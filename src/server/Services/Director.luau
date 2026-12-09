-- Run flow for the whole server (one squad per server, 1-4 players).
--   loading -> play -> (all hives + boss dead) salvage -> complete -> next zone
--   play/salvage -> (every exterminator down at once) failed -> retry same zone
-- Solo is simply a squad of one. Players who join mid-zone drop in at the safe zone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local World = require(script.Parent.World)

local Director = {}
local ScreenRE = Net.get("Screen")
local SALVAGE_TIME = 45
local CONTINUE_TIME = 25
local RETRY_TIME = 12

local votes: { [any]: boolean } = {}
local continueAt = 0

local function PS()
	return State.S.Players
end

local function setPhase(p: string)
	State.phase = p
	State.set("Phase", p)
end

---------------------------------------------------------------- zone loading
function Director.loadZone(area: number, reason: string)
	setPhase("loading")
	votes = {}
	ScreenRE:FireAllClients({ kind = "loading", title = Config.getZone(area).title })
	State.S.Bugs.clearAll()
	State.S.Hazards.clearAll()
	State.S.Pickups.clearAll()
	State.S.Gear.clearAll()
	State.S.Hives.clear()
	State.freezeT = 0
	State.set("FreezeT", 0)
	State.set("SalvageEnd", 0)

	State.area = area
	local zone = Config.getZone(area)
	State.zone = zone
	task.wait() -- let the loading screen land before the heavy build
	State.set("Map", zone.map or "")
	local layout = World.build(zone)
	State.layout = layout
	State.set("Area", area)
	State.set("ZoneTitle", zone.title)
	State.set("BossName", zone.bossName)
	State.set("Endless", zone.endless)
	State.set("SafePos", layout.safe.pos)
	State.set("SafeR", layout.safe.r)
	State.S.Hives.build(layout, zone)

	for _, P in PS().all() do
		P.run = { bounty = 0, salvage = 0, xp = 0, kills = 0, exo = nil }
		P.extract = false
		P.c4 = zone.nHives + 2
		if reason == "retry" then
			PS().topUp(P)
		end
		PS().recompute(P)
		PS().resetVitals(P, reason ~= "next")
		P.invulnUntil = 0
		P.player:SetAttribute("Kills", 0)
		PS().spawn(P)
	end
	State.zoneStartT = os.clock()
	setPhase("play")
	ScreenRE:FireAllClients({ kind = "hide" })
	PS().bannerAll(zone.title, "PLANT C4 ON " .. zone.nHives .. " HIVE MINES • THEN BREACH THE MAIN HIVE")
end

---------------------------------------------------------------- player hooks
function Director.onPlayerJoined(P: any)
	if State.zone then
		P.c4 = State.zone.nHives + 2
	end
	if State.phase ~= "loading" then
		PS().spawn(P)
		if State.zone then
			task.delay(1, function()
				Net.get("Banner"):FireClient(P.player, State.zone.title, "JOIN YOUR SQUAD • PLANT C4 ON THE HIVE MINES")
			end)
		end
	end
	PS().feedAll(P.player.DisplayName .. " joined the contract")
end

function Director.onPlayerLeft(P: any)
	votes[P] = nil
	PS().feedAll(P.player.DisplayName .. " left the contract")
	Director.checkWipe()
	Director.checkVotes()
end

function Director.onPlayerDied(P: any)
	PS().feedAll(P.player.DisplayName .. " is down!")
	if Director.checkWipe() then
		return
	end
	local respawnAt = PS().now() + Config.Player.RespawnTime
	ScreenRE:FireClient(P.player, { kind = "kia", respawnAt = respawnAt })
	task.delay(Config.Player.RespawnTime, function()
		if P.dead and P.player.Parent and (State.phase == "play" or State.phase == "salvage") then
			PS().resetVitals(P, true)
			PS().recompute(P)
			PS().spawn(P)
			ScreenRE:FireClient(P.player, { kind = "hide" })
		end
	end)
end

-- everybody down at the same time = contract failed
function Director.checkWipe(): boolean
	if State.phase ~= "play" and State.phase ~= "salvage" then
		return false
	end
	local all = PS().all()
	if #all == 0 then
		return false
	end
	for _, P in all do
		if not P.dead then
			return false
		end
	end
	if State.phase == "salvage" then
		Director.complete() -- boss is already dead: extract the squad
	else
		Director.fail()
	end
	return true
end

---------------------------------------------------------------- boss + clear
local function nextExoFor(P: any): string?
	for _, id in Config.ExoDropOrder do
		if not P.prof.exoOwned[id] then
			return id
		end
	end
	return nil
end

function Director.onBossKilled(_b: any)
	-- every exterminator gets the boss's exo-limb (the next one they don't own)
	for _, P in PS().all() do
		local id = nextExoFor(P)
		if id then
			P.prof.exoOwned[id] = true
			P.run.exo = id
			local d = Config.Exo[id]
			-- auto-mount into an empty slot so the reward is felt straight away
			if not P.prof.exoEquip[d.slot] then
				P.prof.exoEquip[d.slot] = id
				PS().recompute(P)
				PS().applyExoVisuals(P)
			end
			PS().toast(P, "EXO-LIMB ACQUIRED — " .. d.name, Config.Colors.Epic)
			PS().feed(P, d.name .. " bolted on. Retune it at the EXO BAY")
			PS().sendProfile(P)
		else
			PS().addSalvage(P, 30)
			PS().toast(P, "DUPLICATE MODULE STRIPPED — +30 SALVAGE", Color3.fromRGB(214, 220, 196))
		end
	end
	if #State.aliveHives() == 0 and State.bossSpawned then
		setPhase("salvage")
		State.salvageT = SALVAGE_TIME
		State.set("SalvageEnd", PS().now() + SALVAGE_TIME)
		PS().toastAll("ZONE SECURE — COLLECT THE SALVAGE", Config.Colors.ChemGreen)
		PS().feedAll("Grab the drops. Extraction when the timer runs out")
		PS().feedAll("Press [ENTER] to vote for early extraction")
		State.S.Hives.updateObjective()
	end
end

function Director.voteExtract(P: any)
	if State.phase ~= "salvage" or P.dead then
		return
	end
	votes[P] = true
	local alive = PS().alive()
	local n = 0
	for _, Q in alive do
		if votes[Q] then
			n += 1
		end
	end
	PS().feedAll(P.player.DisplayName .. " is ready to extract (" .. n .. "/" .. #alive .. ")")
	Director.checkVotes()
end

function Director.voteContinue(P: any)
	if State.phase ~= "complete" and State.phase ~= "failed" then
		return
	end
	votes[P] = true
	Director.checkVotes()
end

function Director.checkVotes()
	local all = PS().all()
	if #all == 0 then
		return
	end
	if State.phase == "salvage" then
		local alive = PS().alive()
		for _, P in alive do
			if not votes[P] then
				return
			end
		end
		if #alive > 0 then
			Director.complete()
		end
	elseif State.phase == "complete" or State.phase == "failed" then
		for _, P in all do
			if not votes[P] then
				return
			end
		end
		continueAt = 0
	end
end

---------------------------------------------------------------- results
function Director.complete()
	setPhase("complete")
	votes = {}
	continueAt = os.clock() + CONTINUE_TIME
	local zone = State.zone
	for _, P in PS().all() do
		PS().addBounty(P, 100 * State.area)
		PS().addXp(P, 1000 * State.area)
		P.prof.bestZone = math.max(P.prof.bestZone, State.area)
		ScreenRE:FireClient(P.player, {
			kind = "complete",
			title = zone.title,
			bossName = zone.bossName,
			bounty = P.run.bounty,
			salvage = P.run.salvage,
			xp = P.run.xp,
			kills = P.run.kills,
			exo = P.run.exo,
			wasFinal = State.area == Config.MAX_AREA,
			nextTitle = Config.getZone(State.area + 1).title,
			autoIn = CONTINUE_TIME,
		})
		PS().save(P)
	end
end

function Director.fail()
	setPhase("failed")
	votes = {}
	continueAt = os.clock() + RETRY_TIME
	for _, P in PS().all() do
		ScreenRE:FireClient(P.player, {
			kind = "failed",
			title = State.zone.title,
			kills = P.run.kills,
			bounty = P.run.bounty,
			autoIn = RETRY_TIME,
		})
		PS().save(P)
	end
end

---------------------------------------------------------------- per-frame
function Director.tick(dt: number)
	if State.phase == "salvage" then
		State.salvageT -= dt
		if State.salvageT <= 0 then
			Director.complete()
		end
	elseif State.phase == "complete" then
		if os.clock() >= continueAt then
			task.spawn(Director.loadZone, State.area + 1, "next")
		end
	elseif State.phase == "failed" then
		if os.clock() >= continueAt then
			task.spawn(Director.loadZone, State.area, "retry")
		end
	end
end

function Director.init()
	task.spawn(Director.loadZone, 1, "new")
end

return Director
