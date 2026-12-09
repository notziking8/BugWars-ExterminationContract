# Bug Wars world kit (Blender 4.2+ / bpy). Building blocks for maps:
# heightfield terrain tiles, road/river strips, a modular building generator with real
# interiors (doorways, rooms, stairs, roof access), props, hive structures, gameplay markers,
# lighting, cameras, renders and Roblox exports.
# Units: 1 Blender unit = 1 Roblox stud. Z up. Map origin at the centre of the playable area.
import bpy, bmesh, math, os, random, json
from mathutils import Vector, Matrix, Euler, noise

V = Vector
HERE = os.path.dirname(os.path.abspath(__file__))
import sys
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import bw_kit as BK  # creature kit: shared material helpers, tube/horn lofting

COLLECTIONS = ["01_Terrain", "02_Roads", "03_Buildings", "04_Interiors", "05_Bridges_and_Platforms",
               "06_Industrial_Props", "07_Military_Props", "08_Vegetation", "09_Hive_Assets",
               "10_Toxic_Hazards", "11_Lighting", "12_Gameplay_Markers", "13_Collision_Meshes",
               "14_Modular_Asset_Library", "15_Cameras"]
COL = {}


def setup_scene():
    BK.reset()
    for n in COLLECTIONS:
        c = bpy.data.collections.new(n)
        bpy.context.scene.collection.children.link(c)
        COL[n] = c
    return bpy.context.scene


def link(ob, col):
    COL[col].objects.link(ob)
    return ob


# ---------------------------------------------------------------- materials
def _mat(name, rbx_material, rbx_color):
    m = bpy.data.materials.get(name)
    if m:
        return m, None
    m = bpy.data.materials.new(name)
    m["roblox_material"] = rbx_material
    m["roblox_color"] = rbx_color
    nt, b = BK._nodes(m)
    return m, (nt, b)


def _geo_pos(nt):
    g = nt.nodes.new("ShaderNodeNewGeometry")
    return g


def mat_concrete(name="Concrete", base="#7a776f", dark="#3e3c38", moss=True, scale=0.08):
    m, r = _mat(name, "Concrete", base)
    if not r:
        return m
    nt, b = r
    L = nt.links
    g = _geo_pos(nt)
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = scale; n1.inputs["Detail"].default_value = 10
    L.new(g.outputs["Position"], n1.inputs["Vector"])
    n2 = nt.nodes.new("ShaderNodeTexNoise"); n2.inputs["Scale"].default_value = scale * 12; n2.inputs["Detail"].default_value = 6
    L.new(g.outputs["Position"], n2.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = BK._hex(dark); ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[1].color = BK._hex(base); ramp.color_ramp.elements[1].position = 0.75
    mix = nt.nodes.new("ShaderNodeMath"); mix.operation = "MULTIPLY_ADD"
    L.new(n1.outputs["Fac"], mix.inputs[0]); mix.inputs[1].default_value = 0.6
    L.new(n2.outputs["Fac"], mix.inputs[2])
    m2 = nt.nodes.new("ShaderNodeMath"); m2.operation = "MULTIPLY"; m2.inputs[1].default_value = 0.62
    L.new(mix.outputs[0], m2.inputs[0]); L.new(m2.outputs[0], ramp.inputs["Fac"])
    col = ramp.outputs["Color"]
    # vertical rain streaks
    wave = nt.nodes.new("ShaderNodeTexWave"); wave.bands_direction = "X"; wave.inputs["Scale"].default_value = 0.9
    wave.inputs["Distortion"].default_value = 6
    L.new(g.outputs["Position"], wave.inputs["Vector"])
    sr = nt.nodes.new("ShaderNodeValToRGB"); sr.color_ramp.elements[0].color = (0.55, 0.55, 0.52, 1); sr.color_ramp.elements[1].color = (1, 1, 1, 1)
    L.new(wave.outputs["Fac"], sr.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs["Factor"].default_value = 0.6
    L.new(col, mul.inputs[6]); L.new(sr.outputs["Color"], mul.inputs[7]); col = mul.outputs[2]
    if moss:
        # moss on upward faces and low on walls
        sep = nt.nodes.new("ShaderNodeSeparateXYZ"); L.new(g.outputs["Normal"], sep.inputs["Vector"])
        up = nt.nodes.new("ShaderNodeMapRange"); up.inputs["From Min"].default_value = 0.6; up.inputs["From Max"].default_value = 0.9
        L.new(sep.outputs["Z"], up.inputs["Value"])
        mn = nt.nodes.new("ShaderNodeTexNoise"); mn.inputs["Scale"].default_value = 0.25; mn.inputs["Detail"].default_value = 8
        L.new(g.outputs["Position"], mn.inputs["Vector"])
        mm = nt.nodes.new("ShaderNodeMapRange"); mm.inputs["From Min"].default_value = 0.48; mm.inputs["From Max"].default_value = 0.62
        L.new(mn.outputs["Fac"], mm.inputs["Value"])
        both = nt.nodes.new("ShaderNodeMath"); both.operation = "MULTIPLY"
        L.new(up.outputs["Result"], both.inputs[0]); L.new(mm.outputs["Result"], both.inputs[1])
        mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"
        L.new(both.outputs[0], mx.inputs["Factor"]); L.new(col, mx.inputs[6]); mx.inputs[7].default_value = BK._hex("#4a5a22")
        col = mx.outputs[2]
    L.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.25
    L.new(n2.outputs["Fac"], bump.inputs["Height"]); L.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def mat_asphalt(name="Asphalt"):
    m, r = _mat(name, "Asphalt", "#2c2c2a")
    if not r:
        return m
    nt, b = r
    L = nt.links
    g = _geo_pos(nt)
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 0.6; n1.inputs["Detail"].default_value = 12
    L.new(g.outputs["Position"], n1.inputs["Vector"])
    vor = nt.nodes.new("ShaderNodeTexVoronoi"); vor.feature = "DISTANCE_TO_EDGE"; vor.inputs["Scale"].default_value = 0.12
    L.new(g.outputs["Position"], vor.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = BK._hex("#1c1c1b"); ramp.color_ramp.elements[1].color = BK._hex("#4a4945")
    L.new(n1.outputs["Fac"], ramp.inputs["Fac"])
    crack = nt.nodes.new("ShaderNodeValToRGB")
    crack.color_ramp.elements[0].color = (0.05, 0.05, 0.05, 1); crack.color_ramp.elements[1].position = 0.035
    L.new(vor.outputs["Distance"], crack.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs["Factor"].default_value = 1
    L.new(ramp.outputs["Color"], mul.inputs[6]); L.new(crack.outputs["Color"], mul.inputs[7])
    L.new(mul.outputs[2], b.inputs["Base Color"])
    # wet patches
    wet = nt.nodes.new("ShaderNodeTexNoise"); wet.inputs["Scale"].default_value = 0.05
    L.new(g.outputs["Position"], wet.inputs["Vector"])
    wr = nt.nodes.new("ShaderNodeMapRange"); wr.inputs["From Min"].default_value = 0.45; wr.inputs["From Max"].default_value = 0.6
    wr.inputs["To Min"].default_value = 0.85; wr.inputs["To Max"].default_value = 0.15
    L.new(wet.outputs["Fac"], wr.inputs["Value"]); L.new(wr.outputs["Result"], b.inputs["Roughness"])
    bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.4
    L.new(crack.outputs["Color"], bump.inputs["Height"]); L.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def mat_ground(name="Ground"):
    """Mud / dirt with grass patches; rocky brown on slopes (the brown rim on the top view)."""
    m, r = _mat(name, "Ground", "#4a3e2e")
    if not r:
        return m
    nt, b = r
    L = nt.links
    g = _geo_pos(nt)
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 0.05; n1.inputs["Detail"].default_value = 10
    L.new(g.outputs["Position"], n1.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = BK._hex("#2a241c"); ramp.color_ramp.elements[1].color = BK._hex("#5a4a34")
    L.new(n1.outputs["Fac"], ramp.inputs["Fac"])
    sep = nt.nodes.new("ShaderNodeSeparateXYZ"); L.new(g.outputs["Normal"], sep.inputs["Vector"])
    slope = nt.nodes.new("ShaderNodeMapRange"); slope.inputs["From Min"].default_value = 0.92; slope.inputs["From Max"].default_value = 0.7
    L.new(sep.outputs["Z"], slope.inputs["Value"])
    rock = nt.nodes.new("ShaderNodeMix"); rock.data_type = "RGBA"
    L.new(slope.outputs["Result"], rock.inputs["Factor"]); L.new(ramp.outputs["Color"], rock.inputs[6]); rock.inputs[7].default_value = BK._hex("#7a5a3c")
    gn = nt.nodes.new("ShaderNodeTexNoise"); gn.inputs["Scale"].default_value = 0.09; gn.inputs["Detail"].default_value = 6
    L.new(g.outputs["Position"], gn.inputs["Vector"])
    gr = nt.nodes.new("ShaderNodeMapRange"); gr.inputs["From Min"].default_value = 0.52; gr.inputs["From Max"].default_value = 0.6
    L.new(gn.outputs["Fac"], gr.inputs["Value"])
    flat = nt.nodes.new("ShaderNodeMath"); flat.operation = "SUBTRACT"; flat.inputs[0].default_value = 1
    L.new(slope.outputs["Result"], flat.inputs[1])
    gm = nt.nodes.new("ShaderNodeMath"); gm.operation = "MULTIPLY"
    L.new(gr.outputs["Result"], gm.inputs[0]); L.new(flat.outputs[0], gm.inputs[1])
    grass = nt.nodes.new("ShaderNodeMix"); grass.data_type = "RGBA"
    L.new(gm.outputs[0], grass.inputs["Factor"]); L.new(rock.outputs[2], grass.inputs[6]); grass.inputs[7].default_value = BK._hex("#3e4a1e")
    L.new(grass.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.9
    bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.5
    n3 = nt.nodes.new("ShaderNodeTexNoise"); n3.inputs["Scale"].default_value = 1.5
    L.new(g.outputs["Position"], n3.inputs["Vector"])
    L.new(n3.outputs["Fac"], bump.inputs["Height"]); L.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def mat_rock(name="Rock"):
    m, r = _mat(name, "Slate", "#6a5440")
    if not r:
        return m
    nt, b = r
    L = nt.links
    g = _geo_pos(nt)
    vor = nt.nodes.new("ShaderNodeTexVoronoi"); vor.inputs["Scale"].default_value = 0.35
    L.new(g.outputs["Position"], vor.inputs["Vector"])
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 0.3; n1.inputs["Detail"].default_value = 10
    L.new(g.outputs["Position"], n1.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = BK._hex("#3a2e24"); ramp.color_ramp.elements[1].color = BK._hex("#8a6a4a")
    L.new(n1.outputs["Fac"], ramp.inputs["Fac"])
    sep = nt.nodes.new("ShaderNodeSeparateXYZ"); L.new(g.outputs["Normal"], sep.inputs["Vector"])
    up = nt.nodes.new("ShaderNodeMapRange"); up.inputs["From Min"].default_value = 0.65; up.inputs["From Max"].default_value = 0.9
    L.new(sep.outputs["Z"], up.inputs["Value"])
    moss = nt.nodes.new("ShaderNodeMix"); moss.data_type = "RGBA"
    L.new(up.outputs["Result"], moss.inputs["Factor"]); L.new(ramp.outputs["Color"], moss.inputs[6]); moss.inputs[7].default_value = BK._hex("#4a5424")
    L.new(moss.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.8
    bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.7
    L.new(vor.outputs["Distance"], bump.inputs["Height"]); L.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def mat_metal(name, color, rust=0.5, rough=0.5, rbx="CorrodedMetal"):
    m, r = _mat(name, rbx, color)
    if not r:
        return m
    nt, b = r
    L = nt.links
    g = _geo_pos(nt)
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 0.4; n1.inputs["Detail"].default_value = 12
    L.new(g.outputs["Position"], n1.inputs["Vector"])
    rr = nt.nodes.new("ShaderNodeMapRange"); rr.inputs["From Min"].default_value = 0.6 - rust * 0.2; rr.inputs["From Max"].default_value = 0.68 - rust * 0.2
    L.new(n1.outputs["Fac"], rr.inputs["Value"])
    mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"
    L.new(rr.outputs["Result"], mx.inputs["Factor"]); mx.inputs[6].default_value = BK._hex(color); mx.inputs[7].default_value = BK._hex("#6a3a1a")
    L.new(mx.outputs[2], b.inputs["Base Color"])
    b.inputs["Metallic"].default_value = 0.7
    b.inputs["Roughness"].default_value = rough
    return m


def mat_glass(name="GlassDirty"):
    m, r = _mat(name, "Glass", "#2a3a30")
    if not r:
        return m
    nt, b = r
    b.inputs["Base Color"].default_value = BK._hex("#1a2420")
    b.inputs["Roughness"].default_value = 0.15
    b.inputs["Metallic"].default_value = 0.4
    return m


def mat_window_lit(name, color, strength=3.0):
    m = BK.mat_plain(name, color, rough=0.3, emit=strength)
    m["roblox_material"] = "Neon"
    m["roblox_color"] = color
    return m


def mat_toxic(name="ToxicWater"):
    m, r = _mat(name, "Neon", "#7cfc00")
    if not r:
        return m
    nt, b = r
    L = nt.links
    g = _geo_pos(nt)
    vor = nt.nodes.new("ShaderNodeTexVoronoi"); vor.inputs["Scale"].default_value = 0.15
    L.new(g.outputs["Position"], vor.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = BK._hex("#b8ff2a"); ramp.color_ramp.elements[1].color = BK._hex("#3a8a08"); ramp.color_ramp.elements[1].position = 0.8
    L.new(vor.outputs["Distance"], ramp.inputs["Fac"])
    L.new(ramp.outputs["Color"], b.inputs["Base Color"]); L.new(ramp.outputs["Color"], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = 2.2
    b.inputs["Roughness"].default_value = 0.05
    b.inputs["Coat Weight"].default_value = 1.0
    bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.2
    L.new(vor.outputs["Distance"], bump.inputs["Height"]); L.new(bump.outputs["Normal"], b.inputs["Normal"])
    m["bw_glow"] = True
    return m


def mat_moss(name="Moss"):
    m = BK.mat_chitin(name, base="#3a4a1a", edge="#6a7a2a", rough=0.8, scale=0.6, edge_amt=0.3)
    m["roblox_material"] = "Grass"; m["roblox_color"] = "#3a4a1a"
    return m


def all_materials():
    M = {
        "concrete": mat_concrete("Concrete"),
        "concrete_dark": mat_concrete("ConcreteDark", base="#5a5852", dark="#2a2926"),
        "concrete_light": mat_concrete("ConcreteLight", base="#9a968a", dark="#55524a", moss=False),
        "asphalt": mat_asphalt(),
        "ground": mat_ground(),
        "rock": mat_rock(),
        "rust": mat_metal("RustSteel", "#5a3a26", rust=0.9, rough=0.7),
        "steel": mat_metal("ScratchedSteel", "#4a4e50", rust=0.2, rough=0.4, rbx="DiamondPlate"),
        "yellow_metal": mat_metal("YellowPaint", "#c8961a", rust=0.4, rough=0.55, rbx="Metal"),
        "hazard": BK.mat_hazard("Hazard", a="#d4a21a", b_="#1c1815", scale=0.25),
        "glass": mat_glass(),
        "lit_warm": mat_window_lit("WindowWarm", "#ffb44a", 3.0),
        "lit_green": mat_window_lit("WindowGreen", "#9dff3a", 2.5),
        "toxic": mat_toxic(),
        "moss": mat_moss(),
        "grass": BK.mat_plain("Grass", "#4a5a1e", rough=0.8),
        "egg": BK.mat_glow("EggSac", "#ff9a1a", 4.0, cells=0.5),
        "organic": BK.mat_chitin("HiveOrganic", base="#2a1810", edge="#7a3a1a", rough=0.3, scale=0.8, edge_amt=0.7),
        "root": BK.mat_chitin("HiveRoot", base="#3a2414", edge="#8a5a2a", rough=0.35, scale=1.2),
        "hivegreen": BK.mat_glow("HiveVent", "#8cff1a", 3.5, cells=1.0),
        "red_light": BK.mat_plain("BeaconRed", "#ff2a14", rough=0.3, emit=12),
        "floodlight": BK.mat_plain("Floodlight", "#fff2d0", rough=0.2, emit=20),
        "fabric_yellow": BK.mat_plain("BannerYellow", "#d9a81c", rough=0.9),
        "black": BK.mat_plain("BlackPaint", "#1a1816", rough=0.6),
        "sandbag": BK.mat_plain("Sandbag", "#7a6a48", rough=0.95),
        "wood": BK.mat_plain("CrateWood", "#6a5236", rough=0.85),
        "olive": mat_metal("MilitaryOlive", "#3e4632", rust=0.3, rough=0.6, rbx="Metal"),
        "marker": BK.mat_plain("MarkerPink", "#ff3aff", rough=0.5, emit=2),
    }
    for k, (rm, rc) in {"grass": ("Grass", "#4a5a1e"), "egg": ("Neon", "#ff9a1a"), "organic": ("Slate", "#2a1810"), "root": ("Slate", "#3a2414"),
                        "hivegreen": ("Neon", "#8cff1a"), "red_light": ("Neon", "#ff2a14"), "floodlight": ("Neon", "#fff2d0"),
                        "fabric_yellow": ("Fabric", "#d9a81c"), "black": ("SmoothPlastic", "#1a1816"), "sandbag": ("Fabric", "#7a6a48"),
                        "wood": ("WoodPlanks", "#6a5236"), "marker": ("Neon", "#ff3aff"), "hazard": ("Metal", "#d4a21a")}.items():
        M[k]["roblox_material"] = rm
        M[k]["roblox_color"] = rc
    return M


# ---------------------------------------------------------------- mesh builder (boxes etc. into one bmesh)
class MeshBuilder:
    """Accumulate boxes/cylinders into a single bmesh with world-scale box-projected UVs
    (1 UV unit = 16 studs, so Roblox MaterialVariants tile consistently)."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []

    def _mat_index(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def box(self, center, size, mat, rot_z=0.0, rot=None):
        R = (Euler(rot).to_matrix() if rot else Matrix.Rotation(rot_z, 3, "Z"))
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        c = V(center)
        vs = []
        for dx, dy, dz in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
            vs.append(self.bm.verts.new(c + R @ V((dx * hx, dy * hy, dz * hz))))
        idx = self._mat_index(mat)
        for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            face = self.bm.faces.new([vs[i] for i in f])
            face.material_index = idx
        return vs

    def cyl(self, center, radius, height, mat, sides=12, axis="Z"):
        c = V(center)
        idx = self._mat_index(mat)
        rot = {"Z": Matrix.Identity(3), "X": Matrix.Rotation(math.pi / 2, 3, "Y"), "Y": Matrix.Rotation(math.pi / 2, 3, "X")}[axis]
        bot, top = [], []
        for i in range(sides):
            a = 2 * math.pi * i / sides
            p = V((math.cos(a) * radius, math.sin(a) * radius, 0))
            bot.append(self.bm.verts.new(c + rot @ (p + V((0, 0, -height / 2)))))
            top.append(self.bm.verts.new(c + rot @ (p + V((0, 0, height / 2)))))
        for i in range(sides):
            j = (i + 1) % sides
            f = self.bm.faces.new((bot[i], bot[j], top[j], top[i])); f.material_index = idx
        f = self.bm.faces.new(list(reversed(bot))); f.material_index = idx
        f = self.bm.faces.new(top); f.material_index = idx

    def finish(self, name, col, smooth=False):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for l in f.loops:
                p = l.vert.co
                uv = (p.y, p.z) if ax == 0 else ((p.x, p.z) if ax == 1 else (p.x, p.y))
                l[self.uv].uv = (uv[0] / 16, uv[1] / 16)
            f.smooth = smooth
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        link(ob, col)
        return ob


# ---------------------------------------------------------------- terrain
def point_in_poly(x, y, poly):
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi):
            inside = not inside
        j = i
    return inside


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy
    t = 0 if L2 == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / L2))
    qx, qy = ax + dx * t, ay + dy * t
    return math.hypot(px - qx, py - qy), t


def poly_dist(px, py, pts, closed=False):
    best = 1e9
    n = len(pts)
    for i in range(n if closed else n - 1):
        a, b = pts[i], pts[(i + 1) % n]
        d, _ = seg_dist(px, py, a[0], a[1], b[0], b[1])
        best = min(best, d)
    return best


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def fbm(x, y, scale=0.01, oct=4):
    return noise.fractal(V((x * scale, y * scale, 0.3)), 0.5, 2.0, oct)


def terrain_tiles(height_fn, bounds, tile=110, res=5.0, mat=None, col="01_Terrain", prefix="Terrain", holes=()):
    """Split the heightfield into square tiles (each well under Roblox's 20k-triangle limit)."""
    x0, y0, x1, y1 = bounds
    tiles = []
    ty = y0
    j = 0
    while ty < y1 - 1e-6:
        tx = x0
        i = 0
        while tx < x1 - 1e-6:
            bm = bmesh.new()
            uvl = bm.loops.layers.uv.new("UVMap")
            n = int(round(tile / res))
            grid = []
            for gy in range(n + 1):
                row = []
                for gx in range(n + 1):
                    x, y = tx + gx * res, ty + gy * res
                    row.append(bm.verts.new((x, y, height_fn(x, y))))
                grid.append(row)
            for gy in range(n):
                for gx in range(n):
                    fx, fy = tx + (gx + 0.5) * res, ty + (gy + 0.5) * res
                    if any(h[0] < fx < h[2] and h[1] < fy < h[3] for h in holes):
                        continue  # a building floor replaces the ground here (basements)
                    f = bm.faces.new((grid[gy][gx], grid[gy][gx + 1], grid[gy + 1][gx + 1], grid[gy + 1][gx]))
                    f.smooth = True
                    for l in f.loops:
                        l[uvl].uv = (l.vert.co.x / 16, l.vert.co.y / 16)
            me = bpy.data.meshes.new(f"{prefix}_{i}_{j}")
            bm.to_mesh(me)
            bm.free()
            if mat:
                me.materials.append(mat)
            ob = bpy.data.objects.new(me.name, me)
            link(ob, col)
            tiles.append(ob)
            tx += tile
            i += 1
        ty += tile
        j += 1
    return tiles


def strip(name, pts, width, z_fn, mat, col, step=4.0, lift=0.15, uv_scale=16, edge_drop=0.0):
    """A ribbon (road, river surface, walkway) following a polyline, draped on z_fn."""
    # resample
    rs = [V((pts[0][0], pts[0][1], 0))]
    for a, b in zip(pts, pts[1:]):
        A, B = V((a[0], a[1], 0)), V((b[0], b[1], 0))
        n = max(1, int((B - A).length / step))
        for k in range(1, n + 1):
            rs.append(A.lerp(B, k / n))
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    rows = []
    dist = 0.0
    for i, p in enumerate(rs):
        t = (rs[min(i + 1, len(rs) - 1)] - rs[max(i - 1, 0)])
        t.z = 0
        t.normalize()
        side = V((-t.y, t.x, 0))
        row = []
        for s in (-1, 1):
            q = p + side * (width / 2) * s
            z = z_fn(q.x, q.y) + lift
            row.append(bm.verts.new((q.x, q.y, z)))
        if i > 0:
            dist += (rs[i] - rs[i - 1]).length
        rows.append((row, dist))
    for i in range(len(rows) - 1):
        (r0, d0), (r1, d1) = rows[i], rows[i + 1]
        f = bm.faces.new((r0[0], r0[1], r1[1], r1[0]))
        f.smooth = True
        for l, (u, v) in zip(f.loops, ((0, d0), (width, d0), (width, d1), (0, d1))):
            l[uvl].uv = (u / uv_scale, v / uv_scale)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    link(ob, col)
    return ob


# ---------------------------------------------------------------- markers / cameras / lights
MARKERS = []


def marker(name, pos, kind, size=4.0, yaw=0.0):
    """Gameplay placeholder: a small named mesh (visible in Roblox import) + recorded in JSON."""
    mb = MeshBuilder()
    M = bpy.data.materials["MarkerPink"]
    mb.box(V(pos) + V((0, 0, size / 2)), (size, size, size), M, rot_z=yaw)
    ob = mb.finish(name, "12_Gameplay_Markers")
    ob["bw_marker"] = kind
    MARKERS.append({"name": name, "kind": kind, "position": [round(c, 2) for c in pos], "yaw": round(math.degrees(yaw), 1)})
    return ob


def camera(name, loc, target, lens=35, ortho=None):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.clip_end = 6000
    if ortho:
        cd.type = "ORTHO"
        cd.ortho_scale = ortho
    ob = bpy.data.objects.new(name, cd)
    link(ob, "15_Cameras")
    ob.location = V(loc)
    ob.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    return ob


def point_light(name, pos, color, energy, radius=1.0, kind="POINT", target=None, spot=60):
    ld = bpy.data.lights.new(name, kind)
    ld.color = color
    ld.energy = energy
    if kind in ("POINT", "SPOT"):
        ld.shadow_soft_size = radius
    if kind == "SPOT":
        ld.spot_size = math.radians(spot)
        ld.spot_blend = 0.4
    ob = bpy.data.objects.new(name, ld)
    link(ob, "11_Lighting")
    ob.location = V(pos)
    if target is not None:
        ob.rotation_euler = (V(target) - V(pos)).to_track_quat("-Z", "Y").to_euler()
    return ob


def render(cam, path, res=(1600, 900), samples=32):
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.cycles.samples = samples
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path
