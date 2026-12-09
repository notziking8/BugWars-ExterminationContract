-- Gray-box models built from parts, matched to the concept art:
--   * the yellow hazmat exterminator (hood, black gas mask, green eyes, glowing tank)
--   * weapons, exo-limbs, bugs, pickups, field gear
-- Each builder returns a Model. When the Blender meshes exist, replace the body of a
-- builder with a clone from ReplicatedStorage.Assets and keep the same part names.
local Build = require(script.Parent.Build)
local Config = require(script.Parent.Config)

local Models = {}

local Y = Color3.fromRGB(245, 197, 24)
local BLACK = Color3.fromRGB(24, 22, 20)
local DARK = Color3.fromRGB(40, 42, 44)
local GREEN = Color3.fromRGB(124, 252, 0)

local function nocollide(p: BasePart)
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
end

---------------------------------------------------------------- hazmat suit
-- dresses a default R15 character. Called by the server on spawn.
local function attach(char: Model, partName: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): BasePart?
	local host = char:FindFirstChild(partName) :: BasePart?
	if not host then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "Hazmat"
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.CFrame = host.CFrame * offset
	nocollide(p)
	p.CanQuery = false
	p.Anchored = false
	local w = Instance.new("WeldConstraint")
	w.Part0 = host
	w.Part1 = p
	w.Parent = p
	p.Parent = char
	return p
end
Models.attach = attach

function Models.dressHazmat(char: Model)
	-- strip anything from the avatar
	for _, d in char:GetDescendants() do
		if d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			d:Destroy()
		elseif d:IsA("Decal") and d.Name == "face" then
			d.Transparency = 1
		end
	end
	local bc = char:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	bc.HeadColor3 = Y
	bc.TorsoColor3 = Y
	bc.LeftArmColor3 = Y
	bc.RightArmColor3 = Y
	bc.LeftLegColor3 = Y
	bc.RightLegColor3 = Y
	bc.Parent = char
	for _, part in char:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			part.Color = Y
			part.Material = Enum.Material.SmoothPlastic
		end
	end

	-- hood + gas mask
	local head = char:FindFirstChild("Head") :: BasePart?
	if head then
		local hs = head.Size
		attach(char, "Head", Vector3.new(hs.X * 1.25, hs.Y * 1.22, hs.Z * 1.25), CFrame.new(0, hs.Y * 0.08, hs.Z * 0.04), Y, Enum.Material.SmoothPlastic)
		local mask = attach(char, "Head", Vector3.new(hs.X * 0.95, hs.Y * 0.72, 0.3), CFrame.new(0, -hs.Y * 0.04, -hs.Z * 0.62), BLACK, Enum.Material.SmoothPlastic)
		if mask then
			mask.Name = "Mask"
		end
		for _, sx in { -0.24, 0.24 } do
			local eye = attach(char, "Head", Vector3.new(0.36, 0.36, 0.36), CFrame.new(hs.X * sx, hs.Y * 0.08, -hs.Z * 0.74), GREEN, Enum.Material.Neon, Enum.PartType.Ball)
			if eye then
				eye.Name = "Eye"
			end
			attach(char, "Head", Vector3.new(0.46, 0.46, 0.12), CFrame.new(hs.X * sx, hs.Y * 0.08, -hs.Z * 0.7), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		attach(char, "Head", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, -hs.Y * 0.32, -hs.Z * 0.78) * CFrame.Angles(0, math.pi / 2, 0), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
	end

	-- black tactical vest, belt, gloves, boots, knee pads
	local ut = char:FindFirstChild("UpperTorso") :: BasePart?
	if ut then
		local s = ut.Size
		attach(char, "UpperTorso", Vector3.new(s.X * 0.96, s.Y * 0.84, s.Z * 1.22), CFrame.new(0, -s.Y * 0.04, 0), BLACK, Enum.Material.Fabric)
		for i = -1, 1 do
			attach(char, "UpperTorso", Vector3.new(s.X * 0.2, s.Y * 0.26, 0.28), CFrame.new(i * s.X * 0.26, -s.Y * 0.22, -s.Z * 0.72), Color3.fromRGB(34, 34, 30), Enum.Material.Fabric)
		end
		-- the tank pack on the back, glowing green
		local frame = attach(char, "UpperTorso", Vector3.new(s.X * 0.9, s.Y * 1.05, 0.5), CFrame.new(0, 0, s.Z * 0.82), BLACK, Enum.Material.Metal)
		if frame then
			frame.Name = "Pack"
		end
		local tank = attach(char, "UpperTorso", Vector3.new(s.Y * 1.05, 0.72, 0.72), CFrame.new(-s.X * 0.22, 0, s.Z * 1.2) * CFrame.Angles(0, 0, math.pi / 2), GREEN, Enum.Material.Neon, Enum.PartType.Cylinder)
		if tank then
			tank.Name = "Tank"
			tank.Transparency = 0.08
			local l = Instance.new("PointLight")
			l.Color = GREEN
			l.Brightness = 0.9
			l.Range = 9
			l.Parent = tank
		end
		attach(char, "UpperTorso", Vector3.new(0.86, 0.86, 0.86), CFrame.new(-s.X * 0.22, s.Y * 0.55, s.Z * 1.2), BLACK, Enum.Material.Metal, Enum.PartType.Ball)
		local label = attach(char, "UpperTorso", Vector3.new(0.7, 0.8, 0.1), CFrame.new(s.X * 0.22, 0, s.Z * 1.08), Y, Enum.Material.SmoothPlastic)
		if label then
			local g = Build.surface(label, Enum.NormalId.Back, 40)
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.Size = UDim2.fromScale(1, 1)
			holder.Parent = g
			Build.spiderGlyph(holder, BLACK)
		end
	end
	local lt = char:FindFirstChild("LowerTorso") :: BasePart?
	if lt then
		local s = lt.Size
		attach(char, "LowerTorso", Vector3.new(s.X * 1.04, s.Y * 0.38, s.Z * 1.1), CFrame.new(0, s.Y * 0.1, 0), BLACK, Enum.Material.Fabric)
		attach(char, "LowerTorso", Vector3.new(0.5, 0.5, 0.36), CFrame.new(s.X * 0.42, -s.Y * 0.05, -s.Z * 0.45), Color3.fromRGB(34, 34, 30), Enum.Material.Fabric)
	end
	for _, n in { "LeftHand", "RightHand" } do
		local h = char:FindFirstChild(n) :: BasePart?
		if h then
			attach(char, n, h.Size * 1.12, CFrame.new(), BLACK, Enum.Material.Fabric)
		end
	end
	for _, n in { "LeftFoot", "RightFoot" } do
		local f = char:FindFirstChild(n) :: BasePart?
		if f then
			attach(char, n, f.Size * Vector3.new(1.14, 1.4, 1.18), CFrame.new(0, 0.05, -0.02), BLACK, Enum.Material.Fabric)
		end
	end
	for _, n in { "LeftLowerLeg", "RightLowerLeg" } do
		local l = char:FindFirstChild(n) :: BasePart?
		if l then
			attach(char, n, Vector3.new(l.Size.X * 1.1, l.Size.Y * 0.5, l.Size.Z * 1.1), CFrame.new(0, -l.Size.Y * 0.25, 0), BLACK, Enum.Material.Fabric)
			attach(char, n, Vector3.new(l.Size.X * 0.8, 0.4, 0.3), CFrame.new(0, l.Size.Y * 0.42, -l.Size.Z * 0.55), DARK, Enum.Material.Metal)
		end
	end
	for _, n in { "LeftLowerArm", "RightLowerArm" } do
		local l = char:FindFirstChild(n) :: BasePart?
		if l then
			attach(char, n, Vector3.new(l.Size.X * 1.1, 0.3, l.Size.Z * 1.1), CFrame.new(0, l.Size.Y * 0.4, 0), BLACK, Enum.Material.Fabric)
		end
	end
end

---------------------------------------------------------------- weapons
-- Each weapon model: root part "Grip" at the hand, "Muzzle" attachment at the barrel tip.
-- Forward is -Z.
local function wpart(m: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Build.part(m, size, cf, color, mat or Enum.Material.Metal)
	if shape then
		p.Shape = shape
	end
	nocollide(p)
	p.CanQuery = false
	return p
end

function Models.weapon(id: string): Model
	local m = Instance.new("Model")
	m.Name = "Weapon_" .. id
	local grip = wpart(m, Vector3.new(0.3, 0.7, 0.4), CFrame.new(0, -0.2, 0.05) * CFrame.Angles(-0.25, 0, 0), BLACK)
	grip.Name = "Grip"
	m.PrimaryPart = grip
	local muzzleZ = -2
	if id == "pistol" then
		wpart(m, Vector3.new(0.32, 0.4, 1.4), CFrame.new(0, 0.25, -0.45), DARK)
		wpart(m, Vector3.new(0.34, 0.12, 1.2), CFrame.new(0, 0.48, -0.45), Y, Enum.Material.SmoothPlastic)
		muzzleZ = -1.2
	elseif id == "rifle" then
		wpart(m, Vector3.new(0.4, 0.55, 2.4), CFrame.new(0, 0.3, -0.7), BLACK)
		wpart(m, Vector3.new(0.38, 0.5, 1.2), CFrame.new(0, 0.2, 1.0), DARK) -- stock
		wpart(m, Vector3.new(1.6, 0.2, 0.2), CFrame.new(0, 0.32, -2.5) * CFrame.Angles(0, math.pi / 2, 0), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
		wpart(m, Vector3.new(0.3, 0.8, 0.4), CFrame.new(0, -0.25, -0.65) * CFrame.Angles(0.25, 0, 0), DARK) -- mag
		wpart(m, Vector3.new(0.9, 0.26, 0.26), CFrame.new(0, 0.72, -0.6) * CFrame.Angles(0, math.pi / 2, 0), BLACK, Enum.Material.Metal, Enum.PartType.Cylinder) -- scope
		wpart(m, Vector3.new(0.42, 0.08, 1.6), CFrame.new(0, 0.42, -0.9), GREEN, Enum.Material.Neon)
		muzzleZ = -3.3
	elseif id == "shotgun" then
		wpart(m, Vector3.new(0.42, 0.5, 1.6), CFrame.new(0, 0.3, -0.4), DARK)
		wpart(m, Vector3.new(2.4, 0.3, 0.3), CFrame.new(0, 0.42, -2.1) * CFrame.Angles(0, math.pi / 2, 0), BLACK, Enum.Material.Metal, Enum.PartType.Cylinder)
		wpart(m, Vector3.new(0.4, 0.34, 0.9), CFrame.new(0, 0.12, -1.8), Color3.fromRGB(110, 80, 50), Enum.Material.Wood) -- pump
		wpart(m, Vector3.new(0.38, 0.5, 1.3), CFrame.new(0, 0.18, 1.0), Color3.fromRGB(110, 80, 50), Enum.Material.Wood)
		muzzleZ = -3.3
	elseif id == "launcher" then
		wpart(m, Vector3.new(3.4, 0.8, 0.8), CFrame.new(0, 0.55, -0.8) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(60, 70, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
		wpart(m, Vector3.new(0.3, 0.95, 0.95), CFrame.new(0, 0.55, -2.5) * CFrame.Angles(0, math.pi / 2, 0), Y, Enum.Material.Metal, Enum.PartType.Cylinder)
		wpart(m, Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 0.55, 0.9), GREEN, Enum.Material.Neon, Enum.PartType.Ball)
		muzzleZ = -2.7
	elseif id == "sprayer" then
		wpart(m, Vector3.new(0.3, 0.4, 2.2), CFrame.new(0, 0.3, -0.9), DARK)
		wpart(m, Vector3.new(1.2, 0.6, 0.6), CFrame.new(0, -0.1, -0.5) * CFrame.Angles(0, math.pi / 2, 0), GREEN, Enum.Material.Neon, Enum.PartType.Cylinder)
		wpart(m, Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 0.3, -2.1), Y)
		muzzleZ = -2.4
	elseif id == "zapper" then
		wpart(m, Vector3.new(0.5, 0.5, 2.0), CFrame.new(0, 0.3, -0.6), DARK)
		for i = 0, 2 do
			wpart(m, Vector3.new(0.2, 0.7, 0.7), CFrame.new(0, 0.3, -1.0 - i * 0.45) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(150, 100, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
		end
		wpart(m, Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 0.3, -2.0), Color3.fromRGB(200, 180, 255), Enum.Material.Neon, Enum.PartType.Ball)
		muzzleZ = -2.2
	elseif id == "swatter" then
		wpart(m, Vector3.new(0.22, 0.22, 3.2), CFrame.new(0, 0.1, -1.5), BLACK)
		local head = wpart(m, Vector3.new(1.8, 1.8, 0.12), CFrame.new(0, 0.1, -3.6) * CFrame.Angles(math.pi / 2, 0, 0), Y, Enum.Material.DiamondPlate)
		head.Name = "SwatHead"
		muzzleZ = -3.6
	elseif id == "grenade" then
		wpart(m, Vector3.new(0.7, 0.6, 0.6), CFrame.new(0, 0.3, -0.2) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(58, 90, 26), Enum.Material.Metal, Enum.PartType.Cylinder)
		wpart(m, Vector3.new(0.2, 0.3, 0.2), CFrame.new(0, 0.7, -0.2), Y)
		muzzleZ = -0.4
	elseif id == "glue" then
		wpart(m, Vector3.new(0.9, 0.15, 0.9), CFrame.new(0, 0.3, -0.2), Color3.fromRGB(223, 228, 192), Enum.Material.SmoothPlastic)
		muzzleZ = -0.4
	end
	local att = Instance.new("Attachment")
	att.Name = "Muzzle"
	att.Position = grip.CFrame:PointToObjectSpace(Vector3.new(0, 0.4, muzzleZ))
	att.Parent = grip
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= grip then
			Build.weld(grip, d)
			d.Anchored = false
		end
	end
	grip.Anchored = false
	return m
end

---------------------------------------------------------------- exo-limbs
-- returns a list of part specs: {bodyPart, size, offset, color, material, shape}
function Models.exoParts(id: string): { { any } }
	local steel = Color3.fromRGB(46, 48, 52)
	local n = Enum.Material.Neon
	local mt = Enum.Material.Metal
	local ball = Enum.PartType.Ball
	if id == "mantis" then
		return {
			{ "RightLowerArm", Vector3.new(0.25, 0.4, 2.8), CFrame.new(0.45, -0.3, -0.6) * CFrame.Angles(0.35, 0, 0), Color3.fromRGB(60, 70, 50), mt },
			{ "RightLowerArm", Vector3.new(0.12, 0.2, 2.6), CFrame.new(0.45, -0.5, -0.7) * CFrame.Angles(0.35, 0, 0), GREEN, n },
			{ "RightLowerArm", Vector3.new(0.25, 0.4, 2.2), CFrame.new(-0.45, -0.3, -0.5) * CFrame.Angles(0.45, 0, 0), Color3.fromRGB(60, 70, 50), mt },
			{ "RightLowerArm", Vector3.new(0.12, 0.2, 2.0), CFrame.new(-0.45, -0.5, -0.6) * CFrame.Angles(0.45, 0, 0), GREEN, n },
		}
	elseif id == "injector" then
		return {
			{ "RightLowerArm", Vector3.new(1.0, 0.5, 0.5), CFrame.new(0.5, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(185, 217, 42), n, Enum.PartType.Cylinder },
			{ "RightLowerArm", Vector3.new(0.2, 0.2, 0.9), CFrame.new(0.5, -0.6, -0.3), steel, mt },
		}
	elseif id == "shield" then
		return {
			{ "LeftLowerArm", Vector3.new(0.2, 2.2, 1.8), CFrame.new(-0.55, 0, 0), Color3.fromRGB(30, 40, 30), Enum.Material.Glass },
			{ "LeftLowerArm", Vector3.new(0.24, 2.3, 0.15), CFrame.new(-0.55, 0, -0.9), GREEN, n },
			{ "LeftLowerArm", Vector3.new(0.24, 2.3, 0.15), CFrame.new(-0.55, 0, 0.9), GREEN, n },
		}
	elseif id == "glue" then
		return {
			{ "LeftLowerArm", Vector3.new(0.8, 0.8, 0.8), CFrame.new(-0.5, -0.2, 0), Color3.fromRGB(220, 210, 255), Enum.Material.SmoothPlastic, ball },
		}
	elseif id == "wings" then
		local glass = Enum.Material.Glass
		local wingC = Color3.fromRGB(250, 210, 60)
		return {
			{ "UpperTorso", Vector3.new(0.15, 1.2, 4.2), CFrame.new(-1.4, 0.8, 1.4) * CFrame.Angles(0.5, 0.6, 0.4), wingC, glass },
			{ "UpperTorso", Vector3.new(0.15, 1.2, 4.2), CFrame.new(1.4, 0.8, 1.4) * CFrame.Angles(0.5, -0.6, -0.4), wingC, glass },
			{ "UpperTorso", Vector3.new(0.15, 0.9, 3.2), CFrame.new(-1.2, -0.2, 1.3) * CFrame.Angles(-0.2, 0.7, 0.9), wingC, glass },
			{ "UpperTorso", Vector3.new(0.15, 0.9, 3.2), CFrame.new(1.2, -0.2, 1.3) * CFrame.Angles(-0.2, -0.7, -0.9), wingC, glass },
			{ "UpperTorso", Vector3.new(0.18, 0.1, 4.0), CFrame.new(-1.4, 0.8, 1.4) * CFrame.Angles(0.5, 0.6, 0.4), BLACK, mt },
			{ "UpperTorso", Vector3.new(0.18, 0.1, 4.0), CFrame.new(1.4, 0.8, 1.4) * CFrame.Angles(0.5, -0.6, -0.4), BLACK, mt },
		}
	elseif id == "carapace" then
		return {
			{ "UpperTorso", Vector3.new(2.4, 2.4, 1.0), CFrame.new(0, 0.1, 1.2), Color3.fromRGB(40, 30, 24), Enum.Material.Slate },
			{ "UpperTorso", Vector3.new(0.12, 2.3, 1.1), CFrame.new(0, 0.1, 1.25), GREEN, n },
		}
	elseif id == "hopper" then
		return {
			{ "LeftLowerLeg", Vector3.new(0.25, 1.6, 0.25), CFrame.new(0, 0, 0.55) * CFrame.Angles(0.25, 0, 0), GREEN, n },
			{ "RightLowerLeg", Vector3.new(0.25, 1.6, 0.25), CFrame.new(0, 0, 0.55) * CFrame.Angles(0.25, 0, 0), GREEN, n },
			{ "LeftUpperLeg", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, -0.4, 0.5), steel, mt, ball },
			{ "RightUpperLeg", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, -0.4, 0.5), steel, mt, ball },
		}
	elseif id == "roach" then
		return {
			{ "LeftFoot", Vector3.new(0.2, 0.2, 0.9), CFrame.new(-0.2, -0.2, -0.6), Color3.fromRGB(120, 70, 30), mt },
			{ "RightFoot", Vector3.new(0.2, 0.2, 0.9), CFrame.new(0.2, -0.2, -0.6), Color3.fromRGB(120, 70, 30), mt },
			{ "LeftLowerLeg", Vector3.new(0.15, 1.4, 0.15), CFrame.new(-0.45, 0, 0), Color3.fromRGB(120, 70, 30), mt },
			{ "RightLowerLeg", Vector3.new(0.15, 1.4, 0.15), CFrame.new(0.45, 0, 0), Color3.fromRGB(120, 70, 30), mt },
		}
	elseif id == "scanner" then
		return {
			{ "Head", Vector3.new(0.4, 0.4, 0.4), CFrame.new(0.55, 0.5, -0.7), GREEN, n, ball },
			{ "Head", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0.8, 0.25, -0.65), GREEN, n, ball },
			{ "Head", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0.3, 0.75, -0.6), GREEN, n, ball },
		}
	elseif id == "filter" then
		return {
			{ "Head", Vector3.new(0.55, 0.42, 0.42), CFrame.new(-0.5, -0.45, -0.75) * CFrame.Angles(0, 0.5, math.pi / 2), steel, mt, Enum.PartType.Cylinder },
			{ "Head", Vector3.new(0.55, 0.42, 0.42), CFrame.new(0.5, -0.45, -0.75) * CFrame.Angles(0, -0.5, math.pi / 2), steel, mt, Enum.PartType.Cylinder },
		}
	end
	return {}
end

-- the light external frame: struts on limbs when any exo module is mounted
Models.exoStruts = {
	{ "RightUpperArm", Vector3.new(0.18, 1.2, 0.18), CFrame.new(0.55, 0, 0), Color3.fromRGB(40, 42, 46), Enum.Material.Metal },
	{ "LeftUpperArm", Vector3.new(0.18, 1.2, 0.18), CFrame.new(-0.55, 0, 0), Color3.fromRGB(40, 42, 46), Enum.Material.Metal },
	{ "RightUpperLeg", Vector3.new(0.18, 1.4, 0.18), CFrame.new(0.55, 0, 0), Color3.fromRGB(40, 42, 46), Enum.Material.Metal },
	{ "LeftUpperLeg", Vector3.new(0.18, 1.4, 0.18), CFrame.new(-0.55, 0, 0), Color3.fromRGB(40, 42, 46), Enum.Material.Metal },
	{ "UpperTorso", Vector3.new(0.2, 1.8, 0.2), CFrame.new(0, 0, 0.75), Color3.fromRGB(40, 42, 46), Enum.Material.Metal },
}

---------------------------------------------------------------- bugs (client visuals)
-- Root is anchored and moved by the renderer; legs/wings hang off Motor6Ds so the
-- renderer can animate them by setting Motor6D.Transform.
export type BugRig = { model: Model, root: BasePart, legs: { Motor6D }, wings: { Motor6D }, parts: { BasePart }, colors: { Color3 } }

-- Blender enemy meshes imported in Studio (File > Import 3D) and dropped into
-- ReplicatedStorage.Assets.Enemies replace the gray-box bugs automatically.
Models.ImportedEnemy = {
	broodmother = "Broodmother",
	bulwark = "AcidBrute",
	beetle = "ArmoredBeetle",
	spider = "HunterStalker",
	wasp = "SwarmStinger",
	spitter = "ToxicHiveStalker",
}
local BUG_LENGTH = 3.4 -- studs nose-to-tail of a gray-box bug at scale 1
local BUG_FEET = -0.5 -- ground height relative to the bug root

local function importedTemplate(typeId: string): Model?
	local name = Models.ImportedEnemy[typeId]
	local assets = name and game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local enemies = assets and assets:FindFirstChild("Enemies")
	local template = enemies and enemies:FindFirstChild(name)
	if template and template:IsA("Model") then
		return template
	end
	return nil
end

local function importedBug(template: Model, typeId: string, isBoss: boolean, scale: number): BugRig
	local m = Instance.new("Model")
	m.Name = "Bug_" .. typeId
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.4, 0.4, 0.4)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Parent = m
	m.PrimaryPart = root

	local mesh = template:Clone()
	mesh.Name = "Mesh"
	for _, d in mesh:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Humanoid") then
			d:Destroy()
		end
	end
	-- fit to the gray-box size, then stand it on the ground facing -Z like the old rig
	local box, size = mesh:GetBoundingBox()
	local longest = math.max(size.X, size.Z, 0.01)
	mesh:ScaleTo(mesh:GetScale() * BUG_LENGTH / longest)
	box, size = mesh:GetBoundingBox()
	local rel = box:ToObjectSpace(mesh:GetPivot())
	local yaw = math.rad((template:GetAttribute("YawDegrees") or 180) :: number)
	local target = root.CFrame * CFrame.new(0, BUG_FEET + size.Y / 2, 0) * CFrame.Angles(0, yaw, 0)
	mesh:PivotTo(target * rel)
	mesh.Parent = m

	local parts: { BasePart } = {}
	for _, d in mesh:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = true
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = d
			table.insert(parts, d)
		end
	end
	if parts[1] then
		parts[1].Name = "Body"
	end
	if isBoss and parts[1] then
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 120, 30)
		glow.Brightness = 2
		glow.Range = 14
		glow.Parent = parts[1]
	end
	local colors = {}
	for i, p in parts do
		colors[i] = p.Color
	end
	m:ScaleTo(scale)
	return { model = m, root = root, legs = {}, wings = {}, parts = parts, colors = colors }
end

function Models.bug(typeId: string, isBoss: boolean, scale: number): BugRig
	local template = importedTemplate(typeId)
	if template then
		return importedBug(template, typeId, isBoss, scale)
	end
	local t = Config.BugTypes[typeId]
	local m = Instance.new("Model")
	m.Name = "Bug_" .. typeId
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.4, 0.4, 0.4)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Parent = m
	m.PrimaryPart = root

	local base = t.color :: Color3
	local dark = base:Lerp(Color3.new(0, 0, 0), 0.45)
	local parts: { BasePart } = {}
	local legs: { Motor6D } = {}
	local wings: { Motor6D } = {}

	local function body(size: Vector3, off: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?, hit: boolean?): BasePart
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		if shape then
			p.Shape = shape
		end
		p.CFrame = root.CFrame * off
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = hit ~= false
		p.Massless = true
		p.Anchored = false
		p.CastShadow = true
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		table.insert(parts, p)
		return p
	end

	local function leg(hip: Vector3, side: number, len: number, phase: number, thick: number)
		-- upper segment angles out and up, lower segment drops to the ground
		local upper = Instance.new("Part")
		upper.Size = Vector3.new(len, thick, thick)
		upper.Color = dark
		upper.Material = Enum.Material.SmoothPlastic
		upper.CanCollide = false
		upper.CanQuery = false
		upper.CanTouch = false
		upper.Massless = true
		upper.Parent = m
		local motor = Instance.new("Motor6D")
		motor.Part0 = root
		motor.Part1 = upper
		motor.C0 = CFrame.new(hip) * CFrame.Angles(0, 0, side * 0.55)
		motor.C1 = CFrame.new(-side * len / 2, 0, 0)
		motor:SetAttribute("Phase", phase)
		motor:SetAttribute("Side", side)
		motor.Parent = upper
		local lower = Instance.new("Part")
		lower.Size = Vector3.new(thick * 0.8, len * 1.1, thick * 0.8)
		lower.Color = dark
		lower.Material = Enum.Material.SmoothPlastic
		lower.CanCollide = false
		lower.CanQuery = false
		lower.CanTouch = false
		lower.Massless = true
		lower.Parent = m
		local knee = Instance.new("Motor6D")
		knee.Part0 = upper
		knee.Part1 = lower
		knee.C0 = CFrame.new(side * len / 2, 0, 0) * CFrame.Angles(0, 0, -side * 0.25)
		knee.C1 = CFrame.new(0, len * 0.55, 0)
		knee.Parent = lower
		table.insert(legs, motor)
		table.insert(parts, upper)
		table.insert(parts, lower)
	end

	local function eyes(z: number, y: number, x: number, d: number, count: number?)
		for i = 1, (count or 2) do
			local sx = if i % 2 == 0 then x else -x
			local yy = y + (if i > 2 then d * 0.9 else 0)
			local e = body(Vector3.new(d, d, d), CFrame.new(sx, yy, z), GREEN, Enum.Material.Neon, Enum.PartType.Ball, false)
			e.CastShadow = false
		end
	end

	if typeId == "wasp" then
		local thorax = body(Vector3.new(0.8, 0.8, 1.0), CFrame.new(0, 0, 0), Color3.fromRGB(40, 34, 20), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		thorax.Name = "Body"
		body(Vector3.new(0.65, 0.65, 0.65), CFrame.new(0, 0.05, -0.75), Color3.fromRGB(40, 34, 20), nil, Enum.PartType.Ball)
		for i = 0, 2 do
			body(Vector3.new(0.9 - i * 0.15, 0.8 - i * 0.12, 0.42), CFrame.new(0, -0.1 - i * 0.08, 0.75 + i * 0.38), if i % 2 == 0 then Color3.fromRGB(230, 190, 30) else BLACK, Enum.Material.SmoothPlastic)
		end
		body(Vector3.new(0.12, 0.12, 0.6), CFrame.new(0, -0.35, 2.0) * CFrame.Angles(0.4, 0, 0), BLACK, Enum.Material.Metal, nil, false)
		eyes(-1.0, 0.15, 0.22, 0.26)
		for _, side in { -1, 1 } do
			local wing = Instance.new("Part")
			wing.Size = Vector3.new(1.8, 0.05, 0.7)
			wing.Color = Color3.fromRGB(220, 235, 255)
			wing.Material = Enum.Material.Glass
			wing.Transparency = 0.45
			wing.CanCollide = false
			wing.CanQuery = false
			wing.CanTouch = false
			wing.Massless = true
			wing.Parent = m
			local mo = Instance.new("Motor6D")
			mo.Part0 = root
			mo.Part1 = wing
			mo.C0 = CFrame.new(side * 0.35, 0.4, 0.1)
			mo.C1 = CFrame.new(-side * 0.9, 0, 0)
			mo:SetAttribute("Side", side)
			mo.Parent = wing
			table.insert(wings, mo)
			table.insert(parts, wing)
		end
		for i = 0, 2 do
			for _, side in { -1, 1 } do
				leg(Vector3.new(side * 0.3, -0.3, -0.25 + i * 0.25), side, 0.6, i * 2.1 + (side + 1), 0.1)
			end
		end
	elseif typeId == "spider" then
		local abd = body(Vector3.new(1.7, 1.4, 1.9), CFrame.new(0, 0.55, 0.9), base, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		abd.Name = "Body"
		body(Vector3.new(0.5, 0.3, 0.7), CFrame.new(0, 1.15, 0.9), Color3.fromRGB(170, 60, 220), Enum.Material.Neon, nil, false)
		body(Vector3.new(1.0, 0.7, 1.0), CFrame.new(0, 0.35, -0.3), dark, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		eyes(-0.78, 0.5, 0.18, 0.18, 4)
		for i = 0, 3 do
			for _, side in { -1, 1 } do
				leg(Vector3.new(side * 0.4, 0.4, -0.6 + i * 0.32), side, 1.3, i * 1.6 + (side + 1), 0.14)
			end
		end
	elseif typeId == "beetle" then
		local shell = body(Vector3.new(1.9, 1.1, 2.5), CFrame.new(0, 0.55, 0.15), base, Enum.Material.Metal, Enum.PartType.Ball)
		shell.Name = "Body"
		body(Vector3.new(0.08, 1.12, 2.4), CFrame.new(0, 0.6, 0.15), GREEN, Enum.Material.Neon, nil, false)
		body(Vector3.new(1.1, 0.7, 0.8), CFrame.new(0, 0.4, -1.25), dark, Enum.Material.SmoothPlastic)
		body(Vector3.new(0.25, 0.25, 1.3), CFrame.new(0, 0.75, -1.9) * CFrame.Angles(0.6, 0, 0), BLACK, Enum.Material.Metal)
		eyes(-1.65, 0.45, 0.32, 0.2)
		for i = 0, 2 do
			for _, side in { -1, 1 } do
				leg(Vector3.new(side * 0.75, 0.25, -0.6 + i * 0.6), side, 0.8, i * 2.1 + (side + 1), 0.16)
			end
		end
	else
		-- the ant family: worker / spitter / bulwark / broodmother
		local abdSize = if typeId == "broodmother" then Vector3.new(1.7, 1.3, 2.1) else Vector3.new(1.15, 0.95, 1.45)
		local abd = body(abdSize, CFrame.new(0, 0.5, 1.0), base, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		abd.Name = "Body"
		-- glowing mutation spots on the abdomen (green in the concept art)
		for i = 1, (if typeId == "broodmother" then 6 else 3) do
			local a = i * 2.1
			body(Vector3.new(0.32, 0.32, 0.32), CFrame.new(math.cos(a) * abdSize.X * 0.38, 0.5 + abdSize.Y * 0.3, 1.0 + math.sin(a) * abdSize.Z * 0.3), GREEN, Enum.Material.Neon, Enum.PartType.Ball, false)
		end
		local thorax = body(Vector3.new(0.65, 0.6, 0.9), CFrame.new(0, 0.45, 0.0), dark, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		thorax.Name = "Thorax"
		local head = body(Vector3.new(0.85, 0.75, 0.8), CFrame.new(0, 0.6, -0.75), base, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		head.Name = "Head"
		eyes(-1.08, 0.72, 0.24, 0.22)
		for _, side in { -1, 1 } do
			body(Vector3.new(0.12, 0.12, 0.55), CFrame.new(side * 0.2, 0.42, -1.25) * CFrame.Angles(0, -side * 0.6, 0), BLACK, Enum.Material.Metal, nil, false)
			body(Vector3.new(0.06, 0.06, 0.8), CFrame.new(side * 0.2, 1.05, -1.0) * CFrame.Angles(0.8, side * 0.3, 0), BLACK, Enum.Material.SmoothPlastic, nil, false)
		end
		if typeId == "spitter" then
			-- acid sac + nozzle
			body(Vector3.new(0.8, 0.8, 0.8), CFrame.new(0, 1.1, 1.1), Color3.fromRGB(185, 217, 42), Enum.Material.Neon, Enum.PartType.Ball, false)
			body(Vector3.new(0.22, 0.22, 0.5), CFrame.new(0, 0.45, -1.3), Color3.fromRGB(185, 217, 42), Enum.Material.Neon, nil, false)
		elseif typeId == "bulwark" or typeId == "broodmother" then
			-- the frontal shield slab that shrugs off shots
			local plate = body(Vector3.new(1.5, 1.2, 0.25), CFrame.new(0, 0.7, -1.2) * CFrame.Angles(-0.2, 0, 0), Color3.fromRGB(90, 84, 60), Enum.Material.CorrodedMetal)
			plate.Name = "Plate"
			body(Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 0.55, 2.05), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, Enum.PartType.Ball, false).Name = "Weak"
		end
		if typeId == "broodmother" then
			for i = 0, 3 do
				body(Vector3.new(0.25, 0.9, 0.25), CFrame.new((i - 1.5) * 0.35, 1.3, 0.8 + (i % 2) * 0.4) * CFrame.Angles(0.3, 0, (i - 1.5) * 0.3), BLACK, Enum.Material.Slate, nil, false)
			end
		end
		for i = 0, 2 do
			for _, side in { -1, 1 } do
				leg(Vector3.new(side * 0.3, 0.35, -0.25 + i * 0.25), side, 0.75, i * 2.1 + (side + 1), 0.12)
			end
		end
	end

	if isBoss then
		-- bosses get a molten glow under the plates, like the Broodmother board
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 120, 30)
		glow.Brightness = 2
		glow.Range = 14
		glow.Parent = parts[1]
		local core = body(Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 0.9, 0.95), Color3.fromRGB(255, 130, 30), Enum.Material.Neon, Enum.PartType.Ball, false)
		core.Name = "BossCore"
	end

	local colors = {}
	for i, p in parts do
		colors[i] = p.Color
	end
	m:ScaleTo(scale)
	return { model = m, root = root, legs = legs, wings = wings, parts = parts, colors = colors }
end

---------------------------------------------------------------- pickups / gear / c4 (server side)
local function anchoredModel(name: string): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = name
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.Transparency = 1
	core.Size = Vector3.new(1, 1, 1)
	core.Parent = m
	m.PrimaryPart = core
	return m, core
end

local function deco(m: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Build.part(m, size, cf, color, mat or Enum.Material.SmoothPlastic)
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

function Models.pickup(kind: string, pos: Vector3, color: Color3?): Model
	local m, core = anchoredModel("Pickup")
	local cf = CFrame.new(pos + Vector3.new(0, 1.6, 0))
	core.CFrame = cf
	if kind == "coin" then
		deco(m, Vector3.new(0.25, 1.4, 1.4), cf, Y, Enum.Material.Neon, Enum.PartType.Cylinder)
	elseif kind == "stim" then
		deco(m, Vector3.new(1.4, 0.45, 0.45), cf * CFrame.Angles(0, 0, math.pi / 2), GREEN, Enum.Material.Neon, Enum.PartType.Cylinder)
	elseif kind == "medkit" then
		deco(m, Vector3.new(1.4, 1.0, 1.0), cf, Color3.new(1, 1, 1))
		deco(m, Vector3.new(0.9, 0.25, 1.05), cf, Color3.fromRGB(220, 30, 30), Enum.Material.Neon)
		deco(m, Vector3.new(0.25, 0.8, 1.05), cf, Color3.fromRGB(220, 30, 30), Enum.Material.Neon)
	elseif kind == "battery" or kind == "bigbatt" then
		local s = if kind == "bigbatt" then 1.4 else 1
		deco(m, Vector3.new(0.8, 1.2, 0.8) * s, cf, Color3.fromRGB(63, 169, 255), Enum.Material.Neon)
		deco(m, Vector3.new(0.9, 0.25, 0.9) * s, cf * CFrame.new(0, 0.55 * s, 0), DARK, Enum.Material.Metal)
	elseif kind == "ammo" then
		deco(m, Vector3.new(1.6, 0.9, 1.0), cf, Color3.fromRGB(70, 74, 60), Enum.Material.Metal)
		deco(m, Vector3.new(1.62, 0.25, 1.02), cf, Y, Enum.Material.SmoothPlastic)
	elseif kind == "nade" then
		deco(m, Vector3.new(0.9, 0.9, 0.9), cf, Color3.fromRGB(74, 122, 42), Enum.Material.Metal, Enum.PartType.Ball)
	elseif kind == "scrap" then
		deco(m, Vector3.new(1.0, 0.6, 1.0), cf * CFrame.Angles(0.3, 0.6, 0.2), Color3.fromRGB(150, 160, 140), Enum.Material.CorrodedMetal)
		deco(m, Vector3.new(0.6, 0.6, 0.15), cf * CFrame.new(0.3, 0.3, 0) * CFrame.Angles(0, 0.4, 0), Color3.fromRGB(150, 230, 90), Enum.Material.Neon)
	elseif kind == "gear" then
		local c = color or Color3.fromRGB(180, 190, 170)
		deco(m, Vector3.new(2.4, 1.6, 1.8), cf, Color3.fromRGB(74, 79, 69), Enum.Material.Metal)
		deco(m, Vector3.new(2.5, 0.35, 1.9), cf * CFrame.new(0, 0.85, 0), Color3.fromRGB(51, 56, 47), Enum.Material.Metal)
		deco(m, Vector3.new(2.46, 0.4, 1.86), cf, c, Enum.Material.Neon)
		local lamp = deco(m, Vector3.new(0.35, 0.35, 0.35), cf * CFrame.new(0.8, 1.05, 0), c, Enum.Material.Neon, Enum.PartType.Ball)
		Build.light(lamp, "PointLight", c, 1.5, 10)
	elseif kind == "power" then
		local c = color or GREEN
		local orb = deco(m, Vector3.new(1.3, 1.3, 1.3), cf, c, Enum.Material.Neon, Enum.PartType.Ball)
		deco(m, Vector3.new(2.4, 2.4, 2.4), cf, c, Enum.Material.ForceField, Enum.PartType.Ball)
		Build.light(orb, "PointLight", c, 2, 14)
	end
	-- a soft ground ring so pickups read against the mud
	local ring = deco(m, Vector3.new(0.1, 3, 3), CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2), color or (Config.Pickups[kind] and Config.Pickups[kind].color) or Y, Enum.Material.Neon, Enum.PartType.Cylinder)
	ring.Transparency = 0.6
	ring.Name = "Ring"
	return m
end

function Models.c4(cf: CFrame): Model
	local m, core = anchoredModel("C4")
	core.CFrame = cf
	deco(m, Vector3.new(2.2, 1.2, 0.8), cf, Color3.fromRGB(185, 162, 113), Enum.Material.SmoothPlastic)
	deco(m, Vector3.new(2.25, 0.4, 0.85), cf, BLACK, Enum.Material.Fabric)
	deco(m, Vector3.new(0.8, 0.6, 0.15), cf * CFrame.new(-0.5, 0.1, -0.45), DARK, Enum.Material.Metal)
	local led = deco(m, Vector3.new(0.35, 0.35, 0.35), cf * CFrame.new(0.6, 0.7, 0), Color3.fromRGB(255, 42, 18), Enum.Material.Neon, Enum.PartType.Ball)
	led.Name = "LED"
	Build.light(led, "PointLight", Color3.fromRGB(255, 42, 18), 3, 12)
	-- a timer screen on top, read by the client to show the fuse
	local screen = deco(m, Vector3.new(1.2, 0.1, 0.6), cf * CFrame.new(0, 0.62, 0), Color3.fromRGB(20, 10, 10), Enum.Material.SmoothPlastic)
	screen.Name = "Screen"
	return m
end

function Models.gear(id: string, pos: Vector3): Model
	local d = Config.Gear[id]
	local m, core = anchoredModel("Gear_" .. id)
	local cf = CFrame.new(pos)
	core.CFrame = cf
	local c = d.color
	if id == "turret" then
		deco(m, Vector3.new(2.4, 0.6, 2.4), cf * CFrame.new(0, 0.3, 0), DARK, Enum.Material.Metal, Enum.PartType.Cylinder).CFrame = cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2)
		deco(m, Vector3.new(0.5, 2.0, 0.5), cf * CFrame.new(0, 1.3, 0), DARK, Enum.Material.Metal)
		local head = deco(m, Vector3.new(1.4, 1.0, 1.8), cf * CFrame.new(0, 2.6, 0), Color3.fromRGB(150, 160, 160), Enum.Material.Metal)
		head.Name = "Head"
		local barrel = deco(m, Vector3.new(0.3, 0.3, 1.8), cf * CFrame.new(0, 2.6, -1.6), BLACK, Enum.Material.Metal)
		barrel.Name = "Barrel"
		deco(m, Vector3.new(0.3, 0.3, 0.3), cf * CFrame.new(0.5, 3.15, 0), Color3.fromRGB(255, 40, 30), Enum.Material.Neon, Enum.PartType.Ball)
	elseif id == "drone" then
		local hub = deco(m, Vector3.new(1.4, 0.6, 1.4), cf, DARK, Enum.Material.Metal)
		hub.Name = "Head"
		for _, o in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
			deco(m, Vector3.new(0.1, 1.2, 1.2), cf * CFrame.new(o) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(200, 200, 200), Enum.Material.Glass, Enum.PartType.Cylinder).Transparency = 0.5
		end
		local tankP = deco(m, Vector3.new(0.7, 0.7, 0.7), cf * CFrame.new(0, -0.5, 0), c, Enum.Material.Neon, Enum.PartType.Ball)
		Build.light(tankP, "PointLight", c, 1.5, 10)
	elseif id == "zapper" then
		deco(m, Vector3.new(3, 0.4, 3), cf * CFrame.new(0, 0.2, 0), DARK, Enum.Material.Metal)
		for _, o in { Vector3.new(1.2, 0, 1.2), Vector3.new(-1.2, 0, 1.2), Vector3.new(1.2, 0, -1.2), Vector3.new(-1.2, 0, -1.2) } do
			deco(m, Vector3.new(0.25, 3, 0.25), cf * CFrame.new(o + Vector3.new(0, 1.7, 0)), DARK, Enum.Material.Metal)
		end
		local grid = deco(m, Vector3.new(2.4, 2.6, 2.4), cf * CFrame.new(0, 1.7, 0), c, Enum.Material.ForceField)
		grid.Name = "Head"
		Build.light(grid, "PointLight", c, 2, 18)
	elseif id == "incend" then
		deco(m, Vector3.new(1.8, 1.2, 1.8), cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(120, 50, 30), Enum.Material.Metal, Enum.PartType.Cylinder).CFrame = cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local top = deco(m, Vector3.new(0.8, 0.8, 0.8), cf * CFrame.new(0, 1.5, 0), c, Enum.Material.Neon, Enum.PartType.Ball)
		top.Name = "Head"
		local f = Instance.new("Fire")
		f.Size = 8
		f.Heat = 6
		f.Color = Color3.fromRGB(255, 120, 30)
		f.Parent = top
		Build.light(top, "PointLight", c, 2.5, 26)
		local ring = deco(m, Vector3.new(0.1, 8.5 * 2 * Config.S, 8.5 * 2 * Config.S), cf * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 90, 31), Enum.Material.Neon, Enum.PartType.Cylinder)
		ring.Transparency = 0.82
	elseif id == "shieldgen" then
		deco(m, Vector3.new(1.4, 2.2, 1.4), cf * CFrame.new(0, 1.1, 0), DARK, Enum.Material.Metal)
		local emit = deco(m, Vector3.new(0.9, 0.9, 0.9), cf * CFrame.new(0, 2.6, 0), c, Enum.Material.Neon, Enum.PartType.Ball)
		emit.Name = "Head"
		local dome = deco(m, Vector3.new(16 * Config.S, 16 * Config.S, 16 * Config.S), cf, c, Enum.Material.ForceField, Enum.PartType.Ball)
		dome.Name = "Dome"
		dome.Transparency = 0.2
	end
	return m
end

return Models
