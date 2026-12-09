-- Per-player runtime state: health/shield, ammo, consumables, upgrades, exo frame,
-- powerups, and the persistent profile. Health is custom (shield soaks first),
-- mirrored into Humanoid.Health so the default death flow still works.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local Data = require(script.Parent.Data)

local PS = {}
local byPlayer: { [Player]: any } = {}
local function now(): number
	return workspace:GetServerTimeNow()
end
PS.now = now

---------------------------------------------------------------- messaging
local ToastRE = Net.get("Toast")
local FeedRE = Net.get("Feed")
local BannerRE = Net.get("Banner")
local InventoryRE = Net.get("Inventory")
local ProfileRE = Net.get("Profile")

function PS.toast(P: any, msg: string, color: Color3?)
	ToastRE:FireClient(P.player, msg, color)
end
function PS.toastAll(msg: string, color: Color3?)
	ToastRE:FireAllClients(msg, color)
end
function PS.feedAll(msg: string)
	FeedRE:FireAllClients(msg)
end
function PS.feed(P: any, msg: string)
	FeedRE:FireClient(P.player, msg)
end
function PS.bannerAll(title: string, sub: string?)
	BannerRE:FireAllClients(title, sub)
end

---------------------------------------------------------------- state access
function PS.get(player: Player): any
	return byPlayer[player]
end

function PS.all(): { any }
	local out = {}
	for _, P in byPlayer do
		table.insert(out, P)
	end
	return out
end

function PS.pos(P: any): Vector3?
	local hrp = P.hrp
	if hrp and hrp.Parent then
		return hrp.CFrame.Position
	end
	return nil
end

-- alive players with a body in the world
function PS.alive(): { any }
	local out = {}
	for _, P in byPlayer do
		if not P.dead and P.hrp and P.hrp.Parent then
			table.insert(out, P)
		end
	end
	return out
end

---------------------------------------------------------------- derived stats
function PS.recompute(P: any)
	local prof = P.prof
	local up = prof.upgrades
	P.dmgMult = 1 + (up.dmg or 0) * 0.15
	P.speedMult = 1 + (up.spd or 0) * 0.10
	P.resist = 0
	P.meleeMult = 1
	P.exoFilter, P.exoScan, P.exoRoach = false, false, false
	local maxHp = Config.Player.BaseHp + (up.dura or 0) * 25 + (prof.plates or 0) * 20
	local maxShield = Config.Player.BaseShield
	local eq = prof.exoEquip
	if eq.head == "scanner" then
		P.dmgMult += 0.15
		P.exoScan = true
	elseif eq.head == "filter" then
		P.exoFilter = true
		maxHp += 25
	end
	if eq.back == "carapace" then
		maxShield += 60
		P.resist += 0.12
	end
	if eq.legs == "roach" then
		P.speedMult += 0.25
		P.exoRoach = true
	end
	P.maxHp = maxHp
	P.maxShield = maxShield
	P.hp = math.min(P.hp, maxHp)
	P.shield = math.min(P.shield, maxShield)
	PS.syncAttrs(P)
end

function PS.syncAttrs(P: any)
	local pl: Player = P.player
	pl:SetAttribute("Hp", math.ceil(P.hp))
	pl:SetAttribute("MaxHp", P.maxHp)
	pl:SetAttribute("Shield", math.ceil(P.shield))
	pl:SetAttribute("MaxShield", P.maxShield)
	pl:SetAttribute("SpeedMult", P.speedMult)
	pl:SetAttribute("DmgMult", P.dmgMult)
	pl:SetAttribute("Bounty", P.prof.bounty)
	pl:SetAttribute("Salvage", P.prof.salvage)
	pl:SetAttribute("Level", P.prof.level)
	pl:SetAttribute("Xp", P.prof.xp)
	pl:SetAttribute("XpNext", Config.xpForLevel(P.prof.level))
	pl:SetAttribute("Kills", P.run.kills)
	pl:SetAttribute("Dead", P.dead)
	pl:SetAttribute("ExoScan", P.exoScan)
	pl:SetAttribute("ExoRoach", P.exoRoach)
	for _, slot in Config.ExoSlots do
		pl:SetAttribute("Exo_" .. slot, P.prof.exoEquip[slot] or "")
	end
	local hum = P.hum
	if hum and hum.Parent and hum.Health > 0 then
		hum.MaxHealth = P.maxHp
		hum.Health = math.max(0.01, P.hp)
	end
end

function PS.sendInventory(P: any)
	local ammo = {}
	for i in Config.Weapons do
		local a = P.ammo[i]
		if a then
			ammo[i] = { a.mag, if a.reserve == math.huge then -1 else a.reserve }
		else
			ammo[i] = { P.counts[i] or 0, 0 }
		end
	end
	InventoryRE:FireClient(P.player, {
		loadout = P.prof.loadout,
		cur = P.cur,
		ammo = ammo,
		c4 = P.c4,
		reloadUntil = P.reloadUntil,
	})
	P.player:SetAttribute("C4", P.c4)
end

function PS.sendProfile(P: any)
	ProfileRE:FireClient(P.player, {
		exoOwned = P.prof.exoOwned,
		exoEquip = P.prof.exoEquip,
		upgrades = P.prof.upgrades,
		plates = P.prof.plates,
		bestZone = P.prof.bestZone,
		loadout = P.prof.loadout,
	})
end

---------------------------------------------------------------- consumables
function PS.resetAmmo(P: any)
	P.ammo = {}
	P.counts = {}
	for i, w in Config.Weapons do
		if Config.isMagWeapon(w) then
			P.ammo[i] = { mag = w.magSize, reserve = w.reserve }
		elseif w.count then
			P.counts[i] = w.count
		end
	end
end

-- top-up like the prototype's retryZone()
function PS.topUp(P: any)
	local function atLeast(id: string, n: number)
		local a = P.ammo[Config.WeaponIndex[id]]
		if a and a.reserve ~= math.huge then
			a.reserve = math.max(a.reserve, n)
		end
	end
	atLeast("rifle", 90)
	atLeast("shotgun", 12)
	atLeast("launcher", 6)
	atLeast("sprayer", 150)
	atLeast("zapper", 28)
	local g, gl = Config.WeaponIndex.grenade, Config.WeaponIndex.glue
	P.counts[g] = math.max(P.counts[g] or 0, 2)
	P.counts[gl] = math.max(P.counts[gl] or 0, 1)
end

function PS.addReserve(P: any, id: string, n: number)
	local a = P.ammo[Config.WeaponIndex[id]]
	if a and a.reserve ~= math.huge then
		a.reserve += n
	end
end

---------------------------------------------------------------- economy / progression
function PS.addBounty(P: any, n: number)
	P.prof.bounty += n
	P.run.bounty += n
	P.player:SetAttribute("Bounty", P.prof.bounty)
end
function PS.addSalvage(P: any, n: number)
	P.prof.salvage += n
	P.run.salvage += n
	P.player:SetAttribute("Salvage", P.prof.salvage)
end
function PS.addXp(P: any, n: number)
	local prof = P.prof
	prof.xp += n
	P.run.xp += n
	local leveled = false
	while prof.xp >= Config.xpForLevel(prof.level) do
		prof.xp -= Config.xpForLevel(prof.level)
		prof.level += 1
		leveled = true
	end
	if leveled then
		PS.toast(P, "LEVEL UP — LV. " .. prof.level, Config.Colors.Xp)
	end
	P.player:SetAttribute("Xp", prof.xp)
	P.player:SetAttribute("Level", prof.level)
	P.player:SetAttribute("XpNext", Config.xpForLevel(prof.level))
end

---------------------------------------------------------------- damage
function PS.hurt(P: any, dmg: number, opts: any?)
	if P.dead or dmg <= 0 then
		return
	end
	local t = now()
	if t < P.invulnUntil then
		return
	end
	local p = PS.pos(P)
	if not p or State.inSafeZone(p) then
		return -- nothing reaches you inside the wire
	end
	if State.phase ~= "play" and State.phase ~= "salvage" then
		return
	end
	if P.genShield then
		dmg *= 0.45
	end
	if t < P.blockUntil then
		dmg *= 0.15
		if opts and opts.bug then
			opts.bug.stunT = math.max(opts.bug.stunT or 0, 0.6) -- staggered by the shield
		end
	end
	dmg *= (1 - P.resist)
	if P.shield > 0 then
		local s = math.min(P.shield, dmg)
		P.shield -= s
		dmg -= s
	end
	P.hp -= dmg
	P.lastHurt = t
	P.player:SetAttribute("HurtAt", t)
	if P.hp <= 0 then
		P.hp = 0
		PS.kill(P)
	end
	PS.syncAttrs(P)
end

function PS.heal(P: any, n: number)
	P.hp = math.min(P.maxHp, P.hp + n)
	PS.syncAttrs(P)
end
function PS.addShield(P: any, n: number)
	P.shield = math.min(P.maxShield, P.shield + n)
	PS.syncAttrs(P)
end

function PS.kill(P: any)
	if P.dead then
		return
	end
	P.dead = true
	P.deathAt = now()
	P.player:SetAttribute("Dead", true)
	local hum = P.hum
	if hum and hum.Parent then
		hum.Health = 0
	end
	State.S.Director.onPlayerDied(P)
end

---------------------------------------------------------------- weapon + exo visuals on the body
local function clearNamed(char: Model, name: string)
	for _, c in char:GetChildren() do
		if c.Name == name then
			c:Destroy()
		end
	end
end

function PS.applyWeaponModel(P: any)
	local char = P.char
	if not char or not char.Parent then
		return
	end
	clearNamed(char, "HeldWeapon")
	local hand = char:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return
	end
	local w = Config.Weapons[P.cur]
	local m = Models.weapon(w.id)
	m.Name = "HeldWeapon"
	local grip = m.PrimaryPart :: BasePart
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = grip
	weld.C0 = CFrame.new(0, -hand.Size.Y * 0.45, -0.05) * CFrame.Angles(-math.pi / 2, 0, 0)
	weld.Parent = grip
	m.Parent = char
	char:SetAttribute("WeaponId", w.id)
end

function PS.applyExoVisuals(P: any)
	local char = P.char
	if not char or not char.Parent then
		return
	end
	clearNamed(char, "Exo")
	local any = false
	for _, slot in Config.ExoSlots do
		local id = P.prof.exoEquip[slot]
		if id then
			any = true
			for _, spec in Models.exoParts(id) do
				local part = Models.attach(char, spec[1], spec[2], spec[3], spec[4], spec[5], spec[6])
				if part then
					part.Name = "Exo"
				end
			end
		end
	end
	if any then
		for _, spec in Models.exoStruts do
			local part = Models.attach(char, spec[1], spec[2], spec[3], spec[4], spec[5])
			if part then
				part.Name = "Exo"
			end
		end
	end
end

---------------------------------------------------------------- spawning
function PS.spawn(P: any)
	local player: Player = P.player
	P.dead = false
	player:SetAttribute("Dead", false)
	player:LoadCharacter()
end

local function onCharacter(P: any, char: Model)
	P.char = char
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	local hrp = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not hum or not hrp then
		return
	end
	P.hum = hum
	P.hrp = hrp
	-- no passive regen: health only comes back from stims, medkits and the bench
	local regen = char:WaitForChild("Health", 2)
	if regen then
		regen:Destroy()
	end
	hum.MaxHealth = P.maxHp
	hum.Health = math.max(1, P.hp)
	hum.BreakJointsOnDeath = false
	Models.dressHazmat(char)
	PS.applyWeaponModel(P)
	PS.applyExoVisuals(P)
	PS.syncAttrs(P)
	PS.sendInventory(P)
	hum.Died:Connect(function()
		if not P.dead then
			-- fell out of the world / reset: treat it as a normal death
			P.hp = 0
			PS.kill(P)
		end
	end)
end

function PS.save(P: any)
	Data.save(P.player, P.prof)
end

function PS.resetVitals(P: any, full: boolean)
	if full then
		P.hp = P.maxHp
	else
		P.hp = math.min(P.maxHp, math.max(P.hp, 1) + 50)
	end
	P.shield = P.maxShield
	P.poisonUntil, P.webUntil, P.blockUntil = 0, 0, 0
	P.powers = {}
	P.reloadUntil = 0
	for _, id in { "nonstop", "speedster", "flame", "shocker", "raidlauncher" } do
		P.player:SetAttribute("Power_" .. id, 0)
	end
end

local function onJoin(player: Player)
	local prof = Data.load(player)
	if not player.Parent then
		return
	end
	local P = {
		player = player,
		prof = prof,
		hp = 0,
		maxHp = 100,
		shield = 0,
		maxShield = 100,
		c4 = 0,
		ammo = {},
		counts = {},
		cur = prof.loadout[1] or 2,
		nextFire = 0,
		reloadUntil = 0,
		reloadSlot = 0,
		invulnUntil = 0,
		dodgeReadyAt = 0,
		blockUntil = 0,
		exoReadyAt = {},
		powers = {},
		shockPulseAt = 0,
		webUntil = 0,
		poisonUntil = 0,
		genShield = false,
		dead = true,
		run = { bounty = 0, salvage = 0, xp = 0, kills = 0, startBounty = prof.bounty },
		aimPitch = 0,
		lastHurt = 0,
		lastSave = os.clock(),
	}
	byPlayer[player] = P
	PS.resetAmmo(P)
	PS.recompute(P)
	P.hp, P.shield = P.maxHp, P.maxShield
	P.c4 = State.zone and (State.zone.nHives + 2) or 5
	PS.syncAttrs(P)
	player.CharacterAdded:Connect(function(char)
		onCharacter(P, char)
	end)
	PS.sendProfile(P)
	State.S.Director.onPlayerJoined(P)
end

function PS.init()
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do
		task.spawn(onJoin, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local P = byPlayer[player]
		if P then
			PS.save(P)
			byPlayer[player] = nil
			State.S.Director.onPlayerLeft(P)
		end
	end)
	game:BindToClose(function()
		for _, P in byPlayer do
			PS.save(P)
		end
		task.wait(2)
	end)
	-- aim pitch for arm poses on other clients
	Net.get("Aim").OnServerEvent:Connect(function(player, pitch, ads)
		local P = byPlayer[player]
		if P and P.char and type(pitch) == "number" then
			P.char:SetAttribute("AimPitch", math.clamp(pitch, -1.4, 1.4))
			P.char:SetAttribute("Ads", ads == true)
		end
	end)
end

---------------------------------------------------------------- per-frame
function PS.tick(dt: number)
	local t = now()
	for _, P in byPlayer do
		if not P.dead then
			-- poison (boss venom) ticks through the shield like the prototype
			if t < P.poisonUntil then
				PS.hurt(P, 5 * dt)
			end
			-- reload completes
			if P.reloadUntil > 0 and t >= P.reloadUntil then
				P.reloadUntil = 0
				local a = P.ammo[P.reloadSlot]
				if a and P.reloadSlot == P.cur then
					local need = Config.Weapons[P.reloadSlot].magSize - a.mag
					local take = math.min(need, a.reserve)
					a.mag += take
					if a.reserve ~= math.huge then
						a.reserve -= take
					end
				end
				PS.sendInventory(P)
			end
			-- shocker powerup pulses
			if (P.powers.shocker or 0) > t and t >= P.shockPulseAt then
				P.shockPulseAt = t + 1.0
				State.S.Combat.shockPulse(P)
			end
		end
		-- autosave every couple of minutes
		if os.clock() - P.lastSave > 120 then
			P.lastSave = os.clock()
			PS.save(P)
		end
	end
	-- shield generators are recomputed every frame by the Gear service
	for _, P in byPlayer do
		P.genShield = false
	end
end

return PS
