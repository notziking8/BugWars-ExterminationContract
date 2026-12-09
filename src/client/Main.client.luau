-- Bug Wars — client entry point.
local Client = script.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- follow the server's map so effects and projectiles land on the real ground
local Ground = require(ReplicatedStorage:WaitForChild("Shared").Ground)
local GS = ReplicatedStorage:WaitForChild("GameState")
local function syncMap()
	Ground.useMap(GS:GetAttribute("Map"))
end
GS:GetAttributeChangedSignal("Map"):Connect(syncMap)
syncMap()

require(Client.Store)
require(Client.Sound)
require(Client.BugRender)
require(Client.Fx)
require(Client.Controls)
require(Client.Rig)
require(Client.HUD)
local Menus = require(Client.Menus)

Menus.start()
