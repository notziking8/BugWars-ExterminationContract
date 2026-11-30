-- Persistent player profiles (DataStore). Works in Studio without API access:
-- loading falls back to a fresh profile and saving is skipped with a warning.
-- Turn on "Enable Studio Access to API Services" in Game Settings > Security to test saving.
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Data = {}

local STORE_NAME = "BugWars_Profiles_v1"
local store: DataStore? = nil
local ok = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not ok then
	store = nil
end

export type Profile = {
	bounty: number,
	salvage: number,
	xp: number,
	level: number,
	kills: number,
	bestZone: number,
	plates: number,
	upgrades: { [string]: number },
	exoOwned: { [string]: boolean },
	exoEquip: { [string]: string },
	loadout: { number },
}

function Data.default(): Profile
	return {
		bounty = 0,
		salvage = 0,
		xp = 0,
		level = 1,
		kills = 0,
		bestZone = 0,
		plates = 0,
		upgrades = { dmg = 0, spd = 0, dura = 0 },
		exoOwned = {},
		exoEquip = {},
		loadout = { 1, 2, 3, 4, 7, 8 },
	}
end

local function merge(base: any, saved: any): any
	if type(saved) ~= "table" then
		return base
	end
	for k, v in base do
		if saved[k] ~= nil and type(saved[k]) == type(v) then
			if type(v) == "table" and next(v) ~= nil and #v == 0 then
				base[k] = merge(v, saved[k])
			else
				base[k] = saved[k]
			end
		end
	end
	return base
end

function Data.load(player: Player): Profile
	local prof = Data.default()
	if not store then
		return prof
	end
	local key = "u_" .. player.UserId
	for attempt = 1, 3 do
		local success, result = pcall(function()
			return (store :: DataStore):GetAsync(key)
		end)
		if success then
			return merge(prof, result)
		end
		if RunService:IsStudio() then
			warn("[BugWars] DataStore unavailable in Studio (enable API access to test saving):", result)
			break
		end
		task.wait(attempt)
	end
	return prof
end

function Data.save(player: Player, prof: Profile)
	if not store or player.UserId <= 0 then
		return
	end
	local key = "u_" .. player.UserId
	task.spawn(function()
		local success, err = pcall(function()
			(store :: DataStore):SetAsync(key, prof)
		end)
		if not success then
			warn("[BugWars] save failed for", player.Name, err)
		end
	end)
end

return Data
