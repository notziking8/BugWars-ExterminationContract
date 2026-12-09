-- Projectiles and ground hazards: grenades, launcher canisters, glue traps, raid shots
-- (player side) and acid / fire / web / stinger globs (bug side), plus the pools,
-- glue pads and toxin clouds they leave behind.
-- Projectiles are simulated here and drawn by clients from an Fx message that carries
-- the same launch state, so both sides fly the same arc.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Ground = require(Shared.Ground)
local State = require(script.Parent.State)

local Hazards = {}
local S = Config.S
local GRAV = 20 * S -- prototype gravity for lobbed things (m/s^2 -> studs/s^2)

local FxRE = Net.get("Fx")

local projectiles = {}
local patches = {}
local glue = {}
local clouds = {}
local nextPid = 1

local folder: Folder
local function fx(): Folder
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "Hazards"
		folder.Parent = workspace
	end
	return folder
end

local function PS()
	return State.S.Players
end
local function Bugs()
	return State.S.Bugs
end

---------------------------------------------------------------- spawners
local function launch(kind: string, pos: Vector3, vel: Vector3, grav: boolean, ttl: number, data: any)
	local p = { id = nextPid, kind = kind, pos = pos, vel = vel, grav = grav, ttl = ttl }
	nextPid += 1
	for k, v in data do
		p[k] = v
	end
	table.insert(projectiles, p)
	FxRE:FireAllClients("proj", p.id, kind, pos, vel, grav and GRAV or 0, ttl)
	return p
end

-- player-thrown things. kind: grenade | launcher | glue | raid
function Hazards.playerProjectile(P: any, kind: string, origin: Vector3, dir: Vector3)
	local speed, up = 22, 6
	if kind == "launcher" then
		speed, up = 30, 4.5
	elseif kind == "glue" then
		speed, up = 20, 4
	elseif kind == "raid" then
		speed, up = 24, 6
	end
	launch(kind, origin, dir.Unit * speed * S + Vector3.new(0, up * S, 0), true, if kind == "grenade" then 4 else 3.2, { owner = P, friendly = true })
end

-- bug globs. kind: acid | fire | web | sting
function Hazards.bugProjectile(kind: string, origin: Vector3, vel: Vector3, dmg: number, grav: boolean)
	launch(kind, origin, vel, grav, if kind == "sting" then 2.2 else 3.2, { dmg = dmg, friendly = false })
end

function Hazards.patch(pos: Vector3, radius: number, ttl: number, kind: string, friendly: boolean, owner: any?)
	local color = if kind == "fire" then Color3.fromRGB(255, 90, 31) else Color3.fromRGB(168, 224, 42)
	local gy = Ground.floor(pos.X, pos.Z, pos.Y + 0.5)
	local part = Build.cyl(fx(), 0.25, radius * 2, CFrame.new(pos.X, gy + 0.12, pos.Z), color, Enum.Material.Neon, { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 0.35 })
	if kind == "fire" then
		local f = Instance.new("Fire")
		f.Size = radius * 0.8
		f.Heat = 4
		f.Parent = part
	end
	table.insert(patches, { pos = Vector3.new(pos.X, gy, pos.Z), radius = radius, ttl = ttl, max = ttl, kind = kind, friendly = friendly, owner = owner, part = part, dps = if kind == "fire" then 11 else 9 })
end

function Hazards.gluePad(pos: Vector3)
	local r = 3.4 * S
	local gy = Ground.floor(pos.X, pos.Z, pos.Y + 0.5)
	local part = Build.cyl(fx(), 0.3, r * 2, CFrame.new(pos.X, gy + 0.14, pos.Z), Color3.fromRGB(232, 228, 184), Enum.Material.SmoothPlastic, { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 0.25 })
	table.insert(glue, { pos = Vector3.new(pos.X, gy, pos.Z), radius = r, ttl = 14, part = part })
	PS().feedAll("Glue trap set")
end

-- RAID chemical cloud: the prototype's spawnCloud()
function Hazards.cloud(pos: Vector3, P: any?)
	local mult = if P then P.dmgMult else 1
	for _, b in Bugs().inRadius(pos, 6 * S) do
		Bugs().damage(b, 90 * mult, nil, P)
	end
	for _, h in State.aliveHives() do
		if Util.dist2D(h.pos, pos) < 10 * S then
			State.S.Hives.shellPing(P, h)
		end
	end
	local part = Build.ball(fx(), 4 * S, CFrame.new(pos.X, Ground.floor(pos.X, pos.Z, pos.Y + 0.5) + 1.2 * S, pos.Z), Color3.fromRGB(124, 252, 0), Enum.Material.ForceField, { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	table.insert(clouds, { pos = pos, ttl = 5, part = part, owner = P })
	FxRE:FireAllClients("boom", pos, Color3.fromRGB(124, 252, 0), 6 * S)
end

function Hazards.clearAll()
	table.clear(projectiles)
	table.clear(patches)
	table.clear(glue)
	table.clear(clouds)
	if folder then
		folder:ClearAllChildren()
	end
end

---------------------------------------------------------------- impact
local function impact(p: any, hitPlayer: any?)
	if p.friendly then
		if p.kind == "glue" then
			Hazards.gluePad(p.pos)
		else
			Hazards.cloud(Vector3.new(p.pos.X, Ground.floor(p.pos.X, p.pos.Z, p.pos.Y + 0.5), p.pos.Z), p.owner)
		end
	else
		if hitPlayer then
			PS().hurt(hitPlayer, p.dmg)
			if p.kind == "web" then
				hitPlayer.webUntil = PS().now() + 2.5
				hitPlayer.player:SetAttribute("WebUntil", hitPlayer.webUntil)
				PS().toast(hitPlayer, "WEBBED — SLOWED", Color3.fromRGB(205, 184, 255))
			end
		end
		if p.kind == "acid" then
			Hazards.patch(p.pos, 2.6 * S, 5, "acid", false)
		elseif p.kind == "fire" then
			Hazards.patch(p.pos, 3.4 * S, 5, "fire", false)
		end
		FxRE:FireAllClients("splash", p.pos, p.kind)
	end
	FxRE:FireAllClients("projEnd", p.id)
end

---------------------------------------------------------------- per-frame
function Hazards.tick(dt: number)
	local t = PS().now()
	-- projectiles
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		if p.grav then
			p.vel -= Vector3.new(0, GRAV * dt, 0)
		end
		p.pos += p.vel * dt
		p.ttl -= dt
		local done, hitP = false, nil
		if p.friendly then
			-- burst on contact with a bug (grenades that hit something pop early)
			if p.kind ~= "glue" then
				for _, b in State.bugs do
					local bp = b.pos + Vector3.new(0, b.y + b.radius * 0.4, 0)
					if (bp - p.pos).Magnitude < b.radius then
						done = true
						break
					end
				end
			end
		else
			for _, P in PS().alive() do
				local pp = PS().pos(P)
				if pp and (pp - p.pos).Magnitude < 1.4 * S then
					done, hitP = true, P
					break
				end
			end
		end
		-- lands on whatever floor is under it: ground, a storey, a roof or the basement
		local gy = Ground.floor(p.pos.X, p.pos.Z, p.pos.Y)
		if p.pos.Y <= gy + 0.4 then
			p.pos = Vector3.new(p.pos.X, gy + 0.2, p.pos.Z)
			if p.grav then
				done = true
			end
		end
		if done or p.ttl <= 0 then
			table.remove(projectiles, i)
			if done or p.friendly then
				impact(p, hitP)
			else
				FxRE:FireAllClients("projEnd", p.id)
			end
		end
	end

	-- pools of acid / fire
	for i = #patches, 1, -1 do
		local fp = patches[i]
		fp.ttl -= dt
		if fp.part then
			fp.part.Transparency = 1 - 0.65 * math.min(1, fp.ttl / 1.2)
		end
		if fp.friendly then
			for _, b in table.clone(State.bugs) do
				if not b.flies and Util.dist2D(b.pos, fp.pos) < fp.radius + b.radius * 0.3 then
					Bugs().damage(b, 55 * dt, nil, fp.owner)
				end
			end
		else
			for _, P in PS().alive() do
				local pp = PS().pos(P)
				if pp and pp.Y - fp.pos.Y < 9 and Util.dist2D(pp, fp.pos) < fp.radius then
					PS().hurt(P, fp.dps * (if P.exoFilter then 0.25 else 1) * dt)
				end
			end
		end
		if fp.ttl <= 0 then
			if fp.part then
				fp.part:Destroy()
			end
			table.remove(patches, i)
		end
	end

	-- glue pads root anything that walks in
	for i = #glue, 1, -1 do
		local g = glue[i]
		g.ttl -= dt
		g.part.Transparency = 1 - 0.75 * math.min(1, g.ttl / 2)
		for _, b in State.bugs do
			if not b.flies and Util.dist2D(b.pos, g.pos) < g.radius then
				b.stunT = math.max(b.stunT, 0.25)
				b.glued = math.max(b.glued, 0.4)
			end
		end
		if g.ttl <= 0 then
			g.part:Destroy()
			table.remove(glue, i)
		end
	end

	-- lingering toxin clouds swell and fade, still stinging what is inside
	for i = #clouds, 1, -1 do
		local c = clouds[i]
		c.ttl -= dt
		local k = 1 - c.ttl / 5
		local d = (4 + k * 8) * S
		c.part.Size = Vector3.new(d, d, d)
		c.part.Transparency = math.min(1, 0.1 + k * 0.9)
		for _, b in table.clone(State.bugs) do
			if Util.dist2D(b.pos, c.pos) < d / 2 then
				Bugs().damage(b, 12 * dt * (if c.owner then c.owner.dmgMult else 1), nil, c.owner)
			end
		end
		if c.ttl <= 0 then
			c.part:Destroy()
			table.remove(clouds, i)
		end
	end
	local _ = t
end

return Hazards
