-- Shared server state + the replicated GameState attributes the HUD reads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local State = {}

-- run flow: "loading" | "play" | "salvage" | "complete" | "failed"
State.phase = "loading"
State.area = 1
State.zone = nil :: any
State.layout = nil :: any

State.bugs = {} :: { any }
State.bugById = {} :: { [number]: any }
State.hives = {} :: { any }
State.mainHive = nil :: any
State.boss = nil :: any
State.bossSpawned = false
State.armedHive = nil :: any
State.freezeT = 0
State.salvageT = 0
State.zoneStartT = 0

-- registry so services can call each other without circular requires
State.S = {} :: { [string]: any }

-- replicated values the HUD reads (attributes on ReplicatedStorage.GameState)
local gs = Instance.new("Configuration")
gs.Name = "GameState"
gs.Parent = ReplicatedStorage
State.gs = gs

function State.set(name: string, value: any)
	if gs:GetAttribute(name) ~= value then
		gs:SetAttribute(name, value)
	end
end

function State.aliveHives(): { any }
	local out = {}
	for _, h in State.hives do
		if not h.dead then
			table.insert(out, h)
		end
	end
	return out
end

function State.inSafeZone(p: Vector3): boolean
	local L = State.layout
	if not L then
		return false
	end
	local dx, dz = p.X - L.safe.pos.X, p.Z - L.safe.pos.Z
	return dx * dx + dz * dz < L.safe.r * L.safe.r
end

return State
