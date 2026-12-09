# Bug Wars enemies — Blender source + Roblox export

Six enemies built from the reference sheets:
- The Broodmother (boss)
- Acid Brute
- Armored Beetle
- Hunter Stalker
- Swarm Stinger
- Toxic Hive Stalker

**How they were made:** each enemy is modeled entirely in Python with `bpy`. There's no image-to-3D step, so everything is editable, repeatable code. The meshes are lofted tapered limbs, curved chitin bands with serrated edges, horns, claws, glowing sacs and membrane wings. They aren't primitives dropped into place.

## Files per enemy (`<Name>/`)

| File | What it is |
|---|---|
| `<Name>.blend` | Editable project. Every part is joined into a few skinned meshes, the procedural materials sit next to the baked ones, and all animation actions are included. |
| `<Name>.fbx` | Roblox-ready model in rest pose: rig and skinned meshes, baked textures embedded, 1 Blender unit = 1 stud. |
| `animations/<Name>_<Clip>.fbx` | One clip per file, skeleton only, for the Roblox Animation Editor. |
| `textures/` | Baked 1024² PBR maps: `_BaseColor`, `_Normal`, `_Roughness` for each mesh. |
| `renders/` | Studio renders: front, side, rear, 3/4, top, plus one action pose. |
| `<Name>_report.json` | Triangle counts, bone count and clip list. |

`BugWars_Enemies.blend` is the master project with all six lined up.

## Meshes and budgets
Each enemy is split by what Roblox needs to do with it. Every mesh stays under Roblox's 20k-triangle limit.
- `<Name>_Body`: chitin, armour and flesh. Gets the baked PBR maps.
- `<Name>_Legs`: Broodmother only. Her legs are split off so the boss keeps its detail.
- `<Name>_Glow`: eyes, acid sacs, venom and drips. Set these to the **Neon** material in Studio.
- `<Name>_Wings`: Swarm Stinger only. Set these to **Glass** with transparency around 0.5.

## Rig
Each enemy has one bone per moving part, and the meshes are skinned rigidly (weight 1.0), which suits hard chitin. Bone names are shared across all six enemies, so the game code can drive any of them the same way:
- Body: `Root`, `Body`, `Abdomen`, `Neck`, `Head`
- Mouthparts: `Jaw`, `Mandible_L/R`
- Antennae: `Antenna_L1/L2`, `Antenna_R1/R2`
- Legs: `Leg{n}_{L|R}_{1..4}`, running coxa → femur → tibia → claw
- Wasp only: `Wing_{L|R}{1|2}`, `Stinger`

## Animations
Every enemy has six standard clips: Idle, Walk, Run, Attack, Hit and Death. These extras match the abilities on each sheet:

| Enemy | Extra clips |
|---|---|
| Broodmother | BossSlam, Summon, AcidSpray |
| Acid Brute | AcidSplash, AcidSpit |
| Armored Beetle | Charge, MandibleSlam, ArmorBash |
| Hunter Stalker | Pounce, ClawCombo |
| Swarm Stinger | Fly, StingDive, VenomShot (its Idle is a hover) |
| Toxic Hive Stalker | ToxicBurst, Lunge |

## Import into Roblox Studio
1. **Import the model.** Go to **File → Import 3D**, pick `<Name>.fbx` and leave the rig options on. You get a Model containing the MeshParts and Bones.
2. **Textures:**
   - **`_Body` / `_Legs` mesh:** if the importer didn't apply the textures, add a **SurfaceAppearance** to the MeshPart. Then upload `textures/<Mesh>_BaseColor.png`, `_Normal.png` and `_Roughness.png` as its ColorMap, NormalMap and RoughnessMap.
   - **`_Glow` mesh:** set Material to **Neon** and Color to toxic green, around `#9DFF1A`.
   - **`_Wings` mesh:** set Material to **Glass** and Transparency to about 0.5.
3. **Animations.** Open the Animation Editor (Avatar tab) and select the imported rig. Use ⋯ → **Import → From FBX Animation** and pick `animations/<Name>_<Clip>.fbx`. Tick **Loop** for Idle, Walk, Run and Fly, then publish to get an animation id.

## Rebuild or tweak an enemy
1. Install Blender 4.2 or newer (these were made on 5.3). Headless `pip install bpy` also works.
2. Run one of these:
   ```
   blender -b --python broodmother.py -- <outdir>        # or: python broodmother.py <outdir>
   python _preview.py broodmother <dir>                  # quick look, no bake/export
   python build_master.py <outdir> <outdir>/BugWars_Enemies.blend
   ```
3. Proportions live at the top of each enemy's `build()`: segment centres and radii, the leg layout table, and the head offsets. Shared shapes and materials are in `bw_kit.py`.

`bw_kit.py` uses the Cycles-only Pointiness node for edge wear. Renders use Cycles.
