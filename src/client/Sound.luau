-- Sound effects. The prototype synthesised its audio; Roblox needs sound assets, so this
-- uses sounds that ship with every Roblox client (rbxasset://) as stand-ins.
-- To use better sounds: find them in the Creator Store (Toolbox > Audio), copy the
-- asset id, and replace the entry below with "rbxassetid://<id>". Nothing else changes.
local SoundService = game:GetService("SoundService")

local Sound = {}

Sound.Ids = {
	pistol = { "rbxasset://sounds/paintball.wav", 0.9, 0.55 },
	rifle = { "rbxasset://sounds/paintball.wav", 0.75, 0.45 },
	shotgun = { "rbxasset://sounds/Rocket shot.wav", 1.6, 0.5 },
	launcher = { "rbxasset://sounds/Launching rocket.wav", 1.2, 0.5 },
	sprayer = { "rbxasset://sounds/Rocket whoosh 01.wav", 2.2, 0.18 },
	zapper = { "rbxasset://sounds/electronicpingshort.wav", 0.5, 0.6 },
	swatter = { "rbxasset://sounds/swordslash.wav", 1.0, 0.6 },
	throw = { "rbxasset://sounds/swordlunge.wav", 1.3, 0.5 },
	turret = { "rbxasset://sounds/paintball.wav", 1.1, 0.3 },
	squish = { "rbxasset://sounds/splat.wav", 1.0, 0.55 },
	kill = { "rbxasset://sounds/splat.wav", 0.7, 0.8 },
	boom = { "rbxasset://sounds/collide.wav", 0.5, 1.0 },
	pickup = { "rbxasset://sounds/electronicpingshort.wav", 1.6, 0.35 },
	coin = { "rbxasset://sounds/electronicpingshort.wav", 2.2, 0.25 },
	reload = { "rbxasset://sounds/clickfast.wav", 0.8, 0.6 },
	ui = { "rbxasset://sounds/button.wav", 1.0, 0.5 },
	hurt = { "rbxasset://sounds/collide.wav", 1.4, 0.5 },
	dodge = { "rbxasset://sounds/Rocket whoosh 01.wav", 1.5, 0.45 },
	beep = { "rbxasset://sounds/electronicpingshort.wav", 2.6, 0.3 },
	plant = { "rbxasset://sounds/switch.wav", 1.0, 0.7 },
	boss = { "rbxasset://sounds/collide.wav", 0.25, 1.0 },
	slash = { "rbxasset://sounds/swordslash.wav", 0.8, 0.8 },
	jump = { "rbxasset://sounds/action_jump.mp3", 1.0, 0.5 },
}

local muted = false
local cache: { [string]: Sound } = {}

function Sound.setMuted(m: boolean)
	muted = m
end
function Sound.isMuted(): boolean
	return muted
end

local function base(name: string): Sound?
	local entry = Sound.Ids[name]
	if not entry then
		return nil
	end
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = entry[1]
		s.PlaybackSpeed = entry[2]
		s.Volume = entry[3]
		s.Parent = SoundService
		cache[name] = s
	end
	return s
end

-- 2D one-shot (UI, own weapon)
function Sound.play(name: string, pitchJitter: number?)
	if muted then
		return
	end
	local s = base(name)
	if not s then
		return
	end
	local c = s:Clone()
	if pitchJitter then
		c.PlaybackSpeed *= 1 + (math.random() - 0.5) * pitchJitter
	end
	c.Parent = SoundService
	c:Play()
	c.Ended:Once(function()
		c:Destroy()
	end)
	task.delay(4, function()
		if c.Parent then
			c:Destroy()
		end
	end)
end

-- 3D one-shot at a world position
function Sound.at(name: string, pos: Vector3, pitchJitter: number?)
	if muted then
		return
	end
	local s = base(name)
	if not s then
		return
	end
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local c = s:Clone()
	c.RollOffMaxDistance = 400
	c.RollOffMinDistance = 20
	if pitchJitter then
		c.PlaybackSpeed *= 1 + (math.random() - 0.5) * pitchJitter
	end
	c.Parent = a
	c:Play()
	task.delay(4, function()
		a:Destroy()
	end)
end

return Sound
