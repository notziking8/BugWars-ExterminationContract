-- Client-side copy of what the server tells us: inventory (ammo/loadout) and profile
-- (exo limbs, upgrades). Plus a tiny signal so UI can react to changes.
local Store = {}

Store.inventory = {
	loadout = { 1, 2, 3, 4, 7, 8 },
	cur = 2,
	ammo = {} :: { [number]: { number } },
	c4 = 0,
	reloadUntil = 0,
}
Store.profile = {
	exoOwned = {} :: { [string]: boolean },
	exoEquip = {} :: { [string]: string },
	upgrades = { dmg = 0, spd = 0, dura = 0 },
	plates = 0,
	bestZone = 0,
	loadout = { 1, 2, 3, 4, 7, 8 },
}
Store.menuOpen = false -- true while a full-screen menu has the mouse
Store.ads = false
Store.sprint = false

local listeners: { [string]: { (any) -> () } } = {}
function Store.on(event: string, fn: (any) -> ())
	listeners[event] = listeners[event] or {}
	table.insert(listeners[event], fn)
end
function Store.emit(event: string, data: any?)
	for _, fn in listeners[event] or {} do
		task.spawn(fn, data)
	end
end

return Store
