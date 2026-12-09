-- Walk-in buildings for Quarantine Zone B-14: a port of the Blender generator
-- (art/world/b14_detail.py: wall_run, window_row, stairs, slab_with_hole, building), so
-- doorways, windows, floors, switchback stairs, room partitions and the roof hut sit
-- exactly where they are on the imported Blender meshes.
--
-- Works in Blender's plan coordinates (x, y, z-up) like the original and converts each
-- box on the way out: Blender (x, y, z) -> Roblox (x, z, -y), Blender yaw -> Roblox yaw.
-- Only the random decoration (blown-out lintels, crumbled parapets, glass) is left out.
--
-- Also registers, per building: ground-floor walls for the bug simulation (Colliders),
-- and doors, stairwell and floor heights for bug navigation (Nav).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Colliders = require(script.Parent.Colliders)
local Nav = require(script.Parent.Nav)

local B14Buildings = {}

local T = 1.2 -- wall thickness
local DOOR_W, DOOR_H = 8.0, 10.0
local WIN_W, WIN_H, SILL = 6.0, 6.0, 4.0
local Z0 = 0.4 -- ground-floor level (the flattened building pads)

local COLORS = {
	facility = Color3.fromRGB(150, 148, 140),
	military = Color3.fromRGB(78, 80, 72),
	warehouse = Color3.fromRGB(104, 102, 96),
	lab = Color3.fromRGB(150, 148, 140),
}
local DARK = Color3.fromRGB(70, 68, 64)
local INNER = Color3.fromRGB(140, 136, 126)

type Opening = { t: number, w: number, bottom: number, top: number, kind: string }

---------------------------------------------------------------- output
local parent: Instance
local function box(x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3, yaw: number?, mat: Enum.Material?): Part
	local cf = CFrame.new(x, z, -y) * CFrame.Angles(0, yaw or 0, 0)
	return Build.part(parent, Vector3.new(sx, sz, sy), cf, color, mat or Enum.Material.Concrete)
end

---------------------------------------------------------------- walls with openings
local function wallRun(a: Vector2, b: Vector2, z0: number, h: number, openings: { Opening }, color: Color3, groundFloor: boolean)
	local D = b - a
	local length = D.Magnitude
	if length < 0.5 then
		return
	end
	local u = D / length
	local yaw = math.atan2(u.Y, u.X)
	local function piece(t0: number, t1: number, zb: number, zt: number)
		if t1 - t0 < 0.05 or zt - zb < 0.05 then
			return
		end
		local c = a + u * ((t0 + t1) / 2)
		box(c.X, c.Y, (zb + zt) / 2, t1 - t0, T, zt - zb, color, yaw)
	end
	table.sort(openings, function(p, q)
		return p.t < q.t
	end)
	local cur = 0
	local top = z0 + h
	for _, o in openings do
		local t0, t1 = o.t - o.w / 2, o.t + o.w / 2
		piece(cur, t0, z0, top)
		piece(t0, t1, z0, z0 + o.bottom)
		piece(t0, t1, z0 + o.top, top)
		cur = t1
	end
	piece(cur, length, z0, top)

	-- bugs live on the ground: the ground-floor wall minus its doorways blocks them
	if groundFloor then
		local function col(t0: number, t1: number)
			if t1 - t0 > 0.05 then
				local c = a + u * ((t0 + t1) / 2)
				Colliders.addBox(CFrame.new(c.X, 0, -c.Y) * CFrame.Angles(0, yaw, 0), t1 - t0, T, h)
			end
		end
		cur = 0
		for _, o in openings do
			if o.kind == "door" then
				col(cur, o.t - o.w / 2)
				cur = o.t + o.w / 2
			end
		end
		col(cur, length)
	end
end

local function windowRow(length: number, doorAt: number?, spacing: number): { Opening }
	local ops: { Opening } = {}
	local n = math.max(1, (length - 6) // spacing)
	local start = (length - (n - 1) * spacing) / 2
	for i = 0, n - 1 do
		local tc = start + i * spacing
		if not (doorAt and math.abs(tc - doorAt) < (DOOR_W + WIN_W) / 2 + 0.5) then
			table.insert(ops, { t = tc, w = WIN_W, bottom = SILL, top = SILL + WIN_H, kind = "window" })
		end
	end
	if doorAt then
		table.insert(ops, { t = doorAt, w = DOOR_W, bottom = 0, top = DOOR_H, kind = "door" })
	end
	return ops
end

---------------------------------------------------------------- stairs and slabs
-- switchback in a 2*width x 24 well: flight 0 climbs +y on the east lane to a landing,
-- flight 1 climbs -y on the west lane to the next floor
local function stairs(x: number, y: number, z0: number, fh: number, width: number)
	local n = math.max(2, math.round((fh / 2) / 0.9))
	local rise = (fh / 2) / n
	local run = 18 / n
	for flight = 0, 1 do
		for k = 0, n - 1 do
			local zt = z0 + flight * fh / 2 + (k + 1) * rise
			local sx = x + (if flight == 0 then width / 2 else -width / 2)
			local sy = if flight == 0 then y - 9 + k * run + run / 2 else y + 9 - k * run - run / 2
			box(sx, sy, zt - rise / 2, width - 0.4, run, rise + 0.02, DARK)
		end
	end
	box(x, y + 10.5, z0 + fh / 2 - 0.3, width * 2, 3, 0.6, DARK) -- half landing
	box(x, y - 10.5, z0 + fh - 0.3, width * 2, 3, 0.6, DARK) -- floor landing
end

local function slab(cx: number, cy: number, w: number, d: number, z: number, hole: { number }?, color: Color3)
	local x0, y0, x1, y1 = cx - w / 2, cy - d / 2, cx + w / 2, cy + d / 2
	if not hole then
		box(cx, cy, z, w, d, 1, color)
		return
	end
	local hx0, hy0, hx1, hy1 = hole[1], hole[2], hole[3], hole[4]
	for _, r in { { x0, y0, x1, hy0 }, { x0, hy1, x1, y1 }, { x0, hy0, hx0, hy1 }, { hx1, hy0, x1, hy1 } } do
		if r[3] - r[1] > 0.05 and r[4] - r[2] > 0.05 then
			box((r[1] + r[3]) / 2, (r[2] + r[4]) / 2, z, r[3] - r[1], r[4] - r[2], 1, color)
		end
	end
end

---------------------------------------------------------------- one building
local function building(b: any)
	-- back to Blender plan coordinates
	local cx, cy = b.pos.X, -b.pos.Z
	local w, d = b.size.X, b.size.Z
	local floors, fh, style, enterable = b.floors, b.floorHeight, b.style, b.enter
	local color = COLORS[style] or Color3.fromRGB(112, 110, 104)

	local swW, swD = 13.0, 24.0
	local sx, sy = cx + w / 2 - T - swW / 2 - 0.5, cy + d / 2 - T - swD / 2 - 0.5
	local hole = { sx - swW / 2, sy - swD / 2, sx + swW / 2, sy + swD / 2 }
	local doors: { [string]: number } = {}
	if enterable then
		doors = { S = 0.5, N = 0.35, W = 0.5, E = 0.62 }
	end
	if style == "facility" then
		doors = { S = 0.5, W = 0.4, N = 0.6 }
	end
	local corners = {
		Vector2.new(cx - w / 2, cy - d / 2),
		Vector2.new(cx + w / 2, cy - d / 2),
		Vector2.new(cx + w / 2, cy + d / 2),
		Vector2.new(cx - w / 2, cy + d / 2),
	}
	local sides = {
		{ "S", corners[1], corners[2], w },
		{ "E", corners[2], corners[3], d },
		{ "N", corners[3], corners[4], w },
		{ "W", corners[4], corners[1], d },
	}
	local navDoors = {}
	for f = 0, floors - 1 do
		local z = Z0 + f * fh
		for _, s in sides do
			local sname, a, bb, length = s[1], s[2], s[3], s[4]
			local doorAt = if f == 0 and doors[sname] then doors[sname] * length else nil
			local ops = windowRow(length, doorAt, if style == "office" then 9.5 else 12.0)
			if style == "warehouse" and f == 0 and sname == "S" then
				ops = {
					{ t = length * 0.3, w = 16, bottom = 0, top = 14, kind = "door" },
					{ t = length * 0.72, w = 16, bottom = 0, top = 14, kind = "door" },
				}
			end
			if style == "facility" and f == 1 and sname == "E" then -- overpass entry
				local keep = {}
				for _, o in ops do
					if math.abs(o.t - length * 0.62) > 12 then
						table.insert(keep, o)
					end
				end
				table.insert(keep, { t = length * 0.62, w = 14, bottom = 0, top = 11, kind = "door" })
				ops = keep
			end
			if style == "facility" and f == 0 and sname == "S" then -- main hall doors
				local keep = {}
				for _, o in ops do
					if math.abs(o.t - length * 0.5) > 16 then
						table.insert(keep, o)
					end
				end
				table.insert(keep, { t = length * 0.5, w = 20, bottom = 0, top = 13, kind = "door" })
				ops = keep
			end
			wallRun(a, bb, z, fh, ops, color, f == 0 and enterable)
			if f == 0 then
				local u = (bb - a).Unit
				local out = Vector2.new(u.Y, -u.X)
				for _, o in ops do
					if o.kind == "door" then
						local p = a + u * o.t
						-- door centre and outward normal, in Roblox (x, z)
						table.insert(navDoors, { pos = Vector3.new(p.X, 0, -p.Y), out = Vector3.new(out.X, 0, -out.Y) })
					end
				end
			end
		end
		-- floor ledges and corner pilasters
		for i = 1, 4 do
			local a, bb = corners[i], corners[i % 4 + 1]
			local dd = bb - a
			local yaw = math.atan2(dd.Y, dd.X)
			local nrm = Vector2.new(math.sin(yaw), -math.cos(yaw))
			local m = (a + bb) / 2 + nrm * 0.8
			box(m.X, m.Y, z + 0.2, dd.Magnitude + 2, 1, 0.8, DARK, yaw)
		end
		for _, p in corners do
			box(p.X, p.Y, z + fh / 2, 2.4, 2.4, fh, DARK)
		end
		slab(cx, cy, w - 0.2, d - 0.2, z - 0.2, if f > 0 and enterable then hole else nil, color)
		if enterable and w > 30 and d > 30 then
			-- rooms: a wall across X at mid-depth, one across Y on the west third, and
			-- the stairwell enclosure (open to the west), each with a doorway
			local ix0, ix1 = cx - w / 2 + T, cx + w / 2 - T
			wallRun(Vector2.new(ix0, cy - 2), Vector2.new(sx - swW / 2 - 1, cy - 2), z + 0.3, fh - 1, { { t = (ix1 - ix0) * 0.25, w = DOOR_W, bottom = 0, top = DOOR_H, kind = "door" } }, INNER, f == 0)
			local jy0, jy1 = cy - d / 2 + T, cy - 2
			wallRun(Vector2.new(cx - w / 6, jy0), Vector2.new(cx - w / 6, jy1), z + 0.3, fh - 1, { { t = (jy1 - jy0) / 2, w = DOOR_W, bottom = 0, top = DOOR_H, kind = "door" } }, INNER, f == 0)
			wallRun(Vector2.new(sx - swW / 2, sy - swD / 2), Vector2.new(sx + swW / 2, sy - swD / 2), z + 0.3, fh - 1, { { t = swW / 2, w = DOOR_W, bottom = 0, top = DOOR_H, kind = "door" } }, INNER, f == 0)
		end
		if enterable then
			stairs(sx, sy, z + 0.3, fh, swW / 2)
			-- a dim work light per floor so the rooms aren't pitch black
			local lamp = box(cx - w / 4, cy - d / 4, z + fh - 1.2, 1.6, 1.6, 0.4, Color3.fromRGB(255, 226, 160), nil, Enum.Material.Neon)
			lamp.CanCollide = false
			Build.light(lamp, "PointLight", Color3.fromRGB(255, 214, 150), 0.8, math.min(40, math.max(w, d) * 0.6), { Shadows = false })
		end
	end
	-- roof slab with the stair hatch, parapet, roof-access hut
	local rz = Z0 + floors * fh
	slab(cx, cy, w, d, rz - 0.2, if enterable then hole else nil, color)
	for i = 1, 4 do
		local a, bb = corners[i], corners[i % 4 + 1]
		local dd = bb - a
		box((a.X + bb.X) / 2, (a.Y + bb.Y) / 2, rz + 1.0, dd.Magnitude, T, 2.4, color, math.atan2(dd.Y, dd.X))
	end
	if enterable then
		local hz = rz + 0.3
		local hut = { Vector2.new(hole[1], hole[2]), Vector2.new(hole[3], hole[2]), Vector2.new(hole[3], hole[4]), Vector2.new(hole[1], hole[4]) }
		for i = 1, 4 do
			local a, bb = hut[i], hut[i % 4 + 1]
			local length = (bb - a).Magnitude
			local ops = if i == 4 then { { t = length / 2, w = DOOR_W, bottom = 0, top = DOOR_H, kind = "door" } } else {}
			wallRun(a, bb, hz, 12, ops, DARK, false)
		end
		box((hole[1] + hole[3]) / 2, (hole[2] + hole[4]) / 2, hz + 12.3, swW + 1.6, swD + 1.6, 0.6, DARK)
	else
		-- sealed: one solid footprint for the bugs
		Colliders.addBox(CFrame.new(cx, 0, -cy), w, d, rz)
	end

	local levels = {}
	for f = 0, floors do
		table.insert(levels, Z0 + f * fh + 0.3) -- walkable top of each slab; the last is the roof
	end
	Nav.addBuilding({
		name = b.name,
		cx = cx,
		cz = -cy,
		hw = w / 2,
		hd = d / 2,
		enterable = enterable,
		doors = navDoors,
		stair = Vector3.new(sx, 0, -sy),
		levels = levels,
	})
end

function B14Buildings.build(folder: Instance, list: { any })
	parent = folder
	for _, b in list do
		local m = Instance.new("Model")
		m.Name = b.name
		m.Parent = folder
		parent = m
		building(b)
	end
end

return B14Buildings
