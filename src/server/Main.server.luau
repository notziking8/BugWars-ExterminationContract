-- Bug Wars — server entry point. Wires the services together and runs the frame loop.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Services = script.Parent:WaitForChild("Services")
local State = require(Services.State)

-- remotes must exist before anything connects to them
require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Net"))

local reg = State.S
reg.Players = require(Services.PlayerService)
reg.Bugs = require(Services.Bugs)
reg.Hives = require(Services.Hives)
reg.Hazards = require(Services.Hazards)
reg.Pickups = require(Services.Pickups)
reg.Gear = require(Services.Gear)
reg.Combat = require(Services.Combat)
reg.Economy = require(Services.Economy)
reg.Director = require(Services.Director)

Players.CharacterAutoLoads = false

reg.Combat.init()
reg.Economy.init()
reg.Director.init()
reg.Players.init()

-- one fixed order every frame: players (resets shield-gen flags) -> gear (sets them)
-- -> bugs (attack players) -> hazards -> hives -> pickups -> director
RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	if State.phase == "loading" then
		return
	end
	reg.Players.tick(dt)
	reg.Gear.tick(dt)
	reg.Bugs.tick(dt)
	reg.Hazards.tick(dt)
	reg.Hives.tick(dt)
	reg.Pickups.tick(dt)
	reg.Director.tick(dt)
end)
