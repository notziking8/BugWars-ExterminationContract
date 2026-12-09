-- Safe-zone services: Trader (bounty -> upgrades), Crafting bench (salvage -> hardware),
-- Exo Bay (equip boss limbs), Weapon Rack (pick 6 of 9). All requests come through the
-- "Action" remote and are only honoured inside the safe zone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)

local Economy = {}

local function PS()
	return State.S.Players
end

local function inside(P: any): boolean
	local p = PS().pos(P)
	return p ~= nil and State.inSafeZone(p) and not P.dead
end

local function findUpgrade(id: string): any
	for _, u in Config.Upgrades do
		if u.id == id then
			return u
		end
	end
	return nil
end
local function findRecipe(id: string): any
	for _, r in Config.Recipes do
		if r.id == id then
			return r
		end
	end
	return nil
end

function Economy.upgradeCost(P: any, u: any): number
	if u.flat then
		return u.base
	end
	return Config.upgradeCost(u.base, P.prof.upgrades[u.id] or 0)
end

local function buy(P: any, id: string)
	local u = findUpgrade(id)
	if not u then
		return
	end
	local cost = Economy.upgradeCost(P, u)
	if P.prof.bounty < cost then
		PS().toast(P, "NOT ENOUGH BOUNTY", Config.Colors.Danger)
		return
	end
	P.prof.bounty -= cost
	if id == "dmg" or id == "spd" or id == "dura" then
		P.prof.upgrades[id] = (P.prof.upgrades[id] or 0) + 1
		PS().recompute(P)
		if id == "dura" then
			PS().heal(P, 25)
		end
	elseif id == "ammo" then
		PS().addReserve(P, "rifle", 90)
		PS().addReserve(P, "shotgun", 18)
		PS().addReserve(P, "sprayer", 120)
		PS().addReserve(P, "zapper", 20)
	elseif id == "nade" then
		local g = Config.WeaponIndex.grenade
		P.counts[g] = (P.counts[g] or 0) + 1
	end
	PS().toast(P, "PURCHASED — " .. u.name, Config.Colors.HazYellow)
	PS().syncAttrs(P)
	PS().sendInventory(P)
	PS().sendProfile(P)
end

local function craft(P: any, id: string)
	local r = findRecipe(id)
	if not r then
		return
	end
	if P.prof.salvage < r.cost then
		PS().toast(P, "NOT ENOUGH SALVAGE", Config.Colors.Danger)
		return
	end
	P.prof.salvage -= r.cost
	local Wi = Config.WeaponIndex
	if id == "c4" then
		P.c4 += 1
	elseif id == "med" then
		PS().heal(P, P.maxHp)
	elseif id == "cell" then
		PS().addShield(P, 60)
	elseif id == "ammo" then
		PS().addReserve(P, "rifle", 120)
		PS().addReserve(P, "shotgun", 24)
		PS().addReserve(P, "sprayer", 150)
		PS().addReserve(P, "zapper", 28)
	elseif id == "nade" then
		P.counts[Wi.grenade] = (P.counts[Wi.grenade] or 0) + 2
	elseif id == "plate" then
		P.prof.plates = (P.prof.plates or 0) + 1
		PS().recompute(P)
		PS().heal(P, 20)
	end
	PS().toast(P, "CRAFTED — " .. r.name, Config.Colors.Salvage)
	PS().feed(P, "Crafted " .. r.name)
	PS().syncAttrs(P)
	PS().sendInventory(P)
	PS().sendProfile(P)
end

local function exoEquip(P: any, slot: string, id: string?)
	if not table.find(Config.ExoSlots, slot) then
		return
	end
	if id == nil or id == "" then
		P.prof.exoEquip[slot] = nil
	else
		local d = Config.Exo[id]
		if not d or d.slot ~= slot or not P.prof.exoOwned[id] then
			return
		end
		P.prof.exoEquip[slot] = id
		PS().toast(P, d.name .. " MOUNTED", Config.Colors.ChemGreen)
	end
	PS().recompute(P)
	PS().applyExoVisuals(P)
	PS().sendProfile(P)
end

local function setLoadout(P: any, list: any)
	if type(list) ~= "table" or #list < 1 or #list > Config.LoadoutMax then
		return
	end
	local seen, clean = {}, {}
	for _, i in list do
		if type(i) == "number" and Config.Weapons[i] and not seen[i] then
			seen[i] = true
			table.insert(clean, i)
		end
	end
	if #clean == 0 then
		return
	end
	P.prof.loadout = clean
	if not table.find(clean, P.cur) then
		P.cur = clean[1]
		P.reloadUntil = 0
		PS().applyWeaponModel(P)
	end
	PS().toast(P, "LOADOUT SAVED", Config.Colors.HazYellow)
	PS().sendInventory(P)
	PS().sendProfile(P)
end

function Economy.init()
	Net.get("Action").OnServerEvent:Connect(function(player, action, a1, a2)
		local P = PS().get(player)
		if not P or type(action) ~= "string" then
			return
		end
		-- flow actions work anywhere
		if action == "extract" then
			State.S.Director.voteExtract(P)
			return
		elseif action == "continue" then
			State.S.Director.voteContinue(P)
			return
		elseif action == "profile" then
			PS().sendProfile(P)
			PS().sendInventory(P)
			return
		end
		-- the rest are safe-zone services
		if not inside(P) then
			PS().toast(P, "GET BACK TO THE SAFE ZONE FIRST", Config.Colors.Danger)
			return
		end
		if action == "buy" and type(a1) == "string" then
			buy(P, a1)
		elseif action == "craft" and type(a1) == "string" then
			craft(P, a1)
		elseif action == "exoEquip" and type(a1) == "string" then
			exoEquip(P, a1, if type(a2) == "string" then a2 else nil)
		elseif action == "loadout" then
			setLoadout(P, a1)
		end
	end)
end

return Economy
