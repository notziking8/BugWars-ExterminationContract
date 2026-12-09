-- Quarantine Zone B-14 (Map 01), built from the Blender map's data (Maps/B14Data):
--   * Roblox smooth terrain from the same height field: mud and moss, asphalt roads,
--     concrete pads, a rock rim, the hive basin and green toxic rivers you can wade
--   * gray-box buildings, towers, helipad, overpass, catwalk and gates at the layout
--     positions; invisible walls along the plateau rim so nobody falls off the cliffs
--   * the Settlement (safe zone) on its own plateau outside the West Gate
-- If the Blender sections have been imported into ServerStorage.Maps.B14 (see
-- IMPORT_INTO_STUDIO.md), they're lined up with the data and used as the visuals: the
-- gray-box structures turn invisible but keep doing the collision.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Config = require(Shared.Config)
local Ground = require(Shared.Ground)
local Colliders = require(script.Parent.Colliders)

local WorldB14 = {}

local Y = Color3.fromRGB(245, 197, 24)
local BLACK = Color3.fromRGB(22, 20, 18)
local GREEN = Color3.fromRGB(124, 252, 0)
local CONCRETE = Color3.fromRGB(96, 94, 88)
local METAL = Color3.fromRGB(58, 62, 66)

local rng = Random.new(14)
local function R(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end
local function chance(p: number): boolean
	return rng:NextNumber() < p
end
local function at(x: number, z: number): Vector3
	return Vector3.new(x, Ground.at(x, z), z)
end

---------------------------------------------------------------- terrain
local MATERIAL = {
	g = Enum.Material.Mud,
	G = Enum.Material.Grass,
	a = Enum.Material.Asphalt,
	c = Enum.Material.Concrete,
	w = Enum.Material.Mud,
	r = Enum.Material.Rock,
	h = Enum.Material.Ground,
}

local function terrain(D: any)
	local T = workspace.Terrain
	T:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(64, 56, 40))
	T:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(58, 70, 38))
	T:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(46, 48, 46))
	T:SetMaterialColor(Enum.Material.Concrete, Color3.fromRGB(92, 90, 84))
	T:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(84, 80, 74))
	T:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(78, 52, 26))
	T.WaterColor = Color3.fromRGB(92, 170, 34)
	T.WaterTransparency = 0.2
	T.WaterReflectance = 0.35
	T.WaterWaveSize = 0.06
	T.WaterWaveSpeed = 4
	-- lowland far below the cliffs
	T:FillBlock(CFrame.new(0, -104, 0), Vector3.new(4200, 8, 4200), Enum.Material.Mud)

	local VOX = 4
	local CH = 32 -- columns per chunk side
	local water = D.water :: number
	local x0 = math.floor(D.x0 / VOX) * VOX
	local z0 = math.floor(D.z0 / VOX) * VOX
	local x1 = D.x0 + (D.nx - 1) * D.cell
	local z1 = D.z0 + (D.nz - 1) * D.cell
	local chunks = 0
	for cx = x0, x1, CH * VOX do
		for cz = z0, z1, CH * VOX do
			local hs, ms = {}, {}
			local lo, hi = math.huge, -math.huge
			for i = 1, CH do
				hs[i], ms[i] = {}, {}
				for k = 1, CH do
					local x, z = cx + (i - 0.5) * VOX, cz + (k - 0.5) * VOX
					local h = Ground.surface(x, z)
					hs[i][k] = h
					ms[i][k] = Ground.material(x, z)
					lo, hi = math.min(lo, h), math.max(hi, h)
				end
			end
			local y0 = math.floor((lo - 8) / VOX) * VOX
			local y1 = math.ceil((math.max(hi, water) + VOX) / VOX) * VOX
			local ny = (y1 - y0) // VOX
			local mats, occ = table.create(CH), table.create(CH)
			for i = 1, CH do
				local mi, oi = table.create(ny), table.create(ny)
				mats[i], occ[i] = mi, oi
				for j = 1, ny do
					local yb = y0 + (j - 1) * VOX
					local mj, oj = table.create(CH), table.create(CH)
					mi[j], oi[j] = mj, oj
					for k = 1, CH do
						local h = hs[i][k]
						local solid = math.clamp((h - yb) / VOX, 0, 1)
						local code = ms[i][k]
						if solid > 0 then
							-- steep faces read as rock whatever the paint says
							mj[k] = if solid >= 1 and h - yb > 10 then Enum.Material.Rock else MATERIAL[code] or Enum.Material.Mud
							oj[k] = solid
						elseif code == "w" and yb < water then
							mj[k] = Enum.Material.Water
							oj[k] = math.clamp((water - yb) / VOX, 0, 1)
						else
							mj[k] = Enum.Material.Air
							oj[k] = 0
						end
					end
				end
			end
			T:WriteVoxels(Region3.new(Vector3.new(cx, y0, cz), Vector3.new(cx + CH * VOX, y1, cz + CH * VOX)), VOX, mats, occ)
			chunks += 1
			if chunks % 6 == 0 then
				task.wait()
			end
		end
	end
end

---------------------------------------------------------------- structures
local function rounds(parent: Instance, D: any)
	for _, r in D.rounds do
		local p = at(r.pos.X, r.pos.Z)
		if r.style == "watertower" then
			for i = 0, 3 do
				local a = i * math.pi / 2 + math.pi / 4
				Build.part(parent, Vector3.new(1.4, r.height * 0.6, 1.4), CFrame.new(p + Vector3.new(math.cos(a) * r.radius * 0.6, r.height * 0.3, math.sin(a) * r.radius * 0.6)), METAL, Enum.Material.CorrodedMetal)
			end
			local tankP = Build.cyl(parent, r.height * 0.4, r.radius * 2, CFrame.new(p + Vector3.new(0, r.height * 0.8, 0)), Color3.fromRGB(110, 112, 104), Enum.Material.CorrodedMetal)
			Build.sign(tankP, Enum.NormalId.Front, "B-14", BLACK)
			Colliders.addCircle(p.X, p.Z, r.radius * 0.7, r.height)
		elseif r.style == "silo" then
			Build.cyl(parent, r.height, r.radius * 2, CFrame.new(p + Vector3.new(0, r.height / 2, 0)), Color3.fromRGB(120, 118, 110), Enum.Material.Metal)
			Build.ball(parent, r.radius * 2, CFrame.new(p + Vector3.new(0, r.height, 0)), Color3.fromRGB(110, 108, 100), Enum.Material.Metal)
			Build.cyl(parent, 1.4, r.radius * 2 + 0.4, CFrame.new(p + Vector3.new(0, r.height * 0.7, 0)), Y, Enum.Material.Metal)
			local glow = Build.part(parent, Vector3.new(2, r.height * 0.5, 0.4), CFrame.new(p + Vector3.new(0, r.height * 0.4, -r.radius - 0.1)), GREEN, Enum.Material.Neon, { CanCollide = false })
			Build.light(glow, "PointLight", GREEN, 1.2, 24)
			Colliders.addCircle(p.X, p.Z, r.radius, r.height)
		else -- bunker / generator dome
			Build.cyl(parent, r.height * 0.5, r.radius * 2, CFrame.new(p + Vector3.new(0, r.height * 0.25, 0)), CONCRETE, Enum.Material.Concrete)
			Build.ball(parent, r.radius * 2, CFrame.new(p + Vector3.new(0, r.height * 0.4, 0)), Color3.fromRGB(86, 84, 78), Enum.Material.Concrete)
			local door = Build.part(parent, Vector3.new(8, 7, 1), CFrame.new(p + Vector3.new(0, 3.5, -r.radius + 0.2)), METAL, Enum.Material.DiamondPlate)
			Build.hazard(door, Enum.NormalId.Front, 1)
			Colliders.addCircle(p.X, p.Z, r.radius, r.height)
		end
	end
end

local function buildings(parent: Instance, D: any, kit: any)
	for _, b in D.buildings do
		local x, z, w, h, d = b.pos.X, b.pos.Z, b.size.X, b.size.Y, b.size.Z
		if b.style == "warehouse" then
			kit.warehouse(parent, x, z, w, d, nil)
		elseif b.style == "military" then
			kit.warehouse(parent, x, z, w, d, "QUARANTINE ZONE B-14")
		else
			kit.ruinedTower(parent, x, z, w, d, h, "streets")
		end
		if b.style == "facility" then
			local sign = Build.part(parent, Vector3.new(w * 0.5, 9, 0.4), CFrame.new(x, h * 0.7, z + d / 2 + 0.4), Y, Enum.Material.SmoothPlastic, { CanCollide = false })
			Build.sign(sign, Enum.NormalId.Back, "B-14 RESEARCH FACILITY", BLACK, Y, "QUARANTINE IN EFFECT")
		end
	end
end

local function polylineParts(parent: Instance, pts: { Vector2 }, height: number, width: number, thick: number, rail: boolean)
	for i = 1, #pts - 1 do
		local a = Vector3.new(pts[i].X, height, pts[i].Y)
		local b = Vector3.new(pts[i + 1].X, height, pts[i + 1].Y)
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt((a + b) / 2, b)
		Build.part(parent, Vector3.new(width, thick, len + width * 0.5), cf, Color3.fromRGB(70, 70, 66), Enum.Material.DiamondPlate)
		if rail then
			for _, side in { -1, 1 } do
				Build.part(parent, Vector3.new(0.4, 3, len), cf * CFrame.new(side * width / 2, 1.5 + thick / 2, 0), Y, Enum.Material.Metal)
			end
		end
		-- pillars down to the ground
		local n = math.max(1, math.floor(len / 34))
		for k = 0, n - 1 do
			local p = a:Lerp(b, (k + 0.5) / n)
			local g = Ground.at(p.X, p.Z)
			local ph = height - g
			if ph > 2 then
				Build.part(parent, Vector3.new(2.4, ph, 2.4), CFrame.new(p.X, g + ph / 2, p.Z), CONCRETE, Enum.Material.Concrete)
				Colliders.addCircle(p.X, p.Z, 1.6, ph)
			end
		end
	end
end

local function helipad(parent: Instance, D: any)
	local hp = D.helipad
	local p = Vector3.new(hp.pos.X, 0, hp.pos.Z)
	local pad = Build.cyl(parent, hp.height, hp.radius * 2, CFrame.new(p + Vector3.new(0, hp.height / 2, 0)), Color3.fromRGB(72, 72, 70), Enum.Material.Concrete)
	pad.Name = "Helipad"
	Build.part(parent, Vector3.new(3, 0.2, 18), CFrame.new(p + Vector3.new(-5, hp.height + 0.1, 0)), Y, Enum.Material.Neon, { CanCollide = false })
	Build.part(parent, Vector3.new(3, 0.2, 18), CFrame.new(p + Vector3.new(5, hp.height + 0.1, 0)), Y, Enum.Material.Neon, { CanCollide = false })
	Build.part(parent, Vector3.new(10, 0.2, 3), CFrame.new(p + Vector3.new(0, hp.height + 0.1, 0)), Y, Enum.Material.Neon, { CanCollide = false })
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local l = Build.ball(parent, 1, CFrame.new(p + Vector3.new(math.cos(a) * (hp.radius - 1.5), hp.height + 0.4, math.sin(a) * (hp.radius - 1.5))), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, { CanCollide = false })
		if i % 4 == 0 then
			Build.light(l, "PointLight", Color3.fromRGB(255, 120, 40), 1.2, 16)
		end
	end
	-- ramp up from the west (the extraction road side); a wedge is tall at its +Z end
	Build.wedge(parent, Vector3.new(14, hp.height, 26), CFrame.new(p + Vector3.new(-hp.radius - 11, hp.height / 2, 0)) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(70, 70, 68), Enum.Material.Concrete)
	Colliders.addCircle(p.X, p.Z, hp.radius, hp.height)
end

local function gates(parent: Instance, D: any)
	for _, g in D.gates do
		local p = at(g.pos.X, g.pos.Z)
		local inward = Vector3.new(-p.X, 0, -p.Z).Unit
		local cf = CFrame.lookAt(p, p + inward) -- looking into the zone, X spans the road
		for _, sx in { -15, 15 } do
			local pil = Build.part(parent, Vector3.new(5, 22, 5), cf * CFrame.new(sx, 11, 0), Color3.fromRGB(64, 62, 58), Enum.Material.Concrete)
			Build.hazard(Build.part(parent, Vector3.new(5.2, 3, 5.2), cf * CFrame.new(sx, 2, 0), Y), Enum.NormalId.Front, 0.8)
			Colliders.addBox(pil.CFrame, 5, 5, 22)
		end
		local lintel = Build.part(parent, Vector3.new(35, 4, 3), cf * CFrame.new(0, 23, 0), Color3.fromRGB(48, 46, 42), Enum.Material.Metal)
		if g.open then
			Build.sign(lintel, Enum.NormalId.Front, "QUARANTINE ZONE B-14", Y, Color3.fromRGB(30, 28, 24), "AUTHORISED EXTERMINATORS ONLY")
			Build.sign(lintel, Enum.NormalId.Back, "SETTLEMENT 03", Y, Color3.fromRGB(30, 28, 24), "SAFE ZONE")
		else
			Build.sign(lintel, Enum.NormalId.Front, g.name:upper() .. " GATE", Y, Color3.fromRGB(30, 28, 24), "SEALED")
			local slab = Build.part(parent, Vector3.new(25, 18, 1.6), cf * CFrame.new(0, 9, 0), Color3.fromRGB(80, 80, 76), Enum.Material.DiamondPlate)
			Build.hazard(slab, Enum.NormalId.Front, 2)
			Build.hazard(slab, Enum.NormalId.Back, 2)
			Colliders.addBox(slab.CFrame, 25, 1.6, 18)
		end
		local lamp = Build.part(parent, Vector3.new(26, 0.4, 0.4), cf * CFrame.new(0, 20.8, -1.8), Y, Enum.Material.Neon)
		Build.light(lamp, "SpotLight", Color3.fromRGB(255, 210, 120), 2.5, 40, { Face = Enum.NormalId.Bottom, Angle = 120 })
	end
end

---------------------------------------------------------------- the edge: invisible walls
local function segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

local function wall(parent: Instance, a: Vector2, b: Vector2)
	local len = (b - a).Magnitude
	if len < 0.5 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(Vector3.new(mid.X, 30, mid.Y), Vector3.new(b.X, 30, b.Y))
	-- invisible and unqueryable: stops bodies, not cameras or bullets
	local w = Build.part(parent, Vector3.new(2, 160, len + 2), cf, BLACK, Enum.Material.SmoothPlastic, { Transparency = 1, CastShadow = false, CanQuery = false })
	w.Name = "EdgeWall"
	Colliders.addBox(cf, 2, len + 2, 100)
end

local function walls(parent: Instance, D: any)
	local poly = D.island :: { Vector2 }
	local bA = Vector2.new(D.bridge.a.X, D.bridge.a.Z)
	local bB = Vector2.new(D.bridge.b.X, D.bridge.b.Z)
	local hw = D.bridge.halfWidth
	local bridgeMid = (bA + bB) / 2
	-- island rim, leaving a gap where the bridge meets the West Gate
	for i = 1, #poly do
		local a, b = poly[i], poly[i % #poly + 1]
		local len = (b - a).Magnitude
		local steps = math.max(1, math.ceil(len / 12))
		local runStart: Vector2? = nil
		for s = 0, steps do
			local p = a:Lerp(b, s / steps)
			local open = segDist(p, bA, bB) < hw
			if not open and not runStart then
				runStart = p
			elseif (open or s == steps) and runStart then
				wall(parent, runStart, p)
				runStart = nil
			end
		end
	end
	-- the plateau, open toward the bridge
	local c = Vector2.new(D.safe.pos.X, D.safe.pos.Z)
	local r = D.safe.plateau - 2
	local toBridge = (bridgeMid - c).Unit
	local SEG = 36
	for i = 0, SEG - 1 do
		local a0, a1 = i / SEG * math.pi * 2, (i + 1) / SEG * math.pi * 2
		local p0 = c + Vector2.new(math.cos(a0), math.sin(a0)) * r
		local p1 = c + Vector2.new(math.cos(a1), math.sin(a1)) * r
		local mid = ((p0 + p1) / 2 - c).Unit
		if mid:Dot(toBridge) < math.cos(math.asin(math.min(1, (hw + 4) / r))) then
			wall(parent, p0, p1)
		end
	end
	-- both sides of the bridge
	local dir = (bB - bA).Unit
	local n = Vector2.new(-dir.Y, dir.X)
	for _, side in { -1, 1 } do
		wall(parent, bA - dir * 10 + n * side * hw, bB + dir * 6 + n * side * hw)
	end
end

---------------------------------------------------------------- dressing (gray-box mode)
local function dress(props: Instance, D: any, kit: any, keepOut: { { pos: Vector3, r: number } })
	local function free(x: number, z: number, pad: number): boolean
		if not Ground.inside(x, z, 10) or Colliders.blocked(x, z, pad) then
			return false
		end
		for _, k in keepOut do
			if (Vector2.new(x, z) - Vector2.new(k.pos.X, k.pos.Z)).Magnitude < k.r + pad then
				return false
			end
		end
		return true
	end
	-- road furniture: wrecks, barriers, barrels, crates, lamps
	for _, road in D.roads do
		local pts = road.points
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = (b - a).Magnitude
			local dir = (b - a).Unit
			local side = Vector2.new(-dir.Y, dir.X)
			local yaw = math.atan2(-dir.X, -dir.Y)
			for t = 12, len - 12, 34 do
				local s = if chance(0.5) then 1 else -1
				local p = a + dir * (t + R(-6, 6)) + side * s * (road.width / 2 - R(3, 6))
				if free(p.X, p.Y, 6) and Ground.material(p.X, p.Y) == "a" then
					local cf = CFrame.new(at(p.X, p.Y)) * CFrame.Angles(0, yaw + R(-0.4, 0.4), 0)
					local roll = rng:NextNumber()
					if roll < 0.3 then
						kit.car(props, cf)
					elseif roll < 0.5 then
						kit.jersey(props, cf)
					elseif roll < 0.68 then
						kit.barrel(props, at(p.X, p.Y), chance(0.4))
					elseif roll < 0.8 then
						kit.crate(props, cf, R(3.5, 5))
					end
				end
			end
			for t = 20, len - 10, 70 do
				local p = a + dir * t + side * (road.width / 2 + 2)
				if free(p.X, p.Y, 3) then
					kit.streetLamp(props, CFrame.new(at(p.X, p.Y)) * CFrame.Angles(0, yaw + math.pi / 2, 0), chance(0.65))
				end
			end
		end
	end
	-- rocks and scrub across the plateau, resin and egg pods in the hive basin
	local hc = D.hiveCenter
	for _ = 1, 360 do
		local x, z = R(D.x0 + 60, D.x0 + (D.nx - 1) * D.cell - 60), R(D.z0 + 60, D.z0 + (D.nz - 1) * D.cell - 60)
		local m = Ground.material(x, z)
		if m ~= "a" and m ~= "c" and m ~= "w" and free(x, z, 5) then
			local p = at(x, z)
			local hd = (Vector2.new(x, z) - Vector2.new(hc.X, hc.Z)).Magnitude
			if m == "h" or hd < D.hiveRadius then
				if hd > 46 then
					if chance(0.6) then
						kit.resinGrowth(props, p)
					else
						kit.hivePod(props, p, R(5, 9))
					end
				end
			elseif m == "r" then
				kit.rock(props, p, R(6, 15))
			elseif m == "G" then
				if chance(0.35) then
					kit.pine(props, p, R(20, 34))
				else
					kit.bush(props, p)
				end
			elseif chance(0.5) then
				kit.rock(props, p, R(3, 8))
			end
		end
	end
end

-- far-off ruined city on every side, past the cliffs (the reference sheet's skyline)
local function skyline(parent: Instance, kit: any)
	for i = 0, 40 do
		local a = i / 41 * math.pi * 2 + R(-0.04, 0.04)
		local rr = R(900, 1300)
		local w, h = R(60, 120), R(120, 320)
		local p = Vector3.new(math.cos(a) * rr, -100 + h / 2, math.sin(a) * rr)
		local t = Build.part(parent, Vector3.new(w, h, w), CFrame.lookAt(p, Vector3.new(0, p.Y, 0)), Color3.fromRGB(32, 36, 32), Enum.Material.Concrete, { CanCollide = false, CastShadow = false, CanQuery = false })
		kit.windows(t, Enum.NormalId.Front, math.floor(w / 14), math.floor(h / 18), GREEN, 0.2, true)
	end
end

---------------------------------------------------------------- imported Blender sections
local SKIP = { ["01"] = true, ["12"] = true, ["13"] = true } -- terrain (Roblox terrain is used), markers, collision

local function importSections(parent: Instance, D: any): number
	local maps = ServerStorage:FindFirstChild("Maps")
	local src = maps and maps:FindFirstChild("B14")
	if not src then
		return 0
	end
	local n = 0
	for _, child in src:GetChildren() do
		local key = string.match(child.Name, "B14_(%d%d)")
		local sec = key and D.sections[key]
		if sec and not SKIP[key] and child:IsA("Model") then
			local m = child:Clone()
			-- line it up with the bounds it had in Blender, whatever the importer did
			local box, size = m:GetBoundingBox()
			local want = sec.max - sec.min
			local k = ((want.X / math.max(size.X, 0.01)) + (want.Z / math.max(size.Z, 0.01))) / 2
			if math.abs(k - 1) > 0.01 then
				m:ScaleTo(m:GetScale() * k)
				box, size = m:GetBoundingBox()
			end
			local rel = box:ToObjectSpace(m:GetPivot())
			m:PivotTo((box.Rotation + (sec.max + sec.min) / 2) * rel)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
			m.Parent = parent
			n += 1
		end
	end
	return n
end

-- gray-box structures stay as collision behind the imported meshes
local function hideGrayBox(folder: Instance)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
			d.CastShadow = false
		elseif d:IsA("SurfaceGui") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("Light") or d:IsA("Fire") or d:IsA("Smoke") then
			d:Destroy()
		end
	end
end

---------------------------------------------------------------- build
function WorldB14.build(map: Folder, _zone: any, kit: any): any
	local D = Ground.data()
	assert(D, "B14 map data not loaded")
	rng = Random.new(14)
	terrain(D)

	local structures = Instance.new("Folder")
	structures.Name = "Structures"
	structures.Parent = map
	local edge = Instance.new("Folder")
	edge.Name = "Edge"
	edge.Parent = map

	buildings(structures, D, kit)
	rounds(structures, D)
	helipad(structures, D)
	polylineParts(structures, D.overpass.points, D.overpass.height, 12, 1.5, true)
	polylineParts(structures, D.catwalk.points, D.catwalk.height, 5, 0.8, true)
	gates(structures, D)
	walls(edge, D)

	-- the Settlement: built facing -Z like every safe zone, then turned so its gate
	-- looks east across the bridge into the quarantine zone
	local safePos = Vector3.new(D.safe.pos.X, 0, D.safe.pos.Z)
	local safeR = Config.Player.SafeZoneRadius
	local turn = CFrame.new(safePos) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(-safePos)
	Colliders.setTransform(turn)
	local spawn = kit.buildSafeZone(map, safePos, safeR)
	Colliders.setTransform(nil)
	local sz = map:FindFirstChild("SafeZone")
	if sz then
		for _, d in sz:GetDescendants() do
			if d:IsA("BasePart") then
				d.CFrame = turn * d.CFrame
			end
		end
	end

	local hivePositions = {}
	for _, p in D.hiveMines do
		table.insert(hivePositions, at(p.X, p.Z))
	end
	local mainPos = at(D.hiveCenter.X, D.hiveCenter.Z)

	local imported = Instance.new("Folder")
	imported.Name = "Imported"
	imported.Parent = map
	if importSections(imported, D) > 0 then
		hideGrayBox(structures)
	else
		local props = Instance.new("Folder")
		props.Name = "Props"
		props.Parent = map
		local keepOut = { { pos = safePos, r = D.safe.plateau }, { pos = mainPos, r = 60 } }
		for _, h in hivePositions do
			table.insert(keepOut, { pos = h, r = 34 })
		end
		dress(props, D, kit, keepOut)
	end
	local back = Instance.new("Folder")
	back.Name = "Backdrop"
	back.Parent = map
	skyline(back, kit)

	return {
		safe = { pos = safePos, r = safeR },
		spawn = spawn,
		hivePositions = hivePositions,
		mainHivePos = mainPos,
	}
end

return WorldB14
