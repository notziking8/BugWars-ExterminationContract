-- Server-side bug simulation, ported from the prototype's updateBugs().
-- Bugs are pure data on the server (no Instances): positions are simulated here and
-- streamed to clients as a packed buffer ~15 times a second; clients build and
-- animate the models. This keeps 50+ bugs cheap in co-op.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Ground = require(Shared.Ground)
local State = require(script.Parent.State)
local Colliders = require(script.Parent.Colliders)
local Nav = require(script.Parent.Nav)

local Bugs = {}
local S = Config.S
local rng = Util.rng
local VIS = 1.4 -- model scale multiplier (keeps bugs readable next to a 5-stud exterminator)

local BugSnapRE = Net.get("BugSnap")
local BugDiedRE = Net.get("BugDied")
local FxRE = Net.get("Fx")

local nextId = 1

local function PS()
	return State.S.Players
end

---------------------------------------------------------------- spawning
function Bugs.spawn(typeId: string, pos: Vector3, isBoss: boolean?): any
	local L = State.layout
	if L and not isBoss then
		-- never spawn inside the wire
		local d = Util.dist2D(pos, L.safe.pos)
		local min = L.safe.r + 6 * S
		if d < min then
			local a = if d > 0.01 then math.atan2(pos.Z - L.safe.pos.Z, pos.X - L.safe.pos.X) else rng:NextNumber() * 6.28
			pos = Vector3.new(L.safe.pos.X + math.cos(a) * min, 0, L.safe.pos.Z + math.sin(a) * min)
		end
	end
	pos = Ground.clamp(pos, 8)
	pos = Colliders.resolve(pos, 2)
	pos = Vector3.new(pos.X, Ground.at(pos.X, pos.Z), pos.Z)

	local t = Config.BugTypes[typeId]
	local pm = Config.phaseMult(State.area)
	local nP = math.max(1, #PS().all())
	local coop = if isBoss then Config.coopMult(nP) else 1 + (nP - 1) * 0.15
	local scale = t.size * (if isBoss then 2.4 else 1) * Util.rand(0.9, 1.1)
	local hp = t.hp * pm * (if isBoss then 12 else 1) * coop
	local id = nextId
	nextId = (nextId % 60000) + 1
	local b = {
		id = id,
		type = typeId,
		isBoss = isBoss == true,
		name = if isBoss then State.zone.bossName else t.name,
		hp = hp,
		maxHp = hp,
		dmg = t.dmg * pm * (if isBoss then 1.8 else 1),
		speed = t.speed * (if isBoss then 0.85 else 1) * Util.rand(0.85, 1.15),
		range = t.range * scale,
		radius = 1.25 * scale * VIS,
		scale = scale,
		coin = t.coin * (if isBoss then 25 else 1),
		flies = t.flies == true,
		family = t.family,
		armored = t.armored == true,
		ranged = t.ranged == true,
		charger = t.charger == true,
		shootRange = (t.shootRange or 0) * (if isBoss then 1.3 else 1),
		standoff = (t.standoff or 0) * (if isBoss then 1.2 else 1),
		atkT = rng:NextNumber(),
		wob = rng:NextNumber() * 6.28,
		abilityCd = if isBoss then 3 + rng:NextNumber() * 2 else math.huge,
		pos = pos,
		y = 0,
		face = Vector3.new(0, 0, -1),
		stunT = 0,
		glued = 0,
		burnT = 0,
		plateBroken = 0,
		chargeT = 0,
		chargeCd = 1.5 + rng:NextNumber() * 2,
		retargetT = 0,
		target = nil,
		patrol = nil,
		lastHitBy = nil,
		nav = { level = 0 } :: any, -- building / floor / stair-climb state (see Nav)
		liftY = nil :: number?, -- height while up a floor of a building
	}
	table.insert(State.bugs, b)
	State.bugById[id] = b
	if isBoss then
		State.boss = b
		State.set("BossName", b.name)
		State.set("BossHp", math.ceil(b.hp))
		State.set("BossMaxHp", math.ceil(b.maxHp))
		State.set("BossActive", true)
	end
	return b
end

function Bugs.clearAll()
	table.clear(State.bugs)
	table.clear(State.bugById)
	State.boss = nil
	State.set("BossActive", false)
end

---------------------------------------------------------------- damage
-- fromPos: where the hit came from (armour facing). P: the exterminator responsible.
function Bugs.damage(b: any, dmg: number, fromPos: Vector3?, P: any?)
	if not b or b.dead then
		return
	end
	if b.armored and fromPos then
		local dx, dz = fromPos.X - b.pos.X, fromPos.Z - b.pos.Z
		local L = math.sqrt(dx * dx + dz * dz)
		if L > 0.01 then
			local dot = (dx / L) * b.face.X + (dz / L) * b.face.Z
			-- (a mantis strike cracks the plate open: no facing modifiers while plateBroken)
			if b.plateBroken <= 0 and dot > 0.40 then
				dmg *= 0.12 -- shots skate off the shield slab
			elseif b.plateBroken <= 0 and dot < -0.25 then
				dmg *= 1.8 -- exposed rear sac
			end
		end
	end
	if b.rage then
		dmg *= 0.55
	end
	if b.glued > 0 then
		dmg *= 1.3
	end
	b.hp -= dmg
	if P then
		b.lastHitBy = P
	end
	if b.isBoss then
		State.set("BossHp", math.max(0, math.ceil(b.hp)))
	end
	if b.hp <= 0 then
		Bugs.kill(b)
	elseif b.isBoss and b.type == "broodmother" and not b.rage and b.hp < b.maxHp * 0.5 then
		Bugs.enterRage(b)
	end
end

function Bugs.kill(b: any)
	if b.dead then
		return
	end
	b.dead = true
	State.bugById[b.id] = nil
	local i = table.find(State.bugs, b)
	if i then
		table.remove(State.bugs, i)
	end
	BugDiedRE:FireAllClients(b.id, b.pos, b.type, b.isBoss, b.scale * VIS)
	local P = b.lastHitBy
	if P and P.player.Parent then
		P.run.kills += 1
		P.prof.kills += 1
		P.player:SetAttribute("Kills", P.run.kills)
		PS().addXp(P, math.floor(b.coin * 10 * Config.phaseMult(State.area)))
	end
	State.S.Pickups.rollDrops(b)
	if b.isBoss then
		State.boss = nil
		State.set("BossActive", false)
		PS().toastAll(b.name .. " EXTERMINATED!", Config.Colors.ChemGreen)
		PS().feedAll(b.name .. " exterminated")
		State.S.Director.onBossKilled(b)
	end
end

function Bugs.enterRage(b: any)
	b.rage = true
	b.speed *= 1.45
	b.dmg *= 1.3
	b.abilityCd = math.min(b.abilityCd, 1.2)
	FxRE:FireAllClients("rage", b.id)
	PS().toastAll("ARMOURED RAGE — HIT THE REAR SAC", Config.Colors.Danger)
	PS().feedAll(b.name .. " hardens its plate and charges into a rage")
end

---------------------------------------------------------------- queries
function Bugs.nearest(pos: Vector3, maxD: number, exclude: { [any]: boolean }?): any
	local best, bd = nil, maxD * maxD
	for _, b in State.bugs do
		if not (exclude and exclude[b]) then
			local d = b.pos + Vector3.new(0, b.y, 0) - pos
			local d2 = d:Dot(d)
			if d2 < bd then
				bd, best = d2, b
			end
		end
	end
	return best
end

function Bugs.inRadius(pos: Vector3, r: number): { any }
	local out = {}
	for _, b in State.bugs do
		if Util.dist2D(b.pos, pos) < r + b.radius * 0.5 then
			table.insert(out, b)
		end
	end
	return out
end

---------------------------------------------------------------- boss kit (one per species)
local function hurtNear(center: Vector3, r: number, dmg: number, falloff: boolean, b: any?)
	for _, P in PS().alive() do
		local p = PS().pos(P)
		if p then
			local d = Util.dist2D(p, center)
			if d < r then
				PS().hurt(P, if falloff then dmg * (1 - d / r) else dmg, { bug = b })
			end
		end
	end
end

local function targetPos(b: any): Vector3
	local P = b.target
	local p = P and PS().pos(P)
	if p then
		return p
	end
	return b.pos + b.face * 20
end

local function lob(b: any, kind: string, dir: Vector3, speed: number, up: number, dmg: number, grav: boolean, height: number?)
	State.S.Hazards.bugProjectile(kind, b.pos + Vector3.new(0, (height or 1.6) * S * b.scale * 0.6, 0), dir * speed * S + Vector3.new(0, up * S, 0), dmg, grav)
end

local function flatDir(from: Vector3, to: Vector3): Vector3
	local d = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if d.Magnitude < 0.01 then
		return Vector3.new(0, 0, -1)
	end
	return d.Unit
end

local function broodSlam(b: any)
	FxRE:FireAllClients("slam", b.pos, 12 * S, Color3.fromRGB(212, 255, 58))
	hurtNear(b.pos, 12 * S, b.dmg * 1.4, true, b)
	PS().feedAll(b.name .. " slams the ground!")
end
local function broodSummon(b: any)
	local n = 3 + State.area // 2 + (if b.rage then 2 else 0)
	for _ = 1, n do
		Bugs.spawn("worker", Util.ring(b.pos, 5 * S, 10 * S))
	end
	FxRE:FireAllClients("burst", b.pos, Color3.fromRGB(124, 252, 0))
	PS().feedAll(b.name .. " tears open an egg sac — " .. n .. " workers!")
end
local function broodSpray(b: any)
	local base = flatDir(b.pos, targetPos(b))
	for k = -2, 2 do
		lob(b, "acid", Util.rotY(base, k * 0.18), 17, 6, b.dmg * 0.7, true, 1.8)
	end
	PS().feedAll(b.name .. " sprays toxin!")
end
local function acidBarrage(b: any)
	for _ = 1, 6 do
		local dir = Util.rotY(flatDir(b.pos, targetPos(b)), (rng:NextNumber() - 0.5) * 0.7)
		lob(b, "acid", dir, 14 + rng:NextNumber() * 7, 7, b.dmg * 0.8, true)
	end
	PS().feedAll(b.name .. " floods the street with acid!")
end
local function bulwarkCharge(b: any)
	b.chargeDir = flatDir(b.pos, targetPos(b))
	b.chargeT = 1.5
	b.atkT = 0
	FxRE:FireAllClients("slam", b.pos, 9 * S, Color3.fromRGB(201, 192, 138))
	PS().feedAll(b.name .. " lowers its plate and charges!")
end
local function beetleSlam(b: any)
	FxRE:FireAllClients("slam", b.pos, 9 * S, Color3.fromRGB(255, 200, 80))
	hurtNear(b.pos, 9 * S, b.dmg * 1.2, false, b)
	PS().feedAll(b.name .. " slams the ground!")
end
local function waspVolley(b: any)
	local base = flatDir(b.pos, targetPos(b))
	for i = -1, 1 do
		lob(b, "sting", Util.rotY(base, i * 0.16), 26, 0, b.dmg * 0.55, false, 0.3)
	end
	PS().feedAll(b.name .. " fires a stinger volley!")
end
local function spiderAbility(b: any)
	if rng:NextNumber() < 0.55 then
		lob(b, "web", flatDir(b.pos, targetPos(b)), 19, 0, b.dmg * 0.45, false, 1)
		PS().feedAll(b.name .. " shoots a web!")
	else
		FxRE:FireAllClients("venom", b.pos, 8 * S)
		for _, P in PS().alive() do
			local p = PS().pos(P)
			if p and Util.dist2D(p, b.pos) < 8 * S then
				PS().hurt(P, b.dmg * 0.8, { bug = b })
				P.poisonUntil = PS().now() + 3.5
				P.player:SetAttribute("PoisonUntil", P.poisonUntil)
				PS().toast(P, "POISONED", Color3.fromRGB(138, 92, 255))
			end
		end
		PS().feedAll(b.name .. " releases a venom burst!")
	end
end

local function bossAbility(b: any)
	local ty = b.type
	if ty == "broodmother" then
		b.cycle = ((b.cycle or -1) + 1) % 3
		if b.rage and rng:NextNumber() < 0.4 then
			b.cycle = 0
		end
		if b.cycle == 0 then
			broodSlam(b)
		elseif b.cycle == 1 then
			broodSummon(b)
		else
			broodSpray(b)
		end
	elseif ty == "spitter" then
		acidBarrage(b)
	elseif ty == "bulwark" then
		bulwarkCharge(b)
	elseif ty == "beetle" then
		beetleSlam(b)
	elseif ty == "wasp" then
		waspVolley(b)
	elseif ty == "spider" then
		spiderAbility(b)
	end
end

---------------------------------------------------------------- movement helpers
local function move(b: any, dir: Vector3, dist: number)
	local want = b.pos + dir * dist
	if b.flies then
		b.pos = want
		return
	end
	local layer = if b.nav.under then "basement" else nil
	local got = Colliders.resolve(want, b.radius * 0.6, layer)
	-- if a wall ate most of the step, slide along it: whichever way gets furthest
	-- toward where it was heading (ties go to the bug's own side, so it doesn't dither)
	if (got - b.pos).Magnitude < dist * 0.35 then
		local side = if (b.id % 2 == 0) then 1 else -1
		local bestScore = -math.huge
		for _, ang in { 0.9 * side, -0.9 * side, 1.6 * side, -1.6 * side } do
			local alt = b.pos + Util.rotY(dir, ang) * dist
			local g2 = Colliders.resolve(alt, b.radius * 0.6, layer)
			local mv = g2 - b.pos
			if mv.Magnitude > dist * 0.5 then
				local score = mv.X * dir.X + mv.Z * dir.Z + (if ang * side > 0 then dist * 0.05 else 0)
				if score > bestScore then
					bestScore, got = score, g2
				end
			end
		end
	end
	b.pos = got
end

local function pickTarget(b: any)
	local best, bd = nil, math.huge
	for _, P in PS().alive() do
		local p = PS().pos(P)
		if p and not State.inSafeZone(p) then
			local d = Util.dist2D(p, b.pos)
			-- stick with the current target unless someone is a lot closer
			if P == b.target then
				d *= 0.7
			end
			if d < bd then
				bd, best = d, P
			end
		end
	end
	b.target = best
end

---------------------------------------------------------------- per-frame
local snapAccum = 0

function Bugs.tick(dt: number)
	if State.phase ~= "play" and State.phase ~= "salvage" then
		return
	end
	if State.freezeT > 0 then
		State.freezeT = math.max(0, State.freezeT - dt)
		State.set("FreezeT", State.freezeT)
		if State.freezeT == 0 then
			PS().toastAll("TIME UNFREEZES", Color3.fromRGB(159, 232, 255))
		end
		Bugs.sendSnapshot(dt)
		return
	end

	-- burning
	for _, b in table.clone(State.bugs) do
		if b.burnT > 0 then
			b.burnT -= dt
			Bugs.damage(b, 16 * dt * (if b.burnOwner then b.burnOwner.dmgMult else 1), nil, b.burnOwner)
		end
	end

	-- hives keep pumping out bugs while the zone is live
	local z = State.zone
	local nP = math.max(1, #PS().alive())
	local interval = math.max(0.55, 2.4 - State.area * 0.22) / (1 + (nP - 1) * 0.3)
	if State.phase == "play" then
		local spawners = State.aliveHives()
		if State.mainHive and State.mainHive.armed and not State.mainHive.breached then
			table.insert(spawners, State.mainHive)
		end
		for _, h in spawners do
			h.spawnT -= dt
			local defending = h.armed
			local cap = (h.cap + (if defending then 8 else 0)) * (1 + (nP - 1) * 0.35)
			if h.spawnT <= 0 and #State.bugs < cap then
				h.spawnT = if defending then interval * 0.6 else interval
				local br = h.blockR + 2 * S
				Bugs.spawn(Util.pick(z.roster), Util.ring(h.pos, br, br + 8 * S))
				if defending and rng:NextNumber() < 0.5 then
					Bugs.spawn(Util.pick(z.roster), Util.ring(h.pos, br, br + 12 * S))
				end
			end
		end
	end

	local armed = State.armedHive
	local chargePos = armed and armed.c4Pos
	local L = State.layout
	local anyOutside = false
	for _, P in PS().alive() do
		local p = PS().pos(P)
		if p and not State.inSafeZone(p) then
			anyOutside = true
			break
		end
	end

	for _, b in table.clone(State.bugs) do
		if b.dead then
			continue
		end
		if b.stunT > 0 then
			b.stunT -= dt
			continue
		end
		if b.isBoss then
			b.abilityCd -= dt
			if b.abilityCd <= 0 then
				bossAbility(b)
				b.abilityCd = (Config.BossCooldown[b.type] or 6) * (0.85 + rng:NextNumber() * 0.35)
			end
		end
		if b.plateBroken > 0 then
			b.plateBroken -= dt
		end
		if b.glued > 0 then
			b.glued -= dt
		end
		b.wob += dt * 8
		b.retargetT -= dt
		if b.retargetT <= 0 then
			b.retargetT = 0.4 + rng:NextNumber() * 0.3
			pickTarget(b)
		end

		local P = b.target
		local ppos = P and PS().pos(P)
		if ppos and (P.dead or State.inSafeZone(ppos)) then
			ppos = nil
		end
		local chasing = ppos ~= nil
		local moveTarget: Vector3
		local waypoint = false
		local routed = false -- moveTarget already came from Nav.route
		local distToPlayer = if ppos then Util.dist2D(ppos, b.pos) else math.huge

		if chasing then
			moveTarget = Vector3.new(ppos.X, 0, ppos.Z)
			if not b.flies and not b.isBoss then
				-- doors, stairwells and floors of walk-in buildings
				moveTarget, waypoint = Nav.route(b.nav, b.pos, moveTarget, ppos.Y - 3)
				routed = true
			end
		else
			-- everyone is inside the wire (or dead): prowl outside it
			if not b.patrol or Util.dist2D(b.patrol, b.pos) < 5 * S then
				local ax, az = b.pos.X - L.safe.pos.X, b.pos.Z - L.safe.pos.Z
				local pa = math.atan2(az, ax) + (rng:NextNumber() - 0.5) * 1.7
				local pr = L.safe.r + (26 + rng:NextNumber() * 42) * S
				b.patrol = Ground.clamp(Vector3.new(L.safe.pos.X + math.cos(pa) * pr, 0, L.safe.pos.Z + math.sin(pa) * pr), 10)
			end
			moveTarget = b.patrol
		end

		-- a planted charge pulls the swarm in to chew it off
		if chargePos and not b.isBoss then
			local dCharge = Util.dist2D(b.pos, chargePos)
			if dCharge < 110 * S and (distToPlayer > 6 * S or not anyOutside) then
				moveTarget = chargePos
				chasing, routed, waypoint = true, false, false
			end
			if dCharge < 3.4 * S + b.radius and b.atkT <= 0 then
				b.atkT = 1.0
				State.S.Hives.damageCharge(armed, b.dmg * 0.9)
			end
		end

		-- in the basement but headed somewhere up top (prowling, or after a charge): find the ramp
		if b.nav.under and not routed then
			moveTarget, waypoint = Nav.route(b.nav, b.pos, moveTarget, moveTarget.Y)
		end

		-- wedged against something? follow a local flow field out for a few seconds
		local nav = b.nav
		if not b.flies and not b.isBoss and nav.level == 0 and not nav.climbTo and not nav.under then
			if nav.detourT then
				nav.detourT -= dt
				if nav.detourT <= 0 then
					nav.detourT, nav.win = nil, nil
				else
					local p, wp = Nav.detour(nav, b.pos, moveTarget)
					moveTarget, waypoint = p, waypoint or wp
				end
			end
			nav.chkT = (nav.chkT or 0) + dt
			if nav.chkT >= 1 then
				local reach = if b.ranged then b.standoff else b.range * 0.9
				local far = Util.dist2D(moveTarget, b.pos) > reach + 3
				if far and not nav.detourT and nav.chkPos and Util.dist2D(nav.chkPos, b.pos) < 1.5 then
					nav.detourT, nav.win = 3, nil
				end
				nav.chkT, nav.chkPos = 0, b.pos
			end
		else
			nav.detourT, nav.win, nav.chkPos = nil, nil, nil
		end

		local to = Vector3.new(moveTarget.X - b.pos.X, 0, moveTarget.Z - b.pos.Z)
		local dist = to.Magnitude
		if dist > 0.01 then
			to = to.Unit
			b.face = to
		end

		local charging = false
		if b.charger or b.chargeT > 0 then
			if b.chargeT > 0 then
				charging = true
				b.chargeT -= dt
				move(b, b.chargeDir, b.speed * 3.4 * dt)
				b.face = b.chargeDir
				if ppos and Util.dist2D(ppos, b.pos) < b.range + 1.4 * S and b.atkT <= 0 then
					b.atkT = 1.2
					PS().hurt(P, b.dmg * 1.5, { bug = b })
					b.chargeT = 0
				end
			else
				b.chargeCd -= dt
				if b.chargeCd <= 0 and ppos and distToPlayer < 32 * S and distToPlayer > 4 * S then
					b.chargeCd = 5 + rng:NextNumber() * 4
					b.chargeT = 1.2
					b.chargeDir = flatDir(b.pos, ppos)
					charging = true
				end
			end
		end

		local stopDist = if waypoint then 0.5 else b.range * 0.9
		if b.ranged and ppos and moveTarget == Vector3.new(ppos.X, 0, ppos.Z) then
			stopDist = b.standoff
		end
		if not charging then
			if dist > stopDist then
				move(b, to, b.speed * dt * (if chasing then 1 else 0.7))
			elseif b.ranged and dist < stopDist * 0.65 then
				move(b, -to, b.speed * 0.7 * dt)
			end
		end

		if b.ranged and not b.isBoss and ppos and b.atkT <= 0 and distToPlayer < b.shootRange then
			b.atkT = 2.3 + rng:NextNumber()
			local dir = flatDir(b.pos, ppos)
			local range = distToPlayer / S
			lob(b, "acid", dir, math.min(22, 11 + range * 0.5), 5.5, b.dmg, true, 0.9)
		end

		-- the wire is absolute: nothing crosses it
		local sdx, sdz = b.pos.X - L.safe.pos.X, b.pos.Z - L.safe.pos.Z
		local sd = math.sqrt(sdx * sdx + sdz * sdz)
		local smin = L.safe.r + 1.5 * S + b.radius * 0.5
		if sd < smin and sd > 0.001 then
			b.pos = Vector3.new(L.safe.pos.X + sdx / sd * smin, 0, L.safe.pos.Z + sdz / sd * smin)
		end
		b.pos = Ground.clamp(b.pos, 6) -- also stands it on the ground

		-- up and down inside buildings: climb the stairwell, drop if it walks out a floor up
		if nav.level > 0 and Nav.at(b.pos.X, b.pos.Z, 0) ~= nav.bld then
			nav.level, nav.climbTo, nav.bld = 0, nil, nil
		end
		if nav.climbTo and nav.bld then
			local goal = if nav.climbTo == 0 then b.pos.Y else nav.bld.levels[nav.climbTo + 1]
			local y = b.liftY or b.pos.Y
			y += math.clamp(goal - y, -14 * dt, 14 * dt)
			b.liftY = y
			if math.abs(goal - y) < 0.05 then
				nav.level, nav.climbTo = nav.climbTo, nil
				if nav.level == 0 then
					b.liftY = nil
				end
			end
		elseif nav.level == 0 and b.liftY then
			b.liftY -= 40 * dt -- falling
			if b.liftY <= b.pos.Y then
				b.liftY = nil
			end
		end
		if b.liftY then
			b.pos = Vector3.new(b.pos.X, math.max(b.pos.Y, b.liftY), b.pos.Z)
		end

		-- the facility basement: onto the ramp from the hall floor, down, round, back up
		if not b.flies and not b.isBoss then
			local sub, subY = Ground.basementAt(b.pos.X, b.pos.Z)
			if nav.under and not sub then
				nav.under = false -- walked out of the top of the ramp
			elseif not nav.under and sub == "ramp" and nav.level == 0 and not nav.climbTo then
				nav.under, b.liftY = true, nil
			end
			if nav.under then
				b.pos = Vector3.new(b.pos.X, subY, b.pos.Z)
			end
		end

		if b.flies then
			b.y = (2.2 + math.sin(b.wob * 0.7) * 0.8 + (if dist < 6 * S then -1.4 else 0)) * S
		else
			b.y = 0
		end

		b.atkT -= dt
		if ppos and b.atkT <= 0 then
			local vy = math.abs((ppos.Y - 3) - (b.pos.Y + b.y))
			if distToPlayer < b.range + b.radius * 0.5 + 0.8 * S and vy < 9 then
				b.atkT = 1.1
				FxRE:FireAllClients("bite", b.id)
				PS().hurt(P, b.dmg, { bug = b })
			end
		end
	end

	Bugs.sendSnapshot(dt)
end

---------------------------------------------------------------- replication
local SNAP_RATE = 1 / 15
local REC = 19

function Bugs.sendSnapshot(dt: number)
	snapAccum += dt
	if snapAccum < SNAP_RATE then
		return
	end
	snapAccum = 0
	local list = State.bugs
	local n = #list
	local buf = buffer.create(6 + n * REC)
	buffer.writeu16(buf, 0, n)
	buffer.writef32(buf, 2, workspace:GetServerTimeNow() % 100000)
	local off = 6
	for _, b in list do
		local flags = 0
		if b.isBoss then
			flags += 1
		end
		if b.stunT > 0 or State.freezeT > 0 then
			flags += 2
		end
		if b.rage then
			flags += 4
		end
		if b.glued > 0 then
			flags += 8
		end
		if b.burnT > 0 then
			flags += 16
		end
		if b.plateBroken > 0 then
			flags += 32
		end
		if b.chargeT > 0 then
			flags += 64
		end
		buffer.writeu16(buf, off, b.id)
		buffer.writeu8(buf, off + 2, Config.BugTypeId[b.type])
		buffer.writeu8(buf, off + 3, flags)
		buffer.writef32(buf, off + 4, b.pos.X)
		buffer.writef32(buf, off + 8, b.pos.Y + b.y)
		buffer.writef32(buf, off + 12, b.pos.Z)
		local yaw = math.atan2(-b.face.X, -b.face.Z) % (math.pi * 2)
		buffer.writeu8(buf, off + 16, math.floor(yaw / (math.pi * 2) * 255 + 0.5) % 256)
		buffer.writeu8(buf, off + 17, math.clamp(math.floor(b.hp / b.maxHp * 255 + 0.5), 0, 255))
		buffer.writeu8(buf, off + 18, math.clamp(math.floor(b.scale * VIS * 20 + 0.5), 1, 255))
		off += REC
	end
	BugSnapRE:FireAllClients(buf)
end

return Bugs
