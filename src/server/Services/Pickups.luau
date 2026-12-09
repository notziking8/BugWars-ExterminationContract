-- Loot on the ground: bounty coins, salvage, stims, medkits, shield cells, ammo,
-- grenades, battlefield powerups and field-hardware crates. Same drop table as the
-- prototype's rollDrops(). Whoever walks over a pickup gets it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Ground = require(Shared.Ground)
local State = require(script.Parent.State)

local Pickups = {}
local S = Config.S
local rng = Util.rng
local FxRE = Net.get("Fx")

local list = {}
local folder: Folder

local function PS()
	return State.S.Players
end

local function container(): Folder
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "Pickups"
		folder.Parent = workspace
	end
	return folder
end

function Pickups.clearAll()
	for _, p in list do
		p.model:Destroy()
	end
	table.clear(list)
end

function Pickups.drop(kind: string, pos: Vector3, meta: any?)
	local y = pos.Y
	pos = Ground.clamp(pos, 6)
	pos = Vector3.new(pos.X, Ground.floor(pos.X, pos.Z, y + 1), pos.Z) -- on the floor it fell to
	local color = nil
	if kind == "gear" then
		color = Config.Gear[meta.gearId].color
	elseif kind == "power" then
		color = Config.Powerups[meta.powerId].color
	end
	local m = Models.pickup(kind, pos, color)
	m:SetAttribute("Kind", kind)
	m:AddTag("Pickup")
	m.Parent = container()
	local entry = {
		kind = kind,
		pos = pos,
		model = m,
		ttl = if kind == "coin" then 25 elseif kind == "power" then 32 else 40,
	}
	if meta then
		for k, v in meta do
			entry[k] = v
		end
	end
	table.insert(list, entry)
end

local function dropGear(pos: Vector3)
	Pickups.drop("gear", pos, { gearId = Util.pickWeighted(Config.Gear) })
end

local function around(pos: Vector3, spread: number): Vector3
	return pos + Vector3.new((rng:NextNumber() - 0.5) * spread * S, 0, (rng:NextNumber() - 0.5) * spread * S)
end

function Pickups.rollDrops(b: any)
	Pickups.drop("coin", around(b.pos, 1))
	if b.isBoss then
		for _ = 1, 14 do
			Pickups.drop("coin", around(b.pos, 6))
		end
		for _ = 1, 8 do
			Pickups.drop("scrap", around(b.pos, 7))
		end
		dropGear(b.pos + Vector3.new(2 * S, 0, 2 * S)) -- bosses always leave hardware
		return
	end
	local p = around(b.pos, 2)
	if rng:NextNumber() < 0.38 then
		Pickups.drop("scrap", p + Vector3.new(-0.7 * S, 0, 0.7 * S))
	end
	local r = rng:NextNumber()
	if r < 0.13 then
		Pickups.drop("stim", p)
	elseif r < 0.18 then
		Pickups.drop("medkit", p)
	elseif r < 0.30 then
		Pickups.drop("battery", p)
	elseif r < 0.34 then
		Pickups.drop("bigbatt", p)
	elseif r < 0.48 then
		Pickups.drop("ammo", p)
	elseif r < 0.55 then
		Pickups.drop("nade", p)
	end
	if rng:NextNumber() < 0.10 then
		dropGear(p + Vector3.new(0.6 * S, 0, 0.6 * S))
	end
	-- battlefield powerups (the prototype rolled these on kills too)
	if rng:NextNumber() < 0.045 then
		Pickups.drop("power", around(b.pos, 3), { powerId = Util.pickWeighted(Config.Powerups) })
	end
end

---------------------------------------------------------------- powerups
function Pickups.activatePower(P: any, id: string)
	local d = Config.Powerups[id]
	local t = PS().now()
	if id == "frozone" then
		-- freezes the whole swarm for everyone
		local was = State.freezeT > 0
		State.freezeT += d.dur
		State.set("FreezeT", State.freezeT)
		PS().toastAll((if was then "FRO-ZONE EXTENDED" else "FRO-ZONE — SWARM FROZEN"), d.color)
		FxRE:FireAllClients("freeze", d.dur)
		return
	end
	local cur = P.powers[id] or 0
	local was = cur > t
	P.powers[id] = math.max(cur, t) + d.dur
	if id == "shocker" and not was then
		P.shockPulseAt = t + 0.2
	end
	P.player:SetAttribute("Power_" .. id, P.powers[id])
	PS().toast(P, (if d.rare then "★ RARE! " else "") .. d.label .. (if was then " EXTENDED" else " ACTIVE"), d.color)
	PS().feed(P, d.label .. (if was then " extended +" .. d.dur .. "s" else " activated (" .. d.dur .. "s)"))
end

---------------------------------------------------------------- collection
local function collect(P: any, pu: any)
	local k = pu.kind
	local Wi = Config.WeaponIndex
	if k == "coin" then
		PS().addBounty(P, State.area)
	elseif k == "scrap" then
		local n = rng:NextInteger(2, 4)
		PS().addSalvage(P, n)
		PS().toast(P, "+" .. n .. " SALVAGE", Color3.fromRGB(214, 220, 196))
	elseif k == "stim" then
		PS().heal(P, P.maxHp * 0.5)
		PS().toast(P, "STIM +50% HP", Config.Colors.HpGreen)
	elseif k == "medkit" then
		PS().heal(P, P.maxHp)
		PS().toast(P, "MEDKIT — FULL HP", Config.Colors.HpGreen)
	elseif k == "battery" then
		PS().addShield(P, 50)
		PS().toast(P, "SHIELD CELL +50", Config.Colors.ShieldBlue)
	elseif k == "bigbatt" then
		PS().addShield(P, P.maxShield)
		PS().toast(P, "MEGA CELL — FULL SHIELD", Config.Colors.ShieldBlue)
	elseif k == "ammo" then
		PS().addReserve(P, "rifle", 60)
		PS().addReserve(P, "shotgun", 12)
		PS().addReserve(P, "sprayer", 90)
		PS().addReserve(P, "zapper", 14)
		PS().toast(P, "AMMO RESTOCKED", Color3.fromRGB(204, 204, 204))
		PS().sendInventory(P)
	elseif k == "nade" then
		P.counts[Wi.grenade] = (P.counts[Wi.grenade] or 0) + 1
		PS().toast(P, "+1 CHEM GRENADE")
		PS().sendInventory(P)
	elseif k == "gear" then
		local p = PS().pos(P) or pu.pos
		State.S.Gear.deploy(P, pu.gearId, Vector3.new(p.X, Ground.floor(p.X, p.Z, p.Y), p.Z))
	elseif k == "power" then
		Pickups.activatePower(P, pu.powerId)
	end
	FxRE:FireClient(P.player, "pickup", k)
end

function Pickups.tick(dt: number)
	if #list == 0 then
		return
	end
	local alive = PS().alive()
	local positions = {}
	for i, P in alive do
		positions[i] = PS().pos(P)
	end
	for i = #list, 1, -1 do
		local pu = list[i]
		pu.ttl -= dt
		local taken = false
		local reach = if pu.kind == "coin" then 7 else 5.5
		for j, P in alive do
			local p = positions[j]
			if p and Util.dist2D(p, pu.pos) < reach and p.Y < pu.pos.Y + 12 and p.Y > pu.pos.Y - 2 then
				collect(P, pu)
				taken = true
				break
			end
		end
		if taken or pu.ttl <= 0 then
			pu.model:Destroy()
			table.remove(list, i)
		end
	end
end

return Pickups
