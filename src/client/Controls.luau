-- PC controls, kept from the prototype:
--   WASD move · SHIFT toggle sprint · SPACE jump · C dodge roll
--   LMB fire · RMB (hold) aim down sights · 1-6 / wheel switch · R reload
--   F plant C4 · Q/V/G/X exo abilities · E use station · ENTER extract · P pause · M mute
-- Over-the-shoulder camera with the character always facing where you aim.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Store = require(script.Parent.Store)
local Sound = require(script.Parent.Sound)
local Fx = require(script.Parent.Fx)
local BugRender = require(script.Parent.BugRender)

local Controls = {}
local player = Players.LocalPlayer
local S = Config.S
local P = Config.Player

local FireRE = Net.get("Fire")
local ReloadRE = Net.get("Reload")
local EquipRE = Net.get("Equip")
local DodgeRE = Net.get("Dodge")
local ExoRE = Net.get("Exo")
local PlantRE = Net.get("PlantC4")
local ActionRE = Net.get("Action")
local AimRE = Net.get("Aim")

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

---------------------------------------------------------------- core gui
task.spawn(function()
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCore("ResetButtonCallback", false)
		end)
		if ok then
			break
		end
		task.wait(0.5)
	end
end)

---------------------------------------------------------------- state
local mouseDown = false
local nextFire = 0
local reloadAsked = 0
local dodgeT = 0
local dodgeDir = Vector3.zero
local lastAimSend = 0
local curFov = 70
Controls.dodgeT = 0
Controls.swingT = 0
Controls.recoil = 0

local function char(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function alive(): boolean
	local _, hum = char()
	return hum ~= nil and hum.Health > 0 and player:GetAttribute("Dead") ~= true
end

local function power(id: string): boolean
	return (player:GetAttribute("Power_" .. id) or 0) > serverNow()
end

local function curWeapon(): any
	return Config.Weapons[Store.inventory.cur]
end

---------------------------------------------------------------- aiming
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function refreshFilter()
	local list: { Instance } = { Fx.folder }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	for _, n in { "Pickups", "Hazards", "Deployed", "ClientCorpses" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(list, f)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

local function muzzlePos(): Vector3
	local m = Fx.muzzleOf(player)
	if m then
		return m
	end
	local _, _, hrp = char()
	return if hrp then hrp.Position + Vector3.new(0, 1.5, 0) else workspace.CurrentCamera.CFrame.Position
end

-- camera-centre ray; returns origin, direction
local function aimRay(): (Vector3, Vector3)
	local cam = workspace.CurrentCamera
	local vs = cam.ViewportSize
	local r = cam:ViewportPointToRay(vs.X / 2, vs.Y / 2)
	return r.Origin, r.Direction.Unit
end

local function cast(origin: Vector3, dir: Vector3, dist: number): (Vector3, number?, boolean)
	local res = workspace:Raycast(origin, dir * dist, rayParams)
	if res then
		local id = BugRender.idFromPart(res.Instance)
		local hive = res.Instance:GetAttribute("Hive") == true
		return res.Position, id, hive
	end
	return origin + dir * dist, nil, false
end

local function spreadDir(dir: Vector3, spread: number): Vector3
	return (dir + Vector3.new((math.random() - 0.5) * spread * 2, (math.random() - 0.5) * spread * 2, (math.random() - 0.5) * spread * 2)).Unit
end

---------------------------------------------------------------- firing
local function localAmmo(): { number }?
	return Store.inventory.ammo[Store.inventory.cur]
end

local function fire()
	local w = curWeapon()
	if not w then
		return
	end
	local now = os.clock()
	if now < nextFire then
		return
	end
	refreshFilter()
	local camO, camD = aimRay()
	local aimPoint = cast(camO, camD, 1200)
	local muzzle = muzzlePos()
	local dir = (aimPoint - muzzle)
	dir = if dir.Magnitude > 0.1 then dir.Unit else camD

	-- battlefield powerups override the weapon
	if power("flame") then
		nextFire = now + 0.07
		FireRE:FireServer(Store.inventory.cur, { o = muzzle, d = dir, m = muzzle, mode = "flame" })
		Fx.particles(muzzle + dir * 3, Color3.fromRGB(255, 120, 30), 6, 50, "rbxasset://textures/particles/fire_main.dds", 2)
		return
	elseif power("raidlauncher") then
		nextFire = now + 0.34
		FireRE:FireServer(Store.inventory.cur, { o = muzzle, d = dir, m = muzzle, mode = "raid" })
		return
	end

	if Store.inventory.reloadUntil > serverNow() then
		return
	end
	local nonstop = power("nonstop")
	local a = localAmmo()
	if Config.isMagWeapon(w) and a then
		if a[1] <= 0 and not (nonstop and w.type == "gun") then
			if a[2] ~= 0 and now > reloadAsked + 0.5 then
				reloadAsked = now
				ReloadRE:FireServer()
			end
			return
		end
	elseif (w.type == "grenade" or w.type == "gluetrap") and a and a[1] <= 0 then
		nextFire = now + 0.4
		Sound.play("ui")
		return
	end
	nextFire = now + w.rate

	local payload: any = { o = muzzle, d = dir, m = muzzle }
	if w.type == "gun" then
		local hits, ends, hiveHit = {}, {}, false
		local spread = (w.spread or 0) * (if Store.ads then 0.32 else 1)
		for _ = 1, w.pellets or 1 do
			local d = spreadDir(camD, spread)
			local pt, id, hive = cast(camO, d, 160 * S)
			if id then
				table.insert(hits, id)
				BugRender.flash(id)
			end
			hiveHit = hiveHit or hive
			table.insert(ends, pt)
			Fx.tracer(muzzle, pt)
		end
		payload.h, payload.e, payload.hive = hits, ends, hiveHit
		if #hits > 0 then
			Store.emit("hitmark", #hits)
			Sound.play("squish", 0.3)
		end
		Fx.muzzle(muzzle)
		Sound.play(w.id, 0.12)
		Controls.recoil = if w.id == "shotgun" then 1 else 0.4
		if not (w.auto or nonstop) then
			mouseDown = false
		end
	elseif w.type == "zapper" then
		local _, id = cast(camO, camD, 60 * S)
		payload.h = { id }
		Fx.muzzle(muzzle, Color3.fromRGB(180, 140, 255))
		Controls.recoil = 0.6
		mouseDown = false
	elseif w.type == "sprayer" then
		Fx.particles(muzzle + dir * 2, Color3.fromRGB(160, 230, 50), 4, 34, "rbxasset://textures/particles/smoke_main.dds", 1.4)
		if math.random() < 0.25 then
			Sound.play("sprayer", 0.2)
		end
	elseif w.type == "launcher" then
		Fx.muzzle(muzzle, Color3.fromRGB(150, 255, 80))
		Controls.recoil = 1
		mouseDown = false
	elseif w.type == "melee" then
		Controls.swingT = 0.3
		Sound.play("swatter", 0.2)
		mouseDown = false
	else -- throwables
		Controls.swingT = 0.3
		mouseDown = false
	end
	if a and (Config.isMagWeapon(w) or w.type == "grenade" or w.type == "gluetrap") and not (nonstop and w.type == "gun") then
		a[1] -= 1
	end
	Store.emit("ammo")
	FireRE:FireServer(Store.inventory.cur, payload)
end

---------------------------------------------------------------- weapon switching
local function equipSlot(n: number)
	local idx = Store.inventory.loadout[n]
	if idx and idx ~= Store.inventory.cur then
		Store.inventory.cur = idx
		Store.inventory.reloadUntil = 0
		nextFire = os.clock() + 0.15
		EquipRE:FireServer(idx)
		Store.emit("inventory")
		Sound.play("reload")
	end
end

local function cycle(delta: number)
	local lo = Store.inventory.loadout
	local i = table.find(lo, Store.inventory.cur) or 1
	i = ((i - 1 + delta) % #lo) + 1
	equipSlot(i)
end

---------------------------------------------------------------- dodge / exo movement
local function dodge()
	if dodgeT > 0 or not alive() then
		return
	end
	if serverNow() < (player:GetAttribute("DodgeReady") or 0) - 0.1 then
		return
	end
	local _, hum, hrp = char()
	if not hum or not hrp then
		return
	end
	local md = hum.MoveDirection
	dodgeDir = if md.Magnitude > 0.1 then Vector3.new(md.X, 0, md.Z).Unit else -Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	dodgeT = P.DodgeTime
	Controls.dodgeT = dodgeT
	Controls.dodgeDir = dodgeDir
	DodgeRE:FireServer()
	Sound.play("dodge")
end

Net.get("ExoMove").OnClientEvent:Connect(function(kind: string)
	local _, _, hrp = char()
	if not hrp then
		return
	end
	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	if kind == "wings" then
		hrp.AssemblyLinearVelocity = look * 95 + Vector3.new(0, 60, 0)
	elseif kind == "leap" then
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X, 95, v.Z)
	end
end)

---------------------------------------------------------------- input
local EXO_KEYS = {
	[Enum.KeyCode.Q] = "rarm",
	[Enum.KeyCode.V] = "larm",
	[Enum.KeyCode.G] = "back",
	[Enum.KeyCode.X] = "legs",
}
local NUM = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
}

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.P then
		Store.emit("pause")
		return
	end
	if input.KeyCode == Enum.KeyCode.M and not processed then
		Sound.setMuted(not Sound.isMuted())
		Store.emit("toast", { if Sound.isMuted() then "SOUND MUTED" else "SOUND ON", Color3.fromRGB(200, 200, 200) })
		return
	end
	if processed or Store.menuOpen then
		return
	end
	local kc = input.KeyCode
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseDown = true
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		Store.ads = true
	elseif kc == Enum.KeyCode.LeftShift or kc == Enum.KeyCode.RightShift then
		Store.sprint = not Store.sprint
		Store.emit("sprint")
	elseif kc == Enum.KeyCode.C then
		dodge()
	elseif kc == Enum.KeyCode.R then
		ReloadRE:FireServer()
	elseif kc == Enum.KeyCode.F then
		PlantRE:FireServer()
	elseif kc == Enum.KeyCode.Return or kc == Enum.KeyCode.KeypadEnter then
		ActionRE:FireServer("extract")
	elseif EXO_KEYS[kc] then
		ExoRE:FireServer(EXO_KEYS[kc])
	elseif NUM[kc] then
		equipSlot(NUM[kc])
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseDown = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		Store.ads = false
	end
end)

UserInputService.InputChanged:Connect(function(input, processed)
	if processed or Store.menuOpen then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		cycle(if input.Position.Z > 0 then -1 else 1)
	end
end)

---------------------------------------------------------------- inventory sync
Net.get("Inventory").OnClientEvent:Connect(function(inv)
	Store.inventory.loadout = inv.loadout
	Store.inventory.cur = inv.cur
	Store.inventory.ammo = inv.ammo
	Store.inventory.c4 = inv.c4
	Store.inventory.reloadUntil = inv.reloadUntil or 0
	Store.emit("inventory")
end)

---------------------------------------------------------------- per-frame
-- runs right after the default camera script each frame: the camera module resets the
-- mouse behaviour and rotation type every frame, so we override them here, then add shake
local gameSettings = UserSettings():GetService("UserGameSettings")
RunService:BindToRenderStep("BW_Shake", Enum.RenderPriority.Camera.Value + 1, function()
	if Store.menuOpen or not alive() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		pcall(function()
			gameSettings.RotationType = Enum.RotationType.CameraRelative
		end)
	end
	local cam = workspace.CurrentCamera
	local sh = Store.shake
	local kick = Controls.recoil
	if sh and sh.t > 0 then
		local m = sh.mag * math.min(1, sh.t * 3) * 0.35
		cam.CFrame *= CFrame.Angles((math.random() - 0.5) * m * 0.1, (math.random() - 0.5) * m * 0.1, 0) + Vector3.new((math.random() - 0.5) * m, (math.random() - 0.5) * m, 0)
	end
	if kick > 0 then
		cam.CFrame *= CFrame.Angles(kick * 0.012, 0, 0)
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local _, hum, hrp = char()
	if Store.menuOpen or not alive() then
		mouseDown = false
	end
	Controls.recoil = math.max(0, Controls.recoil - dt * 6)
	Controls.swingT = math.max(0, Controls.swingT - dt)

	-- camera: shoulder offset + aim-down-sights zoom
	local cam = workspace.CurrentCamera
	local targetFov = if Store.ads and alive() then 50 else 70
	curFov += (targetFov - curFov) * math.min(1, dt * 12)
	cam.FieldOfView = curFov
	local zoom = if Store.ads then 9 else 15
	player.CameraMinZoomDistance = zoom
	player.CameraMaxZoomDistance = zoom
	if hum then
		local off = if Store.ads then Vector3.new(2.6, 0.9, 0) else Vector3.new(2.4, 1.1, 0)
		hum.CameraOffset = hum.CameraOffset:Lerp(off, math.min(1, dt * 10))
		hum.AutoRotate = true
	end

	-- movement speed
	if hum and hrp and alive() then
		local spd = P.WalkSpeed * (player:GetAttribute("SpeedMult") or 1)
		if Store.sprint and not Store.ads then
			spd *= P.SprintMult
		end
		if power("speedster") then
			spd *= 1.3
		end
		if Store.ads then
			spd *= P.AimSlow
		end
		if (player:GetAttribute("WebUntil") or 0) > serverNow() then
			spd *= 0.45
		end
		hum.WalkSpeed = spd

		-- dodge roll: a fast, invulnerable burst
		if dodgeT > 0 then
			dodgeT -= dt
			Controls.dodgeT = math.max(0, dodgeT)
			local k = math.max(0, dodgeT / P.DodgeTime)
			local v = P.DodgeSpeed * (0.35 + 0.65 * k)
			local vel = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(dodgeDir.X * v, vel.Y, dodgeDir.Z * v)
		end

		-- fire
		if mouseDown and not Store.menuOpen then
			fire()
		end

		-- aim pitch for other players' arm poses
		local now = os.clock()
		if now - lastAimSend > 0.1 then
			lastAimSend = now
			local pitch = math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
			AimRE:FireServer(pitch, Store.ads)
			local c = player.Character
			if c then
				c:SetAttribute("LocalPitch", pitch)
			end
		end
	end
end)

player.CharacterAdded:Connect(function()
	dodgeT = 0
	Store.ads = false
	mouseDown = false
end)

return Controls
