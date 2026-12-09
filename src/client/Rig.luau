-- Procedural upper-body pose for every exterminator on screen: both arms up on the
-- weapon, torso pitched with the aim, a swatter/throw swing, and the dodge roll.
-- Runs after the default Animate script so walking legs still animate.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Controls = require(script.Parent.Controls)
local Store = require(script.Parent.Store)

local player = Players.LocalPlayer
local Rig = {}

local rollStart: { [Player]: number } = {}
local ROLL = 0.42

function Rig.otherDodged(pl: Player)
	rollStart[pl] = os.clock()
end
Store.on("dodged", Rig.otherDodged)

local function motor(c: Model, part: string, name: string): Motor6D?
	local p = c:FindFirstChild(part)
	return p and p:FindFirstChild(name) :: Motor6D?
end

local function pose(pl: Player, c: Model, isLocal: boolean)
	local hum = c:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local rs = motor(c, "RightUpperArm", "RightShoulder")
	local ls = motor(c, "LeftUpperArm", "LeftShoulder")
	local le = motor(c, "LeftLowerArm", "LeftElbow")
	local re = motor(c, "RightLowerArm", "RightElbow")
	local waist = motor(c, "UpperTorso", "Waist")
	local root = motor(c, "LowerTorso", "Root")
	if not (rs and ls and waist) then
		return
	end
	local pitch = (if isLocal then c:GetAttribute("LocalPitch") else c:GetAttribute("AimPitch")) or 0
	local wid = c:GetAttribute("WeaponId")
	local swing = if isLocal then Controls.swingT else 0
	local twoHanded = wid ~= "pistol" and wid ~= "swatter" and wid ~= "grenade" and wid ~= "glue"

	waist.Transform = CFrame.Angles(pitch * 0.35, 0, 0)
	local armPitch = math.pi / 2 + pitch * 0.65
	if swing > 0 and (wid == "swatter" or wid == "grenade" or wid == "glue") then
		-- overhead chop / overhand throw
		local k = 1 - swing / 0.3
		rs.Transform = CFrame.Angles(0, 0.2, 0) * CFrame.Angles(math.pi * (1.1 - k * 0.9) + pitch * 0.5, 0, 0)
	else
		local recoil = if isLocal then Controls.recoil * 0.25 else 0
		rs.Transform = CFrame.Angles(0, 0.12, 0) * CFrame.Angles(armPitch + recoil, 0, 0)
	end
	if re then
		re.Transform = CFrame.Angles(0.15, 0, 0)
	end
	if twoHanded then
		ls.Transform = CFrame.Angles(0, -0.8, 0) * CFrame.Angles(armPitch - 0.1, 0, 0)
		if le then
			le.Transform = CFrame.Angles(0.55, 0, 0)
		end
	end

	-- dodge roll: tuck and tumble around the hips
	local rt = 0
	local dir: Vector3? = nil
	if isLocal and Controls.dodgeT > 0 then
		rt = 1 - Controls.dodgeT / ROLL
		dir = Controls.dodgeDir
	elseif rollStart[pl] then
		rt = (os.clock() - rollStart[pl]) / ROLL
		if rt > 1 then
			rollStart[pl] = nil
			rt = 0
		else
			local hrp = c:FindFirstChild("HumanoidRootPart") :: BasePart?
			local v = hrp and hrp.AssemblyLinearVelocity
			dir = if v and Vector3.new(v.X, 0, v.Z).Magnitude > 1 then Vector3.new(v.X, 0, v.Z).Unit else nil
		end
	end
	if root and rt > 0 and rt < 1 and dir then
		local hrp = c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local ld = hrp.CFrame:VectorToObjectSpace(dir)
			local axis = Vector3.new(-ld.Z, 0, ld.X)
			if axis.Magnitude > 0.01 then
				local ang = rt * math.pi * 2
				root.Transform = CFrame.new(0, -1.3 * math.sin(rt * math.pi), 0) * CFrame.fromAxisAngle(axis.Unit, -ang)
			end
		end
	end
end

RunService.PreSimulation:Connect(function()
	for _, pl in Players:GetPlayers() do
		local c = pl.Character
		if c and c:FindFirstChild("HeldWeapon") then
			pose(pl, c, pl == player)
		end
	end
end)

return Rig
