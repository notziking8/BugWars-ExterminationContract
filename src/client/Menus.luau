-- Full-screen menus and screens, styled after the concept boards:
--   stations: TRADER (bounty upgrades), CRAFTING (salvage hardware), EXO BAY (exo-limbs),
--             WEAPON RACK (loadout), MISSIONS (briefing)
--   screens:  title, loading, KIA, mission complete, contract failed, pause
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local UI = require(script.Parent.UI)
local Store = require(script.Parent.Store)
local Sound = require(script.Parent.Sound)

local Menus = {}
local C = Config.Colors
local player = Players.LocalPlayer
local ActionRE = Net.get("Action")
local GS = ReplicatedStorage:WaitForChild("GameState")

local gui = UI.new("ScreenGui", {
	Name = "BugWarsMenus",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 10,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
local scale = UI.new("UIScale", { Parent = gui })
local function rescale()
	local vs = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vs.Y / 1080, vs.X / 1920) * 1.05, 0.55, 1.25)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local current: Frame? = nil
local currentName = ""
local refreshers: { [string]: () -> () } = {}

local function closeMenu()
	if current then
		current:Destroy()
		current = nil
	end
	currentName = ""
	Store.menuOpen = false
end
Menus.close = closeMenu

local function chips(parent: Instance)
	local holder = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 18), Size = UDim2.fromOffset(360, 46), Parent = parent })
	UI.list(holder, 8, true, Enum.HorizontalAlignment.Right)
	local _b, bv = UI.chip("BOUNTY", C.Bounty, { Parent = holder })
	local _s, sv = UI.chip("SALVAGE", C.Salvage, { Parent = holder })
	local function upd()
		bv.Text = Util.commas(player:GetAttribute("Bounty") or 0)
		sv.Text = Util.commas(player:GetAttribute("Salvage") or 0)
	end
	upd()
	local c1 = player:GetAttributeChangedSignal("Bounty"):Connect(upd)
	local c2 = player:GetAttributeChangedSignal("Salvage"):Connect(upd)
	holder.Destroying:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
	end)
end

-- dimmed backdrop + big panel with logo, title and close button
local function frame(name: string, title: string, subtitle: string?): (Frame, Frame)
	closeMenu()
	Store.menuOpen = true
	currentName = name
	local dim = UI.new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Parent = gui })
	current = dim
	local panel = UI.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1180, 700), BackgroundTransparency = 0.05, Parent = dim }, C.HazYellow)
	UI.logo({ Position = UDim2.fromOffset(20, 12), Parent = panel }, 0.8)
	UI.heading(title, 40, { Position = UDim2.fromOffset(260, 14), Size = UDim2.fromOffset(520, 44), Parent = panel })
	if subtitle then
		UI.text(subtitle, 14, { Position = UDim2.fromOffset(262, 56), Size = UDim2.fromOffset(520, 18), TextColor3 = Color3.fromRGB(190, 190, 180), FontFace = UI.Title, Parent = panel })
	end
	UI.hazardStrip({ Position = UDim2.fromOffset(680, 22), Parent = panel }, 5)
	chips(panel)
	UI.button("BACK TO THE HUNT [E]", false, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(300, 46), Parent = panel }, function()
		Sound.play("ui")
		closeMenu()
	end)
	local body = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 90), Size = UDim2.new(1, -40, 1, -170), Parent = panel })
	return panel, body
end

local function card(parent: Instance, accent: Color3?): Frame
	local f = UI.panel({ BackgroundColor3 = C.PanelLight, BackgroundTransparency = 0.1, Parent = parent }, accent or Color3.fromRGB(80, 78, 72))
	return f
end

---------------------------------------------------------------- TRADER
local function openTrader()
	local _p, body = frame("Trader", "TRADER", "SPEND BOUNTY ON PERMANENT UPGRADES AND RESTOCKS")
	local grid = UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(360, 170), CellPadding = UDim2.fromOffset(16, 16), Parent = body })
	local _ = grid
	local function render()
		for _, c in body:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		for i, u in Config.Upgrades do
			local lvl = Store.profile.upgrades[u.id] or 0
			local cost = if u.flat then u.base else Config.upgradeCost(u.base, lvl)
			local can = (player:GetAttribute("Bounty") or 0) >= cost
			local c = card(body, if u.flat then nil else C.HazYellow)
			c.LayoutOrder = i
			UI.heading(u.name, 20, { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 24), Parent = c })
			UI.text(u.desc, 14, { FontFace = UI.Body, TextWrapped = true, Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 40), TextYAlignment = Enum.TextYAlignment.Top, Parent = c })
			if not u.flat then
				UI.tag("LV " .. lvl, C.Xp, { Position = UDim2.fromOffset(14, 86), Parent = c })
			end
			UI.text("◆ " .. Util.commas(cost), 20, { FontFace = UI.Title, TextColor3 = C.Bounty, Position = UDim2.fromOffset(14, 120), Size = UDim2.fromOffset(160, 30), Parent = c })
			UI.button(if can then "BUY" else "NEED MORE", can, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14), Size = UDim2.fromOffset(150, 40), Parent = c }, function()
				if can then
					Sound.play("pickup")
					ActionRE:FireServer("buy", u.id)
				end
			end)
		end
	end
	render()
	refreshers.Trader = render
end

---------------------------------------------------------------- CRAFTING
local function openCrafting()
	local _p, body = frame("Crafting", "CRAFTING", "TURN SALVAGE INTO HARDWARE — HIVES ONLY COME DOWN TO C4")
	UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(360, 170), CellPadding = UDim2.fromOffset(16, 16), Parent = body })
	local function render()
		for _, c in body:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		for i, r in Config.Recipes do
			local can = (player:GetAttribute("Salvage") or 0) >= r.cost
			local c = card(body, if r.id == "c4" then C.Orange else nil)
			c.LayoutOrder = i
			UI.heading(r.name, 20, { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 24), Parent = c })
			UI.text(r.desc, 14, { FontFace = UI.Body, TextWrapped = true, Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 56), TextYAlignment = Enum.TextYAlignment.Top, Parent = c })
			if r.id == "c4" then
				UI.tag("CARRYING " .. (player:GetAttribute("C4") or 0), C.Orange, { Position = UDim2.fromOffset(14, 92), Parent = c })
			end
			UI.text("⚙ " .. r.cost, 20, { FontFace = UI.Title, TextColor3 = C.Salvage, Position = UDim2.fromOffset(14, 120), Size = UDim2.fromOffset(160, 30), Parent = c })
			UI.button(if can then "CRAFT" else "NEED SALVAGE", can, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14), Size = UDim2.fromOffset(150, 40), Parent = c }, function()
				if can then
					Sound.play("pickup")
					ActionRE:FireServer("craft", r.id)
				end
			end)
		end
	end
	render()
	refreshers.Crafting = render
end

---------------------------------------------------------------- character preview (exo bay / results)
local function characterViewport(_parent: Instance, props: any): ViewportFrame?
	local char = player.Character
	if not char then
		return nil
	end
	char.Archivable = true
	local ok, clone = pcall(function()
		return char:Clone()
	end)
	if not ok or not clone then
		return nil
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
		end
	end
	local vp = UI.new("ViewportFrame", { BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 150, 140), LightColor = Color3.fromRGB(255, 245, 230), LightDirection = Vector3.new(-0.6, -1, -0.8) })
	for k, v in props do
		if k ~= "Parent" then
			(vp :: any)[k] = v
		end
	end
	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	local hrp = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		clone.PrimaryPart = hrp
		clone:PivotTo(CFrame.new(0, 3, 0) * CFrame.Angles(0, math.pi, 0))
	end
	clone.Parent = wm
	-- pedestal ring like the loadout board
	local ped = Instance.new("Part")
	ped.Shape = Enum.PartType.Cylinder
	ped.Size = Vector3.new(0.6, 7, 7)
	ped.CFrame = CFrame.new(0, -0.3, 0) * CFrame.Angles(0, 0, math.pi / 2)
	ped.Color = Color3.fromRGB(40, 40, 38)
	ped.Anchored = true
	ped.Parent = wm
	local glow = ped:Clone()
	glow.Size = Vector3.new(0.65, 7.4, 7.4)
	glow.Color = C.HazYellow
	glow.Material = Enum.Material.Neon
	glow.CFrame = ped.CFrame * CFrame.new(-0.05, 0, 0)
	glow.Parent = wm
	ped:Clone().Parent = wm
	local cam = Instance.new("Camera")
	cam.FieldOfView = 32
	cam.Parent = vp
	vp.CurrentCamera = cam
	local ang = 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not vp.Parent then
			conn:Disconnect()
			return
		end
		ang += dt * 0.5
		cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(ang) * 15, 5, math.cos(ang) * 15 - 0), Vector3.new(0, 2.6, 0))
	end)
	vp.Parent = props.Parent
	return vp
end

---------------------------------------------------------------- EXO BAY
local exoSlotSel = "rarm"
local function openExoBay()
	local _p, body = frame("ExoBay", "EXO LOADOUT", "AUGMENT YOUR SUIT WITH BOSS-DROPPED EXO-LIMBS")
	local left = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(250, 520), Parent = body })
	UI.list(left, 8)
	local center = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(260, 0), Size = UDim2.fromOffset(360, 520), Parent = body })
	local right = UI.new("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(630, 0), Size = UDim2.new(1, -630, 0, 520), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, Parent = body })
	UI.list(right, 10)
	local function render()
		for _, f in { left, right } do
			for _, c in f:GetChildren() do
				if c:IsA("GuiObject") then
					c:Destroy()
				end
			end
		end
		local eq = Store.profile.exoEquip
		for i, slot in Config.ExoSlots do
			local id = eq[slot]
			local sel = slot == exoSlotSel
			local b = UI.new("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = if sel then C.HazYellow else C.PanelLight, Size = UDim2.new(1, 0, 0, 90), LayoutOrder = i, Parent = left })
			UI.corner(b, 6)
			UI.text(Config.ExoSlotLabel[slot] .. (if Config.ExoKey[slot] then "  [" .. Config.ExoKey[slot] .. "]" else "  (passive)"), 16, { FontFace = UI.Title, TextColor3 = if sel then C.HazBlack else C.HazYellow, Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0, 20), Parent = b })
			UI.text(if id then Config.Exo[id].name else "Open Slot", 14, { FontFace = UI.Bold, TextColor3 = if sel then C.HazBlack else Color3.fromRGB(220, 220, 210), Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 18), Parent = b })
			if id then
				UI.tag(string.upper(Config.Exo[id].rarity), UI.rarityColor(Config.Exo[id].rarity), { Position = UDim2.fromOffset(12, 60), Parent = b })
			end
			b.MouseButton1Click:Connect(function()
				Sound.play("ui")
				exoSlotSel = slot
				render()
			end)
		end
		-- modules for the selected slot
		local any = false
		for _, id in Config.ExoDropOrder do
			local d = Config.Exo[id]
			if d.slot == exoSlotSel then
				any = true
				local owned = Store.profile.exoOwned[id] == true
				local equipped = eq[exoSlotSel] == id
				local col = UI.rarityColor(d.rarity)
				local c = card(right, if owned then col else nil)
				c.Size = UDim2.new(1, -10, 0, 200)
				UI.heading(d.name, 22, { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -150, 0, 26), TextColor3 = if owned then Color3.new(1, 1, 1) else Color3.fromRGB(130, 130, 124), Parent = c })
				UI.tag(string.upper(d.rarity), col, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Parent = c })
				UI.text(d.origin .. (if d.active then "  •  ACTIVE " .. d.cd .. "s" else "  •  PASSIVE"), 12, { FontFace = UI.Title, TextColor3 = C.ChemGreen, Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 16), Parent = c })
				UI.text(d.blurb, 13, { FontFace = UI.Body, TextWrapped = true, Position = UDim2.fromOffset(14, 60), Size = UDim2.new(1, -28, 0, 50), TextYAlignment = Enum.TextYAlignment.Top, Parent = c })
				UI.text("• " .. table.concat(d.effects, "\n• "), 13, { FontFace = UI.Bold, TextColor3 = Color3.fromRGB(150, 230, 90), Position = UDim2.fromOffset(14, 112), Size = UDim2.new(1, -28, 0, 40), TextYAlignment = Enum.TextYAlignment.Top, Parent = c })
				if owned then
					UI.button(if equipped then "✔ EQUIPPED" else "EQUIP", not equipped, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -12), Size = UDim2.fromOffset(170, 38), BackgroundColor3 = if equipped then C.HpGreen else C.HazYellow, TextColor3 = C.HazBlack, Parent = c }, function()
						Sound.play("pickup")
						ActionRE:FireServer("exoEquip", exoSlotSel, if equipped then "" else id)
					end)
				else
					UI.text("🔒 DROPS FROM A ZONE BOSS", 14, { FontFace = UI.Title, TextColor3 = Color3.fromRGB(140, 140, 134), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -18), Size = UDim2.fromOffset(300, 18), TextXAlignment = Enum.TextXAlignment.Right, Parent = c })
				end
			end
		end
		if not any then
			UI.text("No modules for this slot yet.", 16, { Parent = right })
		end
		for _, c in center:GetChildren() do
			c:Destroy()
		end
		task.delay(0.25, function()
			if center.Parent then
				characterViewport(center, { Size = UDim2.fromScale(1, 1), Parent = center })
			end
		end)
	end
	render()
	refreshers.ExoBay = render
end

---------------------------------------------------------------- WEAPON RACK
local function openRack()
	local _p, body = frame("Rack", "WEAPON RACK", "PICK UP TO 6 WEAPONS — ORDER = HOTBAR KEYS 1-6")
	local chosen = table.clone(Store.profile.loadout)
	local grid = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 440), Parent = body })
	UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(268, 136), CellPadding = UDim2.fromOffset(12, 12), Parent = grid })
	local bar = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 450), Size = UDim2.new(1, 0, 0, 50), Parent = body })
	local function render()
		for _, c in grid:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		for _, c in bar:GetChildren() do
			c:Destroy()
		end
		for i, w in Config.Weapons do
			local pos = table.find(chosen, i)
			local c = UI.new("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = C.PanelLight, LayoutOrder = i, Parent = grid })
			UI.corner(c, 6)
			UI.stroke(c, if pos then C.ChemGreen else Color3.fromRGB(80, 78, 72), if pos then 3 else 1.5)
			UI.viewport(Models.weapon(w.id), { Size = UDim2.fromOffset(120, 80), Position = UDim2.fromOffset(6, 8), Parent = c })
			UI.heading(w.name, 15, { Position = UDim2.fromOffset(130, 10), Size = UDim2.fromOffset(130, 36), TextWrapped = true, TextColor3 = Color3.new(1, 1, 1), Parent = c })
			UI.text(w.cat, 12, { FontFace = UI.Title, TextColor3 = C.HazYellow, Position = UDim2.fromOffset(130, 48), Size = UDim2.fromOffset(130, 16), Parent = c })
			local stat = if w.type == "grenade" or w.type == "gluetrap" then "THROWABLE" elseif w.type == "melee" then "DMG " .. w.dmg else string.format("DMG %d%s  •  MAG %d", w.dmg, if (w.pellets or 1) > 1 then "x" .. w.pellets else "", w.magSize or 0)
			UI.text(stat, 12, { FontFace = UI.Body, TextColor3 = Color3.fromRGB(190, 190, 180), Position = UDim2.fromOffset(130, 66), Size = UDim2.fromOffset(130, 16), Parent = c })
			if pos then
				UI.tag("SLOT " .. pos, C.ChemGreen, { Position = UDim2.fromOffset(10, 100), TextColor3 = C.HazBlack, Parent = c })
			end
			c.MouseButton1Click:Connect(function()
				Sound.play("ui")
				local at = table.find(chosen, i)
				if at then
					if #chosen > 1 then
						table.remove(chosen, at)
					end
				elseif #chosen < Config.LoadoutMax then
					table.insert(chosen, i)
				end
				render()
			end)
		end
		UI.button("SAVE LOADOUT", true, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(240, 46), Parent = bar }, function()
			Sound.play("pickup")
			ActionRE:FireServer("loadout", chosen)
		end)
		UI.text(#chosen .. " / " .. Config.LoadoutMax .. " SLOTS", 18, { FontFace = UI.Title, TextColor3 = C.HazYellow, Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(300, 24), Parent = bar })
	end
	render()
end

---------------------------------------------------------------- MISSIONS
local function openMissions()
	local area = GS:GetAttribute("Area") or 1
	local z = Config.getZone(area)
	local _p, body = frame("Missions", "CONTRACT BRIEFING", string.upper(z.title))
	local col = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.55, 0, 1, 0), Parent = body })
	UI.list(col, 10)
	UI.heading(z.title, 28, { TextColor3 = Color3.new(1, 1, 1), Size = UDim2.new(1, 0, 0, 34), Parent = col })
	local roster = {}
	for _, id in z.roster do
		table.insert(roster, Config.BugTypes[id].name)
	end
	local lines = {
		"• Level " .. z.nHives .. " hive mines: plant C4 [F] and defend the charge for " .. Config.C4Fuse .. "s",
		"• Breach the MAIN HIVE (orange beacon) once the mines are down",
		"• Kill " .. z.bossName .. " — it drops an EXO-LIMB",
		"• Hostiles: " .. table.concat(roster, ", "),
		"• The Safe Zone stops every bug. Craft more C4 at the bench.",
	}
	if z.endless then
		table.insert(lines, "• ENDLESS QUARANTINE: everything scales every zone. How deep can your squad go?")
	end
	UI.text(table.concat(lines, "\n"), 17, { FontFace = UI.Body, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, Parent = col })
	UI.text("BEST ZONE CLEARED: " .. (Store.profile.bestZone or 0) .. "      SQUAD: " .. #Players:GetPlayers() .. " / " .. Config.MAX_PLAYERS, 16, { FontFace = UI.Title, TextColor3 = C.HazYellow, Parent = col })
	local ctl = card(body, C.HazYellow)
	ctl.Position = UDim2.new(0.58, 0, 0, 0)
	ctl.Size = UDim2.new(0.42, 0, 1, 0)
	UI.pad(ctl, 16)
	UI.text("CONTROLS\n\nWASD move   SHIFT sprint toggle   SPACE jump\nLMB fire   RMB aim   1-6 / wheel switch   R reload\nC dodge roll (invulnerable)\nF plant C4 on a hive\nQ right arm   V left arm   G back   X legs (exo)\nE use station   ENTER vote extract\nP pause   M mute", 16, { FontFace = UI.Bold, TextWrapped = true, Size = UDim2.fromScale(1, 1), TextYAlignment = Enum.TextYAlignment.Top, Parent = ctl })
end

---------------------------------------------------------------- station prompts
local lastEClose = 0
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local st = prompt:GetAttribute("Station")
	if not st or os.clock() - lastEClose < 0.3 then
		return
	end
	Sound.play("ui")
	if currentName == st then
		closeMenu()
	elseif st == "Trader" then
		openTrader()
	elseif st == "Crafting" then
		openCrafting()
	elseif st == "ExoBay" then
		openExoBay()
	elseif st == "Rack" then
		openRack()
	elseif st == "Missions" then
		openMissions()
	end
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E and current and currentName ~= "" and currentName ~= "Title" and currentName ~= "Pause" then
		-- E closes a station menu
		lastEClose = os.clock()
		closeMenu()
	end
end)

-- keep station menus live as currencies / profile change
local function refresh()
	local r = refreshers[currentName]
	if r and current then
		r()
	end
end
player:GetAttributeChangedSignal("Bounty"):Connect(refresh)
player:GetAttributeChangedSignal("Salvage"):Connect(refresh)
Store.on("profile", refresh)

Net.get("Profile").OnClientEvent:Connect(function(prof)
	Store.profile = prof
	Store.emit("profile")
end)

-- walking out of the safe zone closes station menus
RunService.Heartbeat:Connect(function()
	if current and (currentName == "Trader" or currentName == "Crafting" or currentName == "ExoBay" or currentName == "Rack") then
		local c = player.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local sp = GS:GetAttribute("SafePos")
		if hrp and sp and Util.dist2D(hrp.Position, sp) > (GS:GetAttribute("SafeR") or 50) + 5 then
			closeMenu()
		end
	end
end)

---------------------------------------------------------------- screens
local screen: Frame? = nil
local function clearScreen()
	if screen then
		screen:Destroy()
		screen = nil
	end
	Store.hideHud = false
	if currentName == "Results" or currentName == "Failed" then
		closeMenu()
	end
end

local function titleScreen()
	closeMenu()
	Store.menuOpen = true
	currentName = "Title"
	local dim = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(8, 8, 6), BackgroundTransparency = 0.25, Size = UDim2.fromScale(1, 1), Parent = gui })
	current = dim
	UI.logo({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, -60, 0, 90), Parent = dim }, 2.2)
	local body = UI.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 290), Size = UDim2.fromOffset(980, 420), Parent = dim }, C.HazYellow)
	UI.pad(body, 24)
	UI.list(body, 14)
	UI.heading("TOXIC QUARANTINE CITY — CONTRACT #001", 24, { Size = UDim2.new(1, 0, 0, 28), Parent = body })
	UI.text("A toxic chemical leak turned this city's bugs into monsters. The metropolis is now a QUARANTINE ZONE — and your exterminator crew has been sent in to clean it out. Every zone is seeded with HIVE MINES pumping out bugs. Bullets won't crack them: walk up, PLANT C4 [F], then hold that ground for 30 seconds while the swarm tries to chew the charge off. Level every hive mine and the MAIN HIVE unseals — breach it and the boss comes out swinging. Each boss drops an EXO-LIMB for your suit. Fall back to the SAFE ZONE to buy upgrades and craft gear from salvage — nothing follows you in there. Solo or with up to 3 friends.", 17, { FontFace = UI.Body, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
	UI.text("WASD move  •  SHIFT sprint  •  SPACE jump  •  LMB fire  •  RMB aim  •  C dodge  •  F plant C4  •  Q/V/G/X exo  •  E stations  •  1-6 weapons", 15, { FontFace = UI.Title, TextColor3 = C.ChemGreen, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
	UI.button("START CONTRACT", true, { Size = UDim2.fromOffset(320, 56), TextSize = 26, Parent = body }, function()
		Sound.play("ui")
		closeMenu()
	end)
end

local function loadingScreen(title: string)
	clearScreen()
	Store.hideHud = true
	local f = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(10, 10, 8), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = gui })
	screen = f
	UI.logo({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -40, 0.38, 0), Parent = f }, 1.6)
	UI.heading(string.upper(title), 36, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.52, 0), Size = UDim2.fromOffset(1000, 42), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.new(1, 1, 1), Parent = f })
	UI.text("DEPLOYING SQUAD…", 18, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.6, 0), Size = UDim2.fromOffset(600, 22), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UI.Title, TextColor3 = C.HazYellow, Parent = f })
end

local function kiaScreen(respawnAt: number)
	clearScreen()
	local f = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(60, 0, 0), BackgroundTransparency = 0.6, Size = UDim2.fromScale(1, 1), Parent = gui })
	screen = f
	UI.heading("EXTERMINATOR DOWN", 56, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(1000, 60), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Danger, Parent = f })
	local t = UI.text("", 22, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(600, 26), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UI.Title, Parent = f })
	task.spawn(function()
		while f.Parent do
			t.Text = "REDEPLOYING AT THE SAFE ZONE IN " .. math.max(0, math.ceil(respawnAt - workspace:GetServerTimeNow()))
			task.wait(0.2)
		end
	end)
end

local function resultRow(parent: Instance, icon: string, label: string, value: string, color: Color3, order: number)
	local r = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = order, Parent = parent })
	UI.text(icon, 22, { FontFace = UI.Title, TextColor3 = color, Size = UDim2.fromOffset(34, 40), TextXAlignment = Enum.TextXAlignment.Center, Parent = r })
	UI.text(label, 18, { FontFace = UI.Bold, Position = UDim2.fromOffset(42, 0), Size = UDim2.new(0.6, 0, 1, 0), Parent = r })
	UI.heading(value, 24, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color, Parent = r })
end

local function countdownButton(parent: Instance, text: string, autoIn: number, props: any)
	local endT = os.clock() + autoIn
	local b = UI.button(text, true, props, function()
		Sound.play("ui")
		ActionRE:FireServer("continue")
	end)
	b.Parent = parent
	task.spawn(function()
		while b.Parent do
			b.Text = text .. "  (" .. math.max(0, math.ceil(endT - os.clock())) .. ")"
			task.wait(0.25)
		end
	end)
	return b
end

local function resultsScreen(d: any)
	clearScreen()
	closeMenu()
	Store.menuOpen = true
	currentName = "Results"
	Store.hideHud = true
	local f = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(8, 10, 6), BackgroundTransparency = 0.2, Size = UDim2.fromScale(1, 1), Parent = gui })
	screen = f
	UI.logo({ Position = UDim2.fromOffset(30, 20), Parent = f }, 0.9)
	UI.hazardStrip({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -380, 0, 50), Parent = f }, 4)
	UI.hazardStrip({ Position = UDim2.new(0.5, 380, 0, 50), Parent = f }, 4)
	UI.heading("MISSION COMPLETE", 64, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(760, 70), TextXAlignment = Enum.TextXAlignment.Center, Parent = f })
	UI.text(string.upper(d.bossName) .. " ELIMINATED", 20, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.fromOffset(760, 24), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UI.Title, Parent = f })
	local holder = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(1300, 560), Parent = f })
	local charHolder = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(420, 540), Parent = holder })
	characterViewport(charHolder, { Size = UDim2.fromScale(1, 1), Parent = charHolder })
	local res = UI.panel({ Position = UDim2.fromOffset(440, 0), Size = UDim2.fromOffset(440, 300), Parent = holder }, C.HazYellow)
	UI.pad(res, 18)
	UI.list(res, 8)
	UI.heading("MISSION RESULTS", 24, { TextColor3 = Color3.new(1, 1, 1), LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 30), Parent = res })
	resultRow(res, "◆", "Bounty Earned", "+" .. Util.commas(d.bounty), C.Bounty, 1)
	resultRow(res, "⚙", "Salvage Gained", "+" .. Util.commas(d.salvage), C.Salvage, 2)
	resultRow(res, "XP", "Experience", "+" .. Util.commas(d.xp), C.Xp, 3)
	resultRow(res, "✖", "Bugs Exterminated", Util.commas(d.kills), Color3.fromRGB(230, 230, 220), 4)
	local drop = UI.panel({ Position = UDim2.fromOffset(900, 0), Size = UDim2.fromOffset(400, 300), Parent = holder }, C.Epic)
	UI.pad(drop, 18)
	UI.heading("BOSS DROP UNLOCKED", 22, { Size = UDim2.new(1, 0, 0, 28), Parent = drop })
	if d.exo then
		local e = Config.Exo[d.exo]
		UI.heading(e.name, 26, { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 30), TextColor3 = Color3.new(1, 1, 1), Parent = drop })
		UI.text("EXO-LIMB • " .. Config.ExoSlotLabel[e.slot], 14, { Position = UDim2.fromOffset(0, 80), FontFace = UI.Title, TextColor3 = Color3.fromRGB(200, 200, 190), Parent = drop })
		UI.tag(string.upper(e.rarity), UI.rarityColor(e.rarity), { Position = UDim2.fromOffset(0, 104), Parent = drop })
		UI.text(e.effects[1] .. "\n" .. (e.effects[2] or ""), 15, { Position = UDim2.fromOffset(0, 136), Size = UDim2.new(1, 0, 0, 60), TextWrapped = true, FontFace = UI.Body, TextYAlignment = Enum.TextYAlignment.Top, Parent = drop })
		UI.text("Equip it at the EXO BAY", 13, { Position = UDim2.fromOffset(0, 210), FontFace = UI.Title, TextColor3 = C.ChemGreen, Parent = drop })
	else
		UI.text("You already own every module this boss can drop.\n+30 salvage instead.", 16, { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 60), TextWrapped = true, FontFace = UI.Body, Parent = drop })
	end
	local nextPanel = UI.panel({ Position = UDim2.fromOffset(440, 320), Size = UDim2.fromOffset(860, 110), Parent = holder }, Color3.fromRGB(80, 78, 72))
	UI.pad(nextPanel, 18)
	UI.text(if d.wasFinal then "ALL FIVE ZONES CLEARED. THE QUARANTINE GOES DEEPER…" else "NEXT CONTRACT", 14, { FontFace = UI.Title, TextColor3 = C.HazYellow, Parent = nextPanel })
	UI.heading(d.nextTitle, 26, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 30), TextColor3 = Color3.new(1, 1, 1), Parent = nextPanel })
	countdownButton(holder, if d.wasFinal then "CONTINUE — ENDLESS QUARANTINE" else "CONTINUE", d.autoIn, { Position = UDim2.fromOffset(440 + 860 - 460, 450), Size = UDim2.fromOffset(460, 60), TextSize = 26 })
end

local function failedScreen(d: any)
	clearScreen()
	closeMenu()
	Store.menuOpen = true
	currentName = "Failed"
	Store.hideHud = true
	local f = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(20, 4, 2), BackgroundTransparency = 0.25, Size = UDim2.fromScale(1, 1), Parent = gui })
	screen = f
	UI.heading("CONTRACT FAILED", 64, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.25, 0), Size = UDim2.fromOffset(900, 70), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Danger, Parent = f })
	UI.text("THE SWARM OVERRAN YOUR SQUAD IN " .. string.upper(d.title), 20, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.25, 80), Size = UDim2.fromOffset(900, 24), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UI.Title, Parent = f })
	UI.text("Bugs exterminated: " .. d.kills .. "     Bounty: " .. Util.commas(d.bounty), 18, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.25, 120), Size = UDim2.fromOffset(900, 24), TextXAlignment = Enum.TextXAlignment.Center, Parent = f })
	countdownButton(f, "RETRY ZONE", d.autoIn, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.25, 180), Size = UDim2.fromOffset(360, 56), TextSize = 24 })
end

local function pauseScreen()
	if currentName == "Pause" then
		closeMenu()
		return
	end
	if Store.menuOpen then
		return
	end
	local _p, body = frame("Pause", "PAUSED", "THE SWARM DOES NOT PAUSE — FIND COVER FIRST")
	local col = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })
	UI.list(col, 14)
	UI.text("WASD move   SHIFT toggle sprint   SPACE jump   C dodge roll (invulnerable)\nLMB fire   RMB aim down sights   1-6 / wheel switch   R reload\nF plant C4   Q right arm   V left arm   G back   X legs\nE use station   ENTER vote extract   P pause   M mute", 18, { FontFace = UI.Bold, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = col })
	UI.button(if Sound.isMuted() then "UNMUTE" else "MUTE", false, { Size = UDim2.fromOffset(220, 44), Parent = col }, function()
		Sound.setMuted(not Sound.isMuted())
		pauseScreen()
		pauseScreen()
	end)
	UI.button("RESUME", true, { Size = UDim2.fromOffset(220, 44), Parent = col }, closeMenu)
end
Store.on("pause", pauseScreen)

Net.get("Screen").OnClientEvent:Connect(function(d)
	if d.kind == "hide" then
		clearScreen()
	elseif d.kind == "loading" then
		loadingScreen(d.title)
	elseif d.kind == "kia" then
		kiaScreen(d.respawnAt)
	elseif d.kind == "complete" then
		resultsScreen(d)
	elseif d.kind == "failed" then
		failedScreen(d)
	end
end)

function Menus.start()
	titleScreen()
	ActionRE:FireServer("profile")
end

return Menus
