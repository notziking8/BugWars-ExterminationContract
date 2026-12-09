# Convert B14_markers.json (Blender Z-up) into a Luau module (Roblox Y-up).
# glTF export maps Blender (x, y, z) -> Roblox (x, z, -y).
# Usage: python markers_to_luau.py <B14_markers.json> <out.luau>
import json, sys

src, dst = sys.argv[1], sys.argv[2]
markers = json.load(open(src))
lines = ["-- Generated from the Blender map (art/world). Gameplay marker positions for Quarantine Zone B-14.",
         "-- Coordinates are in studs, relative to the imported map's origin (centre of the plateau).",
         "return {"]
for m in markers:
    x, y, z = m["position"]
    lines.append(f'\t{{ name = "{m["name"]}", kind = "{m["kind"]}", position = Vector3.new({x}, {z}, {-y}), yaw = {m["yaw"]} }},')
lines.append("}")
open(dst, "w").write("\n".join(lines) + "\n")
print(f"wrote {len(markers)} markers to {dst}")
