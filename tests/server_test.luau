--!nocheck
-- Runs the real server code headless with bot exterminators that play the game:
-- walk to hive mines, plant C4, defend it, breach the main hive, fight the boss,
-- use the stations, switch weapons and fire every weapon type.
-- Usage:  rojo build -o build/BugWars.rbxlx && lune run tests/server_test [seconds] [players]
local process = require("@lune/process")
local H = require("./harness")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local SECONDS = tonumber(process.args[1]) or 400
local NPLAYERS = tonumber(process.args[2]) or 2

local IMPORTED = process.args[3] == "imported"

local game = H.boot("build/BugWars.rbxlx", true)
local SSS = game:GetService("ServerScriptService")
local server = SSS:FindFirstChild("Server")
if IMPORTED then
	-- stand-ins for the Blender sections as Studio's importer leaves them
	local dst = game:GetService("ServerStorage").Maps.B14
	for _, name in { "B14_01_Terrain", "B14_03_Buildings", "B14_09_Hive_Assets", "B14_13_Collision_Meshes" } do
		local m = roblox.Instance.new("Model")
		m.Name = name
		local mp = roblox.Instance.new("MeshPart")
		mp.Name = "Mesh"
		mp.Parent = m
		m.Parent = dst
	end
end
H.runScript(server:FindFirstChild("Main"))

local function svc(name)
	return H.require(server.Services:FindFirstChild(name))
end

-- let the zone build
for _ = 1, 30 do
	H.step(1 / 30)
end
local State = svc("State")
do
	local map = game.Workspace:FindFirstChild("Map")
	local imported = map and map:FindFirstChild("Imported")
	local n = if imported then #imported:GetChildren() else -1
	print(string.format("map: %s, imported sections in use: %d, gray-box props: %s", tostring(game.ReplicatedStorage.GameState:GetAttribute("Map")), n, tostring(map and map:FindFirstChild("Props") ~= nil)))
	if IMPORTED then
		assert(n == 2, "expected the 2 visual sections to be imported (terrain/collision skipped)")
		assert(not map:FindFirstChild("Props"), "gray-box props should be skipped when meshes are imported")
	end
end
local PS = svc("PlayerService")
local Config = H.require(game.ReplicatedStorage.Shared.Config)
local Util = H.require(game.ReplicatedStorage.Shared.Util)
local remotes = game.ReplicatedStorage:FindFirstChild("Remotes")
local function remote(name)
	return H.sig(remotes:FindFirstChild(name), "OnServerEvent")
end
local S = Config.S

local Players = game:GetService("Players")
local bots = {}
for i = 1, NPLAYERS do
	local pl = H.addPlayer(Players, "Bot" .. i, 100 + i)
	table.insert(bots, { pl = pl, nextShot = 0, mode = "shop", t = 0 })
end
for _ = 1, 30 do
	H.step(1 / 30)
end

-- trace deaths so balance problems / bugs are visible
local origHurt, origKill = PS.hurt, PS.kill
PS.hurt = function(P, dmg, opts)
	if dmg > 40 then
		print(string.format("  big hit on %s: %.0f (hp %.0f sh %.0f)%s", P.player.Name, dmg, P.hp, P.shield, if opts and opts.bug then " by " .. opts.bug.type .. (if opts.bug.isBoss then "(boss)" else "") else ""))
	end
	return origHurt(P, dmg, opts)
end
PS.kill = function(P)
	print("  KILLED " .. P.player.Name .. " at t=" .. string.format("%.1f", H.simT) .. "\n" .. debug.traceback())
	return origKill(P)
end

local phases = {}
local lastPhase = nil
local screens = {}
H.onRemote = function(name, _target, a)
	if name == "Screen" and type(a) == "table" then
		screens[a.kind] = (screens[a.kind] or 0) + 1
	end
end

local function hrpOf(pl)
	local c = pl.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function moveToward(hrp, target, speed, dt, stopAt)
	local p = hrp.CFrame.Position
	local d = Vector3.new(target.X - p.X, 0, target.Z - p.Z)
	local dist = d.Magnitude
	if dist > stopAt then
		local step = math.min(dist - stopAt, speed * dt)
		hrp.CFrame = CFrame.lookAt(Vector3.new(p.X, 3, p.Z) + d.Unit * step, Vector3.new(target.X, 3, target.Z))
	else
		hrp.CFrame = CFrame.lookAt(Vector3.new(p.X, 3, p.Z), Vector3.new(target.X, 3, target.Z))
	end
	return dist
end

local function nearestBug(pos)
	local best, bd = nil, math.huge
	for _, b in State.bugs do
		local d = (b.pos - pos).Magnitude
		if d < bd then
			best, bd = b, d
		end
	end
	return best, bd
end

local function fireAt(bot, b, P)
	local hrp = hrpOf(bot.pl)
	if not hrp or not b then
		return
	end
	local o = hrp.CFrame.Position + Vector3.new(0, 1.5, 0)
	local tp = b.pos + Vector3.new(0, b.y + 1, 0)
	local dir = (tp - o)
	remote("Fire"):Fire(bot.pl, P.cur, { o = o, d = dir.Unit, m = o, h = { b.id, b.id, b.id, b.id }, e = { tp } })
end

local exercised = {}
local function exerciseWeapons(bot, P)
	-- cycle through every weapon in the loadout once, firing each a few times
	for _, idx in P.prof.loadout do
		remote("Equip"):Fire(bot.pl, idx)
		H.step(0.2)
		for _ = 1, 3 do
			local b = nearestBug(hrpOf(bot.pl).CFrame.Position)
			fireAt(bot, b, P)
			H.step(1.1)
		end
		exercised[Config.Weapons[idx].id] = true
	end
	remote("Equip"):Fire(bot.pl, Config.WeaponIndex.rifle)
end

local shopDone = {}
local totalSim = 0
local dt = 1 / 30
local nextReport = 0
while totalSim < SECONDS do
	H.step(dt)
	totalSim += dt
	if State.phase ~= lastPhase then
		lastPhase = State.phase
		table.insert(phases, string.format("%6.1fs  %s  (zone %d)", totalSim, State.phase, State.area))
	end
	if State.phase == "complete" or State.phase == "failed" then
		for _, bot in bots do
			remote("Action"):Fire(bot.pl, "continue")
		end
	end
	for bi, bot in bots do
		local P = PS.get(bot.pl)
		local hrp = hrpOf(bot.pl)
		if P and hrp and not P.dead and (State.phase == "play" or State.phase == "salvage") then
			-- first visit: use every station once, then change loadout to include all weapon types
			if not shopDone[bi] then
				shopDone[bi] = true
				P.prof.bounty += 500
				P.prof.salvage += 200
				for _, u in Config.Upgrades do
					remote("Action"):Fire(bot.pl, "buy", u.id)
				end
				for _, r in Config.Recipes do
					remote("Action"):Fire(bot.pl, "craft", r.id)
				end
				remote("Action"):Fire(bot.pl, "loadout", if bi == 1 then { 2, 3, 4, 5, 6, 7 } else { 2, 8, 9, 1, 3 })
				H.step(dt)
			end
			-- go after: boss > armed charge > nearest hive / main hive
			local target, stopAt = nil, 0
			if State.boss then
				local b = State.boss
				target = b.pos - b.face * 30 -- get behind the plate
				stopAt = 4
			elseif State.armedHive then
				target = State.armedHive.c4Pos
				stopAt = 25
			else
				local best, bd = nil, math.huge
				for _, h in State.aliveHives() do
					local d = (h.pos - hrp.CFrame.Position).Magnitude
					if d < bd then
						best, bd = h, d
					end
				end
				if not best and State.mainHive and not State.mainHive.breached then
					best = State.mainHive
				end
				if best then
					target = best.pos
					stopAt = best.radius + 3 * S
				end
			end
			if target and State.phase == "play" then
				local dist = moveToward(hrp, target, 34, dt, stopAt)
				if dist <= stopAt + 1 and not State.armedHive and not State.boss and P.c4 > 0 then
					remote("PlantC4"):Fire(bot.pl)
				end
			end
			-- shoot
			if H.simT >= bot.nextShot then
				bot.nextShot = H.simT + 0.1
				local b = State.boss or nearestBug(hrp.CFrame.Position)
				if b and (b.pos - hrp.CFrame.Position).Magnitude < 200 then
					fireAt(bot, b, P)
				end
			end
			-- dodge + exo every so often
			bot.t += dt
			if bot.t > 6 then
				bot.t = 0
				remote("Dodge"):Fire(bot.pl)
				for _, slot in { "rarm", "larm", "back", "legs" } do
					remote("Exo"):Fire(bot.pl, slot)
				end
				remote("Reload"):Fire(bot.pl)
			end
			if not exercised.done and totalSim > 20 and bi == 1 then
				exercised.done = true
				exerciseWeapons(bot, P)
				-- second bot tries the throwables
				local P2 = bots[2] and PS.get(bots[2].pl)
				if P2 then
					exerciseWeapons(bots[2], P2)
				end
			end
		end
		if State.phase == "salvage" then
			remote("Action"):Fire(bot.pl, "extract")
		end
	end
	if totalSim >= nextReport then
		nextReport += 30
		local hp = {}
		for _, bot in bots do
			local P = PS.get(bot.pl)
			table.insert(hp, string.format("%s hp=%d sh=%d c4=%d dead=%s", bot.pl.Name, P.hp, P.shield, P.c4, tostring(P.dead)))
		end
		print(string.format("[t=%5.0f] zone=%d phase=%s bugs=%d hives=%d/%d boss=%s | %s", totalSim, State.area, State.phase, #State.bugs, #State.aliveHives(), #State.hives, State.boss and math.floor(State.boss.hp) or "-", table.concat(hp, " | ")))
	end
	if #H.errors > 0 then
		break
	end
end

print("\n=== phases ===")
for _, l in phases do
	print(l)
end
print("\n=== screens ===")
for k, v in screens do
	print(k, v)
end
print("\n=== weapons exercised ===")
local ws = {}
for k in exercised do
	table.insert(ws, k)
end
print(table.concat(ws, ", "))
print("\n=== remote traffic ===")
for k, v in H.traffic do
	print(k, v)
end
for _, bot in bots do
	local P = PS.get(bot.pl)
	print(bot.pl.Name, "kills", P.prof.kills, "bounty", P.prof.bounty, "salvage", P.prof.salvage, "level", P.prof.level, "exo", Util and table.concat((function()
		local t = {}
		for k in P.prof.exoOwned do
			table.insert(t, k)
		end
		return t
	end)(), ","))
end
print("\nERRORS:", #H.errors)
process.exit(if #H.errors > 0 then 1 else 0)
