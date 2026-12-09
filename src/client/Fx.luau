-- One-shot visual effects the server announces (and a few the local player triggers):
-- projectiles, explosions, tracers, electric arcs, shock rings, splats, dust.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Ground = require(Shared.Ground)
local Sound = require(script.Parent.Sound)
local Store = require(script.Parent.Store)
local BugRender = require(script.Parent.BugRender)

local Fx = {}
local S = Config.S
local player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "ClientFx"
folder.Parent = workspace
Fx.folder = folder

Store.shake = { mag = 0, t = 0 }
function Fx.shake(mag: number, dur: number)
	if mag > Store.shake.mag or Store.shake.t <= 0 then
		Store.shake.mag = mag
	end
	Store.shake.t = math.max(Store.shake.t, dur)
end

local function shakeFrom(pos: Vector3, mag: number, radius: number)
	local cam = workspace.CurrentCamera
	local d = (cam.CFrame.Position - pos).Magnitude
	if d < radius then
		Fx.shake(mag * (1 - d / radius), 0.4)
	end
end

local function fade(inst: Instance, dur: number, props: { [string]: any })
	TweenService:Create(inst, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
	task.delay(dur + 0.05, function()
		inst:Destroy()
	end)
end

local function part(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?, transp: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Neon
	if shape then
		p.Shape = shape
	end
	p.Transparency = transp or 0
	p.Parent = folder
	return p
end

function Fx.tracer(a: Vector3, b: Vector3, color: Color3?, width: number?)
	local len = (b - a).Magnitude
	if len < 0.1 then
		return
	end
	local w = width or 0.14
	local p = part(Vector3.new(w, w, len), CFrame.lookAt((a + b) / 2, b), color or Color3.fromRGB(255, 242, 160), Enum.Material.Neon)
	fade(p, 0.08, { Transparency = 1 })
end

function Fx.muzzle(pos: Vector3, color: Color3?)
	local p = part(Vector3.new(1.2, 1.2, 1.2), CFrame.new(pos), color or Color3.fromRGB(255, 220, 120), Enum.Material.Neon, Enum.PartType.Ball)
	local l = Instance.new("PointLight")
	l.Color = color or Color3.fromRGB(255, 200, 100)
	l.Brightness = 3
	l.Range = 14
	l.Parent = p
	fade(p, 0.06, { Transparency = 1, Size = Vector3.new(0.3, 0.3, 0.3) })
end

function Fx.ring(pos: Vector3, radius: number, color: Color3, dur: number?)
	local p = part(Vector3.new(0.3, 2, 2), CFrame.new(pos.X, Ground.floor(pos.X, pos.Z, pos.Y + 0.5) + 0.4, pos.Z) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon, Enum.PartType.Cylinder, 0.15)
	fade(p, dur or 0.5, { Size = Vector3.new(0.3, radius * 2, radius * 2), Transparency = 1 })
end

function Fx.sphere(pos: Vector3, radius: number, color: Color3, dur: number?, mat: Enum.Material?)
	local p = part(Vector3.new(2, 2, 2), CFrame.new(pos), color, mat or Enum.Material.Neon, Enum.PartType.Ball, 0.2)
	fade(p, dur or 0.45, { Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 })
end

function Fx.particles(pos: Vector3, color: Color3, n: number, speed: number, texture: string?, size: number?)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.7
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 0.8), NumberSequenceKeypoint.new(1, 0) })
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Lifetime = NumberRange.new(0.3, 0.8)
	e.Rate = 0
	e.Parent = a
	e:Emit(n)
	task.delay(1.2, function()
		a:Destroy()
	end)
end

function Fx.smoke(pos: Vector3, color: Color3, n: number, size: number)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Transparency = NumberSequence.new(0.3, 1)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size) })
	e.Speed = NumberRange.new(4, 12)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Rate = 0
	e.Parent = a
	e:Emit(n)
	task.delay(2, function()
		a:Destroy()
	end)
end

function Fx.arc(a: Vector3, b: Vector3, color: Color3?)
	-- jagged lightning between two points
	local pts = { a }
	local segs = 5
	for i = 1, segs - 1 do
		local k = i / segs
		table.insert(pts, a:Lerp(b, k) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.2)
	end
	table.insert(pts, b)
	for i = 1, #pts - 1 do
		Fx.tracer(pts[i], pts[i + 1], color or Color3.fromRGB(190, 150, 255), 0.22)
	end
end

local function charOf(pl: Player): Model?
	return pl and pl.Character
end

local function muzzleOf(pl: Player): Vector3?
	local c = charOf(pl)
	local w = c and c:FindFirstChild("HeldWeapon")
	local grip = w and (w :: Model).PrimaryPart
	local att = grip and grip:FindFirstChild("Muzzle") :: Attachment?
	return att and att.WorldPosition
end
Fx.muzzleOf = muzzleOf

---------------------------------------------------------------- projectiles
local projs: { [number]: any } = {}
local PROJ_LOOK = {
	grenade = { Color3.fromRGB(58, 90, 26), 1.0, Enum.Material.Metal },
	raid = { Color3.fromRGB(58, 90, 26), 1.0, Enum.Material.Metal },
	launcher = { Color3.fromRGB(70, 120, 30), 1.2, Enum.Material.Metal },
	glue = { Color3.fromRGB(223, 228, 192), 1.2, Enum.Material.SmoothPlastic },
	acid = { Color3.fromRGB(185, 217, 42), 1.1, Enum.Material.Neon },
	fire = { Color3.fromRGB(255, 106, 31), 1.2, Enum.Material.Neon },
	web = { Color3.fromRGB(205, 184, 255), 1.0, Enum.Material.Neon },
	sting = { Color3.fromRGB(255, 224, 102), 0.6, Enum.Material.Neon },
}

local function spawnProj(id: number, kind: string, pos: Vector3, vel: Vector3, grav: number, ttl: number)
	local look = PROJ_LOOK[kind] or PROJ_LOOK.acid
	local p = part(Vector3.new(look[2], look[2], look[2]), CFrame.new(pos), look[1], look[3], Enum.PartType.Ball)
	if look[3] == Enum.Material.Neon then
		local l = Instance.new("PointLight")
		l.Color = look[1]
		l.Brightness = 1.5
		l.Range = 8
		l.Parent = p
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.3, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.3, 0)
	a1.Parent = p
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(look[1])
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.Lifetime = 0.25
	trail.LightEmission = 0.5
	trail.Parent = p
	projs[id] = { part = p, pos = pos, vel = vel, grav = grav, ttl = ttl }
	if kind == "grenade" or kind == "glue" or kind == "raid" or kind == "launcher" then
		Sound.at(if kind == "launcher" then "launcher" else "throw", pos, 0.1)
	end
end

local function endProj(id: number)
	local p = projs[id]
	if p then
		projs[id] = nil
		p.part:Destroy()
	end
end

RunService.RenderStepped:Connect(function(dt)
	for id, p in projs do
		p.vel -= Vector3.new(0, p.grav * dt, 0)
		p.pos += p.vel * dt
		p.ttl -= dt
		local gy = Ground.floor(p.pos.X, p.pos.Z, p.pos.Y)
		if p.pos.Y < gy + 0.3 then
			p.pos = Vector3.new(p.pos.X, gy + 0.3, p.pos.Z)
			p.vel = Vector3.zero
		end
		p.part.CFrame = CFrame.new(p.pos)
		if p.ttl < -0.5 then
			endProj(id)
		end
	end
	if Store.shake.t > 0 then
		Store.shake.t -= dt
	end
end)

---------------------------------------------------------------- server events
local handlers: { [string]: (...any) -> () } = {}

handlers.proj = spawnProj
handlers.projEnd = endProj

handlers.boom = function(pos: Vector3, color: Color3, radius: number)
	Fx.sphere(pos + Vector3.new(0, 2, 0), radius, color, 0.5)
	Fx.smoke(pos + Vector3.new(0, 2, 0), color, 14, radius * 0.6)
	Fx.particles(pos + Vector3.new(0, 2, 0), color, 20, 30)
	Sound.at("boom", pos, 0.2)
	shakeFrom(pos, 0.5, 90)
end

handlers.c4boom = function(pos: Vector3, radius: number)
	local e = Instance.new("Explosion")
	e.Position = pos + Vector3.new(0, 4, 0)
	e.BlastRadius = 0
	e.BlastPressure = 0
	e.DestroyJointRadiusPercent = 0
	e.Visible = true
	e.Parent = workspace
	Fx.sphere(pos + Vector3.new(0, 6, 0), radius * 0.7, Color3.fromRGB(255, 170, 60), 0.7)
	Fx.ring(pos, radius, Color3.fromRGB(255, 140, 40), 0.7)
	Fx.smoke(pos + Vector3.new(0, 6, 0), Color3.fromRGB(70, 60, 50), 30, radius * 0.5)
	Fx.particles(pos + Vector3.new(0, 4, 0), Color3.fromRGB(255, 180, 60), 50, 60, nil, 1.6)
	local flash = part(Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(0, 10, 0)), Color3.new(1, 1, 1), Enum.Material.Neon, nil, 1)
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 190, 110)
	l.Brightness = 10
	l.Range = 60
	l.Parent = flash
	fade(l, 0.6, { Brightness = 0 })
	task.delay(0.7, function()
		flash:Destroy()
	end)
	Sound.at("boom", pos)
	Sound.at("boss", pos)
	shakeFrom(pos, 1.6, 260)
end

handlers.slam = function(pos: Vector3, radius: number, color: Color3)
	Fx.ring(pos, radius, color, 0.55)
	Fx.particles(pos + Vector3.new(0, 1, 0), Color3.fromRGB(140, 120, 90), 30, 30, "rbxasset://textures/particles/smoke_main.dds", 2)
	Sound.at("boss", pos, 0.2)
	shakeFrom(pos, 1.2, radius * 3)
end

handlers.burst = function(pos: Vector3, color: Color3)
	Fx.particles(pos + Vector3.new(0, 1.5, 0), color, 24, 25)
	Sound.at("squish", pos, 0.3)
end

handlers.splash = function(pos: Vector3, kind: string)
	local c = if kind == "fire" then Color3.fromRGB(255, 110, 40) elseif kind == "web" then Color3.fromRGB(205, 184, 255) else Color3.fromRGB(170, 230, 40)
	Fx.particles(pos + Vector3.new(0, 0.5, 0), c, 10, 14)
	Sound.at("squish", pos, 0.4)
end

handlers.venom = function(pos: Vector3, radius: number)
	Fx.smoke(pos + Vector3.new(0, 2, 0), Color3.fromRGB(150, 90, 255), 30, radius * 0.8)
	Fx.ring(pos, radius, Color3.fromRGB(150, 90, 255), 0.6)
end

handlers.silk = function(pos: Vector3, radius: number)
	Fx.ring(pos, radius, Color3.fromRGB(235, 230, 255), 0.5)
	Fx.smoke(pos + Vector3.new(0, 1, 0), Color3.fromRGB(240, 240, 255), 20, radius * 0.5)
end

handlers.shock = function(pos: Vector3)
	Fx.ring(pos, 10 * S, Color3.fromRGB(150, 100, 255), 0.35)
	Fx.particles(pos + Vector3.new(0, 2, 0), Color3.fromRGB(170, 130, 255), 30, 35)
	Sound.at("zapper", pos, 0.3)
	shakeFrom(pos, 0.3, 40)
end

handlers.gas = function(a: Vector3, b: Vector3)
	Fx.tracer(a, b, Color3.fromRGB(140, 230, 60), 0.3)
	Fx.smoke(b, Color3.fromRGB(140, 230, 60), 4, 3)
end

handlers.tracer = function(a: Vector3, b: Vector3, kind: string?)
	Fx.tracer(a, b)
	Fx.muzzle(a)
	if kind then
		Sound.at(kind, a, 0.15)
	end
end

handlers.shots = function(pl: Player, muzzle: Vector3, ends: { Vector3 }, wid: string)
	local m = muzzleOf(pl) or muzzle
	for _, e in ends do
		Fx.tracer(m, e)
	end
	Fx.muzzle(m)
	Sound.at(wid, m, 0.1)
end

handlers.arcs = function(from: Vector3, pts: { Vector3 }, chain: boolean?)
	local a = from
	for _, p in pts do
		Fx.arc(a, p)
		if chain then
			a = p
		end
	end
	Sound.at("zapper", from, 0.2)
end

handlers.flame = function(pl: Player, muzzle: Vector3, dir: Vector3)
	local m = muzzleOf(pl) or muzzle
	Fx.particles(m + dir * 3, Color3.fromRGB(255, 120, 30), 6, 50, "rbxasset://textures/particles/fire_main.dds", 2)
end

handlers.spray = function(pl: Player, muzzle: Vector3, dir: Vector3)
	local m = muzzleOf(pl) or muzzle
	Fx.particles(m + dir * 2, Color3.fromRGB(160, 230, 50), 4, 34, "rbxasset://textures/particles/smoke_main.dds", 1.4)
end

handlers.swing = function(pl: Player)
	local c = charOf(pl)
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		Sound.at("swatter", hrp.Position, 0.2)
	end
end

handlers.muzzle = function(pl: Player, wid: string)
	local m = muzzleOf(pl)
	if m then
		Fx.muzzle(m)
		Sound.at(wid, m, 0.1)
	end
end

handlers.reload = function(pl: Player)
	local c = charOf(pl)
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		Sound.at("reload", hrp.Position)
	end
end

handlers.dodge = function(pl: Player)
	if pl ~= player then
		Store.emit("dodged", pl)
	end
	local c = charOf(pl)
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		Fx.smoke(hrp.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(150, 130, 100), 10, 3)
		if pl ~= player then
			Sound.at("dodge", hrp.Position)
		end
	end
end

handlers.exo = function(pl: Player, id: string)
	local c = charOf(pl)
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	if id == "shield" then
		Fx.sphere(hrp.Position, 5, Color3.fromRGB(63, 169, 255), 0.4, Enum.Material.ForceField)
	elseif id == "wings" or id == "hopper" then
		Fx.smoke(hrp.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(160, 140, 110), 16, 4)
		Sound.at("dodge", hrp.Position)
	end
end

handlers.slash = function(_pl: Player, pos: Vector3, look: Vector3)
	for i = -2, 2 do
		local d = Vector3.new(look.X * math.cos(i * 0.3) - look.Z * math.sin(i * 0.3), 0, look.X * math.sin(i * 0.3) + look.Z * math.cos(i * 0.3))
		Fx.tracer(pos + Vector3.new(0, 1, 0) + d * 3, pos + Vector3.new(0, 1.5 + i * 0.4, 0) + d * 16, Color3.fromRGB(185, 255, 90), 0.4)
	end
	Sound.at("slash", pos)
	shakeFrom(pos, 0.4, 30)
end

handlers.plant = function(pos: Vector3)
	Sound.at("plant", pos)
	Fx.ring(pos, 8, Color3.fromRGB(255, 140, 26), 0.6)
end

handlers.bossRoar = function(pos: Vector3)
	Sound.play("boss")
	Fx.ring(pos, 60, Color3.fromRGB(255, 90, 30), 1.0)
	shakeFrom(pos, 1.5, 600)
end

handlers.rage = function(id: number)
	local p = BugRender.position(id)
	if p then
		Fx.ring(p, 30, Color3.fromRGB(255, 60, 20), 0.8)
		Sound.at("boss", p)
		shakeFrom(p, 1.0, 300)
	end
end

handlers.bite = function(id: number)
	BugRender.lunge(id)
end

handlers.freeze = function(dur: number)
	Store.emit("freeze", dur)
end

handlers.pickup = function(kind: string)
	Sound.play(if kind == "coin" then "coin" else "pickup", 0.1)
end

handlers.hitmark = function(n: number)
	Store.emit("hitmark", n)
end

Net.get("Fx").OnClientEvent:Connect(function(kind: string, ...)
	local h = handlers[kind]
	if h then
		h(...)
	end
end)

return Fx
