-- Weapons, dodge and exo-limb abilities. The client aims and does hit detection
-- against the bug models it renders (so shots land where the crosshair is); the
-- server checks fire rate, ammo, range and that the target exists, then applies
-- damage with the shooter's multipliers. Area attacks are resolved fully here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local State = require(script.Parent.State)

local Combat = {}
local S = Config.S
local FxRE = Net.get("Fx")
local ExoMoveRE = Net.get("ExoMove")

local function PS()
	return State.S.Players
end
local function Bugs()
	return State.S.Bugs
end
local function Hazards()
	return State.S.Hazards
end

local function canAct(P: any): boolean
	return P and not P.dead and P.hrp ~= nil and (State.phase == "play" or State.phase == "salvage")
end

local function fxOthers(P: any, ...)
	for _, other in PS().all() do
		if other ~= P then
			FxRE:FireClient(other.player, ...)
		end
	end
end

local function hitmark(P: any, n: number)
	if n > 0 then
		FxRE:FireClient(P.player, "hitmark", n)
	end
end

function Combat.startReload(P: any)
	local w = Config.Weapons[P.cur]
	local a = P.ammo[P.cur]
	if not a or P.reloadUntil > 0 or a.mag >= w.magSize or a.reserve <= 0 then
		return
	end
	P.reloadUntil = PS().now() + w.reload
	P.reloadSlot = P.cur
	PS().sendInventory(P)
	FxRE:FireAllClients("reload", P.player)
end

---------------------------------------------------------------- area attacks
local function cone(_P: any, origin: Vector3, dir: Vector3, range: number, minDot: number, fn: (any) -> ()): number
	local n = 0
	for _, b in table.clone(State.bugs) do
		local to = (b.pos + Vector3.new(0, b.y + b.radius * 0.4, 0)) - origin
		local d = to.Magnitude
		if d < range + b.radius * 0.5 and d > 0.01 and (to / d):Dot(dir) > minDot then
			fn(b)
			n += 1
		end
	end
	return n
end

local function pokeHives(P: any, origin: Vector3, dir: Vector3, range: number)
	for _, h in State.aliveHives() do
		local to = h.pos - origin
		if Util.flat(to).Magnitude < range + h.radius and Util.flat(to).Unit:Dot(Util.flat(dir).Unit) > 0.5 then
			State.S.Hives.shellPing(P, h)
			return
		end
	end
	local mh = State.mainHive
	if mh and not mh.breached and Util.flat(mh.pos - origin).Magnitude < range + mh.radius then
		State.S.Hives.shellPing(P, mh)
	end
end

function Combat.shockPulse(P: any)
	local p = PS().pos(P)
	if not p then
		return
	end
	local n = 0
	for _, b in table.clone(State.bugs) do
		if Util.dist2D(b.pos, p) < 10 * S then
			Bugs().damage(b, 24 * P.dmgMult, p, P)
			b.stunT = 0.85
			n += 1
		end
	end
	FxRE:FireAllClients("shock", p)
	hitmark(P, n)
end

---------------------------------------------------------------- fire
local function onFire(player: Player, slot: number, data: any)
	local P = PS().get(player)
	if not canAct(P) or type(data) ~= "table" or slot ~= P.cur then
		return
	end
	local w = Config.Weapons[P.cur]
	if not w then
		return
	end
	local t = PS().now()
	local hrpPos = P.hrp.CFrame.Position
	local origin = data.o
	local dir = data.d
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 then
		return
	end
	dir = dir.Unit
	if (origin - hrpPos).Magnitude > 20 then
		origin = hrpPos + Vector3.new(0, 1.5, 0)
	end
	local muzzle = if typeof(data.m) == "Vector3" and (data.m - hrpPos).Magnitude < 12 then data.m else origin
	local mode = data.mode

	-- powerup weapons override the equipped one
	if mode == "flame" and (P.powers.flame or 0) > t then
		if t < P.nextFire - 0.03 then
			return
		end
		P.nextFire = t + 0.07
		local n = cone(P, muzzle, dir, 22 * S, 0.78, function(b)
			Bugs().damage(b, 7 * P.dmgMult, hrpPos, P)
			b.burnT = 2.5
			b.burnOwner = P
		end)
		fxOthers(P, "flame", player, muzzle, dir)
		hitmark(P, n)
		return
	elseif mode == "raid" and (P.powers.raidlauncher or 0) > t then
		if t < P.nextFire - 0.05 then
			return
		end
		P.nextFire = t + 0.34
		Hazards().playerProjectile(P, "raid", muzzle, dir)
		return
	end

	if t < P.nextFire - 0.05 then
		return
	end
	local nonstop = (P.powers.nonstop or 0) > t
	local a = P.ammo[P.cur]
	if a then
		if P.reloadUntil > 0 then
			return
		end
		if not nonstop or w.type ~= "gun" then
			if a.mag <= 0 then
				Combat.startReload(P)
				return
			end
			a.mag -= 1
		end
	end
	P.nextFire = t + w.rate

	if w.type == "gun" then
		local hits = if type(data.h) == "table" then data.h else {}
		local n = 0
		for i = 1, math.min(#hits, w.pellets or 1) do
			local b = State.bugById[hits[i]]
			if b and (b.pos - hrpPos).Magnitude < 160 * S then
				Bugs().damage(b, w.dmg * P.dmgMult, hrpPos, P)
				n += 1
			end
		end
		if data.hive then
			pokeHives(P, origin, dir, 160 * S)
		end
		local ends = if type(data.e) == "table" then data.e else {}
		if #ends > 0 and #ends <= 8 then
			fxOthers(P, "shots", player, muzzle, ends, w.id)
		end
	elseif w.type == "launcher" then
		Hazards().playerProjectile(P, "launcher", muzzle, dir)
		fxOthers(P, "muzzle", player, w.id)
	elseif w.type == "sprayer" then
		local n = cone(P, muzzle, dir, 13 * S, 0.72, function(b)
			Bugs().damage(b, w.dmg * P.dmgMult, hrpPos, P)
			b.burnT = math.max(b.burnT, 1.6)
			b.burnOwner = P
		end)
		if Util.rng:NextNumber() < 0.05 then
			local p = muzzle + Util.flat(dir).Unit * 6 * S
			Hazards().patch(p, 2.2 * S, 4, "acid", true, P)
		end
		fxOthers(P, "spray", player, muzzle, dir)
		hitmark(P, n)
	elseif w.type == "zapper" then
		local first = State.bugById[(type(data.h) == "table" and data.h[1]) or -1]
		if not first then
			first = Bugs().nearest(origin + dir * 12 * S, 9 * S)
		end
		local chained = {}
		local pts = {}
		local target = first
		local from = muzzle
		for k = 1, 3 do
			if not target then
				break
			end
			Bugs().damage(target, w.dmg * P.dmgMult * (if k == 1 then 1 else 0.6), from, P)
			target.stunT = math.max(target.stunT, 0.5)
			chained[target] = true
			local tp = target.pos + Vector3.new(0, target.y + 1.5, 0)
			table.insert(pts, tp)
			from = tp
			target = Bugs().nearest(from, 9 * S, chained)
		end
		FxRE:FireAllClients("arcs", muzzle, pts, true)
		hitmark(P, #pts)
	elseif w.type == "melee" then
		local fdir = Util.flat(dir)
		fdir = if fdir.Magnitude > 0.01 then fdir.Unit else Vector3.new(0, 0, -1)
		local n = 0
		for _, b in table.clone(State.bugs) do
			local to = Util.flat(b.pos - hrpPos)
			local d = to.Magnitude
			if d < w.range + b.radius and (d < 1 or (to / d):Dot(fdir) > 0.4) then
				Bugs().damage(b, w.dmg * P.meleeMult * P.dmgMult, hrpPos, P)
				n += 1
			end
		end
		pokeHives(P, hrpPos, fdir, w.range)
		fxOthers(P, "swing", player)
		hitmark(P, n)
	elseif w.type == "grenade" or w.type == "gluetrap" then
		local c = P.counts[P.cur] or 0
		if c <= 0 then
			PS().toast(P, if w.type == "grenade" then "NO GRENADES" else "NO GLUE TRAPS", Config.Colors.Danger)
			return
		end
		P.counts[P.cur] = c - 1
		Hazards().playerProjectile(P, if w.type == "grenade" then "grenade" else "glue", muzzle, dir)
		fxOthers(P, "swing", player)
	end

	if a and a.mag <= 0 and a.reserve > 0 and not nonstop then
		Combat.startReload(P) -- hands-free reload
	end
	if w.type ~= "gun" or a == nil or a.mag % 5 == 0 or a.mag <= 3 then
		PS().sendInventory(P)
	end
end

---------------------------------------------------------------- exo abilities
local function useExo(player: Player, slot: string)
	local P = PS().get(player)
	if not canAct(P) or type(slot) ~= "string" then
		return
	end
	local id = P.prof.exoEquip[slot]
	if not id then
		PS().toast(P, "NO EXO MODULE ON " .. (Config.ExoSlotLabel[slot] or "?") .. " — VISIT THE EXO BAY", Color3.fromRGB(150, 150, 150))
		return
	end
	local d = Config.Exo[id]
	if not d.active then
		return
	end
	local t = PS().now()
	if t < (P.exoReadyAt[slot] or 0) then
		return
	end
	P.exoReadyAt[slot] = t + d.cd
	player:SetAttribute("ExoReady_" .. slot, P.exoReadyAt[slot])
	local p = P.hrp.CFrame.Position
	local look = Util.flat(P.hrp.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)

	if id == "shield" then
		P.blockUntil = t + 4
		player:SetAttribute("BlockUntil", P.blockUntil)
		PS().toast(P, "SHIELD UP — 4s", Config.Colors.ShieldBlue)
		FxRE:FireAllClients("exo", player, id)
	elseif id == "glue" then
		local n = 0
		for _, b in State.bugs do
			if Util.dist2D(b.pos, p) < 9 * S then
				b.stunT = 3.5
				b.glued = 3.5
				n += 1
			end
		end
		FxRE:FireAllClients("silk", p, 9 * S)
		PS().toast(P, "SILK BURST — " .. n .. " ROOTED", Color3.fromRGB(205, 184, 255))
	elseif id == "mantis" then
		local n = 0
		for _, b in table.clone(State.bugs) do
			local to = Util.flat(b.pos - p)
			local dd = to.Magnitude
			if dd < 6.5 * S + b.range and (dd < 1 or (to / dd):Dot(look) > 0.25) then
				b.plateBroken = 5
				Bugs().damage(b, 130 * 3 * P.meleeMult * P.dmgMult, p, P)
				n += 1
			end
		end
		FxRE:FireAllClients("slash", player, p, look)
		PS().toast(P, "SLASH COMBO" .. (if n > 0 then " — " .. n .. " CUT" else ""), Color3.fromRGB(185, 255, 90))
		hitmark(P, n)
	elseif id == "injector" then
		for k = -2, 2 do
			local d2 = Util.rotY(look, k * 0.26)
			Hazards().patch(p + d2 * (5 + math.abs(k) * 1.5) * S, 2.8 * S, 8, "acid", true, P)
		end
		PS().toast(P, "ACID CONE DEPLOYED", Color3.fromRGB(185, 217, 42))
	elseif id == "wings" then
		ExoMoveRE:FireClient(player, "wings")
		FxRE:FireAllClients("exo", player, id)
		PS().toast(P, "WING LAUNCH", Color3.fromRGB(159, 232, 255))
	elseif id == "hopper" then
		ExoMoveRE:FireClient(player, "leap")
		FxRE:FireAllClients("exo", player, id)
		PS().toast(P, "SPRING LEAP", Color3.fromRGB(185, 255, 90))
	end
end

---------------------------------------------------------------- wiring
function Combat.init()
	Net.get("Fire").OnServerEvent:Connect(onFire)
	Net.get("Reload").OnServerEvent:Connect(function(player)
		local P = PS().get(player)
		if canAct(P) then
			Combat.startReload(P)
		end
	end)
	Net.get("Equip").OnServerEvent:Connect(function(player, idx)
		local P = PS().get(player)
		if not P or P.dead or type(idx) ~= "number" or not table.find(P.prof.loadout, idx) or idx == P.cur then
			return
		end
		P.cur = idx
		P.reloadUntil = 0
		P.nextFire = PS().now() + 0.15
		PS().applyWeaponModel(P)
		PS().sendInventory(P)
	end)
	Net.get("Dodge").OnServerEvent:Connect(function(player)
		local P = PS().get(player)
		if not canAct(P) then
			return
		end
		local t = PS().now()
		if t < P.dodgeReadyAt - 0.1 then
			return
		end
		P.invulnUntil = t + Config.Player.DodgeIFrames
		P.dodgeReadyAt = t + Config.Player.DodgeCooldown * (if P.exoRoach then 0.65 else 1)
		player:SetAttribute("InvulnUntil", P.invulnUntil)
		player:SetAttribute("DodgeReady", P.dodgeReadyAt)
		FxRE:FireAllClients("dodge", player)
	end)
	Net.get("Exo").OnServerEvent:Connect(useExo)
	Net.get("PlantC4").OnServerEvent:Connect(function(player)
		local P = PS().get(player)
		if canAct(P) then
			State.S.Hives.plant(P)
		end
	end)
end

return Combat
