-- Builds and animates the bug models from the server's packed snapshots.
-- Positions are interpolated ~120ms behind real time so movement is smooth even at a
-- 15 Hz snapshot rate. Legs and wings are driven procedurally through Motor6D.Transform.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Sound = require(script.Parent.Sound)

local BugRender = {}
local player = Players.LocalPlayer

local INTERP = 0.12
local REC = 19

local folder = Instance.new("Folder")
folder.Name = "ClientBugs"
folder.Parent = workspace
BugRender.folder = folder

local corpses = Instance.new("Folder")
corpses.Name = "ClientCorpses"
corpses.Parent = workspace

type Sample = { t: number, pos: Vector3, yaw: number }
type Bug = {
	id: number,
	type: string,
	isBoss: boolean,
	rig: any,
	samples: { Sample },
	flags: number,
	hp: number,
	lastHp: number,
	barT: number,
	flashT: number,
	speed: number,
	wob: number,
	lastPos: Vector3,
	bar: BillboardGui?,
	fill: Frame?,
	scanMark: BillboardGui?,
	lunge: number,
}

local bugs: { [number]: Bug } = {}
BugRender.bugs = bugs

---------------------------------------------------------------- health bars
local function makeBar(b: Bug)
	local root = b.rig.root
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(if b.isBoss then 0 else 60, 7)
	g.StudsOffsetWorldSpace = Vector3.new(0, 3 + b.rig.model:GetExtentsSize().Y, 0)
	g.AlwaysOnTop = false
	g.MaxDistance = 160
	g.Enabled = false
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(15, 12, 10)
	bg.BorderSizePixel = 0
	bg.Parent = g
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 120, 40)
	fill.BorderSizePixel = 0
	fill.Parent = bg
	g.Adornee = root
	g.Parent = root
	b.bar = g
	b.fill = fill
end

local function makeScanMark(b: Bug)
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(14, 14)
	g.AlwaysOnTop = true
	g.MaxDistance = 70 * Config.S
	g.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	local d = Instance.new("Frame")
	d.Size = UDim2.fromScale(0.7, 0.7)
	d.Position = UDim2.fromScale(0.15, 0.15)
	d.Rotation = 45
	d.BackgroundColor3 = Color3.fromRGB(255, 70, 50)
	d.BorderSizePixel = 0
	d.Parent = g
	g.Adornee = b.rig.root
	g.Parent = b.rig.root
	b.scanMark = g
end

---------------------------------------------------------------- spawn / remove
local function create(id: number, typeIdx: number, flags: number, scale: number): Bug
	local typeId = Config.BugTypeList[typeIdx] or "worker"
	local isBoss = bit32.band(flags, 1) ~= 0
	local rig = Models.bug(typeId, isBoss, scale)
	rig.model:SetAttribute("BugId", id)
	rig.model.Parent = folder
	local b: Bug = {
		id = id,
		type = typeId,
		isBoss = isBoss,
		rig = rig,
		samples = {},
		flags = flags,
		hp = 1,
		lastHp = 1,
		barT = 0,
		flashT = 0,
		speed = 0,
		wob = math.random() * 6,
		lastPos = Vector3.zero,
		lunge = 0,
	}
	makeBar(b)
	makeScanMark(b)
	bugs[id] = b
	return b
end

local function remove(b: Bug)
	bugs[b.id] = nil
	b.rig.model:Destroy()
end

function BugRender.clear()
	for _, b in bugs do
		remove(b)
	end
	corpses:ClearAllChildren()
end

-- find the bug id behind a raycast hit
function BugRender.idFromPart(part: Instance?): number?
	while part and part ~= folder do
		local id = part:GetAttribute("BugId")
		if id then
			return id
		end
		part = part.Parent
	end
	return nil
end

function BugRender.flash(id: number)
	local b = bugs[id]
	if b then
		b.flashT = 0.07
		b.barT = 3
	end
end

function BugRender.position(id: number): Vector3?
	local b = bugs[id]
	return b and b.rig.root.Position
end

---------------------------------------------------------------- network
Net.get("BugSnap").OnClientEvent:Connect(function(buf: buffer)
	local n = buffer.readu16(buf, 0)
	local t = os.clock()
	local seen = {}
	local off = 6
	for _ = 1, n do
		local id = buffer.readu16(buf, off)
		local typeIdx = buffer.readu8(buf, off + 2)
		local flags = buffer.readu8(buf, off + 3)
		local x = buffer.readf32(buf, off + 4)
		local y = buffer.readf32(buf, off + 8)
		local z = buffer.readf32(buf, off + 12)
		local yaw = buffer.readu8(buf, off + 16) / 255 * math.pi * 2
		local hp = buffer.readu8(buf, off + 17) / 255
		local scale = buffer.readu8(buf, off + 18) / 20
		off += REC
		seen[id] = true
		local b = bugs[id]
		if not b then
			b = create(id, typeIdx, flags, scale)
		end
		b.flags = flags
		if hp < b.hp - 0.001 then
			b.barT = 3
			b.flashT = math.max(b.flashT, 0.05)
		end
		b.hp = hp
		local s = b.samples
		table.insert(s, { t = t, pos = Vector3.new(x, y, z), yaw = yaw })
		if #s > 5 then
			table.remove(s, 1)
		end
	end
	for id, b in bugs do
		if not seen[id] then
			remove(b)
		end
	end
end)

local function splat(pos: Vector3, size: number, color: Color3)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.15, size, size)
	p.CFrame = CFrame.new(pos.X, 0.1, pos.Z) * CFrame.Angles(0, math.random() * 6, math.pi / 2)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.25
	p.CastShadow = false
	p.Parent = corpses
	TweenService:Create(p, TweenInfo.new(6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	task.delay(6.2, function()
		p:Destroy()
	end)
end
BugRender.splat = splat

local function gore(pos: Vector3, scale: number)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos + Vector3.new(0, 1, 0)
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(150, 255, 40), Color3.fromRGB(70, 140, 10))
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * scale), NumberSequenceKeypoint.new(1, 0) })
	e.Speed = NumberRange.new(10, 24)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Acceleration = Vector3.new(0, -60, 0)
	e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Rate = 0
	e.Parent = a
	e:Emit(math.floor(18 * math.min(3, scale)))
	task.delay(1.5, function()
		a:Destroy()
	end)
end
BugRender.gore = gore

Net.get("BugDied").OnClientEvent:Connect(function(id: number, pos: Vector3, _type: string, isBoss: boolean, scale: number)
	local b = bugs[id]
	local corpsePos = pos
	if b then
		bugs[id] = nil
		local m = b.rig.model
		corpsePos = b.rig.root.Position
		if b.bar then
			b.bar:Destroy()
		end
		if b.scanMark then
			b.scanMark:Destroy()
		end
		-- flip it belly-up, curl the legs, let it fade
		m.Parent = corpses
		b.rig.root.CFrame = b.rig.root.CFrame * CFrame.new(0, 0.6 * scale, 0) * CFrame.Angles(0, 0, math.pi)
		for _, leg in b.rig.legs do
			leg.Transform = CFrame.Angles(0, 0, -(leg:GetAttribute("Side") or 1) * 0.8)
		end
		for _, p in b.rig.parts do
			p.Color = p.Color:Lerp(Color3.fromRGB(30, 28, 20), 0.4)
		end
		task.delay(4, function()
			for _, p in b.rig.parts do
				if p.Parent then
					TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1 }):Play()
				end
			end
			task.delay(1.3, function()
				m:Destroy()
			end)
		end)
	end
	splat(corpsePos, (if isBoss then 18 else 4) * math.max(1, scale * 0.6), Color3.fromRGB(120, 230, 30))
	gore(corpsePos, scale)
	Sound.at(if isBoss then "boss" else "kill", corpsePos, 0.3)
end)

---------------------------------------------------------------- per-frame
local FREEZE = Color3.fromRGB(160, 220, 255)
local BURN = Color3.fromRGB(255, 120, 40)
local GLUE = Color3.fromRGB(235, 232, 200)
local RAGE = Color3.fromRGB(255, 60, 20)

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	local rt = now - INTERP
	local scanning = player:GetAttribute("ExoScan") == true
	for _, b in bugs do
		local s = b.samples
		if #s == 0 then
			continue
		end
		-- interpolate between the two samples around render time
		local pos, yaw = s[#s].pos, s[#s].yaw
		for i = #s - 1, 1, -1 do
			local a, c = s[i], s[i + 1]
			if a.t <= rt then
				local k = math.clamp((rt - a.t) / math.max(1e-3, c.t - a.t), 0, 1)
				pos = a.pos:Lerp(c.pos, k)
				local dy = (c.yaw - a.yaw + math.pi) % (math.pi * 2) - math.pi
				yaw = a.yaw + dy * k
				break
			elseif i == 1 then
				pos, yaw = a.pos, a.yaw
			end
		end
		local moved = (pos - b.lastPos).Magnitude
		b.lastPos = pos
		b.speed = b.speed + (moved / math.max(dt, 1e-3) - b.speed) * math.min(1, dt * 8)
		local frozen = bit32.band(b.flags, 2) ~= 0
		if not frozen then
			b.wob += dt * (4 + b.speed * 0.9)
		end
		local bob = if b.rig.wings[1] then math.sin(now * 3 + b.id) * 0.6 else math.abs(math.sin(b.wob)) * 0.12
		local lungeOff = 0
		if b.lunge > 0 then
			b.lunge -= dt
			lungeOff = math.sin((1 - b.lunge / 0.25) * math.pi) * 1.6
		end
		b.rig.root.CFrame = CFrame.new(pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -lungeOff)

		-- legs: alternating tripod gait, scaled by speed
		local amp = math.clamp(b.speed / 14, 0.1, 0.55)
		if frozen then
			amp = 0
		end
		for _, leg in b.rig.legs do
			local ph = leg:GetAttribute("Phase") or 0
			local side = leg:GetAttribute("Side") or 1
			local sw = math.sin(b.wob * 1.6 + ph)
			leg.Transform = CFrame.Angles(0, sw * amp, side * math.max(0, math.cos(b.wob * 1.6 + ph)) * amp * 0.6)
		end
		for _, w in b.rig.wings do
			local side = w:GetAttribute("Side") or 1
			w.Transform = if frozen then CFrame.new() else CFrame.Angles(0, 0, side * math.sin(now * 45 + b.id) * 0.7)
		end

		-- status tint / hit flash
		local tint: Color3? = nil
		if b.flashT > 0 then
			b.flashT -= dt
			tint = Color3.new(1, 1, 1)
		elseif frozen then
			tint = FREEZE
		elseif bit32.band(b.flags, 16) ~= 0 and (now * 8) % 1 < 0.5 then
			tint = BURN
		elseif bit32.band(b.flags, 8) ~= 0 then
			tint = GLUE
		elseif bit32.band(b.flags, 4) ~= 0 and (now * 3) % 1 < 0.3 then
			tint = RAGE
		end
		if tint ~= b.rig.tinted then
			b.rig.tinted = tint
			for i, p in b.rig.parts do
				if p.Material ~= Enum.Material.Neon then
					p.Color = if tint then b.rig.colors[i]:Lerp(tint, 0.65) else b.rig.colors[i]
				end
			end
		end

		-- health bar
		if b.bar and b.fill then
			if b.barT > 0 then
				b.barT -= dt
			end
			local show = (b.barT > 0 or scanning) and b.hp < 0.999 and not b.isBoss
			b.bar.Enabled = show
			if show then
				b.fill.Size = UDim2.fromScale(b.hp, 1)
			end
		end
		if b.scanMark then
			b.scanMark.Enabled = scanning
		end
	end
end)

function BugRender.lunge(id: number)
	local b = bugs[id]
	if b then
		b.lunge = 0.25
	end
end

return BugRender
