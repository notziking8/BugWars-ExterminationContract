# Bug Wars enemy modeling kit (runs inside Blender 4.2+ / bpy).
# Procedural building blocks for insect creatures: lofted tapered limbs, curved horns,
# curved chitin plates with serrated edges, ellipsoid body segments, glowing sacs, wings,
# a rigid-part rig (one bone per moving part), procedural animation helpers, PBR texture
# baking, Roblox FBX export and studio renders.
# Conventions: 1 Blender unit = 1 Roblox stud, Z up, creature faces -Y, feet on Z = 0.
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, Euler, Quaternion

V = Vector
RNG = random.Random(7)


# ---------------------------------------------------------------- scene
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "NONE"
    sc.render.fps = 30
    return sc


def collection(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


ACTIVE_COL = None


def _link(ob):
    (ACTIVE_COL or bpy.context.scene.collection).objects.link(ob)
    return ob


def mesh_object(name, bm, mat=None, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    _link(ob)
    if mat:
        me.materials.append(mat)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    return ob


# ---------------------------------------------------------------- materials
def _nodes(mat):
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return nt, bsdf


def _hex(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    # sRGB -> linear
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (1,)


def mat_chitin(name, base="#201a17", edge="#8a4a1c", rough=0.45, scale=6.0, edge_amt=0.55):
    """Worn layered chitin: dark base, rusty/orange worn edges (from geometry pointiness),
    noise colour breakup and a cracked bump."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    nt, b = _nodes(m)
    L = nt.links
    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 8
    L.new(tc.outputs["Object"], noise.inputs["Vector"])
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = scale * 2.2
    L.new(tc.outputs["Object"], vor.inputs["Vector"])
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    pr = nt.nodes.new("ShaderNodeValToRGB")  # pointiness -> worn edges
    pr.color_ramp.elements[0].position = 0.57
    pr.color_ramp.elements[1].position = 0.7
    L.new(geo.outputs["Pointiness"], pr.inputs["Fac"])
    mix_edge = nt.nodes.new("ShaderNodeMix")
    mix_edge.data_type = "RGBA"
    mix_edge.inputs[6].default_value = _hex(base)
    mix_edge.inputs[7].default_value = _hex(edge)
    nm = nt.nodes.new("ShaderNodeMath")
    nm.operation = "MULTIPLY"
    nm.inputs[1].default_value = edge_amt
    nadd = nt.nodes.new("ShaderNodeMath")
    nadd.operation = "ADD"
    L.new(pr.outputs["Color"], nadd.inputs[0])
    L.new(noise.outputs["Fac"], nm.inputs[0])
    nm2 = nt.nodes.new("ShaderNodeMath")
    nm2.operation = "SUBTRACT"
    L.new(nm.outputs[0], nm2.inputs[0])
    nm2.inputs[1].default_value = 0.36
    L.new(nm2.outputs[0], nadd.inputs[1])
    clamp = nt.nodes.new("ShaderNodeClamp")
    L.new(nadd.outputs[0], clamp.inputs["Value"])
    L.new(clamp.outputs[0], mix_edge.inputs["Factor"])
    # darken in the cracks
    crack = nt.nodes.new("ShaderNodeValToRGB")
    crack.color_ramp.elements[0].position = 0.0
    crack.color_ramp.elements[0].color = (0.25, 0.25, 0.25, 1)
    crack.color_ramp.elements[1].position = 0.06
    L.new(vor.outputs["Distance"], crack.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    L.new(mix_edge.outputs[2], mul.inputs[6])
    L.new(crack.outputs["Color"], mul.inputs[7])
    L.new(mul.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = 0.25
    b.inputs["Coat Roughness"].default_value = 0.35
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    bump.inputs["Distance"].default_value = 0.05
    hm = nt.nodes.new("ShaderNodeMath")
    hm.operation = "ADD"
    L.new(vor.outputs["Distance"], hm.inputs[0])
    L.new(noise.outputs["Fac"], hm.inputs[1])
    L.new(hm.outputs[0], bump.inputs["Height"])
    L.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def mat_glow(name, color="#9dff1a", strength=4.0, sss=True, cells=3.5):
    """Toxic biofluid / eyes: emissive with a mottled, cellular inner glow."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    nt, b = _nodes(m)
    L = nt.links
    c = _hex(color)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = cells
    L.new(tc.outputs["Object"], vor.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = c
    ramp.color_ramp.elements[1].color = tuple(x * 0.18 for x in c[:3]) + (1,)
    ramp.color_ramp.elements[1].position = 0.75
    L.new(vor.outputs["Distance"], ramp.inputs["Fac"])
    L.new(ramp.outputs["Color"], b.inputs["Base Color"])
    L.new(ramp.outputs["Color"], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = strength
    b.inputs["Roughness"].default_value = 0.15
    b.inputs["Coat Weight"].default_value = 0.6
    if sss:
        b.inputs["Subsurface Weight"].default_value = 0.3
    m["bw_glow"] = True
    return m


def mat_plain(name, color, rough=0.5, metal=0.0, emit=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    nt, b = _nodes(m)
    b.inputs["Base Color"].default_value = _hex(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = _hex(color)
        b.inputs["Emission Strength"].default_value = emit
        m["bw_glow"] = True
    return m


def mat_hazard(name, a="#d9a21b", b_="#1c1815", scale=3.0):
    """Painted yellow/black hazard stripes, scratched."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    nt, b = _nodes(m)
    L = nt.links
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_profile = "SAW"
    wave.inputs["Scale"].default_value = scale
    wave.bands_direction = "DIAGONAL"
    L.new(tc.outputs["Object"], wave.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].color = _hex(a)
    ramp.color_ramp.elements[1].position = 0.5
    ramp.color_ramp.elements[1].color = _hex(b_)
    L.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 14
    L.new(tc.outputs["Object"], noise.inputs["Vector"])
    wear = nt.nodes.new("ShaderNodeValToRGB")
    wear.color_ramp.elements[0].position = 0.55
    wear.color_ramp.elements[0].color = (1, 1, 1, 1)
    wear.color_ramp.elements[1].position = 0.62
    wear.color_ramp.elements[1].color = _hex("#3a2214")
    L.new(noise.outputs["Fac"], wear.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    L.new(ramp.outputs["Color"], mul.inputs[6])
    L.new(wear.outputs["Color"], mul.inputs[7])
    L.new(mul.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.55
    b.inputs["Metallic"].default_value = 0.3
    return m


def mat_wing(name, tint="#e8eef0", vein="#3a3320", glow="#9dff1a"):
    """Translucent membrane with dark veins and a faint green vein glow."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    nt, b = _nodes(m)
    L = nt.links
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 3.0
    L.new(tc.outputs["Object"], vor.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = _hex(vein)
    ramp.color_ramp.elements[1].position = 0.05
    ramp.color_ramp.elements[1].color = _hex(tint)
    L.new(vor.outputs["Distance"], ramp.inputs["Fac"])
    L.new(ramp.outputs["Color"], b.inputs["Base Color"])
    alpha = nt.nodes.new("ShaderNodeMapRange")
    alpha.inputs["From Max"].default_value = 0.05
    alpha.inputs["To Min"].default_value = 1.0
    alpha.inputs["To Max"].default_value = 0.5
    L.new(vor.outputs["Distance"], alpha.inputs["Value"])
    L.new(alpha.outputs["Result"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = 0.1
    b.inputs["Specular IOR Level"].default_value = 0.8
    b.inputs["Coat Weight"].default_value = 0.4
    b.inputs["Thin Film Thickness"].default_value = 380
    b.inputs["Emission Color"].default_value = _hex(glow)
    b.inputs["Emission Strength"].default_value = 0.08
    m.surface_render_method = "BLENDED"
    m["bw_wing"] = True
    return m


# ---------------------------------------------------------------- geometry
def _frame(t, up_hint):
    t = t.normalized()
    n = up_hint - t * up_hint.dot(t)
    if n.length < 1e-4:
        n = V((1, 0, 0)) - t * t.x
    n.normalize()
    b = t.cross(n).normalized()
    return n, b


def catmull(points, res=4):
    """Smooth a polyline through its points (Catmull-Rom)."""
    if len(points) < 3 or res <= 1:
        return [V(p) for p in points]
    P = [V(points[0]) * 2 - V(points[1])] + [V(p) for p in points] + [V(points[-1]) * 2 - V(points[-2])]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(res):
            t = k / res
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(V(points[-1]))
    return out


def tube(name, points, radii, mat, sides=8, flat=1.0, up=V((0, 0, 1)), res=3, tip=True, cap=True, smooth=True, squash_dir=None):
    """Loft a tapered tube along points. radii: one per input point (interpolated).
    flat < 1 squashes the cross-section (blades, mandibles). The last ring collapses to a
    point when tip=True (claws, horns, spikes)."""
    pts = catmull(points, res)
    n_in = len(points)
    rs = []
    for i in range(len(pts)):
        f = i / (len(pts) - 1) * (n_in - 1)
        a = int(math.floor(f))
        b = min(a + 1, n_in - 1)
        rs.append(radii[a] + (radii[b] - radii[a]) * (f - a))
    bm = bmesh.new()
    rings = []
    prev_n = None
    for i, p in enumerate(pts):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == len(pts) - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        hint = squash_dir if squash_dir is not None else (prev_n if prev_n is not None else up)
        n, b = _frame(t, hint)
        prev_n = n
        if tip and i == len(pts) - 1:
            rings.append([bm.verts.new(p)])
            continue
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            off = n * (math.cos(a) * rs[i] * flat) + b * (math.sin(a) * rs[i])
            ring.append(bm.verts.new(p + off))
        rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(sides):
            k2 = (k + 1) % sides
            if len(r1) == 1:
                bm.faces.new((r0[k], r0[k2], r1[0]))
            else:
                bm.faces.new((r0[k], r0[k2], r1[k2], r1[k]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        if not tip:
            bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_object(name, bm, mat, smooth)


def horn(name, base, direction, length, radius, mat, bend=V((0, 0, 0)), sides=7, flat=1.0, segs=4):
    """Curved tapering spike/claw/fang. bend: sideways vector (fraction of length) that the tip curls toward."""
    d = V(direction).normalized()
    pts, rad = [], []
    for i in range(segs + 1):
        t = i / segs
        pts.append(V(base) + d * length * t + V(bend) * length * (t * t))
        rad.append(radius * (1 - t) ** 0.85 + 0.001)
    return tube(name, pts, rad, mat, sides=sides, flat=flat, res=2, tip=True)


def ellipsoid(name, center, radii, mat, rot=(0, 0, 0), segs=16, rings=10, lumpy=0.0, seed=1, flatten_bottom=0.0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    rng = random.Random(seed)
    R = Euler(rot).to_matrix()
    for v in bm.verts:
        p = v.co
        if lumpy > 0:
            f = 1 + lumpy * (math.sin(p.x * 5.1 + seed) * math.sin(p.y * 4.3) * math.cos(p.z * 3.7 + seed * 0.5) + (rng.random() - 0.5) * 0.4)
            p = p * f
        p = V((p.x * radii[0], p.y * radii[1], p.z * radii[2]))
        if flatten_bottom > 0 and p.z < 0:
            p.z *= 1 - flatten_bottom
        v.co = R @ p + V(center)
    return mesh_object(name, bm, mat)


def plate(name, center, radii, az, el, mat, thick=0.25, nu=10, nv=6, teeth=0, tooth_len=0.6, offset=1.02, rot=(0, 0, 0), tooth_dir="down", rough=0.0, seed=3):
    """A curved armour plate cut from an ellipsoid surface.
    az/el: (min,max) angles in degrees (azimuth around Z measured from -Y, elevation).
    teeth: number of serrations on the lower (tooth_dir) edge."""
    rng = random.Random(seed)
    R = Euler(rot).to_matrix()
    bm = bmesh.new()
    grid = []
    for j in range(nv + 1):
        row = []
        e = math.radians(el[0] + (el[1] - el[0]) * j / nv)
        for i in range(nu + 1):
            a = math.radians(az[0] + (az[1] - az[0]) * i / nu) - math.pi / 2
            p = V((radii[0] * math.cos(e) * math.cos(a), radii[1] * math.cos(e) * math.sin(a), radii[2] * math.sin(e))) * offset
            if rough > 0:
                p *= 1 + (rng.random() - 0.5) * rough
            # serrated bottom edge
            if teeth and j == 0 and tooth_dir == "down" and i % max(1, nu // teeth) == (nu // teeth) // 2:
                p += (p - V((0, 0, p.z + radii[2]))).normalized() * 0 + V((0, 0, -tooth_len)) + p.normalized() * tooth_len * 0.4
            row.append(bm.verts.new(R @ p + V(center)))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_object(name, bm, mat)
    sol = ob.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = thick
    sol.offset = -1
    return ob


def blade_plate(name, a, b, width, height, mat, teeth=5, tooth=0.5, up=V((0, 0, 1)), thick=0.18):
    """A flat serrated armour fin running from a to b (leg blades, crest fins)."""
    a, b = V(a), V(b)
    axis = (b - a)
    n, side = _frame(axis, up)
    bm = bmesh.new()
    bottom, top = [], []
    N = teeth * 2
    for i in range(N + 1):
        t = i / N
        p = a + axis * t
        h = height * math.sin(math.pi * min(1, t * 1.15)) ** 0.6
        if i % 2 == 1:
            h += tooth
        bottom.append(p)
        top.append(p + n * h - axis.normalized() * (tooth * 0.6 if i % 2 == 1 else 0))
    verts_f = []
    for s in (-1, 1):
        off = side * (thick / 2) * s
        verts_f.append(([bm.verts.new(p + off) for p in bottom], [bm.verts.new(p + off) for p in top]))
    (b0, t0), (b1, t1) = verts_f
    for i in range(N):
        bm.faces.new((b0[i], b0[i + 1], t0[i + 1], t0[i]))
        bm.faces.new((b1[i + 1], b1[i], t1[i], t1[i + 1]))
        bm.faces.new((t0[i], t0[i + 1], t1[i + 1], t1[i]))
        bm.faces.new((b0[i + 1], b0[i], b1[i], b1[i + 1]))
    bm.faces.new((b0[0], t0[0], t1[0], b1[0]))
    bm.faces.new((b0[-1], b1[-1], t1[-1], t0[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_object(name, bm, mat, smooth=False)


def wing(name, root, span_dir, length, width, mat, droop=0.0, segs=10):
    """Insect wing membrane: rounded teardrop outline, slight camber."""
    d = V(span_dir).normalized()
    side = d.cross(V((0, 0, 1))).normalized()
    bm = bmesh.new()
    top, bot = [], []
    for i in range(segs + 1):
        t = i / segs
        w = width * math.sin(math.pi * (0.08 + 0.92 * t)) ** 0.7 * (1 - 0.3 * t)
        p = V(root) + d * length * t + V((0, 0, -droop * t * t * length))
        top.append(bm.verts.new(p + side * w * 0.35 + V((0, 0, 0.05 * w))))
        bot.append(bm.verts.new(p - side * w * 0.65))
    for i in range(segs):
        bm.faces.new((top[i], top[i + 1], bot[i + 1], bot[i]))
    return mesh_object(name, bm, mat, smooth=True)


def drip(name, top, length, radius, mat):
    """A hanging drop of acid."""
    pts = [V(top), V(top) + V((0, 0, -length * 0.6)), V(top) + V((0, 0, -length))]
    return tube(name, pts, [radius * 0.6, radius * 0.45, radius], mat, sides=6, res=2, tip=False)


def mirror_x(ob, name=None):
    c = ob.copy()
    c.data = ob.data.copy()
    c.name = name or ob.name.replace("_L", "_R")
    c.data.transform(Matrix.Scale(-1, 4, V((1, 0, 0))))
    c.data.flip_normals()
    for m in c.modifiers:
        pass
    _link(c)
    return c


# ---------------------------------------------------------------- rig (rigid parts)
class Rig:
    def __init__(self, name):
        arm = bpy.data.armatures.new(name + "_Armature")
        self.ob = bpy.data.objects.new(name + "_Rig", arm)
        _link(self.ob)
        self.arm = arm
        self.bones = {}
        self.parts = {}  # bone -> [objects]
        bpy.context.view_layer.objects.active = self.ob
        bpy.ops.object.mode_set(mode="EDIT")

    def bone(self, name, head, tail, parent=None, connect=False, roll_up=True):
        eb = self.arm.edit_bones.new(name)
        eb.head = V(head)
        eb.tail = V(tail)
        if roll_up:
            eb.align_roll(V((0, 0, 1)))
        if parent:
            eb.parent = self.arm.edit_bones[parent]
            eb.use_connect = connect
        self.bones[name] = (V(head), V(tail))
        return name

    def chain(self, prefix, points, parent):
        names = []
        for i in range(len(points) - 1):
            n = f"{prefix}{i + 1}"
            self.bone(n, points[i], points[i + 1], parent if i == 0 else names[-1], connect=i > 0)
            names.append(n)
        return names

    def finish(self):
        bpy.ops.object.mode_set(mode="OBJECT")
        for pb in self.ob.pose.bones:
            pb.rotation_mode = "XYZ"

    def bind(self, ob, bone):
        self.parts.setdefault(bone, []).append(ob)
        ob["bw_bone"] = bone


def apply_all_modifiers(objs):
    for ob in objs:
        if ob.type != "MESH":
            continue
        bpy.context.view_layer.objects.active = ob
        for m in list(ob.modifiers):
            try:
                bpy.ops.object.modifier_apply(modifier=m.name)
            except Exception as e:
                print("modifier", ob.name, m.name, e)


def build_skinned(rig, name, kind_filter):
    """Join every bound part matching kind_filter(ob) into one mesh skinned rigidly
    (weight 1.0) to its bone, parented to the rig with an Armature modifier."""
    objs = []
    for bone, lst in rig.parts.items():
        keep = []
        for ob in lst:
            try:
                ob.name
            except ReferenceError:
                continue  # already merged into an earlier mesh
            keep.append(ob)
            if kind_filter(ob):
                objs.append(ob)
        rig.parts[bone] = keep
    if not objs:
        return None
    apply_all_modifiers(objs)
    for ob in objs:
        vg = ob.vertex_groups.new(name=ob["bw_bone"])
        vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    j = bpy.context.view_layer.objects.active
    for bone in rig.parts:
        rig.parts[bone] = [o for o in rig.parts[bone] if o != j]
    j.name = name
    j.data.name = name
    j.parent = rig.ob
    mod = j.modifiers.new("Armature", "ARMATURE")
    mod.object = rig.ob
    return j


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def decimate_to(ob, budget):
    t = tri_count(ob)
    if t > budget:
        bpy.context.view_layer.objects.active = ob
        d = ob.modifiers.new("Decimate", "DECIMATE")
        d.ratio = budget / t
        bpy.ops.object.modifier_move_to_index(modifier=d.name, index=0)
        bpy.ops.object.modifier_apply(modifier=d.name)
    return tri_count(ob)


# ---------------------------------------------------------------- animation
def new_action(rig, name, frames):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.ob.animation_data_create()
    rig.ob.animation_data.action = act
    act["bw_frames"] = frames
    return act


def key_pose(rig, frame, pose, root_loc=None):
    """pose: {bone: (rx, ry, rz)} in radians, local XYZ euler. Unlisted bones rest."""
    for pb in rig.ob.pose.bones:
        r = pose.get(pb.name, (0, 0, 0))
        pb.rotation_euler = Euler(r)
        pb.keyframe_insert("rotation_euler", frame=frame)
        if pb.name == "Root":
            pb.location = V(root_loc or (0, 0, 0))
            pb.keyframe_insert("location", frame=frame)


def bake_cycle(rig, name, frames, fn, step=2):
    """fn(phase 0..1) -> (pose dict, root location). Keys every `step` frames, loops cleanly."""
    act = new_action(rig, name, frames)
    for f in range(0, frames + 1, step):
        pose, loc = fn(f / frames)
        key_pose(rig, f + 1, pose, loc)
    return act


# ---------------------------------------------------------------- texture bake + export
def bake_textures(ob, outdir, size=1024, margin=8):
    """Smart-UV the mesh and bake BaseColor, Roughness and Normal maps from the procedural
    materials, then swap in a single image-based PBR material (what Roblox imports)."""
    os.makedirs(outdir, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 8
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    # the armature pose must not distort the bake
    arm_mods = [m for m in ob.modifiers if m.type == "ARMATURE"]
    for m in arm_mods:
        m.show_render = False
    imgs = {}
    for kind, cs in (("BaseColor", "sRGB"), ("Roughness", "Non-Color"), ("Normal", "Non-Color")):
        img = bpy.data.images.new(f"{ob.name}_{kind}", size, size, alpha=False)
        img.colorspace_settings.name = cs
        imgs[kind] = img
    def target(img):
        for mat in ob.data.materials:
            nt = mat.node_tree
            n = nt.nodes.get("BW_BAKE") or nt.nodes.new("ShaderNodeTexImage")
            n.name = "BW_BAKE"
            n.image = img
            nt.nodes.active = n
    bk = sc.render.bake
    bk.margin = margin
    target(imgs["BaseColor"])
    bk.use_pass_direct = False
    bk.use_pass_indirect = False
    bk.use_pass_color = True
    bpy.ops.object.bake(type="DIFFUSE")
    target(imgs["Roughness"])
    bpy.ops.object.bake(type="ROUGHNESS")
    target(imgs["Normal"])
    bpy.ops.object.bake(type="NORMAL")
    paths = {}
    for k, img in imgs.items():
        p = os.path.join(outdir, f"{ob.name}_{k}.png")
        img.filepath_raw = p
        img.file_format = "PNG"
        img.save()
        paths[k] = p
    for m in arm_mods:
        m.show_render = True
    # replace materials with the baked PBR material
    pbr = bpy.data.materials.new(ob.name + "_PBR")
    nt, b = _nodes(pbr)
    L = nt.links
    def tex(k):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = imgs[k]
        return n
    L.new(tex("BaseColor").outputs["Color"], b.inputs["Base Color"])
    L.new(tex("Roughness").outputs["Color"], b.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    L.new(tex("Normal").outputs["Color"], nm.inputs["Color"])
    L.new(nm.outputs["Normal"], b.inputs["Normal"])
    return pbr, paths


def export_fbx(objs, path, anim=False, actions=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, global_scale=0.01, apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL", object_types={"MESH", "ARMATURE"},
        mesh_smooth_type="FACE", use_mesh_modifiers=False, add_leaf_bones=False,
        primary_bone_axis="Y", secondary_bone_axis="X", use_armature_deform_only=False,
        bake_anim=anim, bake_anim_use_all_actions=False, bake_anim_use_nla_strips=False,
        bake_anim_force_startend_keying=True, bake_anim_simplify_factor=0.0,
        path_mode="COPY", embed_textures=True)


# ---------------------------------------------------------------- studio renders
def studio(target_objs, size_hint):
    sc = bpy.context.scene
    world = bpy.data.worlds.new("Studio")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.32, 0.32, 0.33, 1)
    bg.inputs["Strength"].default_value = 0.6
    # floor with soft shadow catcher look
    bpy.ops.mesh.primitive_plane_add(size=size_hint * 12)
    floor = bpy.context.object
    floor.name = "StudioFloor"
    floor.data.materials.append(mat_plain("StudioFloorMat", "#8e8e90", rough=0.8))
    def light(name, loc, energy, size, color=(1, 1, 1)):
        l = bpy.data.lights.new(name, "AREA")
        l.energy = energy
        l.size = size
        l.color = color
        o = bpy.data.objects.new(name, l)
        sc.collection.objects.link(o)
        o.location = V(loc)
        d = V((0, 0, size_hint * 0.3)) - o.location
        o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        return o
    s = size_hint
    light("Key", (-s * 1.3, -s * 1.6, s * 1.6), 5200 * (s / 10) ** 2, s * 0.9)
    light("Fill", (s * 1.8, -s * 0.8, s * 0.8), 1600 * (s / 10) ** 2, s * 1.2, (0.9, 0.95, 1.0))
    light("Rim", (s * 0.4, s * 2.0, s * 1.4), 3800 * (s / 10) ** 2, s * 0.7)
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "Medium High Contrast"
    sc.view_settings.exposure = -0.4
    sc.render.film_transparent = False
    return floor


def render_views(name, outdir, center, radius, views=None, res=(1200, 800), samples=48):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.resolution_x, sc.render.resolution_y = res
    cam_data = bpy.data.cameras.get("BW_Cam") or bpy.data.cameras.new("BW_Cam")
    cam_data.lens = 40
    cam = bpy.data.objects.get("BW_Cam") or bpy.data.objects.new("BW_Cam", cam_data)
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    sc.camera = cam
    views = views or {
        "front": (0, -1, 0.18), "side": (1, 0, 0.12), "rear": (0, 1, 0.22),
        "three_quarter": (-0.75, -0.85, 0.42), "top": (0.001, -0.02, 1),
    }
    out = []
    for vname, d in views.items():
        d = V(d).normalized()
        dist = radius * 3.3
        cam.location = V(center) + d * dist
        cam.rotation_euler = (V(center) - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(outdir, f"{name}_{vname}.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        out.append(p)
    return out


def band(name, center, radii, phi, psi, mat, thick=0.3, nu=12, nv=4, teeth=0, tooth_len=0.8, offset=1.03, seed=5, lift=0.0):
    """Armour band wrapping across a segment from side to side (pole on the X axis).
    phi: (min,max) degrees in the Y-Z plane, 0 = front (-Y), 90 = top, 180 = back (+Y).
    psi: (min,max) degrees toward +X (-90 = left side, 90 = right side).
    teeth: serrations on the trailing (back) edge, pointing backwards/out."""
    rng = random.Random(seed)
    bm = bmesh.new()
    grid = []
    for j in range(nv + 1):
        f = math.radians(phi[0] + (phi[1] - phi[0]) * j / nv)
        row = []
        for i in range(nu + 1):
            s = math.radians(psi[0] + (psi[1] - psi[0]) * i / nu)
            d = V((math.sin(s), -math.cos(s) * math.cos(f), math.cos(s) * math.sin(f)))
            p = V((d.x * radii[0], d.y * radii[1], d.z * radii[2])) * (offset + lift * math.sin(math.pi * j / nv))
            if teeth and j == nv and i % max(1, nu // teeth) == (nu // teeth) // 2 and 0 < i < nu:
                # push this trailing-edge vertex out along the segment into a spike
                f2 = f + math.radians(18) * tooth_len
                d2 = V((math.sin(s), -math.cos(s) * math.cos(f2), math.cos(s) * math.sin(f2)))
                p = V((d2.x * radii[0], d2.y * radii[1], d2.z * radii[2])) * (offset + 0.12 * tooth_len)
            p *= 1 + (rng.random() - 0.5) * 0.02
            row.append(bm.verts.new(p + V(center)))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_object(name, bm, mat)
    sol = ob.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = thick
    sol.offset = -1
    return ob


def surface_point(center, radii, phi, psi, push=1.0):
    """Point on an ellipsoid using the band() angles, and its outward normal."""
    f, s = math.radians(phi), math.radians(psi)
    d = V((math.sin(s), -math.cos(s) * math.cos(f), math.cos(s) * math.sin(f)))
    p = V((d.x * radii[0], d.y * radii[1], d.z * radii[2])) * push + V(center)
    n = V((d.x / radii[0], d.y / radii[1], d.z / radii[2])).normalized()
    return p, n


# ---------------------------------------------------------------- procedural animation library
# Bone naming used by every enemy: Root, Body, Abdomen, Neck, Head, Jaw, Mandible_L/R,
# Antenna_L1/L2/R1/R2, Leg{n}_{L|R}_{1..4} (coxa, femur, tibia, claw), Wing_L/R{n}, Stinger.
# Leg bones are rolled so local Z is world-up: rot Z swings a leg forward/back, rot X lifts it.
TAU = math.pi * 2


def legs_of(rig):
    out = []
    for name in rig.bones:
        if name.startswith("Leg") and name.endswith("_1"):
            n, side = name[3:].split("_")[0], name.split("_")[1]
            out.append((int(n), side))
    return sorted(out)


def gait(rig, phase, swing=0.28, lift=0.35, speed=1.0, tripod=True):
    """Alternating-tripod/tetrapod walk. Returns a pose dict."""
    pose = {}
    for n, side in legs_of(rig):
        s = 1 if side == "L" else -1
        group = (n + (0 if side == "L" else 1)) % 2
        t = TAU * (phase * speed + group * 0.5)
        sw = swing * math.sin(t)
        lf = lift * max(0.0, math.cos(t))
        pre = f"Leg{n}_{side}_"
        pose[pre + "1"] = (lf * 0.5, 0, -s * sw)
        pose[pre + "2"] = (lf, 0, 0)
        pose[pre + "3"] = (-lf * 0.6, 0, 0)
        pose[pre + "4"] = (-lf * 0.3, 0, 0)
    return pose


def add(pose, bone, rot, rig):
    if bone in rig.bones:
        r = pose.get(bone, (0, 0, 0))
        pose[bone] = (r[0] + rot[0], r[1] + rot[1], r[2] + rot[2])


def standard_anims(rig, special=None):
    """Idle / Walk / Run / Attack / Hit / Death for any rig built with the naming above.
    special: optional {name: (frames, fn(rig, phase) -> (pose, root))} enemy-specific clips."""
    has = lambda b: b in rig.bones
    def face(pose, p, jaw=0.0, mand=0.0, ant=0.0, look=0.0):
        add(pose, "Jaw", (jaw, 0, 0), rig)
        for sd, s in (("L", 1), ("R", -1)):
            add(pose, f"Mandible_{sd}", (0, 0, s * mand), rig)
            add(pose, f"Antenna_{sd}1", (ant * math.sin(TAU * p + s), 0, s * ant * 0.5), rig)
            add(pose, f"Antenna_{sd}2", (ant * 0.7 * math.sin(TAU * p + 1 + s), 0, 0), rig)
        add(pose, "Head", (0, 0, look), rig)
        return pose
    def wings(pose, p, amp=0.0, rate=1):
        for name in rig.bones:
            if name.startswith("Wing_"):
                s = 1 if "_L" in name else -1
                add(pose, name, (amp * math.sin(TAU * p * rate + (0.3 if name.endswith("2") else 0)), 0, 0), rig)
        return pose
    flier = any(n.startswith("Wing_") for n in rig.bones)
    clips = {}
    # Idle: breathing, sway, twitching mouthparts, antennae feeling the air
    def idle(p):
        pose = gait(rig, 0, 0, 0)
        add(pose, "Body", (0.03 * math.sin(TAU * p), 0, 0.02 * math.sin(TAU * p * 2)), rig)
        add(pose, "Abdomen", (0.05 * math.sin(TAU * p + 0.7), 0, 0), rig)
        add(pose, "Neck", (0.05 * math.sin(TAU * p), 0, 0.08 * math.sin(TAU * p * 0.5)), rig)
        face(pose, p, jaw=0.12 * max(0, math.sin(TAU * p * 2)), mand=0.12 * math.sin(TAU * p * 3), ant=0.2, look=0.15 * math.sin(TAU * p))
        if flier:
            wings(pose, p, 0.6, 12)
        return pose, (0, (0.6 * math.sin(TAU * p * 2) if flier else 0.12 * math.sin(TAU * p)), 0)
    clips["Idle"] = (60, idle)
    def walk(p):
        pose = gait(rig, p, 0.28, 0.35)
        add(pose, "Body", (0, 0.04 * math.sin(TAU * p * 2), 0), rig)
        add(pose, "Abdomen", (0.04 * math.sin(TAU * p * 2), 0, 0.05 * math.sin(TAU * p)), rig)
        face(pose, p, ant=0.15)
        if flier:
            wings(pose, p, 0.6, 12)
        return pose, (0, 0.15 * abs(math.sin(TAU * p * 2)), 0)
    clips["Walk"] = (40, walk)
    def run(p):
        pose = gait(rig, p, 0.42, 0.55)
        add(pose, "Body", (-0.08, 0.06 * math.sin(TAU * p * 2), 0), rig)
        add(pose, "Abdomen", (0.08 * math.sin(TAU * p * 2), 0, 0.08 * math.sin(TAU * p)), rig)
        face(pose, p, ant=0.3, mand=0.15)
        if flier:
            wings(pose, p, 0.8, 8)
        return pose, (0, 0.3 * abs(math.sin(TAU * p * 2)), 0)
    clips["Run"] = (20, run)
    # Attack: rear back, lunge, mandibles snap
    def attack(p):
        pose = gait(rig, 0, 0, 0)
        k = math.sin(math.pi * min(1, p / 0.4)) if p < 0.4 else 0
        lunge = math.sin(math.pi * (p - 0.4) / 0.3) if 0.4 <= p < 0.7 else 0
        add(pose, "Body", (0.25 * k - 0.15 * lunge, 0, 0), rig)
        add(pose, "Neck", (0.3 * k - 0.35 * lunge, 0, 0), rig)
        face(pose, p, jaw=0.45 * k, mand=0.5 * k - 0.3 * lunge)
        for n, side in legs_of(rig):
            if n == 1:
                add(pose, f"Leg1_{side}_2", (0.6 * k - 0.3 * lunge, 0, 0), rig)
                add(pose, f"Leg1_{side}_3", (-0.4 * k + 0.4 * lunge, 0, 0), rig)
        if flier:
            wings(pose, p, 0.6, 10)
            add(pose, "Stinger", (-0.9 * lunge, 0, 0), rig)
        return pose, (0, 0.4 * k, 0)
    clips["Attack"] = (30, attack)
    def hit(p):
        pose = gait(rig, 0, 0, 0)
        k = math.sin(math.pi * p) * (1 - p)
        add(pose, "Body", (0.18 * k, 0, 0.1 * k), rig)
        add(pose, "Neck", (0.3 * k, 0, -0.2 * k), rig)
        face(pose, p, jaw=0.4 * k, mand=0.4 * k)
        for n, side in legs_of(rig):
            add(pose, f"Leg{n}_{side}_2", (0.2 * k, 0, 0), rig)
        return pose, (0, -0.3 * k, 0)
    clips["Hit"] = (16, hit)
    def death(p):
        pose = gait(rig, 0, 0, 0)
        k = min(1, p * 1.6)
        twitch = 0.1 * math.sin(TAU * p * 6) * (1 - p)
        for n, side in legs_of(rig):
            pre = f"Leg{n}_{side}_"
            add(pose, pre + "2", (0.9 * k + twitch, 0, 0), rig)
            add(pose, pre + "3", (-1.4 * k, 0, 0), rig)
            add(pose, pre + "4", (-1.0 * k, 0, 0), rig)
        add(pose, "Body", (0.1 * k, 0.35 * k, 0), rig)
        add(pose, "Neck", (-0.5 * k, 0, 0.3 * k), rig)
        face(pose, p, jaw=0.5 * k, mand=0.6 * k)
        if flier:
            wings(pose, p, 0.3 * (1 - k), 10)
        return pose, (0, -0.45 * k * (rig.height if hasattr(rig, "height") else 6), 0)
    clips["Death"] = (60, death)
    for name, spec in (special or {}).items():
        clips[name] = spec
    acts = {}
    for name, (frames, fn) in clips.items():
        def wrap(p, fn=fn):
            r = fn(p)
            return r
        acts[name] = bake_cycle(rig, name, frames, wrap, step=2)
    rig.ob.animation_data.action = acts["Idle"]
    return acts


def finalize(rig, name, outdir, budget=15000, glow_budget=5000, acts=None, center=None, radius=10, tex_size=1024, split_legs=False):
    """Join parts into skinned meshes, decimate to the Roblox budget, bake PBR textures,
    export FBX (model + one FBX per animation), save .blend, render the studio views."""
    import json
    os.makedirs(outdir, exist_ok=True)
    is_glow = lambda o: any(m and m.get("bw_glow") for m in o.data.materials)
    is_wing = lambda o: any(m and m.get("bw_wing") for m in o.data.materials)
    is_leg = lambda o: o.get("bw_bone", "").startswith("Leg")
    legs = None
    if split_legs:
        legs = build_skinned(rig, name + "_Legs", lambda o: is_leg(o) and not is_glow(o) and not is_wing(o))
    body = build_skinned(rig, name + "_Body", lambda o: not is_glow(o) and not is_wing(o))
    glow = build_skinned(rig, name + "_Glow", lambda o: is_glow(o) and not is_wing(o))
    wings_ = build_skinned(rig, name + "_Wings", lambda o: is_wing(o))
    report = {"name": name}
    meshes = [m for m in (body, legs, glow, wings_) if m]
    for m, b in ((body, budget), (legs, budget), (glow, glow_budget), (wings_, 3000)):
        if m:
            report[m.name + "_tris"] = decimate_to(m, b)
    texdir = os.path.join(outdir, "textures")
    for m in meshes:
        pbr, paths = bake_textures(m, texdir, tex_size)
        m["bw_textures"] = json.dumps(paths)
        if m is body or m is legs:
            m.data.materials.clear()
            m.data.materials.append(pbr)
    # rest-pose model export
    rig.ob.animation_data.action = None
    for pb in rig.ob.pose.bones:
        pb.rotation_euler = (0, 0, 0)
        pb.location = (0, 0, 0)
    export_fbx([rig.ob] + meshes, os.path.join(outdir, f"{name}.fbx"))
    # one FBX per animation clip (Roblox Animation Editor imports one clip per file)
    sc = bpy.context.scene
    for an, act in (acts or {}).items():
        rig.ob.animation_data.action = act
        sc.frame_start, sc.frame_end = 1, int(act["bw_frames"]) + 1
        export_fbx([rig.ob], os.path.join(outdir, "animations", f"{name}_{an}.fbx"), anim=True)
    if acts:
        rig.ob.animation_data.action = acts.get("Idle")
    report["animations"] = sorted((acts or {}).keys())
    report["bones"] = len(rig.bones)
    return meshes, report


def run(name, build_fn, specials_fn, out, budget=12000, glow_budget=4000, height=4.0, center=(0, 0, 3), radius=6, split_legs=False, action_shot=None, floor_size=10):
    """Full per-enemy pipeline: build -> animate -> skin/decimate/bake -> export -> render -> save."""
    import json
    os.makedirs(out, exist_ok=True)
    rig = build_fn()
    rig.height = height
    acts = standard_anims(rig, specials_fn(rig) if specials_fn else None)
    meshes, report = finalize(rig, name, out, budget=budget, glow_budget=glow_budget, acts=acts, split_legs=split_legs)
    studio([], floor_size)
    rig.ob.animation_data.action = None
    for pb in rig.ob.pose.bones:
        pb.rotation_euler = (0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
    renders = os.path.join(out, "renders")
    os.makedirs(renders, exist_ok=True)
    render_views(name, renders, V(center), radius, res=(1200, 800), samples=40)
    if action_shot:
        clip, frame, view = action_shot
        rig.ob.animation_data.action = acts[clip]
        bpy.context.scene.frame_set(frame)
        render_views(f"{name}_{clip}", renders, V(center), radius * 1.05, views={"action": view}, res=(1200, 800), samples=40)
    rig.ob.animation_data.action = acts["Idle"]
    bpy.context.scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, name + ".blend"))
    report["meshes"] = [m.name for m in meshes]
    json.dump(report, open(os.path.join(out, name + "_report.json"), "w"), indent=2)
    print("REPORT", json.dumps(report))
    return rig, acts


def preview(name, build_fn, out, center, radius, floor_size=10, views=("three_quarter", "front", "side", "rear")):
    """Quick look at the raw model (procedural materials) for checking against the sheet."""
    os.makedirs(out, exist_ok=True)
    build_fn()
    studio([], floor_size)
    all_v = {"front": (0, -1, 0.18), "side": (1, 0, 0.12), "rear": (0, 1, 0.22), "three_quarter": (-0.75, -0.85, 0.42), "top": (0.001, -0.02, 1)}
    return render_views(name, out, V(center), radius, views={k: all_v[k] for k in views}, res=(900, 600), samples=20)
