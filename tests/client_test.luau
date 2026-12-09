--!nocheck
-- Runs the real client code headless: builds the HUD and menus, renders bugs from a
-- packed snapshot, plays every Fx kind, opens every station menu and screen, and
-- drives the frame loop. Catches bad property names / nil errors in client code.
-- Usage:  rojo build -o build/BugWars.rbxlx && lune run tests/client_test
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")
local Instance, Vector3, Vector2, CFrame = roblox.Instance, roblox.Vector3, roblox.Vector2, roblox.CFrame

local game = H.boot("build/BugWars.rbxlx", false)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ws = game:GetService("Workspace")

---------------------------------------------------------------- client-side engine stubs
local function method(c, n, f)
	roblox.implementMethod(c, n, f)
end
for _, m in { "SetCore", "SetCoreGuiEnabled" } do
	method("StarterGui", m, function() end)
end
for _, m in { "Play", "Stop", "Pause", "Resume" } do
	method("Sound", m, function() end)
end
method("ParticleEmitter", "Emit", function() end)
method("TweenService", "Create", function()
	return { Play = function() end, Cancel = function() end, Completed = H.Signal.new("Completed") }
end)
method("Workspace", "Raycast", function()
	return nil
end)
method("Camera", "ViewportPointToRay", function(self, x, y)
	return roblox.Ray.new(self.CFrame.Position, self.CFrame.LookVector)
end)
local settingsObj = { RotationType = nil }
H.env.UserSettings = function()
	return { GetService = function()
		return settingsObj
	end }
end

-- remotes + game state the server would have created
H.isServer = true
H.require(RS.Shared.Net)
H.isServer = false
local gsConf = Instance.new("Configuration")
gsConf.Name = "GameState"
gsConf.Parent = RS
for k, v in {
	Phase = "play", Area = 1, ZoneTitle = "Zone 1 — Outer Perimeter", Objective = "[x] Level the hive mines (1/3)\n[ ] Breach the main hive",
	HivesTotal = 3, HivesLeft = 2, BossActive = true, BossName = "THE BROODMOTHER", BossHp = 1200, BossMaxHp = 2400,
	FuseEnd = H.simT + 25, ChargeFrac = 0.6, SafePos = Vector3.new(0, 0, 155), SafeR = 52, SalvageEnd = 0, FreezeT = 0, MainSealed = true,
} do
	gsConf:SetAttribute(k, v)
end

-- the local player, camera, character
local cam = Instance.new("Camera")
cam.CFrame = CFrame.new(0, 10, 200)
cam.Parent = ws
ws.CurrentCamera = cam
cam.ViewportSize = Vector2.new(1920, 1080)
cam.FieldOfView = 70
local pl = Instance.new("Player")
pl.Name = "Tester"
pl.DisplayName = "Tester"
pl.UserId = 1
pl.Parent = Players
local pg = Instance.new("PlayerGui")
pg.Parent = pl
table.insert(H.players, pl)
Players.LocalPlayer = pl
local mate = Instance.new("Player")
mate.Name = "Mate"
mate.DisplayName = "Mate"
mate.Parent = Players
mate:SetAttribute("Hp", 60)
mate:SetAttribute("MaxHp", 100)
table.insert(H.players, mate)
pl:LoadCharacter()
local char = pl.Character
char:PivotTo(CFrame.new(0, 3, 150))
local weapon = H.require(RS.Shared.Models).weapon("rifle")
weapon.Name = "HeldWeapon"
weapon.Parent = char
char:SetAttribute("WeaponId", "rifle")
for k, v in { Hp = 80, MaxHp = 145, Shield = 40, MaxShield = 100, Bounty = 12450, Salvage = 3280, Level = 7, Xp = 600, XpNext = 3400, C4 = 4, Kills = 31, Exo_rarm = "mantis", Exo_back = "wings", ExoReady_rarm = H.simT + 4, Power_flame = H.simT + 5, DodgeReady = H.simT + 1 } do
	pl:SetAttribute(k, v)
end

-- keep Position readable for parts created by client code
local function syncPositions()
	for _, d in ws:GetDescendants() do
		if d:IsA("BasePart") then
			pcall(function()
				d.Position = d.CFrame.Position
			end)
		elseif d:IsA("Attachment") then
			pcall(function()
				local par = d.Parent
				d.WorldPosition = if par:IsA("BasePart") then par.CFrame * d.Position else d.Position
			end)
		end
	end
end
syncPositions()

-- a fake map with hive markers so the HUD marker code runs
local map = Instance.new("Folder")
map.Name = "Map"
map.Parent = ws
for _, n in { "HiveMine", "MainHive", "C4" } do
	local m = Instance.new("Model")
	m.Name = n
	local p = Instance.new("Part")
	p.Name = if n == "HiveMine" then "Glow" else "Core"
	p.CFrame = CFrame.new(100, 5, 0)
	p.Parent = m
	local beam = Instance.new("Part")
	beam.Name = "Beam"
	beam.Parent = m
	m.Parent = map
end
syncPositions()

---------------------------------------------------------------- run the client
local client = game.StarterPlayer.StarterPlayerScripts:FindFirstChild("Client")
H.runScript(client:FindFirstChild("Main"))
local RunService = game:GetService("RunService")
local function frames(n)
	for _ = 1, n do
		H.simT += 1 / 60
		H.runDue()
		syncPositions()
		H.sig(RunService, "PreSimulation"):Fire(1 / 60)
		H.sig(RunService, "RenderStepped"):Fire(1 / 60)
		H.sig(RunService, "Heartbeat"):Fire(1 / 60)
	end
end
frames(10)

local remotes = RS:FindFirstChild("Remotes")
local function toClient(name, ...)
	H.sig(remotes:FindFirstChild(name), "OnClientEvent"):Fire(...)
end

-- inventory / profile
toClient("Inventory", { loadout = { 1, 2, 3, 4, 7, 8 }, cur = 2, ammo = { { 12, -1 }, { 30, 150 }, { 6, 24 }, { 4, 12 }, { 150, 300 }, { 14, 56 }, { 0, 0 }, { 3, 0 }, { 2, 0 } }, c4 = 4, reloadUntil = H.simT + 1 })
toClient("Profile", { exoOwned = { mantis = true, wings = true }, exoEquip = { rarm = "mantis", back = "wings" }, upgrades = { dmg = 1, spd = 0, dura = 2 }, plates = 1, bestZone = 2, loadout = { 1, 2, 3, 4, 7, 8 } })
frames(5)

-- bugs: one of every type plus a boss
local Config = H.require(RS.Shared.Config)
-- imported Blender meshes (as Studio's 3D importer leaves them) must replace gray-box bugs
local enemies = RS.Assets.Enemies -- empty folder from default.project.json
for _, name in { "SwarmStinger", "Broodmother" } do
	local m = Instance.new("Model")
	m.Name = name
	for i = 1, 3 do
		local mp = Instance.new("MeshPart")
		mp.Name = name .. "_part" .. i
		mp.Anchored = true
		mp.Parent = m
	end
	m.Parent = enemies
end

local list = {}
for i, id in Config.BugTypeList do
	table.insert(list, { id = i, type = i, flags = if id == "broodmother" then 1 + 4 else (i % 3) * 2, x = i * 10, y = if id == "wasp" then 5 else 0, z = 30 })
end
local function snap()
	local buf = buffer.create(6 + #list * 19)
	buffer.writeu16(buf, 0, #list)
	buffer.writef32(buf, 2, 1)
	local off = 6
	for _, b in list do
		buffer.writeu16(buf, off, b.id)
		buffer.writeu8(buf, off + 2, b.type)
		buffer.writeu8(buf, off + 3, b.flags)
		buffer.writef32(buf, off + 4, b.x)
		buffer.writef32(buf, off + 8, b.y)
		buffer.writef32(buf, off + 12, b.z)
		buffer.writeu8(buf, off + 16, 40)
		buffer.writeu8(buf, off + 17, 180)
		buffer.writeu8(buf, off + 18, 28)
		off += 19
		b.x += 1
	end
	toClient("BugSnap", buf)
end
for _ = 1, 6 do
	snap()
	frames(4)
end
do
	local imported, gray = 0, 0
	for _, m in ws:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("BugId") then
			if m:FindFirstChild("Mesh") then
				imported += 1
				assert(m.Mesh:FindFirstChild("Body"), "imported bug has no Body part")
			else
				gray += 1
			end
		end
	end
	print(string.format("bugs rendered: %d imported meshes, %d gray-box", imported, gray))
	assert(imported == 2, "expected the 2 imported enemy meshes to be used")
end
toClient("BugDied", 1, Vector3.new(10, 0, 30), "worker", false, 1.4)
toClient("BugDied", 4, Vector3.new(40, 0, 30), "broodmother", true, 6)
frames(5)

-- every effect
local P0 = Vector3.new(0, 1, 0)
local fx = {
	{ "proj", 1, "acid", P0, Vector3.new(10, 20, 0), 50, 3 },
	{ "proj", 2, "grenade", P0, Vector3.new(10, 20, 0), 50, 3 },
	{ "projEnd", 1 },
	{ "boom", P0, Color3 and nil or roblox.Color3.new(0, 1, 0), 15 },
	{ "c4boom", P0, 50 },
	{ "slam", P0, 30, roblox.Color3.new(1, 1, 0) },
	{ "burst", P0, roblox.Color3.new(1, 0, 0) },
	{ "splash", P0, "acid" },
	{ "venom", P0, 20 },
	{ "silk", P0, 20 },
	{ "shock", P0 },
	{ "gas", P0, Vector3.new(5, 1, 5) },
	{ "tracer", P0, Vector3.new(5, 1, 5), "turret" },
	{ "shots", mate, P0, { Vector3.new(5, 1, 5) }, "rifle" },
	{ "arcs", P0, { Vector3.new(5, 1, 5), Vector3.new(9, 1, 5) }, true },
	{ "flame", mate, P0, Vector3.new(0, 0, -1) },
	{ "spray", mate, P0, Vector3.new(0, 0, -1) },
	{ "swing", pl },
	{ "muzzle", pl, "launcher" },
	{ "reload", pl },
	{ "dodge", mate },
	{ "exo", pl, "shield" },
	{ "exo", pl, "wings" },
	{ "slash", pl, P0, Vector3.new(0, 0, -1) },
	{ "plant", P0 },
	{ "bossRoar", P0 },
	{ "rage", 4 },
	{ "bite", 2 },
	{ "freeze", 5 },
	{ "pickup", "coin" },
	{ "hitmark", 2 },
}
for _, e in fx do
	toClient("Fx", table.unpack(e))
	frames(1)
end
frames(20)
toClient("Toast", "TEST TOAST", roblox.Color3.new(1, 1, 0))
toClient("Feed", "Bot planted C4")
toClient("Banner", "ZONE 1", "PLANT C4")
toClient("ExoMove", "wings")
frames(5)

-- input
local UIS = game:GetService("UserInputService")
local function key(kc, typ)
	local input = { KeyCode = kc or roblox.Enum.KeyCode.Space, UserInputType = typ or roblox.Enum.UserInputType.Keyboard, Position = Vector3.new(0, 0, 1) }
	H.sig(UIS, "InputBegan"):Fire(input, false)
	frames(2)
	H.sig(UIS, "InputEnded"):Fire(input, false)
	frames(2)
end
local Store = H.require(client:FindFirstChild("Store"))
Store.menuOpen = false
local K = roblox.Enum.KeyCode
for _, kc in { K.LeftShift, K.C, K.R, K.F, K.Q, K.V, K.G, K.X, K.Two, K.Three, K.One, K.Return, K.M, K.M } do
	key(kc)
end
local mb = { KeyCode = K.Space, UserInputType = roblox.Enum.UserInputType.MouseButton1, Position = Vector3.zero }
H.sig(UIS, "InputBegan"):Fire(mb, false)
frames(20)
H.sig(UIS, "InputEnded"):Fire(mb, false)
H.sig(UIS, "InputChanged"):Fire({ UserInputType = roblox.Enum.UserInputType.MouseWheel, Position = Vector3.new(0, 0, -1), KeyCode = K.Space }, false)
frames(5)

-- every station menu
local PPS = game:GetService("ProximityPromptService")
for _, st in { "Trader", "Crafting", "ExoBay", "Rack", "Missions" } do
	local prompt = Instance.new("ProximityPrompt")
	prompt:SetAttribute("Station", st)
	H.sig(PPS, "PromptTriggered"):Fire(prompt)
	frames(30)
	-- click every button in the open menu
	local menus = pg:FindFirstChild("BugWarsMenus")
	local clicked = 0
	-- menus re-render on click, so re-scan for live buttons after every click
	for _ = 1, 12 do
		local target = nil
		for _, d in menus:GetDescendants() do
			if d:IsA("TextButton") and not d.Text:find("BACK TO THE HUNT") and not d:GetAttribute("Clicked") then
				target = d
				break
			end
		end
		if not target then
			break
		end
		target:SetAttribute("Clicked", true)
		H.sig(target, "MouseButton1Click"):Fire()
		clicked += 1
		frames(1)
	end
	print(string.format("menu %-9s ok, clicked %d buttons", st, clicked))
	pl:SetAttribute("Bounty", (pl:GetAttribute("Bounty") or 0) + 1)
	frames(2)
end
key(K.P)
frames(5)
key(K.P)

-- screens
for _, d in {
	{ kind = "loading", title = "Zone 2 — Infested Streets" },
	{ kind = "hide" },
	{ kind = "kia", respawnAt = H.simT + 8 },
	{ kind = "complete", title = "Zone 1", bossName = "THE BROODMOTHER", bounty = 1200, salvage = 80, xp = 3000, kills = 120, exo = "mantis", wasFinal = false, nextTitle = "Zone 2 — Infested Streets", autoIn = 25 },
	{ kind = "complete", title = "Zone 5", bossName = "THE HIVE QUEEN", bounty = 1200, salvage = 80, xp = 3000, kills = 120, wasFinal = true, nextTitle = "Zone 6 — Deep Quarantine", autoIn = 25 },
	{ kind = "failed", title = "Zone 2", kills = 40, bounty = 300, autoIn = 12 },
	{ kind = "hide" },
} do
	toClient("Screen", d)
	frames(20)
	print("screen " .. d.kind .. " ok")
end

-- salvage phase HUD
gsConf:SetAttribute("Phase", "salvage")
gsConf:SetAttribute("SalvageEnd", H.simT + 30)
frames(10)

print("\nremote calls from client:")
for k, v in H.traffic do
	print(" ", k, v)
end
local nGui = #pg:GetDescendants()
print("PlayerGui descendants:", nGui)
print("ERRORS:", #H.errors)
process.exit(if #H.errors > 0 then 1 else 0)
