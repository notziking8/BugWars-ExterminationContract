-- Bug Wars — client entry point.
local Client = script.Parent

require(Client.Store)
require(Client.Sound)
require(Client.BugRender)
require(Client.Fx)
require(Client.Controls)
require(Client.Rig)
require(Client.HUD)
local Menus = require(Client.Menus)

Menus.start()
