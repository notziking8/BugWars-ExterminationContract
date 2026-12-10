-- Bug Wars — game data, ported 1:1 from the HTML prototype (realbugwars.html).
-- The prototype measured everything in metres; Roblox works in studs.
-- S converts one to the other (1 m = 2.5 studs). Every distance and speed in the
-- tables below is still in the ORIGINAL metres and is scaled once at the bottom
-- of this file, so numbers can be compared directly with the HTML version.

local Config = {}

Config.S = 2.5 -- studs per prototype metre
local S = Config.S

Config.MAX_AREA = 5 -- story zones; after zone 5 the game rolls into Endless Quarantine
Config.WORLD = 220 * S -- half-extent of the playable square
Config.MAX_PLAYERS = 4

-- palette straight from the concept art
Config.Colors = {
	HazYellow = Color3.fromRGB(245, 197, 24),
	HazBlack = Color3.fromRGB(20, 18, 16),
	ChemGreen = Color3.fromRGB(124, 252, 0),
	ShieldBlue = Color3.fromRGB(63, 169, 255),
	HpGreen = Color3.fromRGB(87, 217, 85),
	Danger = Color3.fromRGB(255, 77, 61),
	Panel = Color3.fromRGB(16, 14, 12),
	PanelLight = Color3.fromRGB(34, 31, 27),
	Bounty = Color3.fromRGB(245, 197, 24),
	Salvage = Color3.fromRGB(150, 230, 90),
	Xp = Color3.fromRGB(168, 110, 255),
	Orange = Color3.fromRGB(255, 140, 26),
	Common = Color3.fromRGB(170, 170, 170),
	Rare = Color3.fromRGB(60, 140, 255),
	Epic = Color3.fromRGB(168, 85, 247),
	Legendary = Color3.fromRGB(245, 166, 35),
}

---------------------------------------------------------------- player
Config.Player = {
	BaseHp = 100,
	BaseShield = 100,
	WalkSpeed = 8, -- m/s (scaled below)
	SprintMult = 1.55,
	AimSlow = 0.6,
	DodgeTime = 0.42,
	DodgeSpeed = 28,
	DodgeIFrames = 0.60,
	DodgeCooldown = 1.3,
	RespawnTime = 8,
	SafeZoneRadius = 21,
}

---------------------------------------------------------------- weapons
-- key = hotbar slot shown on the weapon rack; type drives the firing code
export type Weapon = {
	id: string,
	name: string,
	cat: string,
	type: string,
	dmg: number,
	rate: number,
	magSize: number?,
	reserve: number?, -- starting reserve (math.huge = infinite)
	auto: boolean?,
	spread: number?,
	pellets: number?,
	reload: number?,
	range: number?,
	count: number?, -- throwables
}

Config.Weapons = {
	{ id = "pistol", name = "DEBUG-9 PISTOL", cat = "PISTOL", type = "gun", dmg = 34, rate = 0.28, magSize = 12, reserve = math.huge, auto = false, spread = 0.012, pellets = 1, reload = 1.1 },
	{ id = "rifle", name = "SWARM-CUTTER AR", cat = "RIFLE", type = "gun", dmg = 19, rate = 0.09, magSize = 30, reserve = 150, auto = true, spread = 0.03, pellets = 1, reload = 1.6 },
	{ id = "shotgun", name = "NEST-BUSTER 12G", cat = "SHOTGUN", type = "gun", dmg = 16, rate = 0.85, magSize = 6, reserve = 24, auto = false, spread = 0.09, pellets = 8, reload = 2.0 },
	{ id = "launcher", name = "RAID LAUNCHER", cat = "EXPLOSIVE", type = "launcher", dmg = 0, rate = 1.0, magSize = 4, reserve = 12, auto = false, reload = 2.4 },
	{ id = "sprayer", name = "PESTICIDE SPRAYER", cat = "SPRAYER", type = "sprayer", dmg = 9, rate = 0.055, magSize = 150, reserve = 300, auto = true, reload = 2.2 },
	{ id = "zapper", name = "ARC ZAPPER", cat = "ELECTRIC", type = "zapper", dmg = 46, rate = 0.55, magSize = 14, reserve = 56, auto = false, reload = 1.9 },
	{ id = "swatter", name = "FLY SWATTER MK-II", cat = "MELEE", type = "melee", dmg = 90, rate = 0.5, range = 3.4 },
	{ id = "grenade", name = "CHEM GRENADE", cat = "THROWABLE", type = "grenade", dmg = 90, rate = 0.8, count = 3 },
	{ id = "glue", name = "GLUE TRAP", cat = "THROWABLE", type = "gluetrap", dmg = 0, rate = 0.9, count = 2 },
} :: { Weapon }

Config.WeaponIndex = {} :: { [string]: number }
for i, w in Config.Weapons do
	Config.WeaponIndex[w.id] = i
end

Config.LoadoutMax = 6
Config.DefaultLoadout = { 1, 2, 3, 4, 7, 8 }

function Config.isMagWeapon(w: Weapon): boolean
	return w.type == "gun" or w.type == "launcher" or w.type == "sprayer" or w.type == "zapper"
end

---------------------------------------------------------------- bugs
-- how big the bugs are drawn (and how much room they take up) next to a 5-stud player:
-- 1 = the prototype's size. A worker at 2 is about 7 studs nose to tail. Raise it for
-- bigger bugs; past about 2.4 the biggest bosses stop getting bigger.
Config.BugScale = 2.0

Config.BugTypes = {
	worker = { name = "Mutant Worker", hp = 34, dmg = 8, speed = 5.6, size = 1.0, color = Color3.fromHex("6a5730"), range = 1.8, coin = 1, family = "ant", lunge = true },
	spitter = { name = "Acid Spitter", hp = 62, dmg = 11, speed = 4.4, size = 1.2, color = Color3.fromHex("6b5f2a"), range = 2.2, coin = 3, family = "ant", ranged = true, shootRange = 19, standoff = 11 },
	bulwark = { name = "Bulwark Soldier", hp = 240, dmg = 20, speed = 3.4, size = 1.7, color = Color3.fromHex("574a2c"), range = 1.9, coin = 6, family = "ant", armored = true, charger = true },
	broodmother = { name = "Broodmother", hp = 150, dmg = 22, speed = 3.2, size = 2.0, color = Color3.fromHex("6b5526"), range = 1.6, coin = 8, family = "ant", armored = true },
	beetle = { name = "Siege Beetle", hp = 150, dmg = 18, speed = 3.2, size = 1.8, color = Color3.fromHex("1b1f24"), range = 2.4, coin = 4 },
	wasp = { name = "Razor Wasp", hp = 50, dmg = 14, speed = 7.5, size = 1.0, color = Color3.fromHex("6e5a12"), range = 2.2, coin = 3, flies = true },
	spider = { name = "Stalker Spider", hp = 90, dmg = 16, speed = 6.8, size = 1.3, color = Color3.fromHex("241a2e"), range = 2.0, coin = 4 },
} :: { [string]: any }

-- stable numeric ids so bug snapshots can be packed into a buffer
Config.BugTypeList = { "worker", "spitter", "bulwark", "broodmother", "beetle", "wasp", "spider" }
Config.BugTypeId = {} :: { [string]: number }
for i, id in Config.BugTypeList do
	Config.BugTypeId[id] = i
end

Config.BossCooldown = { broodmother = 6.0, spitter = 4.5, bulwark = 7, beetle = 7, wasp = 3.5, spider = 6.5 }

---------------------------------------------------------------- zones
Config.Zones = {
	{ title = "Zone 1 — Quarantine Zone B-14", theme = "b14", map = "B14", roster = { "worker" }, boss = "broodmother", bossName = "THE BROODMOTHER", hiveHp = 600, cap = 17 },
	{ title = "Zone 2 — Infested Streets", theme = "streets", roster = { "worker", "spitter" }, boss = "spitter", bossName = "THE ACID MATRIARCH", hiveHp = 850, cap = 21 },
	{ title = "Zone 3 — Industrial District", theme = "industrial", roster = { "worker", "spitter", "bulwark" }, boss = "bulwark", bossName = "THE BULWARK PRIME", hiveHp = 1100, cap = 25 },
	{ title = "Zone 4 — Residential Blocks", theme = "residential", roster = { "spitter", "bulwark", "beetle", "wasp" }, boss = "wasp", bossName = "THE WASP EMPRESS", hiveHp = 1400, cap = 29 },
	{ title = "Zone 5 — The Hive", theme = "hive", roster = { "bulwark", "beetle", "wasp", "spider" }, boss = "spider", bossName = "THE HIVE QUEEN", hiveHp = 1800, cap = 34 },
}
Config.HivesPerZone = { 4, 3, 4, 4, 5 } -- B-14 has 4 hive mines
Config.EndlessNames = { "Deep Quarantine", "Collapsed Metro", "Reactor Row", "Blacksite Labs", "The Undercity" }
Config.EndlessThemes = { "perimeter", "streets", "industrial", "residential", "hive" }
Config.BossOrder = { "broodmother", "spitter", "bulwark", "wasp", "spider" }

export type ZoneInfo = {
	area: number,
	title: string,
	theme: string,
	map: string?, -- hand-built map (e.g. "B14"); nil = procedural city
	roster: { string },
	boss: string,
	bossName: string,
	hiveHp: number,
	cap: number,
	nHives: number,
	endless: boolean,
}

function Config.getZone(a: number): ZoneInfo
	if a <= Config.MAX_AREA then
		local z = Config.Zones[a]
		return {
			area = a,
			title = z.title,
			theme = z.theme,
			map = z.map,
			roster = z.roster,
			boss = z.boss,
			bossName = z.bossName,
			hiveHp = z.hiveHp,
			cap = z.cap,
			nHives = Config.HivesPerZone[a],
			endless = false,
		}
	end
	-- Endless Quarantine: everything spawns, everything scales, bosses cycle round
	local k = a - 6
	local round = k // 5 + 2
	local bi = k % 5 + 1
	local base = Config.Zones[bi]
	return {
		area = a,
		title = "Zone " .. a .. " — " .. Config.EndlessNames[bi],
		theme = Config.EndlessThemes[bi],
		roster = { "worker", "spitter", "bulwark", "beetle", "wasp", "spider" },
		boss = Config.BossOrder[bi],
		bossName = base.bossName .. " MK-" .. round,
		hiveHp = math.round(1800 * (1 + (a - 5) * 0.18)),
		cap = math.min(50, 34 + (a - 5) * 3),
		nHives = math.min(7, 5 + (a - 5) // 2),
		endless = true,
	}
end

-- bugs get stronger every zone
function Config.phaseMult(a: number): number
	return 1 + (a - 1) * 0.28
end

-- more exterminators, more bugs (keeps co-op from trivialising the swarm)
function Config.coopMult(nPlayers: number): number
	return 1 + math.max(0, nPlayers - 1) * 0.35
end

Config.C4Fuse = 30
function Config.chargeHp(a: number): number
	return 700 + a * 120
end

---------------------------------------------------------------- exo frame
Config.ExoSlots = { "head", "larm", "rarm", "back", "legs" }
Config.ExoSlotLabel = { head = "HEAD", larm = "LEFT ARM", rarm = "RIGHT ARM", back = "BACK", legs = "LEGS" }
Config.ExoKey = { larm = "V", rarm = "Q", back = "G", legs = "X" } -- head modules are passive

Config.Exo = {
	scanner = { slot = "head", rarity = "Epic", name = "COMPOUND EYE SCANNER", origin = "Dragonfly optics", cd = 0,
		blurb = "A lens cluster bolted to the hood. Paints every bug in the sector and lights up the soft spots on armoured ants.",
		effects = { "Marks bugs through walls", "+15% weapon damage" } },
	filter = { slot = "head", rarity = "Rare", name = "SPIRACLE FILTER", origin = "Beetle spiracles", cd = 0,
		blurb = "A bank of chemical scrubbers feeding the mask. Acid pools and burning ground stop mattering nearly as much.",
		effects = { "-75% damage from acid and fire pools", "+25 max health" } },
	shield = { slot = "larm", rarity = "Rare", name = "BEETLE SHIELD", origin = "Rhinoceros beetle elytra", cd = 10, active = "RAISE SHIELD",
		blurb = "A folding elytron plate on the forearm. Snaps open into a wall you can walk behind.",
		effects = { "Blocks 85% of damage for 4s", "Bugs that hit it are staggered" } },
	glue = { slot = "larm", rarity = "Rare", name = "SILK PROJECTOR", origin = "Orb-weaver spinneret", cd = 9, active = "SILK BURST",
		blurb = "A pressurised silk gland strapped to the wrist. Roots everything in a radius to the tarmac.",
		effects = { "Roots bugs in a 9m radius for 3.5s", "Rooted bugs take +30% damage" } },
	mantis = { slot = "rarm", rarity = "Epic", name = "MANTIS BLADE", origin = "Mantis raptorial forelimb", cd = 8, active = "SLASH COMBO",
		blurb = "A folding blade pair driven off the forearm strut. Three strikes, and the last one cracks chitin open.",
		effects = { "3-hit slash, 130 damage each", "Armour break: plated ants lose their shield for 5s" } },
	injector = { slot = "rarm", rarity = "Epic", name = "ACID INJECTOR", origin = "Spitter venom gland", cd = 11, active = "ACID CONE",
		blurb = "Harvested spitter glands plumbed into a wrist nozzle. Lays down a corrosive cone that keeps eating.",
		effects = { "Sprays 5 acid pools", "Pools burn bugs for 8s" } },
	wings = { slot = "back", rarity = "Legendary", name = "WASP WING PACK", origin = "Paper wasp flight muscle", cd = 5, active = "WING LAUNCH",
		blurb = "Two folded wing blades off the pack. Not real flight — one hard launch that gets you out of a corner.",
		effects = { "Launch forward 12m and up", "No fall damage on landing" } },
	carapace = { slot = "back", rarity = "Epic", name = "BEETLE CARAPACE", origin = "Stag beetle dorsal shell", cd = 0,
		blurb = "A shell section grafted over the pack. Heavy, but it soaks what the suit cannot.",
		effects = { "+60 max shield", "-12% damage taken" } },
	hopper = { slot = "legs", rarity = "Rare", name = "GRASSHOPPER LEGS", origin = "Locust femur springs", cd = 6, active = "SPRING LEAP",
		blurb = "Coiled spring struts along the shins. Loads on the crouch and throws you clean over a barricade.",
		effects = { "Leap 3x jump height", "Land without taking fall damage" } },
	roach = { slot = "legs", rarity = "Rare", name = "ROACH SPRINT FRAME", origin = "American cockroach tarsi", cd = 0,
		blurb = "Light tarsal claws and a tendon return spring. Nothing in the city outruns a roach.",
		effects = { "+25% move speed", "-35% dodge cooldown" } },
} :: { [string]: any }

-- what each boss hands over, in the order you meet them
Config.ExoDropOrder = { "mantis", "injector", "shield", "wings", "glue", "carapace", "hopper", "roach", "scanner", "filter" }

---------------------------------------------------------------- powerups (dropped by bugs)
Config.Powerups = {
	nonstop = { label = "NONSTOP AMMO", color = Color3.fromHex("ffd23f"), weight = 22, dur = 10 },
	speedster = { label = "SPEEDSTER", color = Color3.fromHex("39c9ff"), weight = 22, dur = 15 },
	flame = { label = "FRENZY FLAME", color = Color3.fromHex("ff5a1f"), weight = 18, dur = 13 },
	shocker = { label = "SHOCKER", color = Color3.fromHex("8a5cff"), weight = 18, dur = 8 },
	frozone = { label = "FRO-ZONE", color = Color3.fromHex("9fe8ff"), weight = 14, dur = 5 },
	raidlauncher = { label = "RAID LAUNCHER", color = Color3.fromHex("39ff14"), weight = 6, dur = 10, rare = true },
} :: { [string]: any }

---------------------------------------------------------------- field gear (crates)
Config.Gear = {
	turret = { name = "AUTO-TURRET", color = Color3.fromHex("9aa6a8"), dur = 26, weight = 20, blurb = "tracks and fires on its own" },
	drone = { name = "CHEM DRONE", color = Color3.fromHex("8fd94f"), dur = 30, weight = 16, blurb = "orbits you and gasses whatever gets close" },
	zapper = { name = "ELECTRIC BUG TRAP", color = Color3.fromHex("8a5cff"), dur = 24, weight = 16, blurb = "arcs through anything that steps in" },
	ammopack = { name = "EMERGENCY AMMO PACK", color = Color3.fromHex("d6dcc4"), instant = true, weight = 18 },
	cryo = { name = "CRYOGENIC CANISTER", color = Color3.fromHex("9fe8ff"), instant = true, weight = 12 },
	incend = { name = "INCENDIARY UNIT", color = Color3.fromHex("ff5a1f"), dur = 22, weight = 12, blurb = "burns a ring of ground" },
	shieldgen = { name = "SHIELD GENERATOR", color = Color3.fromHex("3fa9ff"), dur = 26, weight = 12, blurb = "projects a damping field" },
} :: { [string]: any }

---------------------------------------------------------------- pickups
Config.Pickups = {
	coin = { color = Config.Colors.HazYellow },
	stim = { color = Color3.fromHex("7CFC00"), label = "STIM +50% HP" },
	medkit = { color = Color3.fromHex("ffffff"), label = "MEDKIT — FULL HP" },
	battery = { color = Color3.fromHex("3fa9ff"), label = "SHIELD CELL +50" },
	bigbatt = { color = Color3.fromHex("0055ff"), label = "MEGA CELL — FULL SHIELD" },
	ammo = { color = Color3.fromHex("999999"), label = "AMMO" },
	nade = { color = Color3.fromHex("4a7a2a"), label = "+1 CHEM GRENADE" },
	scrap = { color = Color3.fromHex("b9c0a8"), label = "SALVAGE" },
} :: { [string]: any }

---------------------------------------------------------------- safe zone economy
-- crafting bench: salvage in, hardware out (bounty is for the store, salvage is for the bench)
Config.Recipes = {
	{ id = "c4", name = "C4 CHARGE", desc = "One more demolition charge. Hives only come down to these.", cost = 20 },
	{ id = "med", name = "FIELD MEDKIT", desc = "Patch straight back up to full health.", cost = 22 },
	{ id = "cell", name = "SHIELD CELL", desc = "+60 shield, applied on the spot.", cost = 16 },
	{ id = "ammo", name = "AMMO CRATE", desc = "+120 rifle rounds, +24 shells, sprayer and zapper refills.", cost = 14 },
	{ id = "nade", name = "RAID GRENADES x2", desc = "Two more chemical grenade cans.", cost = 18 },
	{ id = "plate", name = "REINFORCED PLATING", desc = "+20 max health, permanent. Stacks.", cost = 45 },
}

-- store upgrades are permanent (saved) except the flat restocks
Config.Upgrades = {
	{ id = "dmg", name = "WEAPON DAMAGE +15%", desc = "All weapons hit 15% harder. Stacks.", base = 60 },
	{ id = "spd", name = "SPEED UPGRADE +10%", desc = "Move 10% faster. Stacks.", base = 50 },
	{ id = "dura", name = "DURABILITY +25 HP", desc = "+25 max health, healed on purchase.", base = 50 },
	{ id = "ammo", name = "AMMO RESTOCK", desc = "+90 rifle rounds, +18 shells.", base = 30, flat = true },
	{ id = "nade", name = "RAID GRENADE", desc = "+1 chemical grenade.", base = 25, flat = true },
}
function Config.upgradeCost(base: number, lvl: number): number
	local c = base
	for _ = 1, lvl do
		c = math.round(c * 1.6 / 5) * 5
	end
	return c
end

---------------------------------------------------------------- progression
function Config.xpForLevel(level: number): number
	return 1000 + (level - 1) * 400
end

---------------------------------------------------------------- unit conversion (metres -> studs)
Config.Player.WalkSpeed *= S
Config.Player.DodgeSpeed *= S
Config.Player.SafeZoneRadius *= S
for _, t in Config.BugTypes do
	t.speed *= S
	t.range *= S
	if t.shootRange then
		t.shootRange *= S
	end
	if t.standoff then
		t.standoff *= S
	end
end
for _, w in Config.Weapons do
	if w.range then
		w.range *= S
	end
end

return Config
