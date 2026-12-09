-- In-mission HUD laid out like the concept boards:
--   top-left  logo + objective panel        top-centre  boss bar + C4 charge timer
--   top-right bounty / salvage / level      right       kill feed + squad
--   bottom-left HP + shield                  bottom-right weapon name, ammo, hotbar 1-6
--   centre crosshair + hit marker, world markers on hives / C4 / safe zone
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local UI = require(script.Parent.UI)
local Store = require(script.Parent.Store)
local Sound = require(script.Parent.Sound)

local HUD = {}
local C = Config.Colors
local S = Config.S
local player = Players.LocalPlayer
local GS = ReplicatedStorage:WaitForChild("GameState")

local function serverNow(): number
	return workspace:GetServerTimeNow()
end
local function attr(name: string, default: any): any
	local v = player:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end
local function gs(name: string, default: any): any
	local v = GS:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

---------------------------------------------------------------- root
local gui = UI.new("ScreenGui", {
	Name = "BugWarsHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
HUD.gui = gui
local scale = UI.new("UIScale", { Parent = gui })
local function rescale()
	local vs = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vs.Y / 1080, vs.X / 1920) * 1.05, 0.55, 1.25)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local root = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
HUD.root = root

---------------------------------------------------------------- overlays (vignette / freeze)
local vignette = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
local function edge(rot: number, size: UDim2, pos: UDim2)
	local f = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(200, 20, 10), Size = size, Position = pos, BackgroundTransparency = 0, Parent = vignette })
	UI.new("UIGradient", { Rotation = rot, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }), Parent = f })
end
edge(0, UDim2.new(0.18, 0, 1, 0), UDim2.fromScale(0, 0))
edge(180, UDim2.new(0.18, 0, 1, 0), UDim2.fromScale(0.82, 0))
edge(90, UDim2.new(1, 0, 0.2, 0), UDim2.fromScale(0, 0))
edge(-90, UDim2.new(1, 0, 0.2, 0), UDim2.fromScale(0, 0.8))
local vignetteGroup = UI.new("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), GroupTransparency = 1, Parent = root })
vignette.Parent = vignetteGroup
local freezeTint = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(150, 220, 255), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = root })

---------------------------------------------------------------- top-left: logo + objective
local logo = UI.logo({ Position = UDim2.fromOffset(24, 18), Parent = root }, 0.85)
local obj = UI.panel({ Position = UDim2.fromOffset(24, 88), Size = UDim2.fromOffset(360, 150), Parent = root }, C.HazYellow)
UI.pad(obj, 12)
UI.list(obj, 4)
local objHead = UI.text("◉ OBJECTIVE", 15, { FontFace = UI.Title, TextColor3 = C.HazYellow, LayoutOrder = 1, Parent = obj })
local zoneTitle = UI.text("Zone 1", 13, { FontFace = UI.Bold, TextColor3 = Color3.fromRGB(200, 200, 190), LayoutOrder = 2, Parent = obj })
local objLines = UI.text("", 14, { FontFace = UI.Body, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, TextYAlignment = Enum.TextYAlignment.Top, RichText = true, Parent = obj })
local hiveBar, hiveFill, hiveLbl = UI.bar(C.Orange, { Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 4, Parent = obj })
obj.AutomaticSize = Enum.AutomaticSize.Y
obj.Size = UDim2.fromOffset(360, 0)
local _ = objHead
local _2 = logo

---------------------------------------------------------------- top-centre: boss bar + C4 timer
local bossWrap = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(560, 64), Visible = false, Parent = root })
local bossName = UI.heading("THE BROODMOTHER", 26, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30), TextColor3 = Color3.new(1, 1, 1), Parent = bossWrap })
local _bb, bossFill, bossLbl = UI.bar(C.Danger, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 22), Parent = bossWrap })

local c4Panel = UI.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(240, 110), Visible = false, Parent = root }, C.Orange)
UI.text("C4 CHARGE", 16, { FontFace = UI.Title, TextColor3 = C.HazYellow, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 20), Parent = c4Panel })
local c4Time = UI.heading("0:30", 44, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 46), Parent = c4Panel })
local _cb, c4Fill, c4Lbl = UI.bar(C.HpGreen, { Position = UDim2.new(0, 14, 0, 78), Size = UDim2.new(1, -28, 0, 18), Parent = c4Panel })

local salvagePanel = UI.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(360, 78), Visible = false, Parent = root }, C.ChemGreen)
UI.text("ZONE SECURE — EXTRACTION IN", 14, { FontFace = UI.Title, TextColor3 = C.ChemGreen, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 18), Parent = salvagePanel })
local salvageTime = UI.heading("45", 32, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 32), Parent = salvagePanel })
UI.text("[ENTER] EXTRACT NOW", 12, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(190, 190, 180), Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 16), Parent = salvagePanel })

---------------------------------------------------------------- top-right: currencies + level
local topRight = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 18), Size = UDim2.fromOffset(560, 50), Parent = root })
UI.list(topRight, 10, true, Enum.HorizontalAlignment.Right)
local lvlChip = UI.panel({ Size = UDim2.fromOffset(190, 46), LayoutOrder = 1, Parent = topRight }, C.Xp)
local lvlText = UI.text("Lv. 1", 18, { FontFace = UI.Title, Position = UDim2.fromOffset(10, 3), Size = UDim2.fromOffset(80, 22), Parent = lvlChip })
local _xb, xpFill, xpLbl = UI.bar(C.Xp, { Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 0, 14), Parent = lvlChip })
local _bc, bountyVal = UI.chip("BOUNTY", C.Bounty, { LayoutOrder = 2, Parent = topRight })
local _sc, salvageVal = UI.chip("SALVAGE", C.Salvage, { LayoutOrder = 3, Parent = topRight })
local killsText = UI.text("", 13, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 72), Size = UDim2.fromOffset(300, 18), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(190, 190, 180), Parent = root })

---------------------------------------------------------------- right: feed + squad
local feed = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 100), Size = UDim2.fromOffset(380, 200), Parent = root })
UI.list(feed, 4, false, Enum.HorizontalAlignment.Right)
local squad = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 320), Size = UDim2.fromOffset(220, 200), Parent = root })
UI.list(squad, 6, false, Enum.HorizontalAlignment.Right)

---------------------------------------------------------------- bottom-left: vitals + status
local vitals = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -24), Size = UDim2.fromOffset(330, 120), Parent = root })
local function vitalRow(y: number, color: Color3, icon: string): (Frame, TextLabel)
	local box = UI.panel({ Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(38, 32), Parent = vitals })
	UI.text(icon, 22, { FontFace = UI.Title, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = box })
	local _f, fill, lbl = UI.bar(color, { Position = UDim2.fromOffset(44, y + 2), Size = UDim2.fromOffset(280, 28), Parent = vitals })
	lbl.TextSize = 16
	return fill, lbl
end
local hpFill, hpLbl = vitalRow(44, C.HpGreen, "+")
local shFill, shLbl = vitalRow(82, C.ShieldBlue, "◆")
local status = UI.text("", 13, { Position = UDim2.fromOffset(0, 18), Size = UDim2.fromOffset(330, 18), FontFace = UI.Title, TextColor3 = C.ChemGreen, RichText = true, Parent = vitals })
local powerText = UI.text("", 13, { Position = UDim2.fromOffset(0, -2), Size = UDim2.fromOffset(500, 18), FontFace = UI.Title, TextColor3 = C.HazYellow, RichText = true, Parent = vitals })

---------------------------------------------------------------- bottom-right: weapon + hotbar
local weaponWrap = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -24), Size = UDim2.fromOffset(520, 150), Parent = root })
local weaponName = UI.heading("SWARM-CUTTER AR", 22, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -120, 0, 6), Size = UDim2.fromOffset(330, 26), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.new(1, 1, 1), Parent = weaponWrap })
local ammoText = UI.heading("24 | 150", 30, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(120, 34), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.new(1, 1, 1), Parent = weaponWrap })
local reloadText = UI.text("", 13, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 34), Size = UDim2.fromOffset(300, 16), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.HazYellow, FontFace = UI.Title, Parent = weaponWrap })
local hotbar = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(520, 92), Parent = weaponWrap })
UI.list(hotbar, 8, true, Enum.HorizontalAlignment.Right)
local slotFrames: { Frame } = {}

local iconCache: { [string]: Model } = {}
local function weaponIcon(id: string): Model
	if not iconCache[id] then
		iconCache[id] = Models.weapon(id)
	end
	return iconCache[id]
end

local function buildHotbar()
	for _, f in slotFrames do
		f:Destroy()
	end
	table.clear(slotFrames)
	for i, idx in Store.inventory.loadout do
		local w = Config.Weapons[idx]
		local f = UI.panel({ Size = UDim2.fromOffset(78, 72), LayoutOrder = i, Parent = hotbar }, Color3.fromRGB(80, 78, 72))
		UI.viewport(weaponIcon(w.id), { Size = UDim2.new(1, -6, 1, -18), Position = UDim2.fromOffset(3, 2), Parent = f }, 0.9)
		UI.text(tostring(i), 14, { FontFace = UI.Title, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 18), Size = UDim2.fromOffset(20, 16), Parent = f })
		local count = UI.text("", 11, { Name = "Count", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0, 0, 1, -16), Size = UDim2.new(1, -4, 0, 14), TextColor3 = Color3.fromRGB(200, 200, 190), Parent = f })
		local _ = count
		f:SetAttribute("Idx", idx)
		table.insert(slotFrames, f)
	end
end

---------------------------------------------------------------- bottom-centre: exo abilities
local exoBar = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(380, 64), Parent = root })
UI.list(exoBar, 8, true, Enum.HorizontalAlignment.Center)
local exoSlots: { [string]: any } = {}
for i, slot in { "rarm", "larm", "back", "legs" } do
	local f = UI.panel({ Size = UDim2.fromOffset(88, 60), LayoutOrder = i, Parent = exoBar }, Color3.fromRGB(70, 70, 64))
	local key = UI.text(Config.ExoKey[slot], 16, { FontFace = UI.Title, TextColor3 = C.HazYellow, Position = UDim2.fromOffset(6, 2), Size = UDim2.fromOffset(20, 18), Parent = f })
	local name = UI.text("", 10, { FontFace = UI.Title, TextWrapped = true, Position = UDim2.fromOffset(4, 20), Size = UDim2.new(1, -8, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, Parent = f })
	local cd = UI.new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), Parent = f })
	local cdText = UI.text("", 16, { FontFace = UI.Title, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = f })
	local _ = key
	exoSlots[slot] = { frame = f, name = name, cd = cd, cdText = cdText }
end

---------------------------------------------------------------- centre: crosshair, hitmarker, prompt, toast, banner
local cross = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40), Parent = root })
local crossBars = {}
for i, spec in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
	local vertical = spec[1] == 0
	local b = UI.new("Frame", { BackgroundColor3 = C.ChemGreen, AnchorPoint = Vector2.new(0.5, 0.5), Size = if vertical then UDim2.fromOffset(2, 9) else UDim2.fromOffset(9, 2), Parent = cross })
	UI.stroke(b, Color3.new(0, 0, 0), 1, 0.4)
	crossBars[i] = { b, spec }
end
local dot = UI.new("Frame", { BackgroundColor3 = C.ChemGreen, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 3), Parent = cross })
local _d = dot
local hit = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), Rotation = 45, Parent = root })
for _, v in { true, false } do
	UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = if v then UDim2.fromOffset(2, 26) else UDim2.fromOffset(26, 2), Parent = hit })
end
local hitGroup = UI.new("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), GroupTransparency = 1, Parent = root })
hit.Parent = hitGroup
local hitT = 0

local prompt = UI.heading("", 20, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(600, 26), TextXAlignment = Enum.TextXAlignment.Center, Parent = root })

local toastHolder = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.28, 0), Size = UDim2.fromOffset(800, 120), Parent = root })
UI.list(toastHolder, 4, false, Enum.HorizontalAlignment.Center)

local banner = UI.new("CanvasGroup", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(1000, 120), GroupTransparency = 1, Parent = root })
local bannerTitle = UI.heading("", 54, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 60), Parent = banner })
local bannerSub = UI.text("", 18, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 22), FontFace = UI.Title, TextColor3 = Color3.fromRGB(230, 230, 220), Parent = banner })
UI.hazardStrip({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -330, 0, 30), Parent = banner })
UI.hazardStrip({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, 330, 0, 30), Parent = banner })

function HUD.toast(msg: string, color: Color3?)
	local t = UI.heading(msg, 22, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color or C.HazYellow, Size = UDim2.new(1, 0, 0, 26), Parent = toastHolder })
	local kids = toastHolder:GetChildren()
	if #kids > 5 then
		for _, k in kids do
			if k:IsA("TextLabel") and k ~= t then
				k:Destroy()
				break
			end
		end
	end
	task.delay(2.2, function()
		if t.Parent then
			TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			local st = t:FindFirstChildOfClass("UIStroke")
			if st then
				TweenService:Create(st, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
			task.delay(0.45, function()
				t:Destroy()
			end)
		end
	end)
end

function HUD.feed(msg: string)
	local p = UI.panel({ Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.3, Parent = feed })
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = p })
	UI.text(msg, 13, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), FontFace = UI.Body, Parent = p })
	local kids = {}
	for _, k in feed:GetChildren() do
		if k:IsA("Frame") then
			table.insert(kids, k)
		end
	end
	if #kids > 6 then
		kids[1]:Destroy()
	end
	task.delay(7, function()
		if p.Parent then
			p:Destroy()
		end
	end)
end

local bannerTween: Tween? = nil
function HUD.banner(title: string, sub: string?)
	bannerTitle.Text = title
	bannerSub.Text = sub or ""
	if bannerTween then
		bannerTween:Cancel()
	end
	banner.GroupTransparency = 0
	bannerTween = TweenService:Create(banner, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 2.6), { GroupTransparency = 1 })
	;(bannerTween :: Tween):Play()
end

Net.get("Toast").OnClientEvent:Connect(HUD.toast)
Net.get("Feed").OnClientEvent:Connect(HUD.feed)
Net.get("Banner").OnClientEvent:Connect(HUD.banner)
Store.on("toast", function(d)
	HUD.toast(d[1], d[2])
end)
Store.on("hitmark", function()
	hitT = 0.14
end)
Store.on("inventory", buildHotbar)
buildHotbar()

---------------------------------------------------------------- world markers
local markers: { [Instance]: BillboardGui } = {}
-- billboards must live directly under PlayerGui (not inside a ScreenGui) to render
local markerFolder = Instance.new("Folder")
markerFolder.Name = "BugWarsMarkers"
markerFolder.Parent = player:WaitForChild("PlayerGui")
local function marker(adornee: Instance, color: Color3, label: string): BillboardGui
	local g = UI.new("BillboardGui", { Size = UDim2.fromOffset(160, 44), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 100000, StudsOffsetWorldSpace = Vector3.new(0, 40, 0) })
	local diamond = UI.new("Frame", { BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(14, 14), Rotation = 45, Parent = g })
	UI.stroke(diamond, Color3.new(0, 0, 0), 1.5)
	local t = UI.text(label, 13, { Name = "Label", FontFace = UI.Title, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 16), Parent = g })
	UI.new("UIStroke", { Thickness = 1.5, Parent = t })
	g.Adornee = adornee
	g.Parent = markerFolder
	return g
end

local function scanMarkers()
	local map = workspace:FindFirstChild("Map")
	for inst, g in markers do
		if not inst.Parent then
			g:Destroy()
			markers[inst] = nil
		end
	end
	if not map then
		return
	end
	for _, m in map:GetChildren() do
		if (m.Name == "HiveMine" or m.Name == "MainHive" or m.Name == "C4") and not markers[m] then
			local core = m:FindFirstChild("Glow") or m:FindFirstChild("Core") or m:FindFirstChildWhichIsA("BasePart")
			if core then
				local color = if m.Name == "HiveMine" then Color3.fromRGB(154, 205, 50) elseif m.Name == "C4" then C.Danger else C.Orange
				local label = if m.Name == "HiveMine" then "HIVE MINE" elseif m.Name == "C4" then "C4" else "MAIN HIVE"
				local g = marker(core, color, label)
				if m.Name == "C4" then
					g.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
				end
				markers[m] = g
			end
		end
	end
end
task.spawn(function()
	while true do
		scanMarkers()
		task.wait(1)
	end
end)

local safeAnchor = Instance.new("Part")
safeAnchor.Anchored = true
safeAnchor.CanCollide = false
safeAnchor.CanQuery = false
safeAnchor.Transparency = 1
safeAnchor.Size = Vector3.new(1, 1, 1)
safeAnchor.Parent = workspace.CurrentCamera
local safeMarker = marker(safeAnchor, C.HazYellow, "SAFE ZONE")
safeMarker.StudsOffsetWorldSpace = Vector3.new(0, 30, 0)

---------------------------------------------------------------- squad
local squadRows: { [Player]: any } = {}
local function updateSquad()
	for pl, row in squadRows do
		if not pl.Parent then
			row.frame:Destroy()
			squadRows[pl] = nil
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl ~= player then
			local row = squadRows[pl]
			if not row then
				local f = UI.panel({ Size = UDim2.fromOffset(220, 40), Parent = squad }, Color3.fromRGB(70, 70, 64))
				local n = UI.text(pl.DisplayName, 13, { FontFace = UI.Title, Position = UDim2.fromOffset(8, 2), Size = UDim2.new(1, -16, 0, 16), Parent = f })
				local _b, fill = UI.bar(C.HpGreen, { Position = UDim2.fromOffset(8, 22), Size = UDim2.new(1, -16, 0, 10), Parent = f })
				row = { frame = f, name = n, fill = fill }
				squadRows[pl] = row
			end
			local hp = pl:GetAttribute("Hp") or 0
			local mx = pl:GetAttribute("MaxHp") or 100
			local dead = pl:GetAttribute("Dead") == true
			row.fill.Size = UDim2.fromScale(math.clamp(hp / mx, 0, 1), 1)
			row.name.Text = pl.DisplayName .. (if dead then "  — DOWN" else "")
			row.name.TextColor3 = if dead then C.Danger else Color3.fromRGB(235, 235, 228)
		end
	end
end

---------------------------------------------------------------- per-frame update
local lastHurt = 0
local freezeEnd = 0
Store.on("freeze", function(dur)
	freezeEnd = os.clock() + dur
end)

local function hiveNear(): (boolean, boolean)
	local c = player.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local map = workspace:FindFirstChild("Map")
	if not hrp or not map then
		return false, false
	end
	for _, m in map:GetChildren() do
		if m.Name == "HiveMine" or m.Name == "MainHive" then
			local core = m:FindFirstChild("Glow") or m:FindFirstChild("Core")
			if core then
				local r = if m.Name == "MainHive" then 15 * S else 8 * S
				if Util.dist2D((core :: BasePart).Position, hrp.Position) < r + 6 * S then
					return true, m.Name == "MainHive"
				end
			end
		end
	end
	return false, false
end

RunService.RenderStepped:Connect(function(dt)
	local t = serverNow()
	local inPlay = gs("Phase", "loading") == "play" or gs("Phase", "loading") == "salvage"
	root.Visible = not Store.hideHud

	-- objective
	zoneTitle.Text = gs("ZoneTitle", "")
	local o = gs("Objective", "")
	o = o:gsub("%[x%]", '<font color="#7CFC00">■</font>'):gsub("%[ %]", '<font color="#888888">□</font>')
	objLines.Text = o
	local total, left = gs("HivesTotal", 0), gs("HivesLeft", 0)
	hiveFill.Size = UDim2.fromScale(if total > 0 then left / total else 0, 1)
	hiveLbl.Text = string.format("HIVE MINES %d / %d", left, total)
	hiveBar.Visible = total > 0

	-- boss
	local bossOn = gs("BossActive", false)
	bossWrap.Visible = bossOn and inPlay
	if bossOn then
		local hp, mx = gs("BossHp", 0), math.max(1, gs("BossMaxHp", 1))
		bossName.Text = gs("BossName", "")
		bossFill.Size = UDim2.fromScale(math.clamp(hp / mx, 0, 1), 1)
		bossLbl.Text = Util.commas(hp) .. " / " .. Util.commas(mx)
	end

	-- c4 + salvage
	local fuseEnd = gs("FuseEnd", 0)
	c4Panel.Visible = fuseEnd > t and inPlay
	c4Panel.Position = UDim2.new(0.5, 0, 0, if bossWrap.Visible then 92 else 20)
	if c4Panel.Visible then
		c4Time.Text = Util.fmtTime(fuseEnd - t)
		c4Time.TextColor3 = if fuseEnd - t < 5 then C.Danger else Color3.new(1, 1, 1)
		local frac = gs("ChargeFrac", 1)
		c4Fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
		c4Fill.BackgroundColor3 = if frac < 0.25 then C.Danger elseif frac < 0.5 then C.Orange else C.HpGreen
		c4Lbl.Text = "CHARGE " .. math.floor(frac * 100) .. "%"
	end
	local salEnd = gs("SalvageEnd", 0)
	salvagePanel.Visible = gs("Phase", "") == "salvage" and salEnd > t
	if salvagePanel.Visible then
		salvageTime.Text = tostring(math.ceil(salEnd - t))
	end

	-- currencies + level
	bountyVal.Text = Util.commas(attr("Bounty", 0))
	salvageVal.Text = Util.commas(attr("Salvage", 0))
	lvlText.Text = "Lv. " .. attr("Level", 1)
	local xp, xn = attr("Xp", 0), math.max(1, attr("XpNext", 1000))
	xpFill.Size = UDim2.fromScale(math.clamp(xp / xn, 0, 1), 1)
	xpLbl.Text = Util.commas(xp) .. " / " .. Util.commas(xn)
	xpLbl.TextSize = 11
	killsText.Text = "BUGS KILLED  " .. attr("Kills", 0) .. "    C4  " .. attr("C4", 0)

	-- vitals
	local hp, mhp = attr("Hp", 100), math.max(1, attr("MaxHp", 100))
	local sh, msh = attr("Shield", 100), math.max(1, attr("MaxShield", 100))
	hpFill.Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1)
	hpLbl.Text = hp .. " / " .. mhp .. " HP"
	shFill.Size = UDim2.fromScale(math.clamp(sh / msh, 0, 1), 1)
	shLbl.Text = sh .. " / " .. msh .. " SHIELD"

	-- status line
	local bits = {}
	if attr("InvulnUntil", 0) > t then
		table.insert(bits, '<font color="#9fe8ff">INVULNERABLE</font>')
	elseif attr("DodgeReady", 0) > t then
		table.insert(bits, string.format('<font color="#888888">DODGE %.1fs</font>', attr("DodgeReady", 0) - t))
	else
		table.insert(bits, "DODGE READY [C]")
	end
	table.insert(bits, if Store.sprint then "SPRINT ON" else '<font color="#888888">SPRINT OFF</font>')
	if attr("BlockUntil", 0) > t then
		table.insert(bits, '<font color="#3fa9ff">SHIELD UP</font>')
	end
	if attr("WebUntil", 0) > t then
		table.insert(bits, '<font color="#cdb8ff">WEBBED</font>')
	end
	if attr("PoisonUntil", 0) > t then
		table.insert(bits, '<font color="#8a5cff">POISONED</font>')
	end
	status.Text = table.concat(bits, "   ")
	local pw = {}
	for id, d in Config.Powerups do
		local e = attr("Power_" .. id, 0)
		if e > t then
			table.insert(pw, string.format('<font color="#%s">%s %.0fs</font>', d.color:ToHex(), d.label, e - t))
		end
	end
	if freezeEnd > os.clock() or gs("FreezeT", 0) > 0 then
		table.insert(pw, '<font color="#9fe8ff">SWARM FROZEN</font>')
	end
	powerText.Text = table.concat(pw, "   ")

	-- weapon panel
	local inv = Store.inventory
	local w = Config.Weapons[inv.cur]
	if w then
		local a = inv.ammo[inv.cur]
		local flame = attr("Power_flame", 0) > t
		local raid = attr("Power_raidlauncher", 0) > t
		weaponName.Text = if flame then "FRENZY FLAME" elseif raid then "RAID LAUNCHER" else w.name
		if Config.isMagWeapon(w) and a then
			ammoText.Text = a[1] .. " | " .. (if a[2] < 0 then "∞" else tostring(a[2]))
		elseif a then
			ammoText.Text = "x" .. a[1]
		else
			ammoText.Text = "—"
		end
		if attr("Power_nonstop", 0) > t then
			ammoText.Text = "∞"
		end
		reloadText.Text = if inv.reloadUntil > t then string.format("RELOADING %.1fs", inv.reloadUntil - t) else ""
	end
	for _, f in slotFrames do
		local idx = f:GetAttribute("Idx")
		local selected = idx == inv.cur
		local st = f:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = if selected then C.ChemGreen else Color3.fromRGB(80, 78, 72)
			st.Thickness = if selected then 3 else 2
		end
		local a = inv.ammo[idx]
		local count = f:FindFirstChild("Count") :: TextLabel?
		if count and a then
			local ww = Config.Weapons[idx]
			count.Text = if Config.isMagWeapon(ww) then (if a[2] < 0 then "∞" else tostring(a[1] + math.max(0, a[2]))) else "x" .. a[1]
		end
	end

	-- exo bar
	for slot, s in exoSlots do
		local id = attr("Exo_" .. slot, "")
		local d = Config.Exo[id]
		s.name.Text = if d then d.name else "—"
		s.frame.Visible = true
		local ready = attr("ExoReady_" .. slot, 0)
		if d and d.cd > 0 and ready > t then
			s.cd.Size = UDim2.fromScale(1, math.clamp((ready - t) / d.cd, 0, 1))
			s.cdText.Text = string.format("%.0f", ready - t)
		else
			s.cd.Size = UDim2.fromScale(1, 0)
			s.cdText.Text = ""
		end
		s.name.TextColor3 = if d and d.active then Color3.fromRGB(235, 235, 228) elseif d then C.ChemGreen else Color3.fromRGB(110, 110, 104)
	end

	-- crosshair spread + hit marker
	local gap = if Store.ads then 5 else 9
	for _, cb in crossBars do
		local b, spec = cb[1], cb[2]
		b.Position = UDim2.new(0.5, spec[1] * gap, 0.5, spec[2] * gap)
	end
	cross.Visible = inPlay and not Store.menuOpen
	if hitT > 0 then
		hitT -= dt
		hitGroup.GroupTransparency = 1 - math.clamp(hitT / 0.14, 0, 1)
	else
		hitGroup.GroupTransparency = 1
	end

	-- damage vignette + freeze tint
	local hurtAt = attr("HurtAt", 0)
	if hurtAt > lastHurt then
		lastHurt = hurtAt
		Sound.play("hurt", 0.2)
	end
	local since = t - hurtAt
	local lowHp = 1 - hp / mhp
	vignetteGroup.GroupTransparency = 1 - math.clamp((if since < 0.6 then 0.8 * (1 - since / 0.6) else 0) + (if lowHp > 0.6 then (lowHp - 0.6) * 1.2 else 0), 0, 0.9)
	freezeTint.BackgroundTransparency = if freezeEnd > os.clock() or gs("FreezeT", 0) > 0 then 0.82 else 1

	-- prompts
	local near, isMain = hiveNear()
	if near and inPlay and gs("Phase", "") == "play" then
		if isMain and gs("MainSealed", true) then
			prompt.Text = "MAIN HIVE SEALED — LEVEL THE HIVE MINES"
		elseif attr("C4", 0) > 0 then
			prompt.Text = "[F] PLANT C4"
		else
			prompt.Text = "NO C4 — CRAFT MORE AT THE BENCH"
		end
	else
		prompt.Text = ""
	end

	-- safe zone marker only when you're out of it
	local sp = gs("SafePos", nil)
	local c = player.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if sp and hrp then
		safeAnchor.Position = sp
		safeMarker.Enabled = Util.dist2D(sp, hrp.Position) > gs("SafeR", 50) + 20
	end
	-- distances on markers
	if hrp then
		for m, g in markers do
			local lbl = g:FindFirstChild("Label") :: TextLabel?
			local core = g.Adornee :: BasePart?
			if lbl and core and core.Parent then
				local base = if m.Name == "HiveMine" then "HIVE MINE" elseif m.Name == "C4" then "C4" else "MAIN HIVE"
				lbl.Text = base .. "  " .. math.floor(Util.dist2D(core.Position, hrp.Position) / S) .. "m"
				-- dead mines lose their marker
				g.Enabled = not (m.Name == "HiveMine" and m:FindFirstChild("Beam") == nil)
			end
		end
	end
	updateSquad()
end)

return HUD
