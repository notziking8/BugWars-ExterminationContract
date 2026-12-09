# Quarantine Zone B-14 — Map 01. Built in the roadmap's five phases:
#   1 blockout  2 architecture  3 environmental assets  4 infestation  5 polish/optimisation/export
# Usage: python b14_map.py <outdir> <phase 1-5>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wk
from wk import V, bpy
import b14_layout as L

RNG = random.Random(14)

# ---------------------------------------------------------------- height field
_road_lines = [(w, pts) for _, w, pts in L.ROADS]
_river_lines = [(w, pts) for _, w, pts in L.RIVERS]


def _pad(x, y):
    """Distance outside the nearest building footprint (negative inside)."""
    best = 1e9
    for _, (cx, cy), (w, d), *_ in L.BUILDINGS:
        dx, dy = abs(x - cx) - w / 2, abs(y - cy) - d / 2
        out = math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0)
        best = min(best, out)
    for _, (cx, cy), r, *_ in L.ROUNDS:
        best = min(best, math.hypot(x - cx, y - cy) - r)
    (ex, ey), er = L.EXTRACTION
    best = min(best, math.hypot(x - ex, y - ey) - er)
    return best


def _gate_cut(x, y):
    d = 1e9
    for w, pts in _road_lines:
        d = min(d, wk.poly_dist(x, y, pts) - w / 2)
    return d


def height(x, y):
    inside = wk.point_in_poly(x, y, L.ISLAND)
    edge = wk.poly_dist(x, y, L.ISLAND, closed=True)
    sd = -edge if inside else edge
    base = 1.4 * wk.fbm(x, y, 0.013)
    rim_amt = wk.smoothstep(-48, -14, sd) * (0.7 + 0.6 * (wk.fbm(x + 300, y, 0.025) + 0.5))
    road_d = _gate_cut(x, y)
    rim_amt *= wk.smoothstep(4, 26, road_d)          # roads cut gates through the rim
    h = base + 12.0 * rim_amt
    if sd > 0:                                        # cliffs outside the plateau
        h = base + 12.0 * rim_amt - 95 * wk.smoothstep(0, 22, sd) + 6 * wk.fbm(x, y, 0.05)
        return h
    # hive basin with lumpy organic ground
    hd = math.hypot(x - L.HIVE_CENTER[0], y - L.HIVE_CENTER[1])
    h -= 5.0 * (1 - wk.smoothstep(55, L.HIVE_RADIUS + 20, hd))
    # flatten building pads and roads
    pd = _pad(x, y)
    h = h + (0.4 - h) * (1 - wk.smoothstep(2, 14, pd))
    h = h + (0.0 - h) * (1 - wk.smoothstep(0, 8, road_d))
    # toxic river channels
    for w, pts in _river_lines:
        rd = wk.poly_dist(x, y, pts)
        if rd < w * 1.3:
            depth = 5.5 * (1 - wk.smoothstep(w * 0.3, w * 0.85, rd))
            h = min(h, h - depth) if rd < w * 0.85 else h
    return h


def ground_z(x, y):
    return height(x, y)


# ---------------------------------------------------------------- phase 1: blockout
def phase1(M):
    (fx, fy), (fw, fd) = L.BUILDINGS[0][1], L.BUILDINGS[0][2]
    wk.terrain_tiles(height, (-480, -420, 510, 400), tile=110, res=5.0, mat=M["ground"],
                     holes=[(fx - fw / 2 + 2, fy - fd / 2 + 2, fx + fw / 2 - 2, fy + fd / 2 - 2)])
    # distant lowland around the plateau
    mb = wk.MeshBuilder()
    mb.box((0, 0, -100), (3200, 3200, 2), M["ground"])
    mb.finish("Lowland", "01_Terrain")

    for name, w, pts in L.ROADS:
        wk.strip(name, pts, w, lambda x, y: max(ground_z(x, y), 0.0), M["asphalt"], "02_Roads", lift=0.2)
    for name, w, pts in L.RIVERS:
        wk.strip(name, pts, w * 0.7, lambda x, y: -3.2, M["toxic"], "10_Toxic_Hazards", lift=0.0)

    # building massing: one box per floor so floor heights read at a glance
    for name, (cx, cy), (w, d), floors, fh, style, enter in L.BUILDINGS:
        mb = wk.MeshBuilder()
        for f in range(floors):
            mb.box((cx, cy, 0.4 + fh * f + fh / 2 - 0.3), (w - (f % 2) * 0.6, d - (f % 2) * 0.6, fh - 0.6), M["concrete"])
        ob = mb.finish("Mass_" + name, "03_Buildings")
        ob["enterable"] = enter
    for name, (cx, cy), r, hgt, style in L.ROUNDS:
        mb = wk.MeshBuilder()
        mb.cyl((cx, cy, hgt / 2), r, hgt, M["concrete_dark"], sides=20)
        mb.finish("Mass_" + name, "03_Buildings")
    (ex, ey), er = L.EXTRACTION
    mb = wk.MeshBuilder()
    mb.cyl((ex, ey, 4), er, 8, M["concrete_light"], sides=28)
    mb.finish("Mass_ExtractionPad", "05_Bridges_and_Platforms")

    # overpass deck + pillars, catwalk
    deck_strip(M)
    # hive core placeholder
    mb = wk.MeshBuilder()
    hx, hy = L.HIVE_CENTER
    mb.cyl((hx, hy, 8), 30, 26, M["organic"], sides=16)
    mb.finish("Mass_HiveCore", "09_Hive_Assets")

    gameplay_markers()
    scale_dummies(M)


def deck_strip(M):
    """Elevated overpass deck on pillars, ramping down onto the hive ridge at its east end,
    and the roof-level catwalk in the south."""
    pts = L.OVERPASS
    n = len(pts)
    z_at = lambda i: L.OVERPASS_Z if i < n - 2 else (L.OVERPASS_Z if i == n - 2 else ground_z(*pts[-1]) + 0.5)
    mb = wk.MeshBuilder()
    for i in range(n - 1):
        a, b = V((*pts[i], z_at(i))), V((*pts[i + 1], z_at(i + 1)))
        mid = (a + b) / 2
        d = b - a
        L2 = d.length
        yaw = math.atan2(d.y, d.x)
        pitch = math.atan2(d.z, math.hypot(d.x, d.y))
        mb.box(mid, (L2 + 0.5, 26, 1.6), M["concrete"], rot=(0, -pitch, yaw))
        for s in (-1, 1):
            off = V((-math.sin(yaw), math.cos(yaw), 0)) * 12.5 * s
            mb.box(mid + off + V((0, 0, 1.6)), (L2, 0.8, 2.4), M["concrete_light"], rot=(0, -pitch, yaw))
        if z_at(i) > 6:
            for t in (0.0, 0.5):
                p = a.lerp(b, t)
                gz = ground_z(p.x, p.y)
                mb.box(V((p.x, p.y, (gz + p.z) / 2)), (4, 10, p.z - gz), M["concrete_dark"], rot_z=yaw)
    ob = mb.finish("Overpass", "05_Bridges_and_Platforms")
    mb = wk.MeshBuilder()
    cp = L.CATWALK
    for a, b in zip(cp, cp[1:]):
        A, B = V((*a, L.CATWALK_Z)), V((*b, L.CATWALK_Z))
        d = B - A
        mb.box((A + B) / 2, (d.length + 0.5, 8, 0.8), M["steel"], rot_z=math.atan2(d.y, d.x))
    mb.finish("Catwalk_South", "05_Bridges_and_Platforms")


def gameplay_markers():
    for gname, ((x, y), yaw) in L.GATES.items():
        wk.marker(f"SPAWN_Player_{gname}", (x, y, ground_z(x, y)), "player_spawn", yaw=yaw)
    for i, (x, y) in enumerate(L.HIVE_MINES):
        wk.marker(f"OBJ_HiveMine_{i + 1}", (x, y, ground_z(x, y)), "hive_mine", size=8)
    hx, hy = L.HIVE_CENTER
    wk.marker("BOSS_Broodmother_Arena", (hx, hy, ground_z(hx, hy)), "boss_arena", size=10)
    (ex, ey), _ = L.EXTRACTION
    wk.marker("EXTRACT_Helipad", (ex, ey, 8), "extraction", size=8)


def scale_dummies(M):
    """R15-sized stand-ins (4 x 2 x 5.5 studs) to check doors, stairs and roads read at player scale."""
    mb = wk.MeshBuilder()
    for (x, y) in [(-220, 30), (-130, 92), (0, -108), (200, -200), (-33, 112), (338, -10)]:
        z = max(ground_z(x, y), 0) if (x, y) != (338, -10) else 8
        mb.box((x, y, z + 2.75), (4, 2, 5.5), M["fabric_yellow"])
    mb.finish("ScaleCheck_R15", "12_Gameplay_Markers")


# ---------------------------------------------------------------- lighting + cameras + renders
def lighting_night(sc):
    world = bpy.data.worlds.new("B14_Night")
    sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.48
    ramp.color_ramp.elements[0].color = wk.BK._hex("#16240f")
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = wk.BK._hex("#0a1208")
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.6
    moon = bpy.data.lights.new("Moon", "SUN")
    moon.energy = 0.9
    moon.color = (0.78, 0.95, 0.7)
    moon.angle = math.radians(3)
    mo = bpy.data.objects.new("Moon", moon)
    wk.link(mo, "11_Lighting")
    mo.rotation_euler = (math.radians(50), 0, math.radians(35))
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "Medium High Contrast"
    sc.view_settings.exposure = 0.3


def cameras():
    C = {}
    C["top_ortho"] = wk.camera("CAM_TopOrtho", (8, -10, 900), (8, -10, 0), ortho=860)
    C["aerial"] = wk.camera("CAM_Aerial", (-420, -560, 520), (20, 0, 0), lens=28)
    C["street"] = wk.camera("CAM_Street_PlayerView", (-218, 20, 9), (-210, -100, 5), lens=26)
    C["hive"] = wk.camera("CAM_HiveArena", (70, -20, 40), (205, 80, 6), lens=24)
    C["entrance"] = wk.camera("CAM_QuarantineEntrance", (-360, 10, 14), (-250, 32, 8), lens=26)
    C["extraction"] = wk.camera("CAM_Extraction", (280, -60, 34), (338, -10, 8), lens=26)
    C["front"] = wk.camera("CAM_Front_Elevation", (8, -1400, 40), (8, 0, 20), ortho=900)
    C["rear"] = wk.camera("CAM_Rear_Elevation", (8, 1400, 40), (8, 0, 20), ortho=900)
    C["left"] = wk.camera("CAM_Left_Elevation", (-1400, -10, 40), (0, -10, 20), ortho=900)
    C["right"] = wk.camera("CAM_Right_Elevation", (1400, -10, 40), (0, -10, 20), ortho=900)
    C["interior"] = wk.camera("CAM_Interior_Facility", (-80, 150, 7), (10, 210, 6), lens=20)
    return C


def main(out, phase):
    os.makedirs(out, exist_ok=True)
    sc = wk.setup_scene()
    M = wk.all_materials()
    lighting_night(sc)
    phase1(M)
    if phase >= 2:
        import b14_detail
        b14_detail.build(M, phase)
    C = cameras()
    import json
    json.dump(wk.MARKERS, open(os.path.join(out, "B14_markers.json"), "w"), indent=1)
    if phase >= 2:
        decor = {k: {kk: vv for kk, vv in v.items() if kk != "top_i"} for k, v in b14_detail.DECOR.items()}
        json.dump(decor, open(os.path.join(out, "B14_decor.json"), "w"), indent=1)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, f"Bug_Wars_Quarantine_Zone_B14_phase{phase}.blend"))
    shots = sys.argv[3].split(",") if len(sys.argv) > 3 else ["top_ortho", "aerial", "street"]
    samples = int(sys.argv[4]) if len(sys.argv) > 4 else (24 if phase < 5 else 40)
    scale = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0
    for k in shots:
        if k in ("export", "none"):
            continue
        res = (1400, 1100) if k == "top_ortho" else (1600, 900)
        res = (int(res[0] * scale), int(res[1] * scale))
        elevation = k in ("front", "rear", "left", "right")
        for ob in bpy.data.objects:          # the distant skyline would hide the map in elevations
            if ob.name.startswith("Skyline_"):
                ob.hide_render = elevation
        wk.render(C[k], os.path.join(out, f"p{phase}_{k}.png"), res=res, samples=samples)
    if "export" in shots:
        import b14_polish, b14_props
        tex = b14_polish.bake_material_tiles(os.path.join(out, "textures"))
        inv = b14_polish.export_all(out)
        inv["textures"] = tex
        inv["markers"] = wk.MARKERS
        json.dump(inv, open(os.path.join(out, "B14_asset_inventory.json"), "w"), indent=1)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "Bug_Wars_Quarantine_Zone_B14.blend"))
        # the library file: keep only the modular asset library collection
        keep = set(bpy.data.collections["14_Modular_Asset_Library"].objects)
        for ob in list(bpy.data.objects):
            if ob not in keep:
                bpy.data.objects.remove(ob, do_unlink=True)
        for o in keep:
            o.location = o.location
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "Bug_Wars_Modular_Asset_Library.blend"))


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]))
