-- Hive mines, the main hive, and the C4 plant-and-defend loop.
-- Hive shells shrug off gunfire. Walk up, plant a charge [F], then hold the ground for
-- 30 seconds while the swarm tries to chew it off. Level every mine and the main hive
-- unseals; breach that and the boss comes out swinging.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Ground = require(Shared.Ground)
local State = require(script.Parent.State)
local Colliders = require(script.Parent.Colliders)

local Hives = {}
local S = Config.S
local rng = Util.rng
local FxRE = Net.get("Fx")

local function PS()
	return State.S.Players
end
local function R(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

---------------------------------------------------------------- models
local function hiveMineModel(pos: Vector3): (Model, { BasePart })
	local m = Instance.new("Model")
	m.Name = "HiveMine"
	local mud = Color3.fromRGB(58, 54, 38)
	local mudDk = Color3.fromRGB(44, 42, 28)
	-- stacked mound of rough lumps
	for i = 0, 5 do
		local s = (7 - i) * S * 1.1
		Build.ball(m, s * 2, CFrame.new(pos + Vector3.new(R(-1, 1), i * 2.4 * S * 0.6, R(-1, 1))), if i % 2 == 0 then mud else mudDk, Enum.Material.Slate)
	end
	-- second spire
	for i = 0, 4 do
		local s = (5 - i) * S * 0.9
		Build.ball(m, s * 2, CFrame.new(pos + Vector3.new(2.5 * S, i * 2.6 * S * 0.7 + 2, -2 * S)), mudDk, Enum.Material.Slate)
	end
	-- glowing breeding holes
	local holes = {}
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local hole = Build.ball(m, R(0.8, 1.3) * S * 1.2, CFrame.new(pos + Vector3.new(math.cos(a) * 4.6 * S, R(1.2, 4.7) * S, math.sin(a) * 4.6 * S)), Color3.fromRGB(154, 205, 50), Enum.Material.Neon, { CanCollide = false })
		hole.Name = "Hole"
		table.insert(holes, hole)
	end
	-- resin spikes
	for _ = 1, 8 do
		local a = R(0, 6.28)
		local r = R(6, 10) * S
		Build.part(m, Vector3.new(1.6, R(8, 14), 1.6), CFrame.new(pos + Vector3.new(math.cos(a) * r, 3, math.sin(a) * r)) * CFrame.Angles(R(-0.5, 0.5), 0, R(-0.5, 0.5)), Color3.fromRGB(51, 40, 15), Enum.Material.Slate)
	end
	local core = Build.ball(m, 3 * S, CFrame.new(pos + Vector3.new(0, 5 * S, 0)), Color3.fromRGB(154, 205, 50), Enum.Material.Neon, { CanCollide = false, Transparency = 0.6 })
	core.Name = "Glow"
	Build.light(core, "PointLight", Color3.fromRGB(154, 205, 50), 2.5, 50)
	-- tall green beacon so mines read from across the zone
	local beam = Build.cyl(m, 180 * S, 1.3 * S * 2, CFrame.new(pos + Vector3.new(0, 90 * S, 0)), Color3.fromRGB(154, 205, 50), Enum.Material.Neon, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.8 })
	beam.Name = "Beam"
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Hive", true)
		end
	end
	return m, holes
end

local function mainHiveModel(pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "MainHive"
	local resin = Color3.fromRGB(74, 54, 22)
	local resinDk = Color3.fromRGB(51, 36, 14)
	for i = 0, 7 do
		local s = (15 - i * 1.6) * S
		Build.ball(m, s * 1.6, CFrame.new(pos + Vector3.new(R(-2, 2), i * 2.2 * S, R(-2, 2))), if i % 2 == 0 then resin else resinDk, Enum.Material.Slate)
	end
	for _, o in { Vector3.new(6, 0, -5), Vector3.new(-7, 0, 4), Vector3.new(2, 0, 8) } do
		local h = R(22, 30) * S
		Build.part(m, Vector3.new(7 * S, h, 7 * S), CFrame.new(pos + o * S + Vector3.new(0, h / 2, 0)) * CFrame.Angles(R(-0.15, 0.15), R(0, 3), R(-0.15, 0.15)), resinDk, Enum.Material.Slate)
	end
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2
		Build.ball(m, R(1.2, 2.1) * S * 1.4, CFrame.new(pos + Vector3.new(math.cos(a) * 8.4 * S, R(2, 10) * S, math.sin(a) * 8.4 * S)), Color3.fromRGB(255, 164, 26), Enum.Material.Neon, { CanCollide = false })
	end
	for _ = 1, 12 do
		local a = R(0, 6.28)
		local r = R(6, 13) * S
		Build.part(m, Vector3.new(2, R(10, 22), 2), CFrame.new(pos + Vector3.new(math.cos(a) * r, R(4, 20), math.sin(a) * r)) * CFrame.Angles(R(-0.8, 0.8), 0, R(-0.8, 0.8)), resinDk, Enum.Material.Slate)
	end
	local core = Build.ball(m, 2.6 * S * 2, CFrame.new(pos + Vector3.new(0, 7 * S, -9.5 * S)), Color3.fromRGB(255, 179, 71), Enum.Material.Neon, { CanCollide = false })
	core.Name = "Core"
	Build.light(core, "PointLight", Color3.fromRGB(255, 122, 0), 3, 70)
	local shell = Build.ball(m, 34 * S, CFrame.new(pos + Vector3.new(0, 8 * S, 0)), Color3.fromRGB(255, 192, 106), Enum.Material.ForceField, { CanCollide = false, CanQuery = false, CastShadow = false })
	shell.Name = "Shell"
	local beam = Build.cyl(m, 220 * S, 2.2 * S * 2, CFrame.new(pos + Vector3.new(0, 110 * S, 0)), Color3.fromRGB(255, 140, 26), Enum.Material.Neon, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.72 })
	beam.Name = "Beam"
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Hive", true)
		end
	end
	return m
end

---------------------------------------------------------------- objective text
function Hives.updateObjective()
	local total = #State.hives
	local left = #State.aliveHives()
	State.set("HivesTotal", total)
	State.set("HivesLeft", left)
	local mh = State.mainHive
	State.set("MainSealed", mh ~= nil and mh.sealed)
	State.set("MainBreached", mh ~= nil and mh.breached)
	local lines: { string } = {}
	local function line(done: boolean, text: string)
		table.insert(lines, (if done then "[x] " else "[ ] ") .. text)
	end
	line(left == 0, string.format("Level the hive mines (%d/%d)", total - left, total))
	if State.armedHive then
		line(false, "Defend the C4 charge")
	end
	line(mh ~= nil and mh.breached, "Breach the main hive")
	line(State.bossSpawned and State.boss == nil, "Kill " .. (State.zone and State.zone.bossName or "the boss"))
	State.set("Objective", table.concat(lines, "\n"))
end

---------------------------------------------------------------- build / clear
function Hives.clear()
	for _, h in State.hives do
		if h.model then
			h.model:Destroy()
		end
		if h.c4Model then
			h.c4Model:Destroy()
		end
	end
	if State.mainHive then
		if State.mainHive.model then
			State.mainHive.model:Destroy()
		end
		if State.mainHive.c4Model then
			State.mainHive.c4Model:Destroy()
		end
	end
	table.clear(State.hives)
	State.mainHive = nil
	State.armedHive = nil
	State.bossSpawned = false
	State.set("FuseEnd", 0)
	State.set("ChargeFrac", 0)
end

function Hives.build(layout: any, zone: any)
	Hives.clear()
	local map = workspace:FindFirstChild("Map")
	local perHiveHp = math.round(zone.hiveHp * 0.65 * (1 + (zone.area - 1) * 0.05))
	for i, pos in layout.hivePositions do
		pos = Colliders.resolve(pos, 10 * S)
		pos = Vector3.new(pos.X, Ground.at(pos.X, pos.Z), pos.Z)
		local m, holes = hiveMineModel(pos)
		m.Parent = map
		local h = {
			pos = pos,
			model = m,
			holes = holes,
			isMain = false,
			radius = 8 * S,
			blockR = 8.6 * S,
			hp = perHiveHp,
			cap = zone.cap,
			spawnT = 1.5 + i,
			dead = false,
			armed = false,
		}
		Colliders.addCircle(pos.X, pos.Z, h.blockR, 30)
		table.insert(State.hives, h)
		for _ = 1, 2 + zone.area do
			State.S.Bugs.spawn(Util.pick(zone.roster), Util.ring(pos, 10.5 * S, 17 * S))
		end
	end
	local mpos = Colliders.resolve(layout.mainHivePos, 18 * S)
	mpos = Vector3.new(mpos.X, Ground.at(mpos.X, mpos.Z), mpos.Z)
	local mm = mainHiveModel(mpos)
	mm.Parent = map
	State.mainHive = {
		pos = mpos,
		model = mm,
		isMain = true,
		sealed = true,
		breached = false,
		radius = 15 * S,
		blockR = 12 * S,
		cap = zone.cap,
		spawnT = 0,
		dead = false,
		armed = false,
	}
	Colliders.addCircle(mpos.X, mpos.Z, 12 * S, 60)
	State.set("MainPos", mpos)
	-- roaming swarm across the zone
	for _ = 1, 11 + zone.area * 3 do
		State.S.Bugs.spawn(Util.pick(zone.roster), Util.ring(Vector3.zero, 30 * S, 120 * S))
	end
	Hives.updateObjective()
end

---------------------------------------------------------------- C4
local lastPing: { [any]: number } = {}
function Hives.shellPing(P: any?, h: any)
	if not P then
		return
	end
	local t = os.clock()
	if (lastPing[P] or 0) + 1.4 > t then
		return
	end
	lastPing[P] = t
	PS().toast(P, if h.isMain and h.sealed then "MAIN HIVE SEALED — LEVEL THE MINES FIRST" else "ARMOURED SHELL — PLANT C4 [F]", Config.Colors.Orange)
end

local function targetHive(p: Vector3): any
	local best, bd = nil, math.huge
	local list = State.aliveHives()
	if State.mainHive and not State.mainHive.breached then
		table.insert(list, State.mainHive)
	end
	for _, h in list do
		local d = Util.dist2D(p, h.pos)
		if d < bd then
			bd, best = d, h
		end
	end
	if best and bd < best.radius + 6 * S then
		return best
	end
	return nil
end

function Hives.plant(P: any)
	if State.phase ~= "play" or P.dead then
		return
	end
	local p = PS().pos(P)
	if not p then
		return
	end
	local h = targetHive(p)
	if not h then
		PS().toast(P, "NOTHING TO BREACH HERE", Color3.fromRGB(150, 150, 150))
		return
	end
	if h.armed then
		PS().toast(P, "CHARGE ALREADY SET — GET CLEAR", Config.Colors.Orange)
		return
	end
	if h.isMain and #State.aliveHives() > 0 then
		PS().toast(P, "MAIN HIVE SEALED — LEVEL THE HIVE MINES FIRST", Config.Colors.Danger)
		PS().feed(P, "The seal holds while the mines still feed it")
		return
	end
	if P.c4 <= 0 then
		PS().toast(P, "NO C4 CHARGES — CRAFT MORE AT THE BENCH", Config.Colors.Danger)
		return
	end
	P.c4 -= 1
	PS().sendInventory(P)
	h.armed = true
	h.fuseEnd = PS().now() + Config.C4Fuse
	h.chargeMax = Config.chargeHp(State.area) * (1 + (#PS().alive() - 1) * 0.3)
	h.chargeHp = h.chargeMax
	local dir = Util.flat(p - h.pos)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, 1)
	local cpos = h.pos + dir * (h.radius * 0.8)
	h.c4Pos = Vector3.new(cpos.X, Ground.at(cpos.X, cpos.Z), cpos.Z)
	local c4 = Models.c4(CFrame.lookAt(h.c4Pos + Vector3.new(0, 0.7, 0), h.c4Pos + Vector3.new(0, 0.7, 0) + dir))
	c4.Parent = workspace:FindFirstChild("Map")
	h.c4Model = c4
	State.armedHive = h
	State.set("FuseEnd", h.fuseEnd)
	State.set("ChargeFrac", 1)
	State.set("ArmedPos", h.c4Pos)
	FxRE:FireAllClients("plant", h.c4Pos)
	PS().toastAll("CHARGE ARMED — HOLD THE HIVE FOR " .. Config.C4Fuse .. "s", Config.Colors.Orange)
	PS().feedAll(P.player.DisplayName .. " planted C4 on " .. (if h.isMain then "the MAIN HIVE" else "a hive mine") .. " — the swarm will come for it")
	PS().addXp(P, 50)
	Hives.updateObjective()
end

function Hives.damageCharge(h: any, dmg: number)
	if not h or not h.armed then
		return
	end
	local was = h.chargeHp / h.chargeMax
	h.chargeHp -= dmg
	local frac = h.chargeHp / h.chargeMax
	if was >= 0.5 and frac < 0.5 then
		PS().toastAll("CHARGE AT 50% — CLEAR THEM OFF IT", Config.Colors.Orange)
	elseif was >= 0.25 and frac < 0.25 then
		PS().toastAll("CHARGE FAILING!", Config.Colors.Danger)
	end
	State.set("ChargeFrac", math.max(0, frac))
	if h.chargeHp <= 0 then
		Hives.loseCharge(h)
	end
end

function Hives.loseCharge(h: any)
	h.armed = false
	if h.c4Model then
		h.c4Model:Destroy()
		h.c4Model = nil
	end
	State.armedHive = nil
	State.set("FuseEnd", 0)
	FxRE:FireAllClients("burst", h.c4Pos, Color3.fromRGB(255, 120, 40))
	PS().toastAll("CHARGE DESTROYED — PLANT ANOTHER", Config.Colors.Danger)
	PS().feedAll("The swarm chewed through the charge")
	Hives.updateObjective()
end

local function ringDrop(center: Vector3, r: number): Vector3
	return Util.ring(center, r * 0.4, r)
end

local function destroyHive(h: any)
	h.dead = true
	-- the mound collapses and goes dark
	for _, d in h.model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Beam" or d.Name == "Glow" then
				d:Destroy()
			elseif d.Name == "Hole" then
				d.Color = Color3.fromRGB(30, 30, 24)
				d.Material = Enum.Material.Slate
			else
				d.CFrame = d.CFrame - Vector3.new(0, (d.CFrame.Position.Y - h.pos.Y) * 0.55, 0)
				d.Color = d.Color:Lerp(Color3.fromRGB(20, 20, 16), 0.5)
			end
		end
	end
	for _, P in PS().all() do
		PS().addBounty(P, 40 * State.area)
		PS().addXp(P, 250 * State.area)
	end
	for _ = 1, 5 do
		State.S.Pickups.drop("scrap", ringDrop(h.pos, 5 * S + h.radius))
	end
	for _ = 1, 4 do
		State.S.Pickups.drop("coin", ringDrop(h.pos, 6 * S + h.radius))
	end
	local left = #State.aliveHives()
	if left > 0 then
		PS().toastAll("HIVE MINE LEVELLED — " .. left .. " LEFT", Config.Colors.ChemGreen)
		PS().feedAll("Hive mine levelled. " .. left .. " remaining")
	else
		PS().toastAll("ALL HIVE MINES DOWN — MAIN HIVE EXPOSED", Config.Colors.Orange)
		PS().feedAll("No more reinforcements. The main hive seal is breaking")
		local mh = State.mainHive
		if mh and mh.sealed then
			mh.sealed = false
			local shell = mh.model:FindFirstChild("Shell")
			if shell then
				shell:Destroy()
			end
			local beam = mh.model:FindFirstChild("Beam") :: BasePart?
			if beam then
				beam.Transparency = 0.45
			end
			PS().bannerAll("MAIN HIVE EXPOSED", "FOLLOW THE ORANGE BEACON • PLANT C4 ON IT")
		end
	end
	Hives.updateObjective()
end

local function breachMainHive(h: any)
	h.breached = true
	local core = h.model:FindFirstChild("Core") :: BasePart?
	if core then
		core.Color = Color3.fromRGB(255, 58, 18)
	end
	local beam = h.model:FindFirstChild("Beam")
	if beam then
		beam:Destroy()
	end
	State.bossSpawned = true
	local z = State.zone
	State.S.Bugs.spawn(z.boss, Util.ring(h.pos, 9 * S + h.radius * 0.5, 14 * S + h.radius * 0.5), true)
	FxRE:FireAllClients("bossRoar", h.pos)
	PS().toastAll(z.bossName .. " EMERGES!", Config.Colors.Danger)
	PS().feedAll(z.bossName .. " tears its way out of the main hive")
	PS().bannerAll(z.bossName, "KILL IT")
	Hives.updateObjective()
end

local function detonate(h: any)
	h.armed = false
	if h.c4Model then
		h.c4Model:Destroy()
		h.c4Model = nil
	end
	State.armedHive = nil
	State.set("FuseEnd", 0)
	local R = (if h.isMain then 26 else 20) * S
	FxRE:FireAllClients("c4boom", h.c4Pos or h.pos, R)
	for _, b in table.clone(State.bugs) do
		local d = Util.dist2D(b.pos, h.pos)
		if d < R and not b.isBoss then
			State.S.Bugs.damage(b, 500 * (1 - d / R))
		end
	end
	for _, P in PS().alive() do
		local p = PS().pos(P)
		if p then
			local pd = Util.dist2D(p, h.pos)
			if pd < R * 0.7 then
				PS().hurt(P, math.round(60 * (1 - pd / (R * 0.7))))
				PS().feed(P, "Caught in the blast — stand further back next time")
			end
		end
	end
	if h.isMain then
		breachMainHive(h)
	else
		destroyHive(h)
	end
end

function Hives.tick(_dt: number)
	if State.phase ~= "play" then
		return
	end
	local t = PS().now()
	local live = nil
	local list = table.clone(State.hives)
	if State.mainHive then
		table.insert(list, State.mainHive)
	end
	for _, h in list do
		if h.armed and not h.dead then
			if t >= h.fuseEnd then
				detonate(h)
			elseif not live or h.fuseEnd < live.fuseEnd then
				live = h
			end
		end
	end
	if live ~= State.armedHive then
		State.armedHive = live
		if live then
			State.set("FuseEnd", live.fuseEnd)
			State.set("ArmedPos", live.c4Pos)
			State.set("ChargeFrac", live.chargeHp / live.chargeMax)
		end
	end
end

return Hives
