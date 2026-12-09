# Putting Bug Wars into Roblox Studio

Takes about 10 minutes. You need Roblox Studio, and the kit
`BugWars_Studio_Kit.zip` (or this repo's `roblox-port` branch: Code > Download ZIP).

## 1. Open the game

Open `BugWars.rbxlx` in Studio (File > Open from File). It already holds all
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

The map is in 12 section files in `Map/` (terrain, roads, buildings,
interiors, bridges, props, vegetation, hive, hazards, markers, collision).

1. Import each `.glb` the same way (Import 3D).
2. Drag each one into **ServerStorage > Maps > B14**, which keeps them out of the
   running game for now.
3. To look around it: copy the B14 folder into Workspace, then press F to
   frame it. It is 800 × 800 studs, centered on the origin.

The B-14 map is not wired into gameplay yet. The current game still builds its
own procedural city, and B-14's spawn and hive markers
(`src/shared/Maps/B14Markers.luau`) are ready for that next step.
`B14_13_Collision_Meshes` should end up invisible (Transparency 1,
CanCollide on), and everything else CanCollide off.

## 4. Publish

File > Publish to Roblox. The imported meshes are uploaded to your account
when you import them, so nothing else needs uploading.
