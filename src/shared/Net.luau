-- Named remotes. The server creates them on boot; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local RELIABLE = {
	-- client -> server
	"Fire", -- weapon fired (slot, aim data, client-side hits)
	"Reload",
	"Equip", -- switch weapon
	"Dodge",
	"Exo", -- use an exo-limb ability (slot)
	"PlantC4",
	"Action", -- store / bench / exo bay / rack / mission flow requests
	-- server -> client
	"BugSnap", -- packed bug snapshot (buffer)
	"BugDied",
	"Fx", -- one-shot visual effects
	"Toast",
	"Feed",
	"Banner",
	"Inventory", -- ammo, counts, loadout
	"Profile", -- persistent data: exo limbs owned, upgrades, level
	"ExoMove", -- movement impulse from wings / grasshopper legs
	"Screen", -- mission complete / failed / KIA overlays
}
local UNRELIABLE = {
	"Aim", -- client -> server: aim pitch + ADS, for other players' arm poses
}

local folder: Folder

if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, n in RELIABLE do
		local r = Instance.new("RemoteEvent")
		r.Name = n
		r.Parent = folder
	end
	for _, n in UNRELIABLE do
		local r = Instance.new("UnreliableRemoteEvent")
		r.Name = n
		r.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Net.get(name: string): any
	return folder:WaitForChild(name)
end

return Net
