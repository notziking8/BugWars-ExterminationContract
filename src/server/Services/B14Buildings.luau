-- Walk-in buildings for Quarantine Zone B-14: a port of the Blender generator
-- (art/world/b14_detail.py: wall_run, window_row, stairs, slab_with_hole, building), so
-- doorways, windows, floors, switchback stairs, room partitions and the roof hut sit
-- exactly where they are on the imported Blender meshes.
--
-- Works in Blender's plan coordinates (x, y, z-up) like the original and converts each
-- box on the way out: Blender (x, y, z) -> Roblox (x, z, -y), Blender yaw -> Roblox yaw.
-- The random decoration (window glass and lit panes, blown-out lintels, crumbled parapet,
-- rebar) is replayed from the rolls Blender recorded (B14Data `decor`), not re-rolled, and
-- the main facility gets its roofworks and sign, so everything lines up with the import.
-- The facility's basement (b14_detail.py facility_extras) is built too: the terrain under
-- it is carved out, and it gets its own bug collision layer and a Nav entry.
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
local RUST = Color3.fromRGB(90, 58, 38)
local STEEL = Color3.fromRGB(74, 78, 80)
local YELLOW = Color3.fromRGB(200, 150, 26)
local HAZARD = Color3.fromRGB(212, 162, 26)
local PANES = {
	g = { color = Color3.fromRGB(112, 140, 132), mat = Enum.Material.Glass, transparency = 0.55, thick = 0.2 },
	w = { color = Color3.fromRGB(230, 156, 64), mat = Enum.Material.Neon, transparency = 0.15, thick = 0.25 },
	l = { color = Color3.fromRGB(132, 214, 52), mat = Enum.Material.Neon, transparency = 0.15, thick = 0.25 },
}

type Opening = { t: number, w: number, bottom: number, top: number, kind: string }

---------------------------------------------------------------- output
local parent: Instance
-- the building being built: its recorded decoration and how far through it we are
local deco: any = nil
local basementData: any = nil
local paneI, topI = 0, 0
local lintelAt: { [number]: number } = {}
local function box(x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3, yaw: number?, mat: Enum.Material?): Part
	local cf = CFrame.new(x, z, -y) * CFrame.Angles(0, yaw or 0, 0)
	return Build.part(parent, Vector3.new(sx, sz, sy), cf, color, mat or Enum.Material.Concrete)
end

---------------------------------------------------------------- walls with openings
-- exterior: outer wall (windows get their recorded pane); topFloor: its lintels can be blown out
local function wallRun(a: Vector2, b: Vector2, z0: number, h: number, openings: { Opening }, color: Color3, groundFloor: boolean, exterior: boolean?, topFloor: boolean?)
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
		local lintel = top
		if topFloor then
			local blown = lintelAt[topI]
			topI += 1
			if blown then
				lintel = z0 + blown
			end
		end
		piece(t0, t1, z0 + o.top, lintel)
		if exterior and o.kind == "window" then
			paneI += 1
			local kind = if deco then string.sub(deco.panes, paneI, paneI) else "g"
			local pane = PANES[kind]
			if pane then
				local c = a + u * o.t
				local p = box(c.X, c.Y, z0 + (o.bottom + o.top) / 2, o.w - 0.2, pane.thick, o.top - o.bottom - 0.2, pane.color, yaw, pane.mat)
				p.Transparency = pane.transparency
				p.CastShadow = false
			end
		end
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

---------------------------------------------------------------- the main facility
-- roof silo, cooling stacks, a hazard band along the front and the stencil sign
-- (b14_detail.py facility_extras; the basement is built separately below)
local function facilityExtras(cx: number, cy: number, w: number, d: number, rz: number)
	local function cyl(x: number, y: number, z: number, r: number, h: number, c: Color3, mat: Enum.Material)
		return Build.cyl(parent, h, r * 2, CFrame.new(x, z, -y), c, mat)
	end
	local ax, ay = cx + 18, cy + 6
	cyl(ax, ay, rz + 10, 18, 20, STEEL, Enum.Material.DiamondPlate)
	cyl(ax, ay, rz + 20.6, 19, 1.2, YELLOW, Enum.Material.Metal)
	cyl(ax, ay, rz + 3, 18.6, 2, HAZARD, Enum.Material.Metal)
	for k = 0, 3 do -- legs / braces
		local a = k * math.pi / 2 + 0.4
		box(ax + math.cos(a) * 17, ay + math.sin(a) * 17, rz + 1, 2, 2, 2.4, RUST, nil, Enum.Material.CorrodedMetal)
	end
	for k = 0, 2 do
		cyl(cx - w / 2 + 16 + k * 12, cy + d / 2 - 14, rz + 6, 3, 12, RUST, Enum.Material.CorrodedMetal)
	end
	local band = box(cx, cy - d / 2 - 0.75, 2, w, 0.4, 2, HAZARD, nil, Enum.Material.Metal)
	band.CanCollide = false
	Build.hazard(band, Enum.NormalId.Back, 1)
	local text = "QUARANTINE ZONE B-14"
	local board = box(cx - 30, cy - d / 2 - 1, 22, #text * 4.5 * 0.62 + 3, 0.3, 4.5 * 2.2, Color3.fromRGB(217, 168, 28), nil, Enum.Material.Fabric)
	board.CanCollide = false
	Build.sign(board, Enum.NormalId.Back, text, Color3.fromRGB(26, 24, 22), Color3.fromRGB(217, 168, 28))
end

---------------------------------------------------------------- the facility basement
-- bm is B14Data.basement (Roblox coordinates); built in Blender plan coordinates like the rest
local function basement(bm: any)
	local x0, x1 = bm.room.x0, bm.room.x1
	local y0, y1 = -bm.room.z1, -bm.room.z0 -- Blender y: south wall at y0
	local bx, by, bw, bd = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
	local bz, bh = bm.floor, 12
	local rx0, rx1 = bm.ramp.x0, bm.ramp.x1
	local ry0, ry1 = -bm.ramp.zTop, -bm.ramp.zBottom -- high end at ry0
	local floorTop = Z0 + 0.3

	-- dig it out of the terrain (whole 4-stud voxels, so nothing pokes through the parts)
	local function carve(xa: number, xb: number, za: number, zb: number)
		local ax, bx2 = math.floor(xa / 4) * 4, math.ceil(xb / 4) * 4
		local az, bz2 = math.floor(za / 4) * 4, math.ceil(zb / 4) * 4
		local ya, yb = math.floor((bz - 4) / 4) * 4, 4
		workspace.Terrain:FillBlock(CFrame.new((ax + bx2) / 2, (ya + yb) / 2, (az + bz2) / 2), Vector3.new(bx2 - ax, yb - ya, bz2 - az), Enum.Material.Air)
	end
	carve(x0 - T, x1 + T, bm.room.z0 - T, bm.room.z1 + T)
	carve(rx0 - T, rx1 + T, bm.ramp.zBottom, bm.ramp.zTop)

	local function wall(x: number, y: number, sx: number, sy: number, zb: number, zt: number)
		box(x, y, (zb + zt) / 2, sx, sy, zt - zb, COLORS.warehouse)
		Colliders.addBox(CFrame.new(x, 0, -y), sx, sy, zt - zb) -- on the basement layer
	end
	Colliders.setLayer("basement")
	box(bx, by, bz - 0.5, bw, bd, 1, DARK)
	wall(bx, y1, bw, T, bz, bz + bh)
	wall(x0, by, T, bd, bz, bz + bh)
	wall(x1, by, T, bd, bz, bz + bh)
	for _, seg in { { x0, rx0 }, { rx1, x1 } } do -- south wall, open where the ramp comes in
		if seg[2] - seg[1] > 0.05 then
			wall((seg[1] + seg[2]) / 2, y0, seg[2] - seg[1], T, bz, bz + bh)
		end
	end
	-- the ramp and the walls down both sides of its pit
	local rl = ry1 - ry0
	local pitch = math.atan2(Z0 - bz, rl)
	local rcx, rcy = (rx0 + rx1) / 2, (ry0 + ry1) / 2
	Build.part(parent, Vector3.new(rx1 - rx0, 0.8, rl / math.cos(pitch)), CFrame.new(rcx, (Z0 + bz) / 2, -rcy) * CFrame.fromAxisAngle(Vector3.xAxis, -pitch), DARK, Enum.Material.Concrete)
	for _, x in { rx0 - T / 2, rx1 + T / 2 } do
		wall(x, (ry0 + y0) / 2, T, y0 - ry0, bz - 0.5, floorTop)
	end
	Colliders.setLayer(nil)

	-- safety rail round the pit on the hall floor, open at the top of the ramp
	local function rail(a: Vector2, b: Vector2)
		local D = b - a
		local yaw = math.atan2(D.Y, D.X)
		local n = math.max(1, math.ceil(D.Magnitude / 4))
		for k = 0, n do
			local p = a + D * (k / n)
			box(p.X, p.Y, floorTop + 1.8, 0.4, 0.4, 3.6, YELLOW, nil, Enum.Material.Metal)
		end
		local m = (a + b) / 2
		for _, zb in { 1.9, 3.5 } do
			box(m.X, m.Y, floorTop + zb, D.Magnitude, 0.25, 0.25, YELLOW, yaw, Enum.Material.Metal)
		end
		Build.hazard(box(m.X, m.Y, floorTop + 0.15, D.Magnitude, 0.2, 0.3, HAZARD, yaw, Enum.Material.Metal), Enum.NormalId.Front, 0.5)
		Colliders.addBox(CFrame.new(m.X, 0, -m.Y) * CFrame.Angles(0, yaw, 0), D.Magnitude + 0.4, 0.4, 3.6)
	end
	rail(Vector2.new(rx0 - T / 2, ry0), Vector2.new(rx0 - T / 2, ry1 + T / 2))
	rail(Vector2.new(rx1 + T / 2, ry0), Vector2.new(rx1 + T / 2, ry1 + T / 2))
	rail(Vector2.new(rx0 - T / 2, ry1 + T / 2), Vector2.new(rx1 + T / 2, ry1 + T / 2))

	-- cold lab lights
	for _, lx in { bx - bw / 4, bx + bw / 4 } do
		local lamp = box(lx, by, bz + bh - 0.5, 6, 1.2, 0.3, Color3.fromRGB(200, 255, 214), nil, Enum.Material.Neon)
		lamp.CanCollide = false
		Build.light(lamp, "PointLight", Color3.fromRGB(190, 255, 205), 1.1, 34, { Shadows = false })
	end

	-- and the bugs' way down: one flow-field area over the room and the ramp pit
	local ax0, ax1 = math.min(x0, rx0) - T, math.max(x1, rx1) + T
	local az0, az1 = math.min(bm.room.z0, bm.ramp.zBottom) - T, math.max(bm.room.z1, bm.ramp.zTop)
	Nav.setBasement({
		area = { cx = (ax0 + ax1) / 2, cz = (az0 + az1) / 2, hw = (ax1 - ax0) / 2, hd = (az1 - az0) / 2, layer = "basement" },
		entry = Vector3.new(rcx, floorTop, bm.ramp.zTop + 5),
		down = Vector3.new(rcx, 0, bm.ramp.zTop - 10),
		top = Vector3.new(rcx, 0, bm.ramp.zTop - 3),
	})
end

---------------------------------------------------------------- one building
local function building(b: any)
	-- back to Blender plan coordinates
	local cx, cy = b.pos.X, -b.pos.Z
	local w, d = b.size.X, b.size.Z
	local floors, fh, style, enterable = b.floors, b.floorHeight, b.style, b.enter
	local color = COLORS[style] or Color3.fromRGB(112, 110, 104)
	deco, paneI, topI = b.decor, 0, 0
	local sub = if basementData and basementData.building == b.name then basementData else nil
	table.clear(lintelAt)
	if deco then
		for _, l in deco.lintels do
			lintelAt[l[1]] = l[2]
		end
	end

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
			wallRun(a, bb, z, fh, ops, color, f == 0 and enterable, true, f == floors - 1)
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
		local floorHole = if f > 0 and enterable then hole else nil
		if f == 0 and sub then -- the pit of the basement ramp
			floorHole = { sub.ramp.x0, -sub.ramp.zTop, sub.ramp.x1, -sub.ramp.zBottom }
		end
		slab(cx, cy, w - 0.2, d - 0.2, z - 0.2, floorHole, color)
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
	for i = 1, 4 do -- parapet in 8-stud segments, some crumbled away
		local a, bb = corners[i], corners[i % 4 + 1]
		local dd = bb - a
		local n = math.max(1, dd.Magnitude // 8)
		local standing = if deco then deco.parapet[i] else nil
		for k = 0, n - 1 do
			if not standing or string.sub(standing, k + 1, k + 1) == "1" then
				local p = a + dd * ((k + 0.5) / n)
				box(p.X, p.Y, rz + 1.0, dd.Magnitude / n + 0.05, T, 2.4, color, math.atan2(dd.Y, dd.X))
			end
		end
	end
	if deco then -- rusted rebar sticking out of the damaged roof edge
		for _, r in deco.rebar do
			local x, y, hgt, tx, ty = r[1], r[2], r[3], r[4], r[5]
			-- Blender Euler (tx, ty, 0) about its x and y axes = Roblox x and -z
			local cf = CFrame.new(x, rz + hgt / 2, -y) * CFrame.fromAxisAngle(Vector3.zAxis, -ty) * CFrame.fromAxisAngle(Vector3.xAxis, tx)
			Build.part(parent, Vector3.new(0.35, hgt, 0.35), cf, RUST, Enum.Material.CorrodedMetal, { CanCollide = false, CastShadow = false })
		end
		if paneI ~= #deco.panes then
			warn(string.format("B14Buildings: %s built %d windows but Blender recorded %d", b.name, paneI, #deco.panes))
		end
	end
	if style == "facility" then
		facilityExtras(cx, cy, w, d, rz)
	end
	if sub then
		basement(sub)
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

-- basementDef: B14Data.basement (optional)
function B14Buildings.build(folder: Instance, list: { any }, basementDef: any?)
	parent = folder
	basementData = basementDef
	for _, b in list do
		local m = Instance.new("Model")
		m.Name = b.name
		m.Parent = folder
		parent = m
		building(b)
	end
	deco = nil
end

return B14Buildings
