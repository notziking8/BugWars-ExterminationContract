-- 2D collision for the server-side bug simulation (same idea as the prototype's
-- resolveCollisions). Buildings register oriented boxes, props register circles.
-- A coarse grid keeps lookups cheap with 50+ bugs on the field.
-- Layers keep separate worlds apart: "ground" (everything by default) and "basement"
-- (the facility sub-level, which lies under the hall's walls).
local Colliders = {}

local CELL = 64
type Box = { kind: "box", cx: number, cz: number, ux: number, uz: number, hx: number, hz: number, h: number }
type Circle = { kind: "circle", x: number, z: number, r: number, h: number }
type Col = Box | Circle

local xform: CFrame? = nil -- applied to everything added while set (see setTransform)
local grids: { [string]: { [number]: { Col } } } = { ground = {} }
local layer = "ground" -- where colliders added now go (see setLayer)

local function key(ix: number, iz: number): number
	return ix * 4096 + iz
end

local function insert(c: Col, minX: number, minZ: number, maxX: number, maxZ: number)
	local grid = grids[layer]
	if not grid then
		grid = {}
		grids[layer] = grid
	end
	for ix = math.floor(minX / CELL), math.floor(maxX / CELL) do
		for iz = math.floor(minZ / CELL), math.floor(maxZ / CELL) do
			local k = key(ix, iz)
			local cell = grid[k]
			if not cell then
				cell = {}
				grid[k] = cell
			end
			table.insert(cell, c)
		end
	end
end

-- build something in local space, then rotate/move it into place: colliders added
-- while a transform is set are transformed by it
function Colliders.setTransform(cf: CFrame?)
	xform = cf
end

-- add the following colliders to another layer (nil = back to "ground")
function Colliders.setLayer(name: string?)
	layer = name or "ground"
end

function Colliders.clear()
	grids = { ground = {} }
	layer = "ground"
end

-- footprint of a box: CFrame (yaw only is used) and X/Z size in studs
function Colliders.addBox(cf: CFrame, sx: number, sz: number, h: number?)
	if xform then
		cf = xform * cf
	end
	local look = cf.RightVector
	local c: Box = {
		kind = "box",
		cx = cf.Position.X,
		cz = cf.Position.Z,
		ux = look.X,
		uz = look.Z,
		hx = sx / 2,
		hz = sz / 2,
		h = h or 20,
	}
	local r = math.sqrt(c.hx * c.hx + c.hz * c.hz)
	insert(c, c.cx - r, c.cz - r, c.cx + r, c.cz + r)
end

function Colliders.addCircle(x: number, z: number, r: number, h: number?)
	if xform then
		local p = xform * Vector3.new(x, 0, z)
		x, z = p.X, p.Z
	end
	local c: Circle = { kind = "circle", x = x, z = z, r = r, h = h or 10 }
	insert(c, x - r, z - r, x + r, z + r)
end

-- push a point out of every collider it overlaps; returns the corrected point
function Colliders.resolve(pos: Vector3, r: number, on: string?): Vector3
	local x, z = pos.X, pos.Z
	local grid = grids[on or "ground"]
	local cell = grid and grid[key(math.floor(x / CELL), math.floor(z / CELL))]
	if not cell then
		return pos
	end
	for _, c in cell do
		if c.kind == "circle" then
			local dx, dz = x - c.x, z - c.z
			local min = c.r + r
			local d2 = dx * dx + dz * dz
			if d2 < min * min then
				local d = math.sqrt(d2)
				if d < 1e-3 then
					dx, dz, d = 1, 0, 1
				end
				x = c.x + dx / d * min
				z = c.z + dz / d * min
			end
		else
			-- into box-local space (u = right axis, v = perpendicular)
			local dx, dz = x - c.cx, z - c.cz
			local lu = dx * c.ux + dz * c.uz
			local lv = -dx * c.uz + dz * c.ux
			local ex, ez = c.hx + r, c.hz + r
			if math.abs(lu) < ex and math.abs(lv) < ez then
				local pu, pv = ex - math.abs(lu), ez - math.abs(lv)
				if pu < pv then
					lu = if lu >= 0 then ex else -ex
				else
					lv = if lv >= 0 then ez else -ez
				end
				x = c.cx + lu * c.ux - lv * c.uz
				z = c.cz + lu * c.uz + lv * c.ux
			end
		end
	end
	return Vector3.new(x, pos.Y, z)
end

function Colliders.blocked(x: number, z: number, r: number, on: string?): boolean
	local p = Vector3.new(x, 0, z)
	return (Colliders.resolve(p, r, on) - p).Magnitude > 0.05
end

return Colliders
