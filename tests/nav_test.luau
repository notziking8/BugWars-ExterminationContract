--!nocheck
-- Walk-in buildings on Quarantine Zone B-14: a player hides on an upper floor and the
-- swarm has to find a door, cross the rooms, climb the stairwell and reach that floor.
-- Then the player jumps out and the bugs must come back down and out after them.
-- Usage:  rojo build -o build/BugWars.rbxlx && lune run tests/nav_test
local H = require("./harness")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local game = H.boot("build/BugWars.rbxlx", true)
local server = game:GetService("ServerScriptService"):FindFirstChild("Server")
H.runScript(server:FindFirstChild("Main"))
for _ = 1, 30 do
	H.step(1 / 30)
end
local function svc(name)
	return H.require(server.Services:FindFirstChild(name))
end
local State, PS, Nav, Bugs = svc("State"), svc("PlayerService"), svc("Nav"), svc("Bugs")

local pl = H.addPlayer(game:GetService("Players"), "Hider", 201)
for _ = 1, 30 do
	H.step(1 / 30)
end
local P = PS.get and PS.get(pl) or nil
for _, Q in PS.all() do
	if Q.player == pl then
		P = Q
	end
end
assert(P, "player not registered")
P.hp, P.maxHp = 1e9, 1e9 -- this test is about getting there, not dying

-- the West Office: 4 floors, doors on every side
local bld
for _, b in Nav.buildings() do
	if b.name == "West_Office" then
		bld = b
	end
end
assert(bld and bld.enterable and #bld.levels == 5, "West_Office not registered as a 4-floor walk-in building")
print(string.format("West_Office: %d doors, levels %s", #bld.doors, table.concat(bld.levels, ", ")))

-- clear the field, then one pack of workers outside the building
Bugs.clearAll()
for _, h in State.hives do
	h.spawnT = math.huge
end
State.mainHive.spawnT = math.huge
local pack = {}
for i = 1, 6 do
	table.insert(pack, Bugs.spawn("worker", Vector3.new(bld.cx + bld.hw + 30, 0, bld.cz - 40 + i * 6)))
end

local function hold(pos)
	local hrp = P.hrp
	hrp.CFrame = CFrame.new(pos)
end
local floor = 2
local spot = Vector3.new(bld.cx - bld.hw * 0.5, bld.levels[floor + 1] + 3, bld.cz + bld.hd * 0.5)
local bitten = 0
local origHurt = PS.hurt
PS.hurt = function(Q, dmg, opts)
	if Q == P and opts and opts.bug then
		bitten += 1
	end
	return origHurt(Q, dmg, opts)
end

local function report(label)
	local levels, inside = {}, 0
	for _, b in pack do
		if not b.dead then
			table.insert(levels, string.format("%d@%.0f", b.nav.level, b.pos.Y))
			if Nav.at(b.pos.X, b.pos.Z, 1) == bld then
				inside += 1
			end
		end
	end
	print(string.format("%-28s t=%5.1f inside=%d bites=%d levels=[%s]", label, H.simT, inside, bitten, table.concat(levels, " ")))
	return levels
end

for i = 1, 40 * 30 do
	hold(spot)
	H.step(1 / 30)
	if i % (8 * 30) == 0 then
		report("player on floor " .. floor)
	end
end
local up = 0
for _, b in pack do
	if not b.dead and b.nav.level == floor then
		up += 1
	end
end
assert(up >= 3, "expected most of the pack to reach floor " .. floor .. ", got " .. up)
assert(bitten > 0, "bugs reached the floor but never bit")

-- out of the window and down to the street: they must follow back out
local street = Vector3.new(bld.cx + bld.hw + 40, 3, bld.cz)
bitten = 0
for i = 1, 30 * 30 do
	hold(street)
	H.step(1 / 30)
	if i % (10 * 30) == 0 then
		report("player in the street")
	end
end
local down = 0
for _, b in pack do
	if not b.dead and b.nav.level == 0 and not Nav.at(b.pos.X, b.pos.Z, 1) then
		down += 1
	end
end
assert(down >= 3, "expected the pack to come back out, got " .. down)
assert(bitten > 0, "bugs came out but never bit")

-- every walk-in building, player on its top floor or the roof
local failed = {}
for _, b in Nav.buildings() do
	if b.enterable then
		Bugs.clearAll()
		local floorK = #b.levels - 1 -- the roof
		if b.name:find("Facility") then
			floorK = 1
		end
		local door = b.doors[1]
		local group = {}
		for i = 1, 4 do
			table.insert(group, Bugs.spawn("worker", door.pos + door.out * (14 + i * 3)))
		end
		local target = Vector3.new(b.cx - b.hw * 0.4, b.levels[floorK + 1] + 3, b.cz - b.hd * 0.4)
		local t0 = H.simT
		local reached = 0
		for _ = 1, 45 * 30 do
			hold(target)
			H.step(1 / 30)
			reached = 0
			for _, g in group do
				if not g.dead and g.nav.level == floorK then
					reached += 1
				end
			end
			if reached >= 3 then
				break
			end
		end
		print(string.format("  %-18s %d floors, player on level %d: %d/4 bugs got there in %.1fs", b.name, #b.levels - 1, floorK, reached, H.simT - t0))
		if reached < 3 then
			for _, g in group do
				local inB = Nav.at(g.pos.X, g.pos.Z, 1)
				print("     stuck:", g.pos, "level", g.nav.level, "in", inB and inB.name, "nav.bld", g.nav.bld and g.nav.bld.name)
			end
			table.insert(failed, b.name)
		end
	end
end
assert(#failed == 0, "bugs could not reach the player in: " .. table.concat(failed, ", "))

-- props in the street: a lone bug behind a car or barrier (any angle, any side) must
-- get around it. Runs last: it wipes the colliders.
local Colliders = svc("Colliders")
local cx, cz = 0, 250
local stuck, total = 0, 0
for ang = 0, 165, 15 do
	for _, len in { 16, 26 } do
		for lat = -14, 14, 4 do
			Colliders.clear()
			Colliders.addBox(CFrame.new(cx, 0, cz) * CFrame.Angles(0, math.rad(ang), 0), len, 8, 6)
			Bugs.clearAll()
			local bug = Bugs.spawn("worker", Colliders.resolve(Vector3.new(cx + lat, 0, cz + 9), 2.5))
			local goal = Vector3.new(cx + lat * 0.3 + 4, 3, cz - 18)
			local ok = false
			for _ = 1, 10 * 30 do -- about 3 s in the open; the worst detours take 6-7 s
				hold(goal)
				H.step(1 / 30)
				if math.sqrt((bug.pos.X - goal.X) ^ 2 + (bug.pos.Z - goal.Z) ^ 2) < 7 then
					ok = true
					break
				end
			end
			total += 1
			if not ok then
				stuck += 1
				print(string.format("  stuck behind a %d-stud box at %d degrees, start offset %d: bug at %.1f, %.1f", len, ang, lat, bug.pos.X - cx, bug.pos.Z - cz))
			end
		end
	end
end
print(string.format("  props: %d/%d bugs got around a box", total - stuck, total))
assert(stuck == 0, "bugs got stuck behind props")
print("ERRORS:", #H.errors)
