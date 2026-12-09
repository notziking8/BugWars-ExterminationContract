--!strict
-- Ground height and playable area for the server bug simulation (and anything else that
-- needs "where is the floor here?"). Flat maps: Y = 0 inside the square ±Config.WORLD.
-- Height-mapped maps (Quarantine Zone B-14): a decoded 5-stud grid, bilinear filtered,
-- and an irregular playable area (island polygon + settlement plateau + land bridge).
local Config = require(script.Parent.Config)

local Ground = {}

type Grid = {
	data: any,
	h: { number },
	mat: string,
	nx: number,
	nz: number,
	x0: number,
	z0: number,
	cell: number,
	water: number,
	poly: { Vector2 },
	inward: number, -- +1/-1: which side of each polygon edge is inside
	safeC: Vector2,
	safeR: number,
	bA: Vector2,
	bB: Vector2,
	bHW: number,
	deep: { boolean }, -- cells well inside the playable area (fast accept)
}

local grid: Grid? = nil

---------------------------------------------------------------- geometry helpers
local function segDist(px: number, pz: number, a: Vector2, b: Vector2): (number, number, number)
	local dx, dz = b.X - a.X, b.Y - a.Y
	local l2 = dx * dx + dz * dz
	local t = if l2 > 0 then math.clamp(((px - a.X) * dx + (pz - a.Y) * dz) / l2, 0, 1) else 0
	local qx, qz = a.X + dx * t, a.Y + dz * t
	return math.sqrt((px - qx) ^ 2 + (pz - qz) ^ 2), qx, qz
end

local function inPoly(px: number, pz: number, poly: { Vector2 }): boolean
	local inside = false
	local n = #poly
	local j = n
	for i = 1, n do
		local a, b = poly[i], poly[j]
		if (a.Y > pz) ~= (b.Y > pz) and px < (b.X - a.X) * (pz - a.Y) / (b.Y - a.Y) + a.X then
			inside = not inside
		end
		j = i
	end
	return inside
end

local function polyEdgeDist(px: number, pz: number, poly: { Vector2 }): (number, number)
	local best, bi = math.huge, 1
	local n = #poly
	for i = 1, n do
		local d = segDist(px, pz, poly[i], poly[i % n + 1])
		if d < best then
			best, bi = d, i
		end
	end
	return best, bi
end

-- signed distance into the playable area (positive = inside, by that many studs)
local function depth(g: Grid, x: number, z: number): number
	local best = -math.huge
	local d = polyEdgeDist(x, z, g.poly)
	best = math.max(best, if inPoly(x, z, g.poly) then d else -d)
	best = math.max(best, g.safeR - (Vector2.new(x, z) - g.safeC).Magnitude)
	best = math.max(best, g.bHW - (segDist(x, z, g.bA, g.bB)))
	return best
end

---------------------------------------------------------------- loading
function Ground.load(data: any)
	local alpha = data.alphabet :: string
	local idx: { [number]: number } = {}
	for i = 1, #alpha do
		idx[string.byte(alpha, i)] = i - 1
	end
	local base = #alpha
	local hs = string.gsub(data.heights, "%s", "")
	local ms = string.gsub(data.materials, "%s", "")
	local n = data.nx * data.nz
	assert(#hs == n * 2 and #ms == n, "B14 grid size mismatch")
	local h = table.create(n, 0)
	for i = 1, n do
		local a, b = string.byte(hs, i * 2 - 1, i * 2)
		h[i] = data.qmin + (idx[a] * base + idx[b]) * data.qstep
	end
	-- polygon orientation decides which side of an edge is "in"
	local poly = data.island :: { Vector2 }
	local area = 0
	for i = 1, #poly do
		local a, b = poly[i], poly[i % #poly + 1]
		area += a.X * b.Y - b.X * a.Y
	end
	local g: Grid = {
		data = data,
		h = h,
		mat = ms,
		nx = data.nx,
		nz = data.nz,
		x0 = data.x0,
		z0 = data.z0,
		cell = data.cell,
		water = data.water,
		poly = poly,
		inward = if area > 0 then 1 else -1,
		safeC = Vector2.new(data.safe.pos.X, data.safe.pos.Z),
		safeR = data.safe.plateau,
		bA = Vector2.new(data.bridge.a.X, data.bridge.a.Z),
		bB = Vector2.new(data.bridge.b.X, data.bridge.b.Z),
		bHW = data.bridge.halfWidth,
		deep = {},
	}
	-- precompute "comfortably inside" cells so most clamp() calls are one lookup
	for j = 0, g.nz - 1 do
		for i = 0, g.nx - 1 do
			local x, z = g.x0 + i * g.cell, g.z0 + j * g.cell
			g.deep[j * g.nx + i + 1] = depth(g, x, z) > 16
		end
	end
	grid = g
end

function Ground.unload()
	grid = nil
end

function Ground.active(): boolean
	return grid ~= nil
end

---------------------------------------------------------------- queries
local function cellIndex(g: Grid, x: number, z: number): (number, number, number, number)
	local fx = math.clamp((x - g.x0) / g.cell, 0, g.nx - 1.001)
	local fz = math.clamp((z - g.z0) / g.cell, 0, g.nz - 1.001)
	local i, j = math.floor(fx), math.floor(fz)
	return i, j, fx - i, fz - j
end

-- terrain surface (river beds included)
function Ground.surface(x: number, z: number): number
	local g = grid
	if not g then
		return 0
	end
	local i, j, tx, tz = cellIndex(g, x, z)
	local k = j * g.nx + i + 1
	local h00, h10 = g.h[k], g.h[k + 1]
	local h01, h11 = g.h[k + g.nx], g.h[k + g.nx + 1]
	return (h00 * (1 - tx) + h10 * tx) * (1 - tz) + (h01 * (1 - tx) + h11 * tx) * tz
end

-- terrain material code at a point (see B14Data: g G a c w r h); "g" on flat maps
function Ground.material(x: number, z: number): string
	local g = grid
	if not g then
		return "g"
	end
	local i, j, tx, tz = cellIndex(g, x, z)
	if tx > 0.5 then
		i += 1
	end
	if tz > 0.5 then
		j += 1
	end
	local k = math.min(j, g.nz - 1) * g.nx + math.min(i, g.nx - 1) + 1
	return string.sub(g.mat, k, k)
end

-- where feet go: the surface, or wading depth in the toxic rivers
function Ground.at(x: number, z: number): number
	local g = grid
	if not g then
		return 0
	end
	local s = Ground.surface(x, z)
	if s < g.water - 0.8 and Ground.material(x, z) == "w" then
		return g.water - 0.8
	end
	return s
end

-- the facility sub-level: "ramp" or "room" and the floor height there, or nil
function Ground.basementAt(x: number, z: number): (string?, number)
	local g = grid
	local bm = g and g.data.basement
	if not bm then
		return nil, 0
	end
	local r = bm.room
	if x >= r.x0 and x <= r.x1 and z >= r.z0 and z <= r.z1 then
		return "room", bm.floor
	end
	local p = bm.ramp
	if x >= p.x0 and x <= p.x1 and z <= p.zTop and z >= p.zBottom then
		local t = (p.zTop - z) / (p.zTop - p.zBottom)
		return "ramp", p.yTop + (p.yBottom - p.yTop) * t
	end
	return nil, 0
end

-- the walkable surface under a point at height y: the terrain, a building's floors and
-- roof, or the basement and its ramp (the highest one at or a little above y)
local FLOOR0 = 0.7 -- top of a building's ground slab
function Ground.floor(x: number, z: number, y: number): number
	local base = Ground.at(x, z)
	local g = grid
	if not g then
		return base
	end
	local best, lowest = -math.huge, base
	local function try(h: number)
		lowest = math.min(lowest, h)
		if h <= y + 0.5 and h > best then
			best = h
		end
	end
	try(base)
	local kind, by = Ground.basementAt(x, z)
	if kind then
		try(by)
	end
	for _, b in g.data.buildings or {} do
		if math.abs(x - b.pos.X) <= b.size.X / 2 and math.abs(z - b.pos.Z) <= b.size.Z / 2 then
			for f = 0, b.floors do
				try(FLOOR0 + f * b.floorHeight)
			end
		end
	end
	return if best > -math.huge then best else lowest
end

function Ground.inside(x: number, z: number, margin: number?): boolean
	local g = grid
	local m = margin or 0
	if not g then
		local lim = Config.WORLD - m
		return math.abs(x) <= lim and math.abs(z) <= lim
	end
	return depth(g, x, z) >= m
end

-- nearest point at least `margin` inside the playable area, standing on the ground
function Ground.clamp(pos: Vector3, margin: number): Vector3
	local g = grid
	local x, z = pos.X, pos.Z
	if not g then
		local lim = Config.WORLD - margin
		return Vector3.new(math.clamp(x, -lim, lim), 0, math.clamp(z, -lim, lim))
	end
	local i, j = math.floor((x - g.x0) / g.cell + 0.5), math.floor((z - g.z0) / g.cell + 0.5)
	local fast = i >= 0 and j >= 0 and i < g.nx and j < g.nz and g.deep[j * g.nx + i + 1] and margin <= 12
	if not fast and depth(g, x, z) < margin then
		-- candidates: pushed in from the nearest polygon edge, the plateau, the bridge
		local best, bx, bz = math.huge, x, z
		local function try(cx: number, cz: number)
			if depth(g, cx, cz) >= margin - 0.5 then
				local d = (cx - x) ^ 2 + (cz - z) ^ 2
				if d < best then
					best, bx, bz = d, cx, cz
				end
			end
		end
		local _, ei = polyEdgeDist(x, z, g.poly)
		local a, b = g.poly[ei], g.poly[ei % #g.poly + 1]
		local _, qx, qz = segDist(x, z, a, b)
		local ex, ez = b.X - a.X, b.Y - a.Y
		local len = math.max(1e-3, math.sqrt(ex * ex + ez * ez))
		-- inward normal: left of the edge for counter-clockwise polygons
		local nx, nz = -ez / len * g.inward, ex / len * g.inward
		try(qx + nx * (margin + 0.5), qz + nz * (margin + 0.5))
		try(qx + nx * (margin + 4), qz + nz * (margin + 4))
		local sc = Vector2.new(x, z) - g.safeC
		local sd = if sc.Magnitude > 1e-3 then sc.Unit else Vector2.new(1, 0)
		local sp = g.safeC + sd * math.max(0, g.safeR - margin - 0.5)
		try(sp.X, sp.Y)
		local _, cx, cz = segDist(x, z, g.bA, g.bB)
		local off = Vector2.new(x - cx, z - cz)
		local o = if off.Magnitude > 1e-3 then off.Unit * math.max(0, g.bHW - margin - 0.5) else Vector2.zero
		try(cx + o.X, cz + o.Y)
		if best == math.huge then
			bx, bz = g.safeC.X, g.safeC.Y -- should never happen; somewhere safe
		end
		x, z = bx, bz
	end
	return Vector3.new(x, Ground.at(x, z), z)
end

-- switch maps by name ("B14" = Quarantine Zone B-14; anything else = flat square)
local MAPS = { B14 = "B14Data" }
local loadedName: string? = nil
function Ground.useMap(name: string?)
	local mod = name and MAPS[name]
	if not mod then
		Ground.unload()
		loadedName = nil
	elseif loadedName ~= name then
		Ground.load(require(script.Parent.Maps:FindFirstChild(mod) :: any))
		loadedName = name
	end
end

function Ground.data(): any
	return grid and grid.data
end

return Ground
