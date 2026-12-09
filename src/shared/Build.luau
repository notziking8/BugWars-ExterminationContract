-- Part-building toolkit shared by the map builder, prop/creature models and gear.
-- Everything is plain Parts + SurfaceGuis so the game runs with zero uploaded
-- assets. Swap any of it for Blender meshes later without touching game logic.
local Build = {}

local C = {
	yellow = Color3.fromRGB(245, 197, 24),
	black = Color3.fromRGB(20, 18, 16),
	green = Color3.fromRGB(124, 252, 0),
}
Build.C = C

Build.TitleFont = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
Build.BodyFont = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)

type Props = { [string]: any }

-- generic part. cf may be a CFrame or Vector3
function Build.part(parent: Instance?, size: Vector3, cf: any, color: Color3, material: Enum.Material?, props: Props?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

function Build.cyl(parent: Instance?, height: number, diameter: number, cf: any, color: Color3, material: Enum.Material?, props: Props?): Part
	-- Roblox cylinders run along X; rotate so `height` runs along the CFrame's Y
	local base = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
	local p = Build.part(parent, Vector3.new(height, diameter, diameter), base * CFrame.Angles(0, 0, math.pi / 2), color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function Build.ball(parent: Instance?, d: number, cf: any, color: Color3, material: Enum.Material?, props: Props?): Part
	local p = Build.part(parent, Vector3.new(d, d, d), cf, color, material, props)
	p.Shape = Enum.PartType.Ball
	return p
end

function Build.wedge(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.Parent = parent
	return w
end

function Build.light(parent: Instance, kind: string, color: Color3, brightness: number, range: number, props: Props?): Light
	local l = Instance.new(kind) :: any
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	if props then
		for k, v in props do
			l[k] = v
		end
	end
	l.Parent = parent
	return l
end

function Build.weld(a: BasePart, b: BasePart): WeldConstraint
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
	return w
end

-- weld every BasePart in a model to `root` and unanchor them (for things carried by characters)
function Build.rigidify(model: Instance, root: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d ~= root then
				Build.weld(root, d)
			end
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end
end

-- a SurfaceGui stuck on one face of a part
function Build.surface(part: BasePart, face: Enum.NormalId, ppu: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu or 20
	g.LightInfluence = 0.35
	g.MaxDistance = 600
	g.Parent = part
	return g
end

-- stencilled sign text on a part face
function Build.sign(part: BasePart, face: Enum.NormalId, text: string, color: Color3?, bg: Color3?, sub: string?): SurfaceGui
	local g = Build.surface(part, face, 24)
	g.LightInfluence = 0.15
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bg or C.black
	f.BackgroundTransparency = if bg then 0 else 1
	f.BorderSizePixel = 0
	f.Parent = g
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = if sub then UDim2.fromScale(0.92, 0.62) else UDim2.fromScale(0.92, 0.86)
	t.Position = if sub then UDim2.fromScale(0.04, 0.04) else UDim2.fromScale(0.04, 0.07)
	t.FontFace = Build.TitleFont
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = color or C.yellow
	t.Parent = f
	if sub then
		local s = t:Clone()
		s.FontFace = Build.BodyFont
		s.Text = sub
		s.TextColor3 = Color3.fromRGB(220, 220, 210)
		s.Size = UDim2.fromScale(0.92, 0.3)
		s.Position = UDim2.fromScale(0.04, 0.66)
		s.Parent = f
	end
	return g
end

-- diagonal yellow/black hazard stripes over a whole face
function Build.hazard(part: BasePart, face: Enum.NormalId, stripeStuds: number?)
	local g = Build.surface(part, face, 8)
	g.LightInfluence = 0.8
	g.ClipsDescendants = true
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundColor3 = C.yellow
	holder.BorderSizePixel = 0
	holder.ClipsDescendants = true
	holder.Parent = g
	local sz = part.Size
	local w = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then sz.Z else sz.X
	local h = if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then sz.Z else sz.Y
	local step = (stripeStuds or 1.2) * 8 * 2
	local count = math.ceil((w + h) * 8 / step) + 2
	for i = -1, count do
		local s = Instance.new("Frame")
		s.BorderSizePixel = 0
		s.BackgroundColor3 = C.black
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Size = UDim2.new(0, step / 2, 0, (w + h) * 8 * 1.6)
		s.Position = UDim2.new(0, i * step - h * 4, 0.5, 0)
		s.Rotation = 45
		s.Parent = holder
	end
	return g
end

-- the Bug Wars spider glyph drawn with frames (banners, signs, HUD logo)
function Build.spiderGlyph(parent: GuiObject, color: Color3)
	local function blob(x: number, y: number, w: number, h: number)
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromScale(x, y)
		b.Size = UDim2.fromScale(w, h)
		b.BackgroundColor3 = color
		b.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = b
		b.Parent = parent
		return b
	end
	blob(0.5, 0.6, 0.3, 0.36) -- abdomen
	blob(0.5, 0.38, 0.2, 0.18) -- thorax
	blob(0.5, 0.26, 0.12, 0.1) -- head
	for side = -1, 1, 2 do
		for i = 0, 3 do
			local leg = Instance.new("Frame")
			leg.AnchorPoint = Vector2.new(0.5, 0.5)
			leg.BackgroundColor3 = color
			leg.BorderSizePixel = 0
			leg.Size = UDim2.fromScale(0.36, 0.045)
			leg.Position = UDim2.fromScale(0.5 + side * 0.2, 0.3 + i * 0.1)
			leg.Rotation = side * (-35 + i * 25)
			leg.Parent = parent
			local foot = leg:Clone()
			foot.Size = UDim2.fromScale(0.22, 0.04)
			foot.Position = UDim2.fromScale(0.5 + side * 0.4, 0.3 + i * 0.1 + (i - 1) * 0.06 + 0.07)
			foot.Rotation = side * (60 + i * 10)
			foot.Parent = parent
		end
	end
end

-- hanging cloth banner with the spider emblem (safe zone, bunker gates)
function Build.banner(parent: Instance, cf: CFrame, w: number, h: number, cloth: Color3?, glyph: Color3?): Part
	local p = Build.part(parent, Vector3.new(w, h, 0.2), cf, cloth or C.yellow, Enum.Material.Fabric)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Build.surface(p, face, 16)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.45)
		holder.Size = UDim2.fromScale(0.8, 0.8 * w / h)
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.Parent = holder
		holder.Parent = g
		Build.spiderGlyph(holder, glyph or C.black)
	end
	-- ragged bottom edge
	for i = 0, 2 do
		Build.wedge(parent, Vector3.new(0.2, h * 0.18, w / 3), cf * CFrame.new(-w / 3 + i * w / 3, -h / 2 - h * 0.09, 0) * CFrame.Angles(0, math.pi / 2, math.pi), cloth or C.yellow, Enum.Material.Fabric)
	end
	return p
end

return Build
