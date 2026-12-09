# Quarantine Zone B-14 — phase 5: lighting & atmosphere, skyline, collision/LOD, then exports.
import math, random, os, json
import wk
from wk import V, bpy
import b14_layout as L

RNG = random.Random(505)


def _ground(x, y):
    import b14_map
    return b14_map.ground_z(x, y)


def sky_and_fog(sc):
    """Dark green-tinted night sky with cloud noise and a big moon; thin volumetric haze."""
    world = sc.world
    nt = world.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    grad = nt.nodes.new("ShaderNodeValToRGB")
    grad.color_ramp.elements[0].position = 0.5
    grad.color_ramp.elements[0].color = wk.BK._hex("#5a8a34")
    grad.color_ramp.elements[1].position = 0.8
    grad.color_ramp.elements[1].color = wk.BK._hex("#142a10")
    nt.links.new(sep.outputs["Z"], grad.inputs["Fac"])
    clouds = nt.nodes.new("ShaderNodeTexNoise")
    clouds.inputs["Scale"].default_value = 3.0
    clouds.inputs["Detail"].default_value = 8
    nt.links.new(tc.outputs["Generated"], clouds.inputs["Vector"])
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position = 0.45
    cr.color_ramp.elements[0].color = (0, 0, 0, 1)
    cr.color_ramp.elements[1].position = 0.7
    cr.color_ramp.elements[1].color = (0.55, 0.7, 0.45, 1)
    nt.links.new(clouds.outputs["Fac"], cr.inputs["Fac"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "SCREEN"
    mix.inputs["Factor"].default_value = 0.35
    nt.links.new(grad.outputs["Color"], mix.inputs[6])
    nt.links.new(cr.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.1
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
    # low-lying toxic mist: a bounded volume layer over the plateau (a world-wide volume would
    # also swallow the moonlight, which crosses it over an infinite distance)
    fogm = bpy.data.materials.new("ToxicMist")
    fogm.use_nodes = True
    fnt = fogm.node_tree
    for n in list(fnt.nodes):
        fnt.nodes.remove(n)
    fo = fnt.nodes.new("ShaderNodeOutputMaterial")
    vol = fnt.nodes.new("ShaderNodeVolumePrincipled")
    vol.inputs["Density"].default_value = 0.0022
    vol.inputs["Color"].default_value = wk.BK._hex("#8aaa5a")
    fnt.links.new(vol.outputs["Volume"], fo.inputs["Volume"])
    mb = wk.MeshBuilder()
    mb.box((0, 0, 14), (1500, 1400, 46), fogm)
    mist = mb.finish("ToxicMist_Volume", "11_Lighting")
    mist["decor_only"] = True
    sc.cycles.volume_step_rate = 8.0
    sc.cycles.volume_max_steps = 48
    # the moon: an emissive disc far out, plus the moonlight sun lamp
    mb = wk.MeshBuilder()
    m = wk.BK.mat_plain("MoonDisc", "#e8ffd0", rough=1, emit=6)
    mb.cyl((0, 0, 0), 70, 1, m, sides=32)
    moon = mb.finish("Moon_Disc", "11_Lighting")
    moon.location = (900, 2400, 1000)
    moon.rotation_euler = (math.radians(70), 0, math.radians(200))
    sun = bpy.data.objects.get("Moon")
    sun.data.energy = 1.5
    sun.rotation_euler = (math.radians(55), 0, math.radians(200))
    sc.view_settings.exposure = 0.45


def skyline():
    """Ruined city towers ringing the plateau, with lit windows and red-beacon masts."""
    M = bpy.data.materials
    B = wk.MeshBuilder
    variants = []
    for v in range(4):
        mb = B()
        w, d, h = RNG.uniform(50, 90), RNG.uniform(50, 90), RNG.uniform(110, 260)
        mb.box((0, 0, h / 2), (w, d, h), M["ConcreteDark"])
        for k in range(RNG.randint(2, 4)):     # broken crown
            mb.box((RNG.uniform(-w / 3, w / 3), RNG.uniform(-d / 3, d / 3), h + RNG.uniform(3, 15)), (RNG.uniform(8, w / 2), RNG.uniform(8, d / 2), RNG.uniform(6, 30)), M["ConcreteDark"])
        for f in range(int(h // 12)):
            for c in range(int(w // 10)):
                if RNG.random() < 0.13:
                    mb.box((-w / 2 + 5 + c * 10, -d / 2 - 0.3, 8 + f * 12), (5, 0.4, 6), M["WindowGreen"] if RNG.random() < 0.6 else M["WindowWarm"])
        if v % 2 == 0:
            mb.box((w * 0.2, 0, h + 30), (1.5, 1.5, 60), M["ScratchedSteel"])
            mb.box((w * 0.2, 0, h + 61), (2.5, 2.5, 2.5), M["BeaconRed"])
        variants.append(mb.finish(f"Skyline_Tower_{v + 1}", "14_Modular_Asset_Library"))
        variants[-1].location = (-1400 + v * 120, -2200, 0)
    for k in range(34):
        a = k / 34 * 6.283 + RNG.uniform(-0.04, 0.04)
        r = RNG.uniform(780, 1150)
        src = variants[k % 4]
        ob = bpy.data.objects.new(f"Skyline_{k}", src.data)
        wk.link(ob, "01_Terrain")
        ob.location = (math.cos(a) * r, math.sin(a) * r, -100)
        ob.rotation_euler = (0, 0, a + math.pi / 2)
        ob["asset"] = src.name
        ob["decor_only"] = True


def light_rig():
    """Place real lamps where the props say there are lights."""
    warm = (1.0, 0.72, 0.42)
    for ob in list(bpy.data.objects):
        a = ob.get("asset")
        if not a or ob.users_collection[0].name == "14_Modular_Asset_Library":
            continue
        p, yaw = ob.location, ob.rotation_euler.z
        if a == "Streetlight":
            head = p + V((math.cos(yaw) * 3.4, math.sin(yaw) * 3.4, 17.2))
            wk.point_light(f"L_{ob.name}", head, warm, 22000, 1.5, "SPOT", target=head - V((0, 0, 10)), spot=120)
        elif a == "Floodlight_Tower":
            head = p + V((0, 0, 24))
            tgt = head + V((-math.sin(yaw) * 30, math.cos(yaw) * 30, -24))
            wk.point_light(f"L_{ob.name}", head, (1, 0.95, 0.85), 40000, 3, "SPOT", target=tgt, spot=75)
        elif a == "Watchtower":
            wk.point_light(f"L_{ob.name}", p + V((0, -5, 29)), warm, 12000, 1.5, "SPOT", target=p + V((0, -40, 0)), spot=70)
        elif a == "Radio_Antenna":
            wk.point_light(f"L_{ob.name}", p + V((0, 0, 38)), (1, 0.15, 0.08), 3000, 0.6)
        elif a in ("HiveMine_Large", "Hive_Medium"):
            wk.point_light(f"L_{ob.name}", p + V((0, 0, 8)), (1, 0.55, 0.15), 25000 if a == "HiveMine_Large" else 9000, 4)
    hx, hy = L.HIVE_CENTER
    hz = _ground(hx, hy)
    wk.point_light("L_BossHive_Core", (hx, hy, hz + 28), (1, 0.5, 0.12), 120000, 8)
    wk.point_light("L_BossHive_Green", (hx + 20, hy - 20, hz + 8), (0.5, 1, 0.2), 40000, 6)
    import b14_props
    for name, w, pts in L.RIVERS:
        for (x, y, yaw) in b14_props.along(pts, 55, start=20):
            wk.point_light(f"L_River_{name}_{int(x)}", (x, y, 2), (0.45, 1, 0.15), 14000, 6)
    # dim interior lights in enterable buildings (one per floor)
    for (name, (cx, cy), (w, d), floors, fh, style, enter) in L.BUILDINGS:
        if not enter:
            continue
        for f in range(floors):
            col = (1, 0.8, 0.55) if f % 2 == 0 else (0.6, 1, 0.4)
            wk.point_light(f"L_Int_{name}_{f}", (cx - w * 0.15, cy - d * 0.2, 0.4 + f * fh + fh - 3), col, 2500, 2)
    (ex, ey), er = L.EXTRACTION
    wk.point_light("L_Extraction_Ring", (ex, ey, 14), (1, 0.75, 0.4), 30000, 6)


def collision_and_lod():
    """Low-res terrain collision tiles; LOD1 copies (decimated) of the heavier library assets."""
    import b14_map
    M = bpy.data.materials
    tiles = wk.terrain_tiles(b14_map.height, (-480, -420, 510, 400), tile=110, res=15.0, mat=M["MarkerPink"], col="13_Collision_Meshes", prefix="TerrainCollision")
    for t in tiles:
        t.hide_render = True
    for name in ("Cliff_Section_A", "Cliff_Section_B", "Cliff_Section_C", "HiveMine_Large", "Hive_Medium", "Rock_L_1", "Rock_L_2", "Rubble_Pile"):
        src = bpy.data.objects.get(name)
        if not src:
            continue
        c = src.copy()
        c.data = src.data.copy()
        c.name = name + "_LOD1"
        c.data.name = c.name
        wk.link(c, "14_Modular_Asset_Library")
        c.location = src.location + V((0, -30, 0))
        bpy.context.view_layer.objects.active = c
        d = c.modifiers.new("Decimate", "DECIMATE")
        d.ratio = 0.35
        bpy.ops.object.modifier_apply(modifier=d.name)
        c["lod_of"] = name


def tri_count(ob):
    if ob.type != "MESH":
        return 0
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def bake_material_tiles(outdir, size=512):
    """Bake each world material onto a 16x16-stud tile: BaseColor / Roughness / Normal maps for
    Roblox MaterialVariants or SurfaceAppearance (1 UV unit = 16 studs on every exported mesh)."""
    sc = bpy.context.scene
    names = ["Concrete", "ConcreteDark", "ConcreteLight", "Asphalt", "Ground", "Rock", "RustSteel", "ScratchedSteel",
             "YellowPaint", "Hazard", "Moss", "HiveOrganic", "HiveRoot", "MilitaryOlive"]
    os.makedirs(outdir, exist_ok=True)
    sc.cycles.samples = 4
    res = {}
    for nm in names:
        mat = bpy.data.materials.get(nm)
        if not mat:
            continue
        bpy.ops.mesh.primitive_plane_add(size=16, location=(8, 8, 0))
        pl = bpy.context.object
        pl.data.materials.append(mat)
        imgs = {}
        for kind, cs in (("BaseColor", "sRGB"), ("Roughness", "Non-Color"), ("Normal", "Non-Color")):
            img = bpy.data.images.new(f"{nm}_{kind}", size, size)
            img.colorspace_settings.name = cs
            imgs[kind] = img
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        mat.node_tree.nodes.active = node
        bk = sc.render.bake
        bk.margin = 0
        for kind, bt in (("BaseColor", "DIFFUSE"), ("Roughness", "ROUGHNESS"), ("Normal", "NORMAL")):
            node.image = imgs[kind]
            bk.use_pass_direct = False
            bk.use_pass_indirect = False
            bk.use_pass_color = True
            bpy.ops.object.select_all(action="DESELECT")
            pl.select_set(True)
            bpy.context.view_layer.objects.active = pl
            bpy.ops.object.bake(type=bt)
            p = os.path.join(outdir, f"{nm}_{kind}.png")
            imgs[kind].filepath_raw = p
            imgs[kind].file_format = "PNG"
            imgs[kind].save()
            res.setdefault(nm, {})[kind] = os.path.basename(p)
        mat.node_tree.nodes.remove(node)
        bpy.data.objects.remove(pl, do_unlink=True)
    return res


def export_all(outdir):
    """GLB per map section (shared meshes stay instanced), FBX per library asset, library .blend,
    asset inventory with dimensions + triangle counts, markers JSON + Luau module."""
    sc = bpy.context.scene
    ex = os.path.join(outdir, "export")
    os.makedirs(os.path.join(ex, "sections"), exist_ok=True)
    os.makedirs(os.path.join(ex, "library_fbx"), exist_ok=True)
    sections = ["01_Terrain", "02_Roads", "03_Buildings", "04_Interiors", "05_Bridges_and_Platforms", "06_Industrial_Props",
                "07_Military_Props", "08_Vegetation", "09_Hive_Assets", "10_Toxic_Hazards", "12_Gameplay_Markers", "13_Collision_Meshes"]
    inventory = {"sections": {}, "library": []}
    for sec in sections:
        col = bpy.data.collections[sec]
        objs = [o for o in col.objects if o.type == "MESH" and not o.get("decor_only") or (o.type == "MESH" and sec == "01_Terrain" and not o.get("decor_only"))]
        objs = [o for o in col.objects if o.type == "MESH" and not o.get("decor_only")]
        if sec == "03_Buildings":
            objs += [o for o in bpy.data.collections["11_Lighting"].objects if o.type == "MESH" and "LitWindows" in o.name]
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.hide_render = False
            o.select_set(True)
        if not objs:
            continue
        bpy.context.view_layer.objects.active = objs[0]
        path = os.path.join(ex, "sections", f"B14_{sec}.glb")
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True,
                                  export_yup=True, export_lights=False, export_cameras=False)
        inventory["sections"][sec] = {"file": os.path.basename(path), "objects": len(objs),
                                      "triangles": sum(tri_count(o) for o in objs),
                                      "max_mesh_triangles": max(tri_count(o) for o in objs)}
        if sec == "13_Collision_Meshes":
            for o in objs:
                o.hide_render = True
    for o in bpy.data.collections["14_Modular_Asset_Library"].objects:
        if o.type != "MESH":
            continue
        loc = o.location.copy()
        o.location = (0, 0, 0)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.fbx(filepath=os.path.join(ex, "library_fbx", f"{o.name}.fbx"), use_selection=True,
                                 global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL",
                                 object_types={"MESH"}, mesh_smooth_type="FACE")
        dims = [round(d, 2) for d in o.dimensions]
        o.location = loc
        uses = sum(1 for ob in bpy.data.objects if ob.data == o.data) - 1
        inventory["library"].append({"name": o.name, "category": o.get("asset_category", "Decor"), "dimensions_studs": dims,
                                     "triangles": tri_count(o), "placed_instances": uses})
    return inventory


def build(M):
    sc = bpy.context.scene
    sky_and_fog(sc)
    skyline()
    light_rig()
    collision_and_lod()
