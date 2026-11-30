-- UI kit matching the concept boards: dark panels, hazard-yellow accents, heavy italic
-- stencil headings, rarity colours, chem-green highlights.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Config = require(Shared.Config)

local UI = {}
local C = Config.Colors
UI.C = C

UI.Title = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
UI.Bold = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
UI.Body = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
UI.Stencil = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)

type Props = { [string]: any }

local function apply(inst: Instance, props: Props?)
	if props then
		for k, v in props do
			if k ~= "Parent" then
				(inst :: any)[k] = v
			end
		end
		if props.Parent then
			inst.Parent = props.Parent
		end
	end
end

function UI.new(class: string, props: Props?): any
	local i = Instance.new(class)
	if i:IsA("GuiObject") then
		(i :: any).BorderSizePixel = 0
	end
	apply(i, props)
	return i
end

function UI.corner(parent: Instance, r: number?)
	UI.new("UICorner", { CornerRadius = UDim.new(0, r or 6), Parent = parent })
end

function UI.stroke(parent: Instance, color: Color3?, thick: number?, transp: number?)
	return UI.new("UIStroke", { Color = color or C.HazYellow, Thickness = thick or 2, Transparency = transp or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent })
end

function UI.pad(parent: Instance, px: number)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px), PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px), Parent = parent })
end

function UI.list(parent: Instance, gap: number?, horizontal: boolean?, align: Enum.HorizontalAlignment?)
	return UI.new("UIListLayout", {
		Padding = UDim.new(0, gap or 6),
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		Parent = parent,
	})
end

-- dark translucent panel with an optional coloured edge
function UI.panel(props: Props?, edge: Color3?): Frame
	local f = UI.new("Frame", { BackgroundColor3 = C.Panel, BackgroundTransparency = 0.12 })
	apply(f, props)
	UI.corner(f, 6)
	if edge then
		UI.stroke(f, edge, 2, 0.1)
	end
	return f
end

function UI.text(text: string, size: number, props: Props?): TextLabel
	local t = UI.new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		FontFace = UI.Bold,
		TextColor3 = Color3.fromRGB(235, 235, 228),
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, size + 4),
	})
	apply(t, props)
	return t
end

-- big italic yellow heading with a dark outline (the BUG WARS logo look)
function UI.heading(text: string, size: number, props: Props?, color: Color3?): TextLabel
	local t = UI.text(text, size, { FontFace = UI.Title, TextColor3 = color or C.HazYellow })
	UI.new("UIStroke", { Color = Color3.fromRGB(10, 9, 8), Thickness = math.max(1.5, size / 14), Parent = t })
	apply(t, props)
	return t
end

function UI.button(text: string, primary: boolean, props: Props?, onClick: (() -> ())?): TextButton
	local b = UI.new("TextButton", {
		Text = text,
		FontFace = UI.Title,
		TextSize = 20,
		AutoButtonColor = true,
		BackgroundColor3 = if primary then C.HazYellow else Color3.fromRGB(58, 56, 52),
		TextColor3 = if primary then C.HazBlack else Color3.fromRGB(230, 230, 225),
		Size = UDim2.fromOffset(200, 44),
	})
	UI.corner(b, 5)
	if not primary then
		UI.stroke(b, Color3.fromRGB(90, 88, 82), 1.5)
	end
	apply(b, props)
	if onClick then
		b.MouseButton1Click:Connect(onClick)
	end
	return b
end

-- horizontal bar: returns frame, fill, label
function UI.bar(fillColor: Color3, props: Props?): (Frame, Frame, TextLabel)
	local bg = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(12, 12, 10), BackgroundTransparency = 0.25, Size = UDim2.fromOffset(240, 22) })
	UI.corner(bg, 3)
	UI.stroke(bg, Color3.fromRGB(70, 70, 64), 1)
	local fill = UI.new("Frame", { BackgroundColor3 = fillColor, Size = UDim2.fromScale(1, 1), Parent = bg })
	UI.corner(fill, 3)
	UI.new("UIGradient", {
		Color = ColorSequence.new(fillColor:Lerp(Color3.new(1, 1, 1), 0.25), fillColor),
		Rotation = 90,
		Parent = fill,
	})
	local label = UI.text("", 14, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UI.Title, ZIndex = 3, Parent = bg })
	UI.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.2, Parent = label })
	apply(bg, props)
	return bg, fill, label
end

-- currency chip like "◆ Bounty 14,250"
function UI.chip(label: string, color: Color3, props: Props?): (Frame, TextLabel)
	local f = UI.panel({ Size = UDim2.fromOffset(170, 46) }, color)
	local icon = UI.new("Frame", { BackgroundColor3 = color, Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(12, 14), Rotation = 45, Parent = f })
	UI.corner(icon, 3)
	UI.text(label, 11, { Position = UDim2.fromOffset(40, 4), Size = UDim2.new(1, -46, 0, 14), TextColor3 = color, FontFace = UI.Stencil, Parent = f })
	local v = UI.text("0", 20, { Position = UDim2.fromOffset(40, 18), Size = UDim2.new(1, -46, 0, 24), FontFace = UI.Title, Parent = f })
	apply(f, props)
	return f, v
end

function UI.rarityColor(r: string?): Color3
	if r == "Legendary" then
		return C.Legendary
	elseif r == "Epic" then
		return C.Epic
	elseif r == "Rare" then
		return C.Rare
	end
	return C.Common
end

function UI.tag(text: string, color: Color3, props: Props?): TextLabel
	local t = UI.text(text, 12, { FontFace = UI.Title, TextColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, BackgroundColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18) })
	UI.corner(t, 3)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = t })
	apply(t, props)
	return t
end

-- strip of diagonal hazard stripes (header accents)
function UI.hazardStrip(props: Props?, stripes: number?): Frame
	local f = UI.new("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromOffset(90, 26) })
	for i = 0, (stripes or 4) - 1 do
		local s = UI.new("Frame", { BackgroundColor3 = C.HazYellow, Size = UDim2.new(0, 10, 1.6, 0), Position = UDim2.new(0, i * 20 + 6, -0.3, 0), Rotation = 25, Parent = f })
		s.BorderSizePixel = 0
	end
	apply(f, props)
	return f
end

-- the BUG WARS / EXTERMINATION CONTRACT logo block
function UI.logo(props: Props?, scale: number?): Frame
	local s = scale or 1
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(260 * s, 70 * s) })
	local glyphHolder = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(52 * s, 52 * s), Position = UDim2.fromOffset(0, 6 * s), Parent = f })
	Build.spiderGlyph(glyphHolder, C.HazYellow)
	UI.heading("BUG WARS", 38 * s, { Position = UDim2.fromOffset(56 * s, 0), Size = UDim2.new(1, -56 * s, 0, 42 * s), Parent = f })
	local sub = UI.text("EXTERMINATION CONTRACT", 12 * s, {
		FontFace = UI.Title,
		TextColor3 = C.HazBlack,
		BackgroundColor3 = C.HazYellow,
		BackgroundTransparency = 0,
		Position = UDim2.fromOffset(58 * s, 44 * s),
		Size = UDim2.fromOffset(190 * s, 18 * s),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = f,
	})
	sub.Rotation = -2
	apply(f, props)
	return f
end

-- 3D icon of a model inside a ViewportFrame (weapons, exo parts, rewards)
function UI.viewport(model: Model, props: Props?, camDist: number?, angle: CFrame?): ViewportFrame
	local vp = UI.new("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 160),
		LightColor = Color3.fromRGB(255, 245, 230),
		LightDirection = Vector3.new(-1, -1, -0.5),
		Size = UDim2.fromOffset(80, 60),
	})
	apply(vp, props)
	local m = model:Clone()
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local d = (camDist or 1) * size.Magnitude * 1.7
	local dir = (angle or CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(math.rad(-15), 0, 0)).LookVector
	cam.CFrame = CFrame.lookAt(cf.Position - dir * d, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

return UI
