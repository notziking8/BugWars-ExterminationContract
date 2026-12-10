# Putting Bug Wars into Roblox Studio

Takes about 10 minutes. You need Roblox Studio, and the kit
`BugWars_Studio_Kit.zip` (or this repo's `roblox-port` branch: Code > Download ZIP).

## 1. Open the game

Extract the zip first (right-click > Extract All): Studio can't open files from
inside a zip. Then open `BugWars.rbxlx` in Studio (File > Open from File). It already holds all
the game code, lighting and the folders below. Press **Play** to check it runs:
you get the gray-box version of the game.

If you edit the code later, use Rojo instead of re-opening the file: run
`rojo serve` in the repo folder and click **Connect** in Studio's Rojo plugin.
Rojo leaves the `Assets` and `Maps` folders alone, so your imported models stay.

## 2. Import the six enemies

For each file in `Enemies/`:

1. Home tab > **Import 3D**, pick the `.fbx`, and click **Import** in the
   preview window. The textures are inside the FBX, so they come in on their own.
2. The model lands in Workspace. In the Explorer, drag it into
   **ReplicatedStorage > Assets > Enemies**.
3. Rename it to exactly the name below. Spelling matters.

| File | Rename to | Replaces in game |
|---|---|---|
| Broodmother.fbx | `Broodmother` | Broodmother (boss) |
| AcidBrute.fbx | `AcidBrute` | Bulwark Soldier |
| ArmoredBeetle.fbx | `ArmoredBeetle` | Siege Beetle |
| HunterStalker.fbx | `HunterStalker` | Stalker Spider |
| SwarmStinger.fbx | `SwarmStinger` | Razor Wasp |
| ToxicHiveStalker.fbx | `ToxicHiveStalker` | Acid Spitter |

That's all the code needs. Press Play and those bugs use the Blender models,
sized to match the old ones. Mutant Workers stay gray-box for now.

**If an enemy walks backwards:** select its model in Assets > Enemies, add an
attribute (Properties > Attributes > +) named `YawDegrees`, type Number, value `0`.
The default is 180.

**Animations:** the clips are in `Enemies/<Name>/animations/*.fbx`. Roblox only
takes animations through the Animation Editor (Avatar tab > Animation Editor >
select the rig > ... > Import > From FBX Animation), and then you publish
each clip. For now, the game moves the models in code (bobbing, lunging, dying).

## 3. Import the map (Quarantine Zone B-14)

Zone 1 already plays on B-14 without importing anything. The game builds it from the
Blender map's data: terrain with toxic rivers, roads, gray-box buildings, the hive
basin, the 4 hive mines, and the Settlement (safe zone) on a plateau outside the
West Gate. Importing the meshes swaps in the Blender look:

1. Import each `.glb` from `Map/` with **Import 3D**. You can skip
   `B14_01_Terrain`, `B14_12_Gameplay_Markers` and `B14_13_Collision_Meshes`:
   the game uses Roblox terrain and its own collision instead.
2. Drag them into **ServerStorage > Maps > B14** and keep the names
   (`B14_03_Buildings` and so on). The game finds them by the number in the name.
3. Press Play. Each section is moved and scaled into place automatically, so it
   doesn't matter where the importer put it. The gray-box buildings turn invisible
   but still do the collision. They are built floor by floor with the same doors,
   rooms, stairs and floors as the Blender buildings, so you can walk into the
   imported buildings and climb them, and the bugs follow you in.

## 4. Publish

File > Publish to Roblox. The imported meshes are uploaded to your account
when you import them, so nothing else needs uploading.
