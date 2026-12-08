# Image-to-3D inputs (blender-creature skill, step 1)

One clean hero view per enemy, cropped from the reference sheets with the sheet text
painted out. Feed each to Hunyuan3D-2 (`scripts/hy3d_shape.py <Name>_input.png <Name>_raw.glb`).

| File | Source view | Notes |
|---|---|---|
| Broodmother_input.png | main 3/4 front render | antenna tips may clip slightly |
| AcidBrute_input.png | main 3/4 front render | keep the canisters + hazard plates |
| ArmoredBeetle_input.png | main 3/4 front render | |
| HunterStalker_input.png | main 3/4 side render | |
| SwarmStinger_input.png | main front render | wings are thin/translucent: model them separately in Blender if they come out solid |
| ToxicHiveStalker_input.png | "Side view (right)" turnaround, upscaled 2.6x | the hero render overlaps the sheet text, so this smaller view was used |
