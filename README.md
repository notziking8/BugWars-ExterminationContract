# Bug Wars — Extermination Contract (Roblox)

A Roblox port of the Bug Wars HTML prototype (`realbugwars (2).html`), playable
**solo or co-op (1–4 players)**, with the PC controls from the prototype.

## Open it in Roblox Studio

### Option A: open the place file (quickest)
1. Download `BugWars.rbxlx` (built from this repo; rebuild it any time with `rojo build -o BugWars.rbxlx`).
2. Double-click it, or in Studio use **File → Open from File**.
3. Press **Play** (F5).

### Option B: live-sync with Rojo (recommended while developing)
1. Install the Rojo plugin in Studio (Plugins → Manage Plugins → search “Rojo”, by *rojo-rbx*), and the Rojo CLI 7.4+
   (`cargo install rojo`, or Aftman/Foreman, or download from the Rojo GitHub releases).
2. In this folder run:
   ```
   rojo serve
   ```
3. In Studio: open a new Baseplate, then click **Rojo → Connect**. Code edits now sync live.

### Studio settings to set once (Game Settings, after publishing)
- **Security → Enable Studio Access to API Services**: on (so progress saves while testing).
- **Places → Max Players**: 4 (one squad per server).
- **Avatar → Avatar Type**: R15. (The suit is built onto the default R15 body.)

### Testing co-op in Studio
**Test → Clients and Servers → 2 players → Start**. Each client window is one exterminator.

## Controls (same as the prototype)
| Key | Action |
|---|---|
| WASD / Space | move / jump |
| Shift | toggle sprint |
| Left mouse / Right mouse (hold) | fire / aim down sights |
| 1–6, mouse wheel | switch weapon (pick your 6 at the Weapon Rack) |
| R | reload (also automatic) |
| C | dodge roll (invulnerable) |
| F | plant C4 on a hive |
| Q / V / G / X | exo-limb abilities: right arm / left arm / back / legs |
| E | use a Safe Zone station |
| Enter | vote to extract early after the boss dies |
| P / M | pause / mute |

## What's in the game
All gameplay from the prototype is ported:
- **5 story zones + Endless Quarantine**: Quarantine Zone B-14 (the hand-built Blender map), Infested Streets, Industrial District, Residential Blocks, The Hive.
- **Hive mines + C4**: plant, then defend the charge for 30s while the swarm tries to chew it off. Level every mine, breach the main hive, and kill the boss.
- **5 bosses** with their own attacks: Broodmother (slam, egg sac, toxin spray, armoured rage), Acid Matriarch, Bulwark Prime, Wasp Empress and Hive Queen.
- **7 bug types**: worker, spitter, bulwark (armoured front, weak rear), beetle, wasp (flying), spider and broodmother.
- **9 weapons**: pistol, Swarm-Cutter AR, shotgun, Raid Launcher, pesticide sprayer, Arc Zapper (chains), Fly Swatter, chem grenades and glue traps.
- **10 exo-limbs** dropped by bosses: Mantis Blade, Acid Injector, Beetle Shield, Wasp Wings, Silk Projector, Carapace, Grasshopper Legs, Roach Frame, Scanner and Spiracle Filter.
- **Power-ups**: Nonstop Ammo, Speedster, Frenzy Flame, Shocker, Fro-Zone and Raid Launcher.
- **Field gear crates**: turret, chem drone, bug zapper, incendiary, shield generator, ammo pack and cryo.
- **Safe Zone hub**: Trader (bounty → permanent upgrades), Crafting (salvage → C4, medkits, ammo, plating), Exo Bay, Weapon Rack and Missions board.
- **Progression saved per player**: bounty, salvage, XP/level, upgrades, owned and equipped exo-limbs, loadout and best zone.
- **Co-op**: bugs and spawn rates scale with squad size, every player gets the boss exo-limb, and downed players redeploy after 8s. If the whole squad goes down at once, the contract fails and the zone restarts.

## Code layout
```
src/shared/            (ReplicatedStorage.Shared)
  Config.luau          all game data: weapons, bugs, zones, exo-limbs, powerups, gear, prices
  Models.luau          hazmat suit, weapons, exo parts, bugs, pickups, gear (swap for Blender meshes here)
  Build.luau           part / sign / hazard-stripe / banner helpers
  Net.luau, Util.luau
src/server/            (ServerScriptService.Server)
  Main.server.luau     boot + frame loop
  Services/World       procedural zone builder (one theme per concept board)
  Services/WorldB14    Zone 1: Quarantine Zone B-14 from shared/Maps/B14Data (terrain, layout, imported meshes)
  Services/B14Buildings walk-in B-14 buildings: floors, doors, rooms, stairs, roofs, Blender's window/damage decoration
  Services/Nav         building registry + flow fields so bugs follow players through doors, up stairs and down into the facility basement
  Services/Director    zone flow: play → salvage → results → next zone / retry
  Services/Bugs        bug AI + boss attacks + snapshot streaming
  Services/Hives       hive mines, main hive, C4
  Services/Combat      weapons, dodge, exo abilities (server-validated)
  Services/Hazards     grenades, globs, acid/fire pools, glue, clouds
  Services/Pickups, Gear, Economy, PlayerService, Data (DataStore), Colliders, State
src/client/            (StarterPlayerScripts.Client)
  Main.client.luau, Controls (camera/input/shooting), BugRender, Fx, Rig (arm poses),
  HUD, Menus, UI (style kit), Sound, Store
```

## Automated tests (no Studio needed)
`tests/` holds a headless harness that runs the real game scripts under
[Lune](https://github.com/lune-org/lune) (`cargo install lune`). Lune checks every property name
against Roblox's API database.
```
rojo build -o build/BugWars.rbxlx
lune run tests/server_test 400 2   # 2 bot exterminators play for 400 simulated seconds
lune run tests/server_test 60 2 imported   # same, with stand-in imported B-14 mesh sections
lune run tests/nav_test            # bugs chase a player into every B-14 building, up to its roof and down to the basement
lune run tests/client_test          # builds HUD + every menu/screen, renders bugs, plays every effect
```
In the server test the bots clear Zone 1 end-to-end (C4 on every mine, breach, Broodmother,
salvage, extraction vote) and roll into Zone 2.

## Sounds
Roblox needs uploaded audio, so `src/client/Sound.luau` uses built-in stand-ins.
To use better sounds, find them in the Creator Store (Toolbox → Audio) and paste their
asset ids into the `Sound.Ids` table. No other code needs to change.

## Graphics
The current visuals are gray-box geometry built from parts, using real materials, Future
lighting, bloom and atmosphere tuned to each concept board. See `docs/BLENDER_PLAN.md` for
the Blender asset list and how each model replaces its gray-box builder.
