# Blender plan — getting the look to match the concept art

The game runs today on gray-box part geometry. Every model is produced by one builder
function, so each Blender asset can replace exactly one builder without touching gameplay.

## Ground rules for every asset
- **Scale:** 1 Blender unit = 1 stud. The exterminator is about 5.5 studs tall. A door is about 9 studs.
- **Mesh limit:** Roblox caps a MeshPart at 20k triangles, so split large buildings into pieces.
- **Textures:** 1024×1024 max per map. Use PBR via SurfaceAppearance (Color, Normal, Roughness, Metalness).
- **Style:** chunky, bevelled, slightly blocky shapes with painterly wear (see the concept boards). Avoid photoreal detail.
- **Palette:** hazard yellow `#F5C518`, near-black `#141210`, chem green `#7CFC00` (emissive),
  rust and concrete greys. Glow is done with Neon parts or emissive textures, which pick up the game's bloom.
- **Export:** FBX, Y-up, apply transforms, origin at the base centre. Import with the **3D Importer** (File → Import 3D).
- **Where it goes:** put imported models in `ReplicatedStorage/Assets/<Name>` (create the folder in Studio).
  The builder functions then clone from there instead of building parts.

## Asset list (priority order)

### 1. Modular quarantine kit (biggest visual win; used by every zone)
| Asset | Replaces | Notes |
|---|---|---|
| Concrete wall segment 60×26 + hazard band | `World.boundary` | tileable, stencilled “QUARANTINE ZONE” variant |
| Jersey barrier (yellow/black) | `World.jersey` | 3 wear variants |
| Watchtower (truss legs, cabin, floodlight) | `World.watchtower` | floodlight = SpotLight attachment named `Lamp` |
| Chain-link fence + razor wire (8 studs) | `World.fence` | alpha-cut texture |
| Barrel (biohazard) + leaking barrel | `World.barrel` | |
| Crates: wood, military | `World.crate` | |
| Rusted car (2 variants) | `World.car` | |
| Street lamp | `World.streetLamp` | |
| Rocks (6 sizes) | `World.rock` | Slate look, mossy tops for Perimeter |
| Acid pool decal / mesh | `World.acidPool` | keep the Neon green surface |

### 2. Safe Zone hub (03_Safe_Zone board)
Gate with SAFE ZONE / SETTLEMENT 03 sign, ring wall segment, vendor stall shell (one
mesh, 5 signs swapped by text), campfire, comms mast with dish, banners with the spider emblem.
Replaces `World.buildSafeZone` and `World.stall`. **Keep the `Interact` pad and its
ProximityPrompt**: the code looks for them.

### 3. Hives
Hive mine mound (resin, glowing green breeding holes) and the main hive (orange resin spires,
core, translucent shell). Replace `Hives.hiveMineModel` / `Hives.mainHiveModel`. Keep the part
names `Glow`, `Beam`, `Hole`, `Core`, `Shell`, and the `Hive` attribute on hit parts.

### 4. Bugs (from the concept boards: brown chitin, green glowing eyes and spots)
Worker ant, spitter, bulwark (front plate), broodmother (boss), beetle, wasp, spider.
Rig each with bones for 6–8 legs (+ wings). The client animates legs procedurally today, so either:
- export legs as separate meshes and keep the Motor6D layout from `Models.bug`, **or**
- export a skinned rig with a walk animation, upload the animation, and play it in `BugRender`.
Keep the root at ground level, facing -Z.

### 5. Exterminator + gear
The hazmat suit is built onto the R15 body (`Models.dressHazmat`). For the concept-art look,
model the hood + gas mask, vest, glowing tank pack, gloves and boots as **Accessories /
LayeredClothing**, or as a full custom StarterCharacter rig. Weapons (`Models.weapon`) and
exo-limbs (`Models.exoParts`) are separate props welded to hands and limbs.

### 6. Zone-specific sets
- **Perimeter:** quarantine bunker gate (04 board), sandbag lines, tents, the castle on the hill.
- **Infested streets:** ruined tower blocks with vines (tile a facade module), hive pod clusters.
- **Industrial / mining:** warehouse, “STORAGE 03” and “PROCESSING” sheds, crane, rail tracks + ore carts, pipes, smokestack.
- **Residential:** two house variants, apartment block, picket fence.
- **The Hive:** resin growths, egg sacs, organic arches.

## Terrain
Roblox terrain is already used for the ground and cliffs. In Studio, use the Terrain Editor
to hand-sculpt each zone's outskirts (cliffs, waterfalls, mud) to match the boards. The playable
square (±550 studs) must stay flat at Y = 0, because the bug simulation assumes flat ground.
