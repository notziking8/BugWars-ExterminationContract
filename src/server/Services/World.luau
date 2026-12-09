-- Procedural zone builder. Each zone theme follows one of the concept boards:
--   perimeter   -> 01_Quarantine_Perimeter (sunset, mud, rocks, watchtowers, quarantine walls)
--   streets     -> 02_Infested_City (green night, ruined towers, wrecked cars, hive pods)
--   industrial  -> 05_Hive_Mining_Complex (warehouses, stacks, catwalks, rail carts)
--   residential -> 02/04 mix (apartment blocks, fences, barriers)
--   hive        -> resin growth everywhere, orange sacs, toxic haze
-- The safe zone at spawn follows 03_Safe_Zone, its gate follows 04_Quarantine_Bunker.
--
-- Everything here is gray-box geometry with real materials and lighting. When the
-- Blender kit is ready, swap the builder functions for cloned meshes: positions,
-- colliders and gameplay hooks stay the same.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Config = require(Shared.Config)
local Util = require(Shared.Util)
local Ground = require(Shared.Ground)
local Colliders = require(script.Parent.Colliders)

local S = Config.S
local World = {}

local rng = Util.rng
local function R(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end
local function chance(p: number): boolean
	return rng:NextNumber() < p
end

local Y = Color3.fromRGB(245, 197, 24)
local BLACK = Color3.fromRGB(22, 20, 18)
local GREEN = Color3.fromRGB(124, 252, 0)
local CONCRETE_DK = Color3.fromRGB(78, 76, 70)
local RUST = Color3.fromRGB(122, 72, 40)
local METAL = Color3.fromRGB(58, 62, 66)

local HALF = 360 -- city grid half-size (studs)
local BLOCK = 120
local ROADW = 38
local EDGE = Config.WORLD -- boundary wall

---------------------------------------------------------------- theme setup
local THEMES = {
	perimeter = {
		ground = Enum.Material.Mud, groundColor = Color3.fromRGB(96, 74, 52),
		road = Enum.Material.Ground, roadColor = Color3.fromRGB(110, 86, 60),
		clock = 18.05, ambient = Color3.fromRGB(90, 70, 60), outdoor = Color3.fromRGB(140, 110, 90),
		atmo = Color3.fromRGB(214, 160, 120), decay = Color3.fromRGB(120, 80, 70), density = 0.3, haze = 1.6, glare = 0.6,
		tint = Color3.fromRGB(255, 236, 220), bright = 2.2, skyline = false, cliffs = true, trees = true,
	},
	streets = {
		ground = Enum.Material.Asphalt, groundColor = Color3.fromRGB(52, 54, 50),
		road = Enum.Material.Asphalt, roadColor = Color3.fromRGB(40, 42, 40),
		clock = 0.2, ambient = Color3.fromRGB(40, 64, 36), outdoor = Color3.fromRGB(70, 110, 60),
		atmo = Color3.fromRGB(70, 120, 50), decay = Color3.fromRGB(20, 50, 16), density = 0.38, haze = 2.4, glare = 0,
		tint = Color3.fromRGB(225, 255, 215), bright = 1.4, skyline = true, cliffs = false, trees = false,
	},
	industrial = {
		ground = Enum.Material.Concrete, groundColor = Color3.fromRGB(86, 84, 78),
		road = Enum.Material.Asphalt, roadColor = Color3.fromRGB(46, 46, 44),
		clock = 18.4, ambient = Color3.fromRGB(80, 64, 54), outdoor = Color3.fromRGB(130, 100, 80),
		atmo = Color3.fromRGB(190, 140, 100), decay = Color3.fromRGB(100, 60, 50), density = 0.36, haze = 2.0, glare = 0.4,
		tint = Color3.fromRGB(255, 232, 210), bright = 2.0, skyline = false, cliffs = true, trees = true,
	},
	residential = {
		ground = Enum.Material.Grass, groundColor = Color3.fromRGB(58, 70, 40),
		road = Enum.Material.Asphalt, roadColor = Color3.fromRGB(44, 46, 44),
		clock = 23.5, ambient = Color3.fromRGB(46, 60, 40), outdoor = Color3.fromRGB(80, 110, 70),
		atmo = Color3.fromRGB(90, 130, 70), decay = Color3.fromRGB(30, 60, 26), density = 0.34, haze = 2.0, glare = 0,
		tint = Color3.fromRGB(230, 255, 220), bright = 1.6, skyline = true, cliffs = false, trees = true,
	},
	-- Quarantine Zone B-14: toxic green night under a big moon (map reference sheet)
	b14 = {
		ground = Enum.Material.Mud, groundColor = Color3.fromRGB(60, 54, 40),
		road = Enum.Material.Asphalt, roadColor = Color3.fromRGB(40, 42, 40),
		clock = 0.6, ambient = Color3.fromRGB(46, 70, 40), outdoor = Color3.fromRGB(84, 118, 70),
		atmo = Color3.fromRGB(84, 134, 56), decay = Color3.fromRGB(26, 56, 20), density = 0.36, haze = 2.2, glare = 0,
		tint = Color3.fromRGB(228, 255, 214), bright = 1.6, skyline = true, cliffs = false, trees = false,
	},
	hive = {
		ground = Enum.Material.Mud, groundColor = Color3.fromRGB(60, 44, 26),
		road = Enum.Material.Asphalt, roadColor = Color3.fromRGB(40, 36, 30),
		clock = 20.5, ambient = Color3.fromRGB(70, 46, 24), outdoor = Color3.fromRGB(110, 80, 40),
		atmo = Color3.fromRGB(130, 100, 40), decay = Color3.fromRGB(70, 36, 10), density = 0.45, haze = 2.6, glare = 0.2,
		tint = Color3.fromRGB(255, 230, 190), bright = 1.6, skyline = true, cliffs = false, trees = false,
	},
}

local function ensure(className: string, name: string): any
	local e = Lighting:FindFirstChild(name)
	if not e then
		e = Instance.new(className)
		e.Name = name
		e.Parent = Lighting
	end
	return e
end

local function setupLighting(t: any)
	Lighting.ClockTime = t.clock
	Lighting.Ambient = t.ambient
	Lighting.OutdoorAmbient = t.outdoor
	Lighting.Brightness = t.bright
	Lighting.ExposureCompensation = 0.1
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.8
	Lighting.GeographicLatitude = 30

	local a = ensure("Atmosphere", "BW_Atmosphere")
	a.Color = t.atmo
	a.Decay = t.decay
	a.Density = t.density
	a.Offset = 0.15
	a.Haze = t.haze
	a.Glare = t.glare

	local sky = ensure("Sky", "BW_Sky")
	sky.StarCount = 1500
	sky.MoonAngularSize = 14
	sky.SunAngularSize = 18
	sky.CelestialBodiesShown = true

	local bloom = ensure("BloomEffect", "BW_Bloom")
	bloom.Intensity = 0.9
	bloom.Size = 30
	bloom.Threshold = 0.92

	local cc = ensure("ColorCorrectionEffect", "BW_Grade")
	cc.Contrast = 0.12
	cc.Saturation = 0.12
	cc.Brightness = 0.02
	cc.TintColor = t.tint

	local rays = ensure("SunRaysEffect", "BW_Rays")
	rays.Intensity = 0.06
	rays.Spread = 0.6

	local terrain = workspace.Terrain
	terrain:SetMaterialColor(t.ground, t.groundColor)
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(92, 88, 82))
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(70, 86, 44))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(100, 80, 58))
	pcall(function()
		(terrain :: any).Decoration = true
	end)
end

---------------------------------------------------------------- props
local map: Folder
local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = map
	return f
end

-- a SurfaceGui window grid; lit panes glow under bloom
local function windows(part: BasePart, face: Enum.NormalId, cols: number, rows: number, litColor: Color3, litChance: number, far: boolean?)
	cols = math.clamp(cols, 1, 6)
	rows = math.clamp(rows, 1, if far then 10 else 8)
	local g = Build.surface(part, face, 4)
	g.MaxDistance = if far then 3000 else 700
	g.LightInfluence = 0
	g.Brightness = 2.2
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(0.84, 0.86)
	holder.Position = UDim2.fromScale(0.08, 0.06)
	holder.Parent = g
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromScale(0.5 / cols, 0.45 / rows)
	grid.CellSize = UDim2.fromScale(0.5 / cols, 0.55 / rows)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.Parent = holder
	for _ = 1, cols * rows do
		local w = Instance.new("Frame")
		w.BorderSizePixel = 0
		if chance(litChance) then
			w.BackgroundColor3 = litColor
			w.BackgroundTransparency = R(0, 0.3)
		else
			w.BackgroundColor3 = Color3.fromRGB(14, 16, 14)
			w.BackgroundTransparency = 0.1
		end
		w.Parent = holder
	end
end

local function vines(parent: Instance, base: CFrame, width: number, height: number)
	for _ = 1, math.max(1, math.floor(width / 9)) do
		local len = R(height * 0.25, height * 0.8)
		local x = R(-width / 2 + 1, width / 2 - 1)
		Build.part(parent, Vector3.new(R(1.2, 2.6), len, 0.5), base * CFrame.new(x, -len / 2, -0.4), Color3.fromRGB(R(50, 80), R(80, 110), 30), Enum.Material.Grass, { CanCollide = false, CastShadow = false })
	end
end

local function acidPool(parent: Instance, pos: Vector3, radius: number, light: boolean?)
	local p = Build.cyl(parent, 0.3, radius * 2, CFrame.new(pos.X, 0.06, pos.Z), GREEN, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.25 })
	p.Name = "AcidPool"
	if light then
		Build.light(p, "PointLight", GREEN, 1.6, radius * 2.2)
	end
	return p
end

local function barrel(parent: Instance, pos: Vector3, leaking: boolean?)
	local col = if chance(0.5) then Color3.fromRGB(200, 160, 30) else RUST
	local b = Build.cyl(parent, 4.4, 3, CFrame.new(pos + Vector3.new(0, 2.2, 0)), col, Enum.Material.CorrodedMetal)
	Build.cyl(parent, 0.5, 3.1, CFrame.new(pos + Vector3.new(0, 1.2, 0)), BLACK, Enum.Material.Metal)
	Build.cyl(parent, 0.5, 3.1, CFrame.new(pos + Vector3.new(0, 3.2, 0)), BLACK, Enum.Material.Metal)
	if leaking then
		acidPool(parent, pos + Vector3.new(R(-3, 3), 0, R(-3, 3)), R(2.5, 4))
	end
	Colliders.addCircle(pos.X, pos.Z, 1.6, 4)
	return b
end

local function crate(parent: Instance, cf: CFrame, s: number)
	local wood = chance(0.5)
	local c = Build.part(parent, Vector3.new(s, s * 0.8, s), cf * CFrame.new(0, s * 0.4, 0), if wood then Color3.fromRGB(120, 96, 60) else Color3.fromRGB(70, 78, 56), if wood then Enum.Material.WoodPlanks else Enum.Material.Metal)
	Build.part(parent, Vector3.new(s + 0.2, 0.4, s + 0.2), cf * CFrame.new(0, s * 0.8, 0), BLACK, Enum.Material.Metal)
	Colliders.addBox(c.CFrame, s, s, s)
end

local function jersey(parent: Instance, cf: CFrame)
	local b = Build.part(parent, Vector3.new(10, 3.4, 2.4), cf * CFrame.new(0, 1.7, 0), Color3.fromRGB(170, 166, 156), Enum.Material.Concrete)
	local top = Build.part(parent, Vector3.new(10, 0.6, 2.5), cf * CFrame.new(0, 3.6, 0), Y, Enum.Material.SmoothPlastic)
	Build.hazard(b, Enum.NormalId.Front, 1)
	Build.hazard(b, Enum.NormalId.Back, 1)
	top.Color = BLACK
	Colliders.addBox(b.CFrame, 10, 2.4, 4)
end

local function car(parent: Instance, cf: CFrame)
	local body = Color3.fromRGB(R(90, 130), R(60, 80), R(40, 55))
	local b = Build.part(parent, Vector3.new(7, 2.6, 15), cf * CFrame.new(0, 2.1, 0), body, Enum.Material.CorrodedMetal)
	Build.part(parent, Vector3.new(6.4, 2.2, 7.5), cf * CFrame.new(0, 4.4, 0.8), body:Lerp(BLACK, 0.3), Enum.Material.CorrodedMetal)
	Build.part(parent, Vector3.new(6.2, 1.9, 0.2), cf * CFrame.new(0, 4.4, -2.95), Color3.fromRGB(30, 40, 36), Enum.Material.Glass, { Transparency = 0.3 })
	for _, o in { Vector3.new(-3.4, 1.1, -4.6), Vector3.new(3.4, 1.1, -4.6), Vector3.new(-3.4, 1.1, 4.6), Vector3.new(3.4, 1.1, 4.6) } do
		local w = Build.cyl(parent, 1.2, 2.4, cf * CFrame.new(o) * CFrame.Angles(0, 0, math.pi / 2), BLACK, Enum.Material.Rubber)
		w.CastShadow = false
	end
	Colliders.addBox(b.CFrame, 7, 15, 5)
end

local function streetLamp(parent: Instance, cf: CFrame, lit: boolean)
	Build.part(parent, Vector3.new(0.8, 18, 0.8), cf * CFrame.new(0, 9, 0), METAL, Enum.Material.Metal)
	local arm = Build.part(parent, Vector3.new(0.6, 0.6, 6), cf * CFrame.new(0, 17.6, -2.8), METAL, Enum.Material.Metal)
	local head = Build.part(parent, Vector3.new(2, 0.8, 3), cf * CFrame.new(0, 17.4, -5.6), if lit then Color3.fromRGB(255, 220, 150) else METAL, if lit then Enum.Material.Neon else Enum.Material.Metal)
	if lit then
		Build.light(head, "SpotLight", Color3.fromRGB(255, 200, 130), 3, 48, { Face = Enum.NormalId.Bottom, Angle = 95, Shadows = false })
	end
	arm.CastShadow = false
	Colliders.addCircle(cf.Position.X, cf.Position.Z, 0.8, 18)
end

local function rock(parent: Instance, pos: Vector3, s: number)
	local r = Build.part(parent, Vector3.new(s * R(0.9, 1.4), s * R(0.6, 1.0), s * R(0.9, 1.3)), CFrame.new(pos + Vector3.new(0, s * 0.25, 0)) * CFrame.Angles(R(-0.4, 0.4), R(0, 6.28), R(-0.4, 0.4)), Color3.fromRGB(R(80, 100), R(78, 94), R(72, 86)), Enum.Material.Slate)
	Colliders.addCircle(pos.X, pos.Z, s * 0.55, s)
	return r
end

local function pine(parent: Instance, pos: Vector3, h: number)
	Build.cyl(parent, h * 0.5, h * 0.06, CFrame.new(pos + Vector3.new(0, h * 0.25, 0)), Color3.fromRGB(70, 50, 34), Enum.Material.Wood)
	for i = 0, 3 do
		local s = h * (0.5 - i * 0.1)
		Build.part(parent, Vector3.new(s, h * 0.2, s), CFrame.new(pos + Vector3.new(0, h * (0.35 + i * 0.16), 0)) * CFrame.Angles(0, i * 0.8, 0), Color3.fromRGB(38, 70 + i * 6, 40), Enum.Material.Grass, { CastShadow = true })
	end
	Colliders.addCircle(pos.X, pos.Z, h * 0.05 + 0.8, h)
end

local function bush(parent: Instance, pos: Vector3)
	Build.ball(parent, R(3, 6), CFrame.new(pos + Vector3.new(0, 1, 0)), Color3.fromRGB(R(50, 70), R(80, 100), 34), Enum.Material.Grass, { CanCollide = false })
end

local function hivePod(parent: Instance, pos: Vector3, s: number)
	-- the glowing orange egg clusters from the Infested City board
	Build.ball(parent, s * 1.4, CFrame.new(pos + Vector3.new(0, s * 0.3, 0)), Color3.fromRGB(70, 46, 22), Enum.Material.Slate)
	for i = 1, 3 do
		local o = Vector3.new(R(-s * 0.4, s * 0.4), s * R(0.5, 0.9), R(-s * 0.4, s * 0.4))
		local pod = Build.ball(parent, s * R(0.5, 0.8), CFrame.new(pos + o), Color3.fromRGB(255, 170, 40), Enum.Material.Neon, { CanCollide = false })
		if i == 1 then
			Build.light(pod, "PointLight", Color3.fromRGB(255, 150, 40), 1.4, s * 4)
		end
	end
	for _ = 1, 4 do
		local a = R(0, 6.28)
		Build.part(parent, Vector3.new(0.8, 0.8, s * 2.4), CFrame.new(pos + Vector3.new(math.cos(a) * s * 0.8, 0.4, math.sin(a) * s * 0.8)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(R(-0.3, 0.3), 0, 0), Color3.fromRGB(60, 40, 20), Enum.Material.Slate, { CanCollide = false })
	end
	Colliders.addCircle(pos.X, pos.Z, s * 0.7, s)
end

local function fence(parent: Instance, a: Vector3, b: Vector3)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(mid, mid + (b - a)) * CFrame.Angles(0, math.pi / 2, 0)
	Build.part(parent, Vector3.new(len, 9, 0.2), cf * CFrame.new(0, 4.5, 0), Color3.fromRGB(150, 150, 140), Enum.Material.DiamondPlate, { Transparency = 0.55, CastShadow = false })
	for i = 0, math.floor(len / 10) do
		Build.part(parent, Vector3.new(0.5, 10, 0.5), cf * CFrame.new(-len / 2 + i * 10, 5, 0), METAL, Enum.Material.Metal)
	end
	-- razor wire coil along the top
	Build.cyl(parent, len, 1.4, cf * CFrame.new(0, 10.2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(160, 160, 150), Enum.Material.DiamondPlate, { Transparency = 0.5, CanCollide = false })
	Colliders.addBox(cf, len, 1, 10)
end

local function watchtower(parent: Instance, cf: CFrame, h: number)
	local w = 10
	for _, o in { Vector3.new(-w / 2, 0, -w / 2), Vector3.new(w / 2, 0, -w / 2), Vector3.new(-w / 2, 0, w / 2), Vector3.new(w / 2, 0, w / 2) } do
		Build.part(parent, Vector3.new(1, h, 1), cf * CFrame.new(o + Vector3.new(0, h / 2, 0)), Color3.fromRGB(54, 46, 40), Enum.Material.CorrodedMetal)
	end
	for i = 1, 3 do -- cross bracing
		local y = h * i / 4
		Build.part(parent, Vector3.new(w * 1.4, 0.5, 0.5), cf * CFrame.new(0, y, -w / 2) * CFrame.Angles(0, 0, 0.6 * (i % 2 * 2 - 1)), Color3.fromRGB(54, 46, 40), Enum.Material.CorrodedMetal, { CanCollide = false })
		Build.part(parent, Vector3.new(w * 1.4, 0.5, 0.5), cf * CFrame.new(0, y, w / 2) * CFrame.Angles(0, 0, -0.6 * (i % 2 * 2 - 1)), Color3.fromRGB(54, 46, 40), Enum.Material.CorrodedMetal, { CanCollide = false })
	end
	local floor = Build.part(parent, Vector3.new(w + 3, 1, w + 3), cf * CFrame.new(0, h, 0), Color3.fromRGB(70, 62, 52), Enum.Material.WoodPlanks)
	local cabin = Build.part(parent, Vector3.new(w, 6, w), cf * CFrame.new(0, h + 3.5, 0), Color3.fromRGB(64, 60, 54), Enum.Material.Metal)
	windows(cabin, Enum.NormalId.Front, 3, 1, Color3.fromRGB(255, 210, 120), 0.8)
	windows(cabin, Enum.NormalId.Back, 3, 1, Color3.fromRGB(255, 210, 120), 0.8)
	Build.part(parent, Vector3.new(w + 4, 1, w + 4), cf * CFrame.new(0, h + 7, 0), BLACK, Enum.Material.Metal)
	-- yellow railing
	for _, side in { -1, 1 } do
		Build.part(parent, Vector3.new(w + 3, 0.4, 0.4), cf * CFrame.new(0, h + 2.6, side * (w / 2 + 1.4)), Y, Enum.Material.Metal)
		Build.part(parent, Vector3.new(0.4, 0.4, w + 3), cf * CFrame.new(side * (w / 2 + 1.4), h + 2.6, 0), Y, Enum.Material.Metal)
	end
	-- floodlight
	local lamp = Build.part(parent, Vector3.new(3, 2, 1), cf * CFrame.new(0, h + 8.5, -w / 2) * CFrame.Angles(-0.5, 0, 0), Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
	Build.light(lamp, "SpotLight", Color3.fromRGB(255, 235, 190), 4, 90, { Face = Enum.NormalId.Front, Angle = 50, Shadows = true })
	floor.CastShadow = true
	Colliders.addBox(cf, w + 1, w + 1, h + 8)
end

---------------------------------------------------------------- buildings
local function ruinedTower(parent: Instance, px: number, pz: number, w: number, d: number, h: number, theme: string)
	local cf = CFrame.new(px, h / 2, pz)
	local wallC = Color3.fromRGB(R(80, 110), R(78, 104), R(70, 92))
	local body = Build.part(parent, Vector3.new(w, h, d), cf, wallC, Enum.Material.Concrete)
	local lit = if theme == "streets" or theme == "residential" or theme == "hive" then GREEN else Color3.fromRGB(255, 200, 110)
	local litChance = if theme == "perimeter" or theme == "industrial" then 0.18 else 0.26
	local floors = math.max(2, math.floor(h / 12))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local fw = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then d else w
		windows(body, face, math.max(2, math.floor(fw / 10)), floors, if chance(0.3) then Y else lit, litChance)
	end
	-- floor slabs sticking out every storey
	for i = 1, floors - 1 do
		Build.part(parent, Vector3.new(w + 1.2, 0.8, d + 1.2), CFrame.new(px, i * h / floors, pz), CONCRETE_DK, Enum.Material.Concrete, { CanCollide = false })
	end
	-- broken roofline
	for _ = 1, math.random(2, 4) do
		local cw = R(w * 0.2, w * 0.45)
		local ch = R(3, 9)
		Build.part(parent, Vector3.new(cw, ch, R(d * 0.2, d * 0.5)), CFrame.new(px + R(-w / 3, w / 3), h + ch / 2, pz + R(-d / 3, d / 3)), wallC:Lerp(BLACK, 0.15), Enum.Material.Concrete)
	end
	if chance(0.4) then -- antenna / dish
		Build.part(parent, Vector3.new(0.6, 18, 0.6), CFrame.new(px + w * 0.3, h + 9, pz), METAL, Enum.Material.Metal)
		local red = Build.ball(parent, 1.2, CFrame.new(px + w * 0.3, h + 18, pz), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
		Build.light(red, "PointLight", Color3.fromRGB(255, 40, 30), 1, 14)
	end
	if theme ~= "industrial" then
		vines(parent, CFrame.new(px, h, pz - d / 2 - 0.3), w, h)
		vines(parent, CFrame.new(px, h, pz + d / 2 + 0.3) * CFrame.Angles(0, math.pi, 0), w, h)
	end
	-- a painted quarantine mural on some walls, like the B-14 building
	if chance(0.35) and h > 30 then
		local mural = Build.part(parent, Vector3.new(w * 0.8, h * 0.28, 0.2), CFrame.new(px, h * 0.55, pz - d / 2 - 0.15), Y, Enum.Material.SmoothPlastic, { CanCollide = false })
		local codes = { "QUARANTINE\nZONE B-14", "QUARANTINE\nZONE A-3", "DO NOT\nENTER", "HIVE\nACTIVITY" }
		Build.sign(mural, Enum.NormalId.Front, codes[math.random(1, #codes)], BLACK, Y)
	end
	Colliders.addBox(cf, w, d, h)
end

local function warehouse(parent: Instance, px: number, pz: number, w: number, d: number, label: string?)
	local h = R(22, 30)
	local cf = CFrame.new(px, h / 2, pz)
	local body = Build.part(parent, Vector3.new(w, h, d), cf, Color3.fromRGB(R(56, 72), R(58, 70), R(56, 66)), Enum.Material.CorrodedMetal)
	-- pitched roof
	-- a wedge is tall at its +Z end: both halves rise to the ridge in the middle
	Build.wedge(parent, Vector3.new(w, 7, d / 2), CFrame.new(px, h + 3.5, pz - d / 4), Color3.fromRGB(44, 46, 48), Enum.Material.CorrodedMetal)
	Build.wedge(parent, Vector3.new(w, 7, d / 2), CFrame.new(px, h + 3.5, pz + d / 4) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(44, 46, 48), Enum.Material.CorrodedMetal)
	-- roller door with hazard frame
	local door = Build.part(parent, Vector3.new(w * 0.4, h * 0.55, 0.4), CFrame.new(px, h * 0.275, pz - d / 2 - 0.2), Color3.fromRGB(80, 80, 76), Enum.Material.DiamondPlate)
	local lintel = Build.part(parent, Vector3.new(w * 0.46, 2, 0.6), CFrame.new(px, h * 0.55 + 1, pz - d / 2 - 0.3), Y, Enum.Material.Metal)
	Build.hazard(lintel, Enum.NormalId.Front, 1)
	door.CastShadow = false
	windows(body, Enum.NormalId.Left, math.floor(d / 10), 1, Color3.fromRGB(255, 200, 110), 0.6)
	windows(body, Enum.NormalId.Right, math.floor(d / 10), 1, Color3.fromRGB(255, 200, 110), 0.6)
	local sign = Build.part(parent, Vector3.new(w * 0.6, 5, 0.4), CFrame.new(px, h - 4, pz - d / 2 - 0.25), BLACK, Enum.Material.Metal, { CanCollide = false })
	Build.sign(sign, Enum.NormalId.Front, label or "STORAGE 0" .. math.random(1, 9), Color3.fromRGB(230, 230, 220))
	-- wall lamps
	for _, sx in { -w * 0.3, w * 0.3 } do
		local l = Build.part(parent, Vector3.new(1.6, 0.6, 1), CFrame.new(px + sx, h * 0.6 + 2, pz - d / 2 - 0.6), Color3.fromRGB(255, 220, 150), Enum.Material.Neon, { CanCollide = false })
		Build.light(l, "SpotLight", Color3.fromRGB(255, 200, 130), 2.5, 34, { Face = Enum.NormalId.Bottom, Angle = 110 })
	end
	Colliders.addBox(cf, w, d, h)
end

local function smokestack(parent: Instance, px: number, pz: number)
	local h = R(50, 80)
	Build.cyl(parent, h, 8, CFrame.new(px, h / 2, pz), Color3.fromRGB(96, 84, 76), Enum.Material.Brick)
	Build.cyl(parent, 2, 9, CFrame.new(px, h - 6, pz), BLACK, Enum.Material.Metal)
	Build.cyl(parent, 2, 9, CFrame.new(px, h - 12, pz), Y, Enum.Material.Metal)
	local beacon = Build.ball(parent, 1.4, CFrame.new(px, h + 0.8, pz), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
	Build.light(beacon, "PointLight", Color3.fromRGB(255, 50, 30), 1.5, 20)
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(140, 140, 130)
	smoke.Size = 12
	smoke.RiseVelocity = 8
	smoke.Opacity = 0.12
	smoke.Parent = beacon
	Colliders.addCircle(px, pz, 4.5, h)
end

local function tank(parent: Instance, px: number, pz: number)
	local h = R(16, 26)
	local d = R(14, 20)
	Build.cyl(parent, h, d, CFrame.new(px, h / 2, pz), Color3.fromRGB(120, 118, 110), Enum.Material.Metal)
	Build.cyl(parent, 1.2, d + 0.4, CFrame.new(px, h * 0.7, pz), Y, Enum.Material.Metal)
	Build.part(parent, Vector3.new(2, 2, d * 1.6), CFrame.new(px, h * 0.4, pz) * CFrame.Angles(0, R(0, 3), 0), METAL, Enum.Material.Metal, { CanCollide = false })
	local glow = Build.part(parent, Vector3.new(1.5, h * 0.6, 0.4), CFrame.new(px, h * 0.45, pz - d / 2 - 0.1), GREEN, Enum.Material.Neon, { CanCollide = false })
	glow.Transparency = 0.2
	Colliders.addCircle(px, pz, d / 2, h)
end

local function house(parent: Instance, px: number, pz: number, w: number, d: number)
	local h = R(14, 22)
	local wallC = Color3.fromRGB(R(100, 140), R(96, 126), R(84, 110))
	local cf = CFrame.new(px, h / 2, pz)
	local body = Build.part(parent, Vector3.new(w, h, d), cf, wallC, Enum.Material.Brick)
	Build.wedge(parent, Vector3.new(w + 2, 8, d / 2 + 1), CFrame.new(px, h + 4, pz - d / 4), Color3.fromRGB(70, 46, 40), Enum.Material.Slate)
	Build.wedge(parent, Vector3.new(w + 2, 8, d / 2 + 1), CFrame.new(px, h + 4, pz + d / 4) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(70, 46, 40), Enum.Material.Slate)
	windows(body, Enum.NormalId.Front, math.max(2, math.floor(w / 9)), 2, GREEN, 0.2)
	windows(body, Enum.NormalId.Back, math.max(2, math.floor(w / 9)), 2, Color3.fromRGB(255, 210, 120), 0.2)
	vines(parent, CFrame.new(px, h, pz - d / 2 - 0.3), w, h)
	Colliders.addBox(cf, w, d, h)
end

local function resinGrowth(parent: Instance, pos: Vector3)
	local s = R(5, 12)
	Build.ball(parent, s, CFrame.new(pos + Vector3.new(0, s * 0.2, 0)), Color3.fromRGB(R(90, 110), R(64, 76), 24), Enum.Material.Slate)
	if chance(0.5) then
		local sac = Build.ball(parent, s * 0.4, CFrame.new(pos + Vector3.new(R(-s / 3, s / 3), s * 0.5, R(-s / 3, s / 3))), Color3.fromRGB(240, 160, 30), Enum.Material.Neon, { CanCollide = false })
		Build.light(sac, "PointLight", Color3.fromRGB(255, 150, 40), 1.2, s * 2.5)
	end
	for _ = 1, 2 do
		Build.part(parent, Vector3.new(1.6, R(8, 16), 1.6), CFrame.new(pos + Vector3.new(R(-s / 2, s / 2), 4, R(-s / 2, s / 2))) * CFrame.Angles(R(-0.4, 0.4), 0, R(-0.4, 0.4)), Color3.fromRGB(52, 38, 18), Enum.Material.Slate)
	end
	Colliders.addCircle(pos.X, pos.Z, s * 0.45, s)
end

---------------------------------------------------------------- safe zone
-- built to the Safe Zone board: fortified ring, gate with sign, watchtowers,
-- banners, vendor stalls (Trader / Crafting / Exo Bay / Weapon Rack / Missions)
local function stall(parent: Instance, cf: CFrame, label: string, sub: string, accent: Color3, station: string): BasePart
	local f = Instance.new("Model")
	f.Name = station
	f.Parent = parent
	Build.part(f, Vector3.new(16, 1, 10), cf * CFrame.new(0, 0.5, 0), Color3.fromRGB(64, 58, 50), Enum.Material.WoodPlanks)
	local counter = Build.part(f, Vector3.new(14, 4, 2.4), cf * CFrame.new(0, 3, -3.5), Color3.fromRGB(46, 44, 40), Enum.Material.Metal)
	Build.part(f, Vector3.new(14.4, 0.4, 2.8), cf * CFrame.new(0, 5.2, -3.5), accent, Enum.Material.Neon)
	for _, x in { -7.5, 7.5 } do
		Build.part(f, Vector3.new(0.8, 12, 0.8), cf * CFrame.new(x, 6.5, -4.5), BLACK, Enum.Material.Metal)
		Build.part(f, Vector3.new(0.8, 12, 0.8), cf * CFrame.new(x, 6.5, 4.5), BLACK, Enum.Material.Metal)
	end
	Build.part(f, Vector3.new(17, 0.8, 11), cf * CFrame.new(0, 12.6, 0), Color3.fromRGB(52, 50, 46), Enum.Material.CorrodedMetal)
	local board = Build.part(f, Vector3.new(15, 3.6, 0.6), cf * CFrame.new(0, 10.4, -5.2), BLACK, Enum.Material.Metal)
	Build.sign(board, Enum.NormalId.Front, label, accent, BLACK, sub)
	local strip = Build.part(f, Vector3.new(15, 0.3, 0.4), cf * CFrame.new(0, 8.5, -5.3), accent, Enum.Material.Neon)
	Build.light(strip, "SpotLight", accent, 2, 22, { Face = Enum.NormalId.Bottom, Angle = 120 })
	-- shelves of stock behind the counter
	for i = 0, 2 do
		Build.part(f, Vector3.new(12, 0.4, 2), cf * CFrame.new(0, 3 + i * 2.6, 3.8), Color3.fromRGB(60, 56, 50), Enum.Material.Metal)
		for j = 0, 4 do
			Build.part(f, Vector3.new(1.4, 1.4, 1.2), cf * CFrame.new(-5 + j * 2.5, 4 + i * 2.6, 3.8), if (i + j) % 3 == 0 then accent else Color3.fromRGB(70, 74, 60), if (i + j) % 3 == 0 then Enum.Material.Neon else Enum.Material.Metal, { CanCollide = false })
		end
	end
	-- the interaction point sits in front of the counter
	local pad = Build.part(f, Vector3.new(8, 0.2, 4), cf * CFrame.new(0, 0.15, -7), accent, Enum.Material.Neon, { Transparency = 0.6, CanCollide = false })
	pad.Name = "Interact"
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 3, 0)
	att.Parent = pad
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StationPrompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = label
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt:SetAttribute("Station", station)
	prompt.Parent = att
	Colliders.addBox(cf * CFrame.new(0, 0, 1), 16, 9, 12)
	return counter
end

local function buildSafeZone(parent: Instance, center: Vector3, r: number)
	local sz = Instance.new("Folder")
	sz.Name = "SafeZone"
	sz.Parent = parent
	-- concrete pad + plank walkways
	Build.cyl(sz, 0.6, r * 2 + 6, CFrame.new(center.X, 0.05, center.Z), Color3.fromRGB(92, 90, 84), Enum.Material.Concrete)
	for i = -1, 1 do
		Build.part(sz, Vector3.new(6, 0.5, r * 1.6), CFrame.new(center.X + i * 18, 0.45, center.Z), Color3.fromRGB(96, 76, 54), Enum.Material.WoodPlanks)
	end
	-- hazard ring painted on the ground at the boundary
	local segs = 28
	for i = 0, segs - 1 do
		local a = i / segs * math.pi * 2
		local p = center + Vector3.new(math.sin(a) * (r - 2), 0.42, math.cos(a) * (r - 2))
		Build.part(sz, Vector3.new(2 * math.pi * r / segs, 0.1, 2), CFrame.lookAt(p, Vector3.new(center.X, 0.42, center.Z)), if i % 2 == 0 then Y else BLACK, Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	-- ring wall with a gate facing the city (-Z)
	local SEG = 16
	local wallH = 16
	for i = 0, SEG - 1 do
		local a = (i + 0.5) / SEG * math.pi * 2
		local facing = math.cos(a - math.pi) -- 1 when the segment faces -Z
		if facing < 0.93 then
			local p = center + Vector3.new(math.sin(a) * r, 0, math.cos(a) * r)
			local cf = CFrame.lookAt(p, Vector3.new(center.X, 0, center.Z))
			local segW = 2 * math.pi * r / SEG * 1.08
			local wall = Build.part(sz, Vector3.new(segW, wallH, 3), cf * CFrame.new(0, wallH / 2, 0), Color3.fromRGB(72, 70, 66), Enum.Material.Concrete)
			local band = Build.part(sz, Vector3.new(segW, 1.6, 3.2), cf * CFrame.new(0, wallH - 2.5, 0), Y, Enum.Material.SmoothPlastic)
			Build.hazard(band, Enum.NormalId.Front, 0.8)
			Build.hazard(band, Enum.NormalId.Back, 0.8)
			-- walkway + railing on top
			Build.part(sz, Vector3.new(segW, 0.6, 5), cf * CFrame.new(0, wallH, 1.5), Color3.fromRGB(56, 52, 48), Enum.Material.DiamondPlate)
			wall.CastShadow = true
			if i % 3 == 0 then
				Build.banner(sz, cf * CFrame.new(0, wallH - 7.5, 1.8) * CFrame.Angles(0, math.pi, 0), 6, 9)
			end
			if i % 4 == 1 then
				local lamp = Build.part(sz, Vector3.new(2, 1.2, 1.2), cf * CFrame.new(0, wallH + 4, 1), Color3.fromRGB(255, 225, 160), Enum.Material.Neon)
				Build.part(sz, Vector3.new(0.5, 4, 0.5), cf * CFrame.new(0, wallH + 2, 1), METAL, Enum.Material.Metal)
				Build.light(lamp, "SpotLight", Color3.fromRGB(255, 215, 150), 2.5, 60, { Face = Enum.NormalId.Back, Angle = 70 })
			end
		end
	end
	-- the gate (Quarantine Bunker style): two pillars, lintel with SAFE ZONE sign
	local gz = center.Z - r
	for _, sx in { -15, 15 } do
		local pil = Build.part(sz, Vector3.new(6, 24, 6), CFrame.new(center.X + sx, 12, gz), Color3.fromRGB(64, 62, 58), Enum.Material.Concrete)
		pil.CastShadow = true
		Build.hazard(Build.part(sz, Vector3.new(6.2, 3, 6.2), CFrame.new(center.X + sx, 2, gz), Y), Enum.NormalId.Front, 0.8)
		Colliders.addBox(pil.CFrame, 6, 6, 24)
	end
	local lintel = Build.part(sz, Vector3.new(36, 6, 4), CFrame.new(center.X, 26, gz), Color3.fromRGB(48, 46, 42), Enum.Material.Metal)
	Build.sign(lintel, Enum.NormalId.Front, "SAFE ZONE", Y, Color3.fromRGB(30, 28, 24), "SETTLEMENT 03")
	Build.sign(lintel, Enum.NormalId.Back, "SAFE ZONE", Y, Color3.fromRGB(30, 28, 24), "EXTERMINATOR HUB")
	local gl = Build.part(sz, Vector3.new(30, 0.4, 0.4), CFrame.new(center.X, 22.8, gz - 2.2), Y, Enum.Material.Neon)
	Build.light(gl, "SpotLight", Color3.fromRGB(255, 210, 120), 3, 40, { Face = Enum.NormalId.Bottom, Angle = 120 })
	Build.banner(sz, CFrame.new(center.X - 15, 16, gz - 3.3), 5, 8)
	Build.banner(sz, CFrame.new(center.X + 15, 16, gz - 3.3), 5, 8)
	-- watchtowers either side of the gate
	watchtower(sz, CFrame.new(center.X - 30, 0, gz + 6), 22)
	watchtower(sz, CFrame.new(center.X + 30, 0, gz + 6), 22)

	-- stations, laid out like the hub board: trader left, crafting right, exo bay at the back
	local c = center
	stall(sz, CFrame.new(c.X - 30, 0, c.Z - 4) * CFrame.Angles(0, -0.5, 0), "TRADER", "WEAPON UPGRADES • RESTOCK", Y, "Trader")
	stall(sz, CFrame.new(c.X + 30, 0, c.Z - 4) * CFrame.Angles(0, 0.5, 0), "CRAFTING", "SALVAGE → HARDWARE", Color3.fromRGB(150, 230, 90), "Crafting")
	stall(sz, CFrame.new(c.X, 0, c.Z + 30), "EXO BAY", "BOLT ON EXO-LIMBS", GREEN, "ExoBay")
	stall(sz, CFrame.new(c.X - 32, 0, c.Z + 24) * CFrame.Angles(0, -1.0, 0), "WEAPON RACK", "PICK YOUR LOADOUT", Color3.fromRGB(255, 140, 26), "Rack")
	stall(sz, CFrame.new(c.X + 32, 0, c.Z + 24) * CFrame.Angles(0, 1.0, 0), "MISSIONS", "CONTRACT BRIEFING", Color3.fromRGB(80, 190, 255), "Missions")

	-- campfire with crates
	local fireBase = Build.cyl(sz, 1, 6, CFrame.new(c.X + 12, 0.6, c.Z + 8), Color3.fromRGB(70, 66, 60), Enum.Material.Slate)
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 8
	fire.Parent = fireBase
	Build.light(fireBase, "PointLight", Color3.fromRGB(255, 150, 60), 2.5, 30, { Shadows = true })
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.4
		crate(sz, CFrame.new(c.X + 12 + math.cos(a) * 8, 0, c.Z + 8 + math.sin(a) * 8) * CFrame.Angles(0, a, 0), 3.2)
	end
	-- green fuel cells by the trader (the glowing canisters on the board)
	for i = 0, 2 do
		local cell = Build.cyl(sz, 5, 2.2, CFrame.new(c.X - 44 + i * 2.6, 2.5, c.Z - 14), GREEN, Enum.Material.Neon, { Transparency = 0.15 })
		if i == 1 then
			Build.light(cell, "PointLight", GREEN, 1.4, 16)
		end
	end
	-- comms mast with dish
	local mastX, mastZ = c.X - 42, c.Z + 40
	Build.part(sz, Vector3.new(1.2, 40, 1.2), CFrame.new(mastX, 20, mastZ), METAL, Enum.Material.Metal)
	Build.cyl(sz, 1, 10, CFrame.new(mastX + 2, 38, mastZ) * CFrame.Angles(0, 0, -0.9), Color3.fromRGB(200, 200, 196), Enum.Material.Metal)
	local blink = Build.ball(sz, 1.2, CFrame.new(mastX, 41, mastZ), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
	Build.light(blink, "PointLight", Color3.fromRGB(255, 40, 30), 1, 18)

	-- the spawn pad
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SafeSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(c.X, 0.5, c.Z + 6)
	spawn.Color = Color3.fromRGB(56, 54, 50)
	spawn.Material = Enum.Material.DiamondPlate
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = sz
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	return spawn
end

---------------------------------------------------------------- perimeter / backdrop
local function boundary(parent: Instance, theme: any)
	-- quarantine wall at the edge of the playable square
	local segLen = 60
	for side = 0, 3 do
		for i = -EDGE, EDGE - 1, segLen do
			local along = i + segLen / 2
			local pos: Vector3
			local yaw: number
			if side == 0 then
				pos, yaw = Vector3.new(along, 0, -EDGE), 0
			elseif side == 1 then
				pos, yaw = Vector3.new(along, 0, EDGE), math.pi
			elseif side == 2 then
				pos, yaw = Vector3.new(-EDGE, 0, along), -math.pi / 2
			else
				pos, yaw = Vector3.new(EDGE, 0, along), math.pi / 2
			end
			local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
			local wall = Build.part(parent, Vector3.new(segLen + 0.5, 26, 4), cf * CFrame.new(0, 13, 0), Color3.fromRGB(70, 68, 64), Enum.Material.Concrete)
			local band = Build.part(parent, Vector3.new(segLen + 0.6, 2.4, 4.2), cf * CFrame.new(0, 4, 0), Y)
			Build.hazard(band, Enum.NormalId.Back, 1.2)
			if (i // segLen) % 3 == 0 then
				local sign = Build.part(parent, Vector3.new(26, 10, 0.4), cf * CFrame.new(0, 14, 2.2), Y, Enum.Material.SmoothPlastic, { CanCollide = false })
				Build.sign(sign, Enum.NormalId.Back, "QUARANTINE ZONE " .. string.char(64 + math.random(1, 4)) .. "-" .. math.random(1, 19), BLACK, Y)
			end
			wall.CastShadow = false
		end
	end
	-- invisible ceiling-high blocker so nobody climbs out
	for _, d in { { Vector3.new(0, 60, -EDGE - 4), Vector3.new(EDGE * 2 + 20, 120, 4) }, { Vector3.new(0, 60, EDGE + 4), Vector3.new(EDGE * 2 + 20, 120, 4) }, { Vector3.new(-EDGE - 4, 60, 0), Vector3.new(4, 120, EDGE * 2 + 20) }, { Vector3.new(EDGE + 4, 60, 0), Vector3.new(4, 120, EDGE * 2 + 20) } } do
		Build.part(parent, d[2], d[1], BLACK, Enum.Material.SmoothPlastic, { Transparency = 1, CastShadow = false })
	end

	local terrain = workspace.Terrain
	if theme.cliffs then
		-- rock cliffs just past the wall and distant mountains (Perimeter / Mining boards)
		for i = 0, 23 do
			local a = i / 24 * math.pi * 2
			local rr = EDGE + R(70, 110)
			terrain:FillBall(Vector3.new(math.cos(a) * rr, R(-10, 20), math.sin(a) * rr), R(50, 80), Enum.Material.Rock)
		end
		for i = 0, 13 do
			local a = i / 14 * math.pi * 2 + R(0, 0.2)
			local rr = R(1150, 1500)
			local h = R(260, 520)
			local p = Vector3.new(math.cos(a) * rr, h * 0.3, math.sin(a) * rr)
			Build.wedge(parent, Vector3.new(R(300, 500), h, R(180, 300)), CFrame.lookAt(p, Vector3.new(0, p.Y, 0)), Color3.fromRGB(R(70, 90), R(66, 82), R(62, 74)), Enum.Material.Slate).CastShadow = false
			Build.wedge(parent, Vector3.new(R(300, 500), h * 0.8, R(180, 300)), CFrame.lookAt(p, Vector3.new(0, p.Y, 0)) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, R(120, 200)), Color3.fromRGB(R(60, 80), R(60, 76), R(56, 70)), Enum.Material.Slate).CastShadow = false
		end
	end
	if theme.skyline then
		-- ruined skyline with lit windows past the wall (Infested City / Safe Zone boards)
		for i = 0, 36 do
			local a = i / 36 * math.pi * 2 + R(-0.05, 0.05)
			local rr = R(EDGE + 140, EDGE + 420)
			local w, h = R(50, 100), R(90, 260)
			local p = Vector3.new(math.cos(a) * rr, h / 2, math.sin(a) * rr)
			local t = Build.part(parent, Vector3.new(w, h, w), CFrame.lookAt(p, Vector3.new(0, h / 2, 0)), Color3.fromRGB(34, 38, 34), Enum.Material.Concrete, { CanCollide = false, CastShadow = false, CanQuery = false })
			windows(t, Enum.NormalId.Front, math.floor(w / 12), math.floor(h / 16), GREEN, 0.22, true)
		end
	end
	if theme.trees then
		for _ = 1, 40 do
			local a = R(0, 6.28)
			local rr = R(EDGE - 120, EDGE - 20)
			pine(parent, Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr), R(26, 44))
		end
	end

	-- the hive spire on the horizon with toxic green veins (every board has one)
	local sp = Vector3.new(R(-300, 300), 0, -EDGE - 520)
	Build.ball(parent, 360, CFrame.new(sp + Vector3.new(0, -60, 0)), Color3.fromRGB(36, 34, 30), Enum.Material.Basalt, { CanCollide = false, CastShadow = false })
	for i = 0, 6 do
		local h = R(160, 320)
		local o = Vector3.new(R(-140, 140), h / 2 + 40, R(-80, 80))
		local spike = Build.part(parent, Vector3.new(R(30, 60), h, R(30, 60)), CFrame.new(sp + o) * CFrame.Angles(R(-0.2, 0.2), R(0, 3), R(-0.2, 0.2)), Color3.fromRGB(40, 38, 34), Enum.Material.Basalt, { CanCollide = false, CastShadow = false })
		if i % 2 == 0 then
			Build.part(parent, Vector3.new(4, h * 0.7, spike.Size.Z + 0.5), spike.CFrame, GREEN, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		end
	end
	local beam = Build.cyl(parent, 600, 30, CFrame.new(sp + Vector3.new(0, 400, 0)), GREEN, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.82 })
	beam.Name = "HiveBeacon"
end

---------------------------------------------------------------- public
export type Layout = {
	safe: { pos: Vector3, r: number },
	spawn: BasePart,
	hivePositions: { Vector3 },
	mainHivePos: Vector3,
}

function World.clear()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	workspace.Terrain:Clear()
	Colliders.clear()
	require(script.Parent.Nav).clear()
end

function World.build(zone: Config.ZoneInfo): Layout
	World.clear()
	Ground.useMap(zone.map)
	local theme = THEMES[zone.theme] or THEMES.perimeter
	setupLighting(theme)
	if zone.map == "B14" then
		map = Instance.new("Folder")
		map.Name = "Map"
		map.Parent = workspace
		return require(script.Parent.WorldB14).build(map, zone, World.kit)
	end

	map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace
	local props = folder("Props")
	local bldg = folder("Buildings")
	local back = folder("Backdrop")

	-- ground: terrain slab with the top surface at Y = 0
	local terrain = workspace.Terrain
	terrain:FillBlock(CFrame.new(0, -8, 0), Vector3.new(EDGE * 2 + 900, 16, EDGE * 2 + 900), theme.ground)
	-- patches of a second material for variety
	for _ = 1, 26 do
		local p = Vector3.new(R(-EDGE, EDGE), -6, R(-EDGE, EDGE))
		local m = if zone.theme == "perimeter" then Enum.Material.Ground elseif zone.theme == "residential" then Enum.Material.Mud else Enum.Material.Ground
		terrain:FillBlock(CFrame.new(p) * CFrame.Angles(0, R(0, 3), 0), Vector3.new(R(30, 90), 12, R(30, 90)), m)
	end

	-- layout: safe zone at the south, hive mines scattered, main hive far out
	local safePos = Vector3.new(0, 0, 62 * S)
	local safeR = Config.Player.SafeZoneRadius
	local hivePositions = {}
	for _ = 1, zone.nHives do
		local pos
		for _ = 1, 80 do
			pos = Util.ring(Vector3.zero, 78 * S, 188 * S)
			local ok = Util.dist2D(pos, safePos) > 78 * S
			for _, o in hivePositions do
				if Util.dist2D(o, pos) < 68 * S then
					ok = false
				end
			end
			if ok then
				break
			end
		end
		table.insert(hivePositions, pos)
	end
	local mainPos
	for _ = 1, 80 do
		mainPos = Util.ring(Vector3.zero, 135 * S, 185 * S)
		local ok = Util.dist2D(mainPos, safePos) > 120 * S
		for _, o in hivePositions do
			if Util.dist2D(o, mainPos) < 70 * S then
				ok = false
			end
		end
		if ok then
			break
		end
	end
	mainPos = Vector3.new(math.clamp(mainPos.X, -EDGE + 60, EDGE - 60), 0, math.clamp(mainPos.Z, -EDGE + 60, EDGE - 60))

	local function clearOf(x: number, z: number, pad: number): boolean
		if Util.dist2D(Vector3.new(x, 0, z), safePos) < safeR + pad + 20 then
			return false
		end
		for _, h in hivePositions do
			if Util.dist2D(Vector3.new(x, 0, z), h) < 24 + pad then
				return false
			end
		end
		if Util.dist2D(Vector3.new(x, 0, z), mainPos) < 40 + pad then
			return false
		end
		return true
	end

	-- roads
	local roadMat = theme.road
	for i = -3, 3 do
		local c = i * BLOCK
		Build.part(props, Vector3.new(ROADW, 0.4, HALF * 2 + ROADW), CFrame.new(c, -0.15, 0), theme.roadColor, roadMat, { CastShadow = false })
		Build.part(props, Vector3.new(HALF * 2 + ROADW, 0.4, ROADW), CFrame.new(0, -0.14, c), theme.roadColor, roadMat, { CastShadow = false })
		if zone.theme ~= "perimeter" then
			for j = -HALF, HALF - 1, 24 do -- dashed centre line
				Build.part(props, Vector3.new(0.8, 0.1, 10), CFrame.new(c, 0.07, j + 12), Color3.fromRGB(200, 170, 60), Enum.Material.SmoothPlastic, { CanCollide = false, CastShadow = false, Transparency = 0.35 })
			end
		end
	end

	-- city blocks
	local inner = BLOCK - ROADW
	for bx = -3, 2 do
		for bz = -3, 2 do
			local cx, cz = (bx + 0.5) * BLOCK, (bz + 0.5) * BLOCK
			if clearOf(cx, cz, inner * 0.6) then
				local t = zone.theme
				local roll = rng:NextNumber()
				if t == "industrial" then
					if roll < 0.45 then
						warehouse(bldg, cx, cz, R(inner * 0.6, inner * 0.85), R(inner * 0.5, inner * 0.8), if chance(0.5) then "PROCESSING" else nil)
					elseif roll < 0.65 then
						smokestack(bldg, cx - 14, cz)
						tank(bldg, cx + 16, cz + 10)
					elseif roll < 0.85 then
						tank(bldg, cx - 14, cz - 12)
						tank(bldg, cx + 14, cz + 12)
					else
						ruinedTower(bldg, cx, cz, R(30, 50), R(30, 50), R(30, 60), t)
					end
				elseif t == "residential" then
					if roll < 0.55 then
						house(bldg, cx - inner * 0.22, cz - inner * 0.2, R(24, 30), R(22, 28))
						house(bldg, cx + inner * 0.22, cz + inner * 0.2, R(24, 30), R(22, 28))
						fence(props, Vector3.new(cx - inner / 2, 0, cz + inner / 2 - 2), Vector3.new(cx - 2, 0, cz + inner / 2 - 2))
					else
						ruinedTower(bldg, cx, cz, R(36, 56), R(36, 56), R(50, 90), t)
					end
				elseif t == "perimeter" then
					if roll < 0.35 then
						ruinedTower(bldg, cx, cz, R(30, 46), R(30, 46), R(26, 48), t)
					elseif roll < 0.55 then
						warehouse(bldg, cx, cz, R(40, 60), R(34, 50), "QUARANTINE ZONE A-3")
					elseif roll < 0.75 then
						watchtower(bldg, CFrame.new(cx, 0, cz), R(22, 30))
						for _ = 1, 5 do
							rock(props, Vector3.new(cx + R(-30, 30), 0, cz + R(-30, 30)), R(5, 11))
						end
					else
						for _ = 1, 7 do
							rock(props, Vector3.new(cx + R(-34, 34), 0, cz + R(-34, 34)), R(5, 14))
						end
						pine(props, Vector3.new(cx + R(-20, 20), 0, cz + R(-20, 20)), R(26, 40))
					end
				elseif t == "hive" then
					if roll < 0.5 then
						ruinedTower(bldg, cx, cz, R(30, 50), R(30, 50), R(30, 70), t)
					end
					for _ = 1, 3 do
						resinGrowth(props, Vector3.new(cx + R(-34, 34), 0, cz + R(-34, 34)))
					end
				else -- streets
					if roll < 0.75 then
						ruinedTower(bldg, cx, cz, R(inner * 0.5, inner * 0.8), R(inner * 0.5, inner * 0.8), R(40, 110), t)
					else
						ruinedTower(bldg, cx - 16, cz - 14, R(24, 34), R(24, 34), R(30, 60), t)
						hivePod(props, Vector3.new(cx + 18, 0, cz + 18), R(6, 10))
					end
				end
			end
		end
	end

	-- street props along the roads
	for _ = 1, 70 do
		local onX = chance(0.5)
		local lane = rng:NextInteger(-3, 3) * BLOCK
		local along = R(-HALF, HALF)
		local x = if onX then lane + R(-ROADW / 2 + 4, ROADW / 2 - 4) else along
		local z = if onX then along else lane + R(-ROADW / 2 + 4, ROADW / 2 - 4)
		if clearOf(x, z, 8) then
			local roll = rng:NextNumber()
			local yaw = if onX then R(-0.3, 0.3) else math.pi / 2 + R(-0.3, 0.3)
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)
			if roll < 0.32 and zone.theme ~= "perimeter" then
				car(props, cf)
			elseif roll < 0.55 then
				jersey(props, cf)
			elseif roll < 0.72 then
				barrel(props, Vector3.new(x, 0, z), chance(0.5))
				barrel(props, Vector3.new(x + 3.4, 0, z + 1), false)
			elseif roll < 0.84 then
				crate(props, cf, R(3.5, 5))
				crate(props, cf * CFrame.new(4.2, 0, 0.6), R(3, 4))
			else
				acidPool(props, Vector3.new(x, 0, z), R(4, 9), true)
			end
		end
	end
	-- lamps at intersections
	for i = -3, 3 do
		for j = -3, 3 do
			if (i + j) % 2 == 0 and clearOf(i * BLOCK, j * BLOCK, 6) then
				streetLamp(props, CFrame.new(i * BLOCK + ROADW / 2 + 2, 0, j * BLOCK + ROADW / 2 + 2) * CFrame.Angles(0, math.pi * 0.75, 0), chance(0.7))
			end
		end
	end
	-- outskirts: rocks, acid, debris between the grid and the wall
	for _ = 1, 90 do
		local a = R(0, 6.28)
		local rr = R(HALF + 20, EDGE - 30)
		local p = Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
		p = Vector3.new(math.clamp(p.X, -EDGE + 20, EDGE - 20), 0, math.clamp(p.Z, -EDGE + 20, EDGE - 20))
		if clearOf(p.X, p.Z, 6) then
			local roll = rng:NextNumber()
			if zone.theme == "hive" and roll < 0.5 then
				resinGrowth(props, p)
			elseif roll < 0.45 then
				rock(props, p, R(5, 15))
			elseif roll < 0.6 then
				acidPool(props, p, R(5, 12), chance(0.4))
			elseif roll < 0.72 and (zone.theme == "perimeter" or zone.theme == "industrial" or zone.theme == "residential") then
				pine(props, p, R(24, 40))
			elseif roll < 0.82 then
				barrel(props, p, true)
			elseif roll < 0.9 and zone.theme == "streets" then
				hivePod(props, p, R(6, 10))
			else
				bush(props, p)
			end
		end
	end
	-- perimeter-specific dressing: watchtowers and fence runs on the outskirts
	if zone.theme == "perimeter" or zone.theme == "industrial" then
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2 + 0.3
			local p = Vector3.new(math.cos(a) * (EDGE - 60), 0, math.sin(a) * (EDGE - 60))
			if clearOf(p.X, p.Z, 12) then
				watchtower(props, CFrame.new(p) * CFrame.Angles(0, -a, 0), R(26, 34))
			end
		end
	end
	for _ = 1, 6 do
		local a = R(0, 6.28)
		local p = Vector3.new(math.cos(a) * R(HALF, EDGE - 50), 0, math.sin(a) * R(HALF, EDGE - 50))
		local q = p + Vector3.new(R(-60, 60), 0, R(-60, 60))
		if clearOf(p.X, p.Z, 10) and clearOf(q.X, q.Z, 10) then
			fence(props, p, q)
		end
	end

	boundary(back, theme)
	local spawn = buildSafeZone(map, safePos, safeR)

	return {
		safe = { pos = safePos, r = safeR },
		spawn = spawn,
		hivePositions = hivePositions,
		mainHivePos = mainPos,
	}
end

-- builders shared with the hand-made maps (WorldB14)
World.kit = {
	windows = windows,
	acidPool = acidPool,
	barrel = barrel,
	crate = crate,
	jersey = jersey,
	car = car,
	streetLamp = streetLamp,
	rock = rock,
	pine = pine,
	bush = bush,
	hivePod = hivePod,
	fence = fence,
	watchtower = watchtower,
	ruinedTower = ruinedTower,
	warehouse = warehouse,
	smokestack = smokestack,
	tank = tank,
	resinGrowth = resinGrowth,
	buildSafeZone = buildSafeZone,
}

return World
