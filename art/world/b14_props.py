# Quarantine Zone B-14 — phase 3 (environmental assets) and phase 4 (infestation).
# Every prop is a master mesh in 14_Modular_Asset_Library; the map places linked instances
# (shared mesh data) so repeated assets cost nothing extra and export as reusable meshes.
import math, random
import bmesh
import wk
from wk import V, bpy, noise
import b14_layout as L

RNG = random.Random(303)
LIB = {}          # name -> master object
LIB_SLOT = [0]


def _ground(x, y):
    import b14_map
    return b14_map.ground_z(x, y)


def lib(name, mb, category):
    """Register a library asset: finish the builder at the origin, park it in the library grid."""
    ob = mb.finish(name, "14_Modular_Asset_Library")
    i = LIB_SLOT[0]
    LIB_SLOT[0] += 1
    ob.location = (-1400 + (i % 12) * 60, -1400 - (i // 12) * 60, 0)
    ob["asset_category"] = category
    LIB[name] = ob
    return ob


def place(name, pos, yaw=0.0, scale=1.0, col="06_Industrial_Props", z=None):
    m = LIB[name]
    ob = bpy.data.objects.new(f"{name}.{len(bpy.data.objects)}", m.data)
    wk.link(ob, col)
    x, y = pos[0], pos[1]
    ob.location = (x, y, _ground(x, y) if z is None else z)
    ob.rotation_euler = (0, 0, yaw)
    ob.scale = (scale, scale, scale) if isinstance(scale, (int, float)) else scale
    ob["asset"] = name
    return ob


# ---------------------------------------------------------------- organic shapes
def blob(mb, center, radius, mat, seed=0, squash=(1, 1, 1), rough=0.35, subdiv=2):
    """Displaced icosphere (rocks, boulders, hive lumps, egg sacs)."""
    bm = mb.bm
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=subdiv, radius=1.0)
    idx = mb._mat_index(mat)
    vmap = {}
    off = V((seed * 13.1, seed * 7.7, seed * 3.3))
    for v in tmp.verts:
        p = v.co.copy()
        d = 1 + rough * noise.noise(p * 1.7 + off) + rough * 0.5 * noise.noise(p * 4.1 + off)
        p = V((p.x * squash[0], p.y * squash[1], p.z * squash[2])) * radius * d
        vmap[v] = bm.verts.new(V(center) + p)
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        nf.material_index = idx
        nf.smooth = True
    tmp.free()


def tube(mb, pts, radii, mat, sides=8):
    """Lofted tube into a MeshBuilder (pipes, tendrils, vines, cables)."""
    P = wk.BK.catmull(pts, 3)
    n_in = len(pts)
    idx = mb._mat_index(mat)
    rings = []
    prev = V((0, 0, 1))
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
        n, b = wk.BK._frame(t, prev)
        prev = n
        f = i / (len(P) - 1) * (n_in - 1)
        a = int(f)
        r = radii[min(a, n_in - 1)] + (radii[min(a + 1, n_in - 1)] - radii[min(a, n_in - 1)]) * (f - a)
        rings.append([mb.bm.verts.new(p + (n * math.cos(2 * math.pi * k / sides) + b * math.sin(2 * math.pi * k / sides)) * r) for k in range(sides)])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            f = mb.bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
            f.material_index = idx
            f.smooth = True


# ---------------------------------------------------------------- library
def build_library(M):
    B = wk.MeshBuilder
    # --- architecture modules (16-stud grid, 14-stud storey)
    for kind in ("Solid", "Window", "Door", "Damaged", "Damaged2"):
        mb = B()
        if kind == "Solid":
            mb.box((0, 0, 7), (16, 1.2, 14), M["concrete"])
        elif kind == "Window":
            mb.box((-6, 0, 7), (4, 1.2, 14), M["concrete"]); mb.box((6, 0, 7), (4, 1.2, 14), M["concrete"])
            mb.box((0, 0, 2), (8, 1.2, 4), M["concrete"]); mb.box((0, 0, 12), (8, 1.2, 4), M["concrete"])
            mb.box((0, 0, 7), (7.8, 0.2, 5.8), M["glass"])
        elif kind == "Door":
            mb.box((-6, 0, 7), (4, 1.2, 14), M["concrete"]); mb.box((6, 0, 7), (4, 1.2, 14), M["concrete"])
            mb.box((0, 0, 12), (8, 1.2, 4), M["concrete"]); mb.box((0, -0.7, 10.2), (8.6, 0.3, 0.5), M["hazard"])
        else:
            h = 9 if kind == "Damaged" else 6
            mb.box((-4, 0, 7), (8, 1.2, 14), M["concrete"]); mb.box((4, 0, h / 2), (8, 1.2, h), M["concrete"])
            for k in range(3):
                mb.box((1 + k * 2.5, 0, h + 1.5), (0.3, 0.3, 3 + k), M["rust"], rot=(0, 0.2 * (k - 1), 0))
        lib(f"Wall_{kind}_16", mb, "Architecture")
    mb = B(); mb.box((0, 0, 7), (2.4, 2.4, 14), M["concrete_dark"]); lib("Column_14", mb, "Architecture")
    mb = B(); mb.box((0, 0, -0.5), (16, 16, 1), M["concrete"]); lib("Floor_16", mb, "Architecture")
    mb = B(); mb.box((0, 0, -0.5), (16, 16, 1), M["concrete_dark"]); mb.box((0, -7.4, 1), (16, 1.2, 2.4), M["concrete_dark"]); lib("Roof_Edge_16", mb, "Architecture")
    mb = B()
    for k in range(14):
        mb.box((0, -6.5 + k * 1.0, 0.5 + k * 1.0 - 0.5), (6, 1.0, 1.0 + k * 1.0 if False else 1.0), M["concrete_dark"])
    lib("Stairs_Straight_14", mb, "Architecture")
    mb = B(); mb.box((0, 0, 3), (10, 28, 0.8), M["concrete"], rot=(math.atan2(6, 28), 0, 0)); lib("Ramp_6", mb, "Architecture")
    mb = B()
    for s in (-1, 1):
        mb.box((s * 1, 0, 7), (0.3, 0.3, 14), M["yellow_metal"])
    for k in range(13):
        mb.box((0, 0, 1 + k), (2, 0.25, 0.25), M["yellow_metal"])
    lib("Ladder_14", mb, "Architecture")
    mb = B()
    mb.box((0, 0, 0), (24, 16, 1.6), M["concrete"])
    for s in (-1, 1):
        mb.box((0, s * 7.6, 1.4), (24, 0.8, 2.0), M["concrete_light"])
    for s in (-1, 1):
        mb.box((s * 9, 0, -6), (3, 12, 10), M["concrete_dark"])
    lib("Bridge_Segment_24", mb, "Architecture")
    mb = B()
    mb.box((0, 0, 0), (16, 6, 0.3), M["steel"])
    for s in (-1, 1):
        mb.box((0, s * 2.9, 1.8), (16, 0.2, 0.2), M["yellow_metal"]); mb.box((0, s * 2.9, 0.9), (16, 0.15, 0.15), M["yellow_metal"])
        for k in range(5):
            mb.box((-8 + k * 4, s * 2.9, 1), (0.2, 0.2, 2), M["steel"])
    lib("Catwalk_16", mb, "Architecture")
    mb = B()
    mb.box((0, 0, 2.0), (8, 0.2, 0.2), M["yellow_metal"]); mb.box((0, 0, 1.0), (8, 0.15, 0.15), M["yellow_metal"])
    for k in range(3):
        mb.box((-4 + k * 4, 0, 1), (0.25, 0.25, 2.1), M["steel"])
    lib("Railing_8", mb, "Architecture")

    # --- terrain
    for i in range(3):
        mb = B()
        for k in range(5 + i):
            blob(mb, (RNG.uniform(-10, 10), RNG.uniform(-4, 4), RNG.uniform(0, 14)), RNG.uniform(6, 11), M["rock"], seed=i * 10 + k, squash=(1.3, 0.8, 1.0), rough=0.3)
        lib(f"Cliff_Section_{'ABC'[i]}", mb, "Terrain")
    for i, (r, sq) in enumerate([(2.5, (1, 0.9, 0.7)), (4.5, (1.2, 1, 0.8)), (8, (1.3, 1.1, 0.9))]):
        for v in range(2):
            mb = B(); blob(mb, (0, 0, r * 0.4), r, M["rock"], seed=i * 3 + v, squash=sq, rough=0.4)
            lib(f"Rock_{'SML'[i]}_{v + 1}", mb, "Terrain")
    mb = B()
    for k in range(9):
        blob(mb, (RNG.uniform(-4, 4), RNG.uniform(-4, 4), RNG.uniform(0, 1.5)), RNG.uniform(0.8, 2.2), M["concrete_dark"], seed=40 + k, rough=0.5, subdiv=1)
    for k in range(4):
        mb.box((RNG.uniform(-3, 3), RNG.uniform(-3, 3), 0.8), (RNG.uniform(2, 5), RNG.uniform(1, 3), 0.8), M["concrete"], rot=(RNG.uniform(-0.4, 0.4), RNG.uniform(-0.4, 0.4), RNG.uniform(0, 3)))
        mb.box((RNG.uniform(-3, 3), RNG.uniform(-3, 3), 1.5), (0.3, 0.3, 3), M["rust"], rot=(RNG.uniform(-0.8, 0.8), RNG.uniform(-0.8, 0.8), 0))
    lib("Rubble_Pile", mb, "Terrain")
    for v in range(2):
        mb = B()
        for k in range(14):
            a = RNG.uniform(0, 6.28); r = RNG.uniform(0, 2.2); hgt = RNG.uniform(1.2, 3.2)
            mb.box((math.cos(a) * r, math.sin(a) * r, hgt / 2), (0.15, 0.5, hgt), M["grass"], rot=(RNG.uniform(-0.4, 0.4), RNG.uniform(-0.4, 0.4), RNG.uniform(0, 3)))
        lib(f"Grass_Clump_{v + 1}", mb, "Vegetation")
    for v in range(3):
        mb = B()
        for k in range(4):
            x = RNG.uniform(-3, 3); ln = RNG.uniform(6, 14)
            tube(mb, [(x, 0, 0), (x + RNG.uniform(-1, 1), -0.3, -ln * 0.5), (x + RNG.uniform(-1.5, 1.5), -0.2, -ln)], [0.35, 0.3, 0.15], M["moss"], sides=5)
        lib(f"Vine_Hanging_{v + 1}", mb, "Vegetation")
    mb = B(); blob(mb, (0, 0, 0), 3, M["moss"], seed=7, squash=(1.4, 1.2, 0.18), rough=0.3); lib("Moss_Patch", mb, "Vegetation")
    for v in range(2):
        mb = B(); blob(mb, (0, 0, 0.05), 4 + v * 3, M["toxic"], seed=60 + v, squash=(1.3, 1, 0.03), rough=0.4)
        lib(f"Toxic_Puddle_{v + 1}", mb, "Toxic")

    # --- industrial
    mb = B(); mb.cyl((0, 0, 0), 1.2, 16, M["rust"], axis="X")
    for s in (-1, 1):
        mb.cyl((s * 7.5, 0, 0), 1.5, 0.8, M["steel"], axis="X")
    lib("Pipe_Straight_16", mb, "Industrial")
    mb = B(); tube(mb, [(0, 0, 0), (4, 0, 0), (6, 0, 2), (6, 0, 6)], [1.2, 1.2, 1.2, 1.2], M["rust"], sides=10); lib("Pipe_Elbow", mb, "Industrial")
    mb = B()
    mb.cyl((0, 0, 5), 1.0, 24, M["yellow_metal"], axis="X"); mb.cyl((0, 2.6, 5), 0.7, 24, M["rust"], axis="X")
    for k in range(3):
        mb.box((-9 + k * 9, 1.3, 2.5), (0.6, 4, 5), M["steel"])
    lib("Pipe_Run_24", mb, "Industrial")
    mb = B(); mb.box((0, 0, 1.6), (5, 3.5, 3.2), M["steel"]); mb.cyl((0, 0, 3.6), 1.2, 0.8, M["steel"]);
    for k in range(5):
        mb.box((-2 + k, -1.8, 1.6), (0.15, 0.1, 2.6), M["black"])
    lib("AC_Unit", mb, "Industrial")
    mb = B(); mb.box((0, 0, 2), (4, 6, 4), M["olive"]); mb.cyl((0, 3.4, 2.5), 1.3, 1.2, M["steel"], axis="Y"); mb.box((0, -3.2, 3.5), (2, 0.3, 1), M["hazard"]); lib("Vent_Unit", mb, "Industrial")
    for v, (r, h) in enumerate([(5, 12), (3.5, 16)]):
        mb = B(); mb.cyl((0, 0, h / 2 + 1), r, h, M["steel"], sides=18); mb.cyl((0, 0, h * 0.7), r + 0.2, 1.2, M["hazard"], sides=18)
        for k in range(4):
            a = k * math.pi / 2
            mb.box((math.cos(a) * r * 0.8, math.sin(a) * r * 0.8, 0.5), (1, 1, 1.2), M["rust"])
        mb.cyl((r + 0.4, 0, h * 0.4), 0.5, 0.6, M["toxic"], axis="X")
        lib(f"Chem_Tank_{v + 1}", mb, "Industrial")
    mb = B(); mb.box((0, 0, 2), (9, 4.5, 4), M["yellow_metal"]); mb.box((-3, 0, 4.4), (2, 3, 0.8), M["black"]); mb.cyl((3.2, 0, 5), 0.5, 2.5, M["rust"])
    mb.box((4.6, 0, 2), (0.2, 3.5, 2.5), M["hazard"]); lib("Generator", mb, "Industrial")
    mb = B(); mb.cyl((0, 0, 3), 0.4, 6, M["steel"]); mb.cyl((0, 0, 7.5), 4, 0.5, M["concrete_light"], axis="Y"); mb.box((0, -1.5, 7.5), (0.3, 3, 0.3), M["steel"]); lib("Satellite_Dish", mb, "Industrial")
    mb = B()
    for k in range(4):
        z = k * 8
        w = 4 - k * 0.8
        for sx in (-1, 1):
            for sy in (-1, 1):
                mb.box((sx * w / 2, sy * w / 2, z + 4), (0.4, 0.4, 8), M["steel"], rot=(sy * -0.05, sx * 0.05, 0))
    mb.box((0, 0, 34), (0.4, 0.4, 6), M["steel"]); mb.box((0, 0, 37.2), (0.9, 0.9, 0.9), M["red_light"])
    lib("Radio_Antenna", mb, "Industrial")
    mb = B(); mb.box((0, 0, 2.5), (8, 6, 5), M["steel"]); mb.box((0, 0, 6), (3, 3, 2), M["rust"]); mb.cyl((-4.5, 0, 3), 1.6, 1.0, M["black"], axis="X"); mb.box((0, -3.1, 2), (6, 0.2, 0.6), M["hazard"])
    lib("Machine_Press", mb, "Industrial")
    mb = B(); mb.cyl((0, 0, 9), 0.35, 18, M["steel"]); mb.box((1.6, 0, 17.8), (3.6, 0.5, 0.5), M["steel"]); mb.box((3.4, 0, 17.6), (1.6, 1.2, 0.5), M["floodlight"]); lib("Streetlight", mb, "Industrial")
    mb = B()
    for sx in (-1, 1):
        for sy in (-1, 1):
            mb.box((sx * 1.5, sy * 1.5, 11), (0.4, 0.4, 22), M["steel"])
    mb.box((0, 0, 22.5), (5, 5, 0.6), M["steel"])
    for k in range(4):
        mb.box((-1.8 + k * 1.2, -1.5, 24), (1.0, 0.6, 1.0), M["floodlight"])
    lib("Floodlight_Tower", mb, "Industrial")

    # --- military
    for v in range(2):
        mb = B(); mb.box((0, 0, 1.8), (10, 2.4, 3.6), M["concrete_light"] if v == 0 else M["concrete"]); mb.box((0, 0, 1.0), (10.05, 2.45, 1.0), M["hazard"])
        lib(f"Jersey_Barrier_{v + 1}", mb, "Military")
    mb = B()
    mb.box((0, 0, 4.5), (16, 0.15, 9), M["steel"])
    for k in range(3):
        mb.box((-8 + k * 8, 0, 5), (0.4, 0.4, 10), M["rust"])
    tube(mb, [(-8, 0, 10.3), (0, 0, 10.3), (8, 0, 10.3)], [0.6, 0.6, 0.6], M["steel"], sides=6)
    lib("ChainLink_Fence_16", mb, "Military")
    mb = B()
    for s in (-1, 1):
        mb.box((s * 9, 0, 6), (1.2, 1.2, 12), M["steel"]); mb.box((s * 4.5, 0, 6), (8.6, 0.3, 11), M["steel"])
    mb.box((0, 0, 12.3), (19, 1, 0.8), M["hazard"]); lib("Security_Gate", mb, "Military")
    mb = B()
    for row in range(3):
        for k in range(5 - (row % 2)):
            mb.box((-4 + k * 2 + (row % 2), 0, 0.5 + row * 0.9), (2.0, 1.4, 0.9), M["sandbag"], rot=(0, 0, RNG.uniform(-0.1, 0.1)))
    lib("Sandbag_Wall", mb, "Military")
    for v, mat in enumerate((M["wood"], M["olive"])):
        mb = B(); mb.box((0, 0, 1.5), (3, 3, 3), mat); mb.box((0, 0, 3.05), (3.1, 3.1, 0.2), M["black"]); mb.box((0, -1.52, 1.5), (2, 0.05, 0.6), M["fabric_yellow"])
        lib(f"Supply_Crate_{v + 1}", mb, "Military")
    mb = B(); mb.box((0, 0, 0.7), (3, 1.6, 1.4), M["olive"]); mb.box((0, 0, 1.45), (3.1, 1.7, 0.15), M["black"]); lib("Ammo_Box", mb, "Military")
    for v, mat in enumerate((M["rust"], M["olive"])):
        mb = B(); mb.box((0, 0, 4.25), (20, 8, 8.5), mat)
        for k in range(10):
            mb.box((-9 + k * 2, -4.05, 4.25), (0.6, 0.15, 8), M["steel"])
        lib(f"Shipping_Container_{v + 1}", mb, "Military")
    mb = B(); mb.box((0, 0, 3), (0.3, 0.3, 6), M["steel"]); mb.box((0, -0.2, 5.5), (4, 0.15, 3), M["fabric_yellow"]); mb.box((0, -0.3, 5.5), (3.2, 0.05, 0.6), M["black"]); lib("Warning_Sign", mb, "Military")
    for v in range(2):
        mb = B()
        body = M["rust"]
        mb.box((0, 0, 2.2), (6.5, 14, 2.6), body); mb.box((0, 0.6, 4.4), (6, 7, 2.0), body)
        mb.box((0, -2.8, 4.4), (5.6, 0.2, 1.7), M["glass"])
        for sx in (-1, 1):
            for sy in (-1, 1):
                mb.cyl((sx * 3.2, sy * 4.4, 1.2), 1.2, 1.0, M["black"], axis="X")
        if v == 1:
            mb.box((0, 5, 3.6), (6.6, 4, 0.2), M["concrete_dark"])  # crushed roof debris
        lib(f"Car_Wreck_{v + 1}", mb, "Military")
    mb = B(); mb.box((0, -3, 3), (7.5, 6, 5), M["olive"]); mb.box((0, 5, 4.5), (8, 12, 7), M["olive"]); mb.box((0, -5.9, 3.6), (6.5, 0.2, 2), M["glass"])
    for sx in (-1, 1):
        for sy in (-4, 3, 8):
            mb.cyl((sx * 3.8, sy, 1.6), 1.6, 1.2, M["black"], axis="X")
    lib("Military_Truck", mb, "Military")
    mb = B(); mb.box((0, 0, 0), (6, 0.15, 9), M["fabric_yellow"])
    for k in range(3):
        mb.box((-2 + k * 2, -0.2, -5), (1.6, 0.1, 1.6), M["fabric_yellow"], rot=(0, math.pi / 4, 0))
    lib("Quarantine_Banner", mb, "Military")
    mb = B()
    for sx in (-1, 1):
        for sy in (-1, 1):
            mb.box((sx * 4, sy * 4, 11), (0.8, 0.8, 22), M["rust"])
    mb.box((0, 0, 22), (11, 11, 0.8), M["wood"]); mb.box((0, 0, 25), (9, 9, 5), M["concrete_dark"]); mb.box((0, 0, 27.8), (11.5, 11.5, 0.6), M["black"])
    for sx in (-1, 1):
        mb.box((sx * 5.6, 0, 23.4), (0.3, 11, 0.3), M["yellow_metal"]); mb.box((0, sx * 5.6, 23.4), (11, 0.3, 0.3), M["yellow_metal"])
    mb.box((0, -4.6, 25.5), (6, 0.2, 2), M["lit_warm"]); mb.box((0, -4.6, 29), (2.4, 1, 1.2), M["floodlight"])
    mb.box((4.4, 0, 11), (0.8, 2, 22), M["yellow_metal"])  # ladder
    lib("Watchtower", mb, "Military")

    # --- interior / lab props
    mb = B(); mb.box((0, 0, 2.2), (8, 3, 0.3), M["steel"])
    for sx in (-1, 1):
        mb.box((sx * 3.6, 0, 1.1), (0.4, 2.6, 2.2), M["steel"])
    mb.cyl((-2, 0, 2.9), 0.4, 1.2, M["toxic"]); mb.cyl((1.5, 0.5, 2.8), 0.3, 1.0, M["glass"])
    lib("Lab_Bench", mb, "Interior")
    mb = B(); mb.cyl((0, 0, 0.5), 2.2, 1.0, M["steel"]); mb.cyl((0, 0, 4.5), 1.8, 7, M["glass"]); mb.cyl((0, 0, 4.5), 1.2, 6.5, M["toxic"]); mb.cyl((0, 0, 8.3), 2.2, 0.8, M["steel"])
    lib("Containment_Pod", mb, "Interior")
    mb = B(); mb.box((0, 0, 4), (2, 10, 8), M["steel"]); mb.box((-1.05, 0, 5), (0.1, 8, 4), M["lit_green"]); lib("Server_Rack_Wall", mb, "Interior")


# ---------------------------------------------------------------- phase 3 placement
def along(pts, spacing, offset=0.0, start=0.0):
    """Points every `spacing` studs along a polyline, pushed sideways by `offset`; yields (x, y, yaw)."""
    out = []
    acc = start
    for a, b in zip(pts, pts[1:]):
        A, B = V((a[0], a[1], 0)), V((b[0], b[1], 0))
        d = B - A
        ln = d.length
        if ln < 1e-3:
            continue
        u = d / ln
        side = V((-u.y, u.x, 0))
        t = acc
        while t < ln:
            p = A + u * t + side * offset
            out.append((p.x, p.y, math.atan2(u.y, u.x)))
            t += spacing
        acc = t - ln
    return out


def phase3(M):
    build_library(M)
    # rocky cliffs: layered cliff sections all round the plateau edge, facing outwards
    isl = L.ISLAND + [L.ISLAND[0]]
    for i, (x, y, yaw) in enumerate(along(isl, 26, offset=-4)):
        name = f"Cliff_Section_{'ABC'[i % 3]}"
        for tier, (dz, sc) in enumerate(((-12, 1.3), (-32, 1.6), (-56, 1.9))):
            place(name, (x - math.sin(yaw) * tier * 6, y + math.cos(yaw) * tier * 6), yaw + RNG.uniform(-0.3, 0.3), sc * RNG.uniform(0.85, 1.15), col="01_Terrain", z=_ground(x, y) + dz)
    # boulders on the high-ground rim (cover, not along roads)
    for (x, y, yaw) in along(isl, 37, offset=-26, start=10):
        import b14_map
        if b14_map._gate_cut(x, y) > 12 and b14_map._pad(x, y) > 6:
            place(f"Rock_{RNG.choice('ML')}_{RNG.randint(1, 2)}", (x, y), RNG.uniform(0, 6.3), RNG.uniform(0.8, 1.4), col="01_Terrain")

    # gates: checkpoint dressing, main Quarantine Entrance (West) gets the full set
    for gname, ((gx, gy), yaw) in L.GATES.items():
        fwd = V((math.cos(yaw), math.sin(yaw), 0))
        side = V((-fwd.y, fwd.x, 0))
        P = lambda a, b: (gx + fwd.x * a + side.x * b, gy + fwd.y * a + side.y * b)
        place("Watchtower", P(-14, 26), yaw, col="07_Military_Props")
        place("Watchtower", P(-14, -26), yaw, col="07_Military_Props")
        for k in (-1, 1):
            place("Sandbag_Wall", P(-28, k * 13), yaw + math.pi / 2, col="07_Military_Props")
            place("Jersey_Barrier_1", P(-40, k * 7), yaw + math.pi / 2 + k * 0.3, col="07_Military_Props")
        place("Floodlight_Tower", P(-24, 30), yaw, col="06_Industrial_Props")
        place("Warning_Sign", P(-30, -18), yaw + math.pi, col="07_Military_Props")
        for k in range(3):
            place(f"Supply_Crate_{k % 2 + 1}", P(-20 - k * 3.2, -20 - (k % 2) * 3), yaw + RNG.uniform(-0.3, 0.3), col="07_Military_Props")
        if gname == "West":
            place("Military_Truck", P(-60, -14), yaw + 0.25, col="07_Military_Props")
            place("Car_Wreck_1", P(-75, 16), yaw + 1.9, col="07_Military_Props")
            place("Shipping_Container_2", P(-48, 30), yaw, col="07_Military_Props")
            place("Shipping_Container_1", P(-48, -34), yaw + 0.05, col="07_Military_Props")
            for k in range(-2, 3):
                place("ChainLink_Fence_16", P(-6, 40 + k * 0), yaw + math.pi / 2, col="07_Military_Props") if k == 0 else None
            place("Quarantine_Banner", P(-7, 21), yaw + math.pi / 2, col="07_Military_Props", z=_ground(*P(-7, 21)) + 14)
            place("Ammo_Box", P(-24, 8), yaw, col="07_Military_Props")

    # streets: lights, wrecks, barricade chokepoints, fences with spider banners, rubble
    for name, w, pts in L.ROADS:
        for i, (x, y, yaw) in enumerate(along(pts, 64, offset=w / 2 + 2.5, start=20)):
            place("Streetlight", (x, y), yaw - math.pi / 2, col="06_Industrial_Props")
        for i, (x, y, yaw) in enumerate(along(pts, 90, offset=RNG.choice([-1, 1]) * w * 0.22, start=45)):
            place(f"Car_Wreck_{i % 2 + 1}", (x, y), yaw + RNG.uniform(-0.6, 0.6) + (math.pi if i % 3 == 0 else 0), col="07_Military_Props")
    for (x, y, yaw) in along(L.ROADS[1][2], 120, offset=0, start=60) + along(L.ROADS[3][2], 130, offset=0, start=80):
        for k in (-1, 1):
            place(f"Jersey_Barrier_{(k + 3) // 2}", (x - math.sin(yaw) * k * 6, y + math.cos(yaw) * k * 6), yaw + math.pi / 2 + k * 0.25, col="07_Military_Props")
    # chain-link fence line with spider banners beside the West Avenue (the 3/4 reference shot)
    for (x, y, yaw) in along([(-236, 120), (-236, 40)], 16, offset=0):
        place("ChainLink_Fence_16", (x, y), yaw, col="07_Military_Props")
    place("Quarantine_Banner", (-236.5, 80), math.pi / 2, col="07_Military_Props", z=6)
    for (name, (cx, cy), (w, d), floors, fh, style, enter) in L.BUILDINGS:
        for k in range(2):
            a = RNG.uniform(0, 6.28)
            place("Rubble_Pile", (cx + math.cos(a) * (w / 2 + 4), cy + math.sin(a) * (d / 2 + 4)), RNG.uniform(0, 6.3), RNG.uniform(0.8, 1.4), col="01_Terrain")
        # rooftop gear
        rz = 0.4 + floors * fh
        place("AC_Unit", (cx - w * 0.25, cy - d * 0.2), 0, col="06_Industrial_Props", z=rz)
        if floors >= 3:
            place("Satellite_Dish" if RNG.random() < 0.5 else "Radio_Antenna", (cx - w * 0.3, cy + d * 0.25), RNG.uniform(0, 6), col="06_Industrial_Props", z=rz)
        # vines hanging from the roofline on two faces
        for k in range(int(w / 14)):
            place(f"Vine_Hanging_{RNG.randint(1, 3)}", (cx - w / 2 + 6 + k * 14, cy - d / 2 - 1.0), 0, col="08_Vegetation", z=rz + RNG.uniform(-2, 0))
        for k in range(int(d / 16)):
            place(f"Vine_Hanging_{RNG.randint(1, 3)}", (cx + w / 2 + 1.0, cy - d / 2 + 6 + k * 16), math.pi / 2, col="08_Vegetation", z=rz - fh * RNG.uniform(0, 1))
        for k in range(4):
            a = RNG.uniform(0, 6.28)
            place(f"Grass_Clump_{RNG.randint(1, 2)}", (cx + math.cos(a) * (w / 2 + 2), cy + math.sin(a) * (d / 2 + 2)), RNG.uniform(0, 6), col="08_Vegetation")
    # industrial district: pipes + tanks + generators around the facility and the power hall
    (fx, fy), (fw, fd) = L.BUILDINGS[0][1], L.BUILDINGS[0][2]
    for k in range(5):
        place("Pipe_Run_24", (fx - fw / 2 + 14 + k * 26, fy + fd / 2 + 6), 0, col="06_Industrial_Props")
    for k in range(3):
        place(f"Chem_Tank_{k % 2 + 1}", (fx + fw / 2 + 10, fy + 30 - k * 16), 0, col="06_Industrial_Props")
    place("Pipe_Elbow", (fx + fw / 2 + 2, fy + 40), 0, col="06_Industrial_Props")
    px, py = 240, -155
    for k in range(3):
        place("Generator", (px - 18 + k * 12, py - 26), 0, col="06_Industrial_Props")
    place("Pipe_Run_24", (px, py + 24), 0, col="06_Industrial_Props")
    place("Machine_Press", (px + 32, py), math.pi / 2, col="06_Industrial_Props")
    for k in range(4):
        place(f"Chem_Tank_{k % 2 + 1}", (130 + k * 10, -280 + (k % 2) * 8), 0, col="06_Industrial_Props")
    # extraction: floodlight towers, comms, barriers
    (ex, ey), er = L.EXTRACTION
    for k in range(4):
        a = k * math.pi / 2 + 0.4
        place("Floodlight_Tower", (ex + math.cos(a) * (er + 6), ey + math.sin(a) * (er + 6)), a + math.pi, col="06_Industrial_Props")
    place("Radio_Antenna", (ex + 14, ey + er + 14), 0, col="06_Industrial_Props")
    place("Satellite_Dish", (ex - 12, ey + er + 12), 2.4, col="06_Industrial_Props")
    for k in range(6):
        a = -1.2 + k * 0.45
        place("Jersey_Barrier_2", (ex + math.cos(a) * (er + 18), ey + math.sin(a) * (er + 18)), a + math.pi / 2, col="07_Military_Props")
    # facility interior: lab benches, containment pods, server racks (Area C research rooms)
    for k in range(4):
        place("Lab_Bench", (fx - 50 + k * 14, fy - 30), 0, col="04_Interiors", z=0.4)
        place("Lab_Bench", (fx - 50 + k * 14, fy - 12), 0, col="04_Interiors", z=0.4)
    for k in range(5):
        place("Containment_Pod", (fx + 10 + k * 9, fy - 50), 0, col="04_Interiors", z=0.4)
    for k in range(3):
        place("Server_Rack_Wall", (fx + 70, fy - 30 + k * 12), 0, col="04_Interiors", z=0.4)
    for (name, (cx, cy), (w, d), floors, fh, style, enter) in L.BUILDINGS:
        if style == "lab":
            for k in range(3):
                place("Lab_Bench", (cx - w / 4 + k * 8, cy - d / 4), 0, col="04_Interiors", z=0.4)
            place("Containment_Pod", (cx + w / 4, cy + d / 5), 0, col="04_Interiors", z=0.4)
    # gameplay markers: loot, pickups, defence, secrets, enemy spawns, expansion gates
    loot = [(-275, 158, 0.6), (-290, -58, 0.6), (-178, -62, 28.6), (98, -168, 0.6), (350, -188, 42.6), (-33, 230, 0.6), (-92, -60, 14.6)]
    for i, (x, y, z) in enumerate(loot):
        wk.marker(f"LOOT_Container_{i + 1}", (x, y, z), "loot", size=3)
    for i, (x, y) in enumerate([(-220, 0), (-60, -108), (150, -110), (300, -60), (-150, 92), (60, 88)]):
        wk.marker(f"PICKUP_{'Health' if i % 2 == 0 else 'Ammo'}_{i // 2 + 1}", (x + 14, y + 14, max(_ground(x + 14, y + 14), 0)), "pickup_health" if i % 2 == 0 else "pickup_ammo", size=2)
    for i, (x, y, z) in enumerate([(-268, 240, 28.4), (98, -168, 70.4), (352, -188, 56.4), (338, -10, 8)]):
        wk.marker(f"DEFENSE_Position_{i + 1}", (x, y, z), "defense", size=3)
    for i, (x, y, z) in enumerate([(-73, 193, -11.6), (-200, -160, 34), (290, -200, 14.4)]):
        wk.marker(f"SECRET_Reward_{i + 1}", (x, y, z), "secret", size=2)
    hx, hy = L.HIVE_CENTER
    for i in range(6):
        a = i * math.pi / 3
        x, y = hx + math.cos(a) * 85, hy + math.sin(a) * 85
        wk.marker(f"SPAWN_Enemy_Hive_{i + 1}", (x, y, _ground(x, y)), "enemy_spawn", size=3)
    for i, (x, y) in enumerate(L.HIVE_MINES):
        wk.marker(f"SPAWN_Enemy_Mine_{i + 1}", (x + 20, y + 20, _ground(x + 20, y + 20)), "enemy_spawn", size=3)
    for i, (x, y) in enumerate([(150, 318), (-380, 220), (395, 120)]):
        wk.marker(f"EXPANSION_Gate_{i + 1}", (x, y, _ground(x, y)), "expansion", size=6)


# ---------------------------------------------------------------- phase 4: infestation
def hive_mound(mb, c, radius, M, seed, height=1.0, pods=8, vents=4):
    cx, cy, cz = c
    rng = random.Random(seed)
    for k in range(7):
        a = rng.uniform(0, 6.28)
        r = radius * rng.uniform(0, 0.45)
        blob(mb, (cx + math.cos(a) * r, cy + math.sin(a) * r, cz + radius * 0.25 * height), radius * rng.uniform(0.45, 0.7),
             M["organic"], seed=seed + k, squash=(1, 1, 0.8 * height), rough=0.3)
    for k in range(pods):
        a = rng.uniform(0, 6.28)
        r = radius * rng.uniform(0.3, 0.75)
        z = cz + radius * rng.uniform(0.2, 0.7) * height
        blob(mb, (cx + math.cos(a) * r, cy + math.sin(a) * r, z), radius * rng.uniform(0.12, 0.22), M["egg"], seed=seed + 50 + k, rough=0.15, subdiv=2)
    for k in range(vents):
        a = rng.uniform(0, 6.28)
        r = radius * 0.62
        blob(mb, (cx + math.cos(a) * r, cy + math.sin(a) * r, cz + radius * 0.35 * height), radius * 0.16, M["hivegreen"], seed=seed + 90 + k, squash=(1, 1, 0.6), rough=0.1)
    # root tendrils arching out and down into the ground
    for k in range(10):
        a = k / 10 * 6.28 + rng.uniform(-0.2, 0.2)
        r0, r1 = radius * 0.5, radius * rng.uniform(1.3, 2.2)
        pts = [(cx + math.cos(a) * r0, cy + math.sin(a) * r0, cz + radius * 0.5 * height),
               (cx + math.cos(a) * (r0 + r1) / 2, cy + math.sin(a) * (r0 + r1) / 2, cz + radius * 0.45 * height),
               (cx + math.cos(a) * r1, cy + math.sin(a) * r1, _ground(cx + math.cos(a) * r1, cy + math.sin(a) * r1) + 0.3)]
        tube(mb, pts, [radius * 0.09, radius * 0.07, radius * 0.03], M["root"], sides=7)


def phase4(M):
    import b14_map
    _rm = [ob for ob in bpy.data.objects if ob.name.startswith("Mass_HiveCore")]
    for ob in _rm:
        bpy.data.objects.remove(ob, do_unlink=True)
    B = wk.MeshBuilder
    # hive asset variants into the library
    for nm, rad, pods, seed in (("Nest_Small", 6, 4, 1), ("Hive_Medium", 12, 7, 2), ("HiveMine_Large", 20, 10, 3)):
        mb = B(); hive_mound(mb, (0, 0, 0), rad, M, seed, pods=pods); lib(nm, mb, "Hive")
    for v in range(2):
        mb = B()
        for k in range(5 + v * 3):
            blob(mb, (RNG.uniform(-2, 2), RNG.uniform(-2, 2), RNG.uniform(0.5, 2.5)), RNG.uniform(1.0, 1.8), M["egg"], seed=200 + k + v * 10, rough=0.12)
        lib(f"Egg_Cluster_{v + 1}", mb, "Hive")
    for v in range(3):
        mb = B()
        a = v * 1.3
        tube(mb, [(0, 0, 0.3), (6, 2 * math.sin(a), 1.5), (12, -2, 0.6), (18, 1, 0.2)], [1.3, 1.0, 0.7, 0.2], M["root"], sides=7)
        lib(f"Tendril_{v + 1}", mb, "Hive")
    mb = B(); blob(mb, (0, 0, 2), 2.5, M["hivegreen"], seed=300, squash=(1, 1, 1.2), rough=0.15); blob(mb, (0, 0, 0.6), 3, M["organic"], seed=301, squash=(1, 1, 0.4)); lib("Toxic_Sac", mb, "Hive")
    mb = B(); mb.box((0, 0, 7), (16, 1.2, 14), M["concrete"])
    for k in range(6):
        blob(mb, (RNG.uniform(-6, 6), -1.0, RNG.uniform(1, 12)), RNG.uniform(1.5, 3), M["organic"], seed=320 + k, squash=(1, 0.4, 1))
    blob(mb, (2, -1.4, 5), 1.2, M["egg"], seed=330)
    lib("Wall_Infested_16", mb, "Hive")
    mb = B(); blob(mb, (0, 0, 0), 8, M["organic"], seed=340, squash=(1.4, 1.1, 0.08), rough=0.5); lib("Organic_Ground", mb, "Hive")

    # ---- Area E: the central boss hive + surrounding smaller hives in the Broodmother arena
    hx, hy = L.HIVE_CENTER
    hz = b14_map.ground_z(hx, hy)
    mb = B()
    hive_mound(mb, (hx, hy, hz - 2), 34, M, 777, height=1.0, pods=16, vents=7)
    blob(mb, (hx, hy, hz + 26), 9, M["egg"], seed=780, rough=0.12)      # glowing crown sac
    ob = mb.finish("Boss_Hive_Core", "09_Hive_Assets")
    col = wk.MeshBuilder(); col.cyl((hx, hy, hz + 10), 26, 24, M["marker"], sides=12)
    col.finish("Boss_Hive_Core_Collision", "13_Collision_Meshes").hide_render = True
    for k, a in enumerate((0.5, 2.2, 3.6, 5.0)):
        x, y = hx + math.cos(a) * 62, hy + math.sin(a) * 62
        place("Hive_Medium", (x, y), a, 1.0 + 0.2 * (k % 2), col="09_Hive_Assets")
        place(f"Egg_Cluster_{k % 2 + 1}", (hx + math.cos(a + 0.5) * 45, hy + math.sin(a + 0.5) * 45), a, 1.4, col="09_Hive_Assets")
    for k in range(14):
        a = k / 14 * 6.28
        place(f"Tendril_{k % 3 + 1}", (hx + math.cos(a) * 40, hy + math.sin(a) * 40), a, (1.5, 1.5, 1.5), col="09_Hive_Assets")
    for k in range(8):
        a = k / 8 * 6.28 + 0.2
        place("Organic_Ground", (hx + math.cos(a) * 70, hy + math.sin(a) * 70), a, 1.2, col="09_Hive_Assets")
    # arena cover + elevated positions: rock outcrops, rubble, barricades in a ring at 80-95 studs
    for k in range(10):
        a = k / 10 * 6.28 + 0.15
        r = 88 + (k % 2) * 8
        x, y = hx + math.cos(a) * r, hy + math.sin(a) * r
        if k % 3 == 0:
            place("Rock_L_1", (x, y), a, 1.2, col="01_Terrain")
        elif k % 3 == 1:
            place("Rubble_Pile", (x, y), a, 1.5, col="01_Terrain")
        else:
            place("Jersey_Barrier_2", (x, y), a + math.pi / 2, col="07_Military_Props")
    # ---- the 4 Hive Mine objectives
    for i, (x, y) in enumerate(L.HIVE_MINES):
        place("HiveMine_Large", (x, y), RNG.uniform(0, 6.3), 1.0, col="09_Hive_Assets")
        place(f"Egg_Cluster_{i % 2 + 1}", (x + 16, y - 10), 0, col="09_Hive_Assets")
        place("Organic_Ground", (x - 12, y + 8), 0.5, col="09_Hive_Assets")
    # ---- infestation creeping over nearby buildings (Area E edge + south-east)
    for (x, y, yaw) in [(53, 150, math.pi / 2), (53, 120, math.pi / 2), (326, -150, math.pi / 2), (215, -140, 0)]:
        place("Wall_Infested_16", (x + 1.5, y), yaw, col="09_Hive_Assets", z=0.4)
    for k in range(8):
        x, y = RNG.uniform(-300, 300), RNG.uniform(-250, 250)
        import b14_map as bm_
        if bm_._pad(x, y) > 8 and bm_._gate_cut(x, y) > 6:
            place("Nest_Small", (x, y), RNG.uniform(0, 6.3), col="09_Hive_Assets")
    # ---- Area D toxic drainage: puddles along the rivers, broken drain pipes spilling into them,
    # a covered concrete culvert over a stretch of the main river (underground drainage tunnel)
    for name, w, pts in L.RIVERS:
        for i, (x, y, yaw) in enumerate(along(pts, 34, offset=(w * 0.9) * (1 if i % 2 else -1), start=10)):
            place(f"Toxic_Puddle_{i % 2 + 1}", (x, y), yaw, 1.0, col="10_Toxic_Hazards")
            place(f"Grass_Clump_{i % 2 + 1}", (x + 4, y - 3), yaw, col="08_Vegetation")
    rm = L.RIVERS[0][2]
    mb = B()
    A, Bp = V((*rm[1], 0)), V((*rm[2], 0))
    d = Bp - A
    yaw = math.atan2(d.y, d.x)
    mid = (A + Bp) / 2
    nrm = V((-math.sin(yaw), math.cos(yaw), 0))
    floor_z = -5.5
    for s in (-1, 1):
        mb.box(mid + nrm * s * 13 + V((0, 0, floor_z + 5)), (d.length, 1.6, 10), M["concrete_dark"], rot_z=yaw)
        mb.box(mid + nrm * s * 9.5 + V((0, 0, floor_z + 2.6)), (d.length, 5, 0.6), M["concrete"], rot_z=yaw)   # walkways
    mb.box(mid + V((0, 0, floor_z + 10.4)), (d.length * 0.8, 28, 1.2), M["concrete"], rot_z=yaw)              # roof slab (tunnel)
    for k in range(4):
        p = A.lerp(Bp, 0.15 + k * 0.23)
        mb.box(p + V((0, 0, floor_z + 9.6)), (1.2, 26, 0.6), M["rust"], rot_z=yaw)
    mb.finish("Drainage_Culvert_Tunnel", "05_Bridges_and_Platforms")
    wk.point_light("CulvertGlow", (mid.x, mid.y, floor_z + 6), (0.5, 1.0, 0.25), 1500, 4)
    for (x, y, yaw) in along(rm, 70, offset=11, start=30):
        place("Pipe_Elbow", (x, y), yaw + math.pi, 0.8, col="10_Toxic_Hazards", z=1.5)
    # small road bridges where roads cross the rivers
    for (x, y, yaw) in [(L.RIVERS[0][2][6][0], -110, 0.0), (-130, -2, math.pi / 2)]:
        place("Bridge_Segment_24", (x, y), yaw, col="05_Bridges_and_Platforms", z=0.0)


def build(M, phase):
    phase3(M)
    if phase >= 4:
        phase4(M)
    if phase >= 5:
        import b14_polish
        b14_polish.build(M)
