# Quarantine Zone B-14 — phases 2-5 on top of the phase-1 blockout.
import math, random
import wk
from wk import V, bpy
import b14_layout as L

RNG = random.Random(1414)
# every random decoration choice per building (panes, blown lintels, parapet gaps, rebar),
# written to B14_decor.json so the Roblox gray-box buildings match the imported meshes.
# Recording never draws from RNG, so the meshes are unchanged.
DECOR = {}
T = 1.2          # wall thickness (studs)
DOOR_W, DOOR_H = 8.0, 10.0
WIN_W, WIN_H, SILL = 6.0, 6.0, 4.0


def _remove_prefix(prefix):
    for ob in list(bpy.data.objects):
        if ob.name.startswith(prefix):
            bpy.data.objects.remove(ob, do_unlink=True)


# ---------------------------------------------------------------- walls with openings
def wall_run(mb, col_mb, a, b, z0, h, openings, mat, glass_mb, lit_mb, M, broken_top=False, damage=0.0, rec=None):
    """A straight wall from a to b (2D) between z0 and z0+h with rectangular openings.
    openings: list of (t_center, width, bottom, top, kind) where t is distance along the wall.
    Adds glass / lit panes to window openings and a simplified collision box set."""
    A, B = V((a[0], a[1], 0)), V((b[0], b[1], 0))
    D = B - A
    length = D.length
    if length < 0.5:
        return
    u = D / length
    yaw = math.atan2(u.y, u.x)

    def piece(t0, t1, zb, zt, m=mat):
        if t1 - t0 < 0.05 or zt - zb < 0.05:
            return
        c = A + u * ((t0 + t1) / 2)
        mb.box((c.x, c.y, (zb + zt) / 2), (t1 - t0, T, zt - zb), m, rot_z=yaw)

    ops = sorted(openings, key=lambda o: o[0])
    cur = 0.0
    top = z0 + h
    for (tc, w, ob, ot, kind) in ops:
        t0, t1 = tc - w / 2, tc + w / 2
        piece(cur, t0, z0, top)
        piece(t0, t1, z0, z0 + ob)             # sill (0 for doors)
        lt = top
        if broken_top and RNG.random() < damage:
            lt = z0 + ot + RNG.uniform(0, h - ot) * 0.3   # blown-out lintel
            if rec is not None:
                rec["lintels"].append([rec["top_i"], round(lt - z0, 3)])
        if broken_top and rec is not None:
            rec["top_i"] += 1
        piece(t0, t1, z0 + ot, lt)
        if kind == "window":
            c = A + u * tc
            r = RNG.random()
            if r < 0.22:
                warm = RNG.random() < 0.6
                lit_mb.box((c.x, c.y, z0 + (ob + ot) / 2), (w - 0.2, 0.25, ot - ob - 0.2), M["lit_warm"] if warm else M["lit_green"], rot_z=yaw)
                pane = "w" if warm else "l"
            elif r < 0.65:
                glass_mb.box((c.x, c.y, z0 + (ob + ot) / 2), (w - 0.2, 0.2, ot - ob - 0.2), M["glass"], rot_z=yaw)
                pane = "g"
            else:
                pane = "."   # broken, left open
            if rec is not None:
                rec["panes"].append(pane)
        cur = t1
    piece(cur, length, z0, top)
    # collision: whole wall minus doors
    cur = 0.0
    for (tc, w, ob, ot, kind) in ops:
        if kind == "door":
            t0 = tc - w / 2
            if t0 - cur > 0.05:
                c = A + u * ((cur + t0) / 2)
                col_mb.box((c.x, c.y, z0 + h / 2), (t0 - cur, T, h), M["marker"], rot_z=yaw)
            c = A + u * tc
            col_mb.box((c.x, c.y, z0 + ot + (h - ot) / 2), (w, T, h - ot), M["marker"], rot_z=yaw)
            cur = tc + w / 2
    if length - cur > 0.05:
        c = A + u * ((cur + length) / 2)
        col_mb.box((c.x, c.y, z0 + h / 2), (length - cur, T, h), M["marker"], rot_z=yaw)


def window_row(length, door_at=None, spacing=10.0):
    ops = []
    n = max(1, int((length - 6) // spacing))
    start = (length - (n - 1) * spacing) / 2
    for i in range(n):
        tc = start + i * spacing
        if door_at is not None and abs(tc - door_at) < (DOOR_W + WIN_W) / 2 + 0.5:
            continue
        ops.append((tc, WIN_W, SILL, SILL + WIN_H, "window"))
    if door_at is not None:
        ops.append((door_at, DOOR_W, 0.0, DOOR_H, "door"))
    return ops


def stairs(mb, x, y, z0, fh, mat, along_y=True, width=6.0):
    """Switchback stair in a 2*width x 22 stud well: two flights of fh/2 with a landing."""
    rise = 0.9
    n = max(2, int(round((fh / 2) / rise)))
    rise = (fh / 2) / n
    run = 18.0 / n    # each flight spans the 18-stud well between the landings
    for flight in (0, 1):
        for k in range(n):
            zt = z0 + flight * fh / 2 + (k + 1) * rise
            if along_y:
                sx = x + (width / 2 if flight == 0 else -width / 2)
                sy = y - 9 + k * run + run / 2 if flight == 0 else y + 9 - k * run - run / 2
                mb.box((sx, sy, zt - rise / 2 - 0.0), (width - 0.4, run, rise + 0.02), mat)
                mb.box((sx, sy, (z0 + zt) / 2 - rise / 2), (width - 0.4, run, max(0.1, zt - z0 - rise)), mat) if k == n - 1 else None
            else:
                sy = y + (width / 2 if flight == 0 else -width / 2)
                sx = x - 9 + k * run + run / 2 if flight == 0 else x + 9 - k * run - run / 2
                mb.box((sx, sy, zt - rise / 2), (run, width - 0.4, rise + 0.02), mat)
        # landing
        lz = z0 + fh / 2
        if along_y:
            mb.box((x, y + 9 + 1.5 if flight == 0 else y - 9 - 1.5, lz - 0.3 if flight == 0 else z0 + fh - 0.3), (width * 2, 3, 0.6), mat)
        else:
            mb.box((x + 9 + 1.5 if flight == 0 else x - 9 - 1.5, y, lz - 0.3 if flight == 0 else z0 + fh - 0.3), (3, width * 2, 0.6), mat)


def slab_with_hole(mb, cx, cy, w, d, z, hole, mat, thick=1.0):
    """Floor slab w x d centred at (cx,cy) with a rectangular hole (hx0,hy0,hx1,hy1)."""
    x0, y0, x1, y1 = cx - w / 2, cy - d / 2, cx + w / 2, cy + d / 2
    if not hole:
        mb.box((cx, cy, z), (w, d, thick), mat)
        return
    hx0, hy0, hx1, hy1 = hole
    for (a0, b0, a1, b1) in ((x0, y0, x1, hy0), (x0, hy1, x1, y1), (x0, hy0, hx0, hy1), (hx1, hy0, x1, hy1)):
        if a1 - a0 > 0.05 and b1 - b0 > 0.05:
            mb.box(((a0 + a1) / 2, (b0 + b1) / 2, z), (a1 - a0, b1 - b0, thick), mat)


def building(M, name, c, size, floors, fh, style, enterable):
    cx, cy = c
    w, d = size
    z0 = 0.4
    mat = {"facility": M["concrete_light"], "military": M["concrete_dark"], "warehouse": M["concrete"], "lab": M["concrete_light"]}.get(style, M["concrete"])
    shell = wk.MeshBuilder()
    glass = wk.MeshBuilder()
    lit = wk.MeshBuilder()
    col = wk.MeshBuilder()
    inner = wk.MeshBuilder()
    damage = {"office": 0.35, "military": 0.15, "warehouse": 0.25, "lab": 0.2, "facility": 0.1}.get(style, 0.2)
    rec = DECOR[name] = {"panes": [], "lintels": [], "top_i": 0, "parapet": [], "rebar": []}
    # stairwell in the north-east inner corner
    sw_w, sw_d = 13.0, 24.0
    sx, sy = cx + w / 2 - T - sw_w / 2 - 0.5, cy + d / 2 - T - sw_d / 2 - 0.5
    hole = (sx - sw_w / 2, sy - sw_d / 2, sx + sw_w / 2, sy + sw_d / 2)
    doors = {}
    if enterable:
        doors = {"S": 0.5, "N": 0.35, "W": 0.5, "E": 0.62}
    if style == "facility":
        doors = {"S": 0.5, "W": 0.4, "N": 0.6}
    for f in range(floors):
        z = z0 + f * fh
        top_floor = f == floors - 1
        corners = [(cx - w / 2, cy - d / 2), (cx + w / 2, cy - d / 2), (cx + w / 2, cy + d / 2), (cx - w / 2, cy + d / 2)]
        sides = [("S", corners[0], corners[1], w), ("E", corners[1], corners[2], d), ("N", corners[2], corners[3], w), ("W", corners[3], corners[0], d)]
        for sname, a, b, length in sides:
            door_at = doors[sname] * length if (f == 0 and sname in doors) else None
            ops = window_row(length, door_at, spacing=9.5 if style == "office" else 12.0)
            if style == "warehouse" and f == 0 and sname == "S":
                ops = [(length * 0.3, 16, 0, 14, "door"), (length * 0.72, 16, 0, 14, "door")]
            if style == "facility" and f == 1 and sname == "E":
                ops = [o for o in ops if abs(o[0] - length * 0.62) > 12] + [(length * 0.62, 14, 0, 11, "door")]   # overpass entry
            if style == "facility" and f == 0 and sname == "S":
                ops = [o for o in ops if abs(o[0] - length * 0.5) > 16] + [(length * 0.5, 20, 0, 13, "door")]   # main hall doors
            # inset the run so corners overlap cleanly
            A = V(a); B = V(b)
            u = (B - A).normalized()
            wall_run(shell, col, (A + u * 0.0), (B), z, fh, ops, mat, glass, lit, M, broken_top=top_floor, damage=damage, rec=rec)
        # floor band ledge and corner pilasters
        for (a, b) in ((corners[0], corners[1]), (corners[1], corners[2]), (corners[2], corners[3]), (corners[3], corners[0])):
            A, B = V((*a, 0)), V((*b, 0))
            mid = (A + B) / 2
            dd = B - A
            yaw = math.atan2(dd.y, dd.x)
            nrm = V((math.sin(yaw), -math.cos(yaw), 0))
            shell.box(mid + nrm * 0.8 + V((0, 0, z + 0.2)), (dd.length + 2.0, 1.0, 0.8), M["concrete_dark"], rot_z=yaw)
        for (px, py) in corners:
            shell.box((px, py, z + fh / 2), (2.4, 2.4, fh), M["concrete_dark"])
        # slab: ground slab solid, upper slabs with the stairwell hole
        ground_hole = L.BASEMENT_RAMP if style == "facility" else None   # basement ramp pit
        slab_with_hole(shell, cx, cy, w - 0.2, d - 0.2, z - 0.2, hole if f > 0 else ground_hole, mat)
        col.box((cx, cy, z - 0.2), (w, d, 1.0), M["marker"])
        # interior partitions with doorways (rooms) on every floor of enterable buildings
        if enterable and w > 30 and d > 30:
            # wall across X at mid-depth with two doorways
            ix0, ix1 = cx - w / 2 + T, cx + w / 2 - T
            ops = [((ix1 - ix0) * 0.25, DOOR_W, 0, DOOR_H, "door"), ((ix1 - ix0) * 0.7, DOOR_W, 0, DOOR_H, "door")]
            wall_run(inner, col, (ix0, cy - 2), (sx - sw_w / 2 - 1, cy - 2), z + 0.3, fh - 1.0, ops[:1], M["concrete_light"], glass, lit, M)
            # wall across Y on the west third
            jy0, jy1 = cy - d / 2 + T, cy - 2
            wall_run(inner, col, (cx - w / 6, jy0), (cx - w / 6, jy1), z + 0.3, fh - 1.0, [((jy1 - jy0) / 2, DOOR_W, 0, DOOR_H, "door")], M["concrete_light"], glass, lit, M)
            # stairwell enclosure (open on the west side)
            wall_run(inner, col, (sx - sw_w / 2, sy - sw_d / 2), (sx + sw_w / 2, sy - sw_d / 2), z + 0.3, fh - 1.0, [(sw_w / 2, DOOR_W, 0, DOOR_H, "door")], M["concrete_light"], glass, lit, M)
        if enterable and f < floors:
            stairs(shell, sx, sy, z + 0.3, fh, M["concrete_dark"], along_y=True, width=sw_w / 2)
    # roof slab with stair hatch, parapet, roof-access hut
    rz = z0 + floors * fh
    slab_with_hole(shell, cx, cy, w, d, rz - 0.2, hole if enterable else None, mat)
    col.box((cx, cy, rz - 0.2), (w, d, 1.0), M["marker"])
    for (a, b) in ((( cx - w / 2, cy - d / 2), (cx + w / 2, cy - d / 2)), ((cx + w / 2, cy - d / 2), (cx + w / 2, cy + d / 2)),
                   ((cx + w / 2, cy + d / 2), (cx - w / 2, cy + d / 2)), ((cx - w / 2, cy + d / 2), (cx - w / 2, cy - d / 2))):
        A, B = V((*a, 0)), V((*b, 0))
        dd = B - A
        n = max(1, int(dd.length // 8))
        keep = ""
        for k in range(n):
            if RNG.random() < damage * 0.6:
                keep += "0"
                continue   # crumbled parapet
            keep += "1"
            t0, t1 = k / n, (k + 1) / n
            p = A.lerp(B, (t0 + t1) / 2)
            shell.box((p.x, p.y, rz + 1.0), (dd.length / n + 0.05, T, 2.4), mat, rot_z=math.atan2(dd.y, dd.x))
        rec["parapet"].append(keep)
    if enterable:
        # roof access hut over the stairwell with an open doorway to the west
        hz = rz + 0.3
        hut = [(hole[0], hole[1]), (hole[2], hole[1]), (hole[2], hole[3]), (hole[0], hole[3])]
        for i, (a, b) in enumerate(zip(hut, hut[1:] + hut[:1])):
            length = (V(b) - V(a)).length
            ops = [(length / 2, DOOR_W, 0, DOOR_H, "door")] if i == 3 else []
            wall_run(shell, col, a, b, hz, 12, ops, M["concrete_dark"], glass, lit, M)
        shell.box(((hole[0] + hole[2]) / 2, (hole[1] + hole[3]) / 2, hz + 12.3), (sw_w + 1.6, sw_d + 1.6, 0.6), M["concrete_dark"])
        stairs(shell, sx, sy, rz - 0.1 - fh, fh, M["concrete_dark"], along_y=True, width=sw_w / 2) if False else None
    # exposed beams / rebar on damaged tops
    for _ in range(int(6 * damage * (w + d) / 40)):
        side = RNG.choice([0, 1, 2, 3])
        t = RNG.uniform(0.1, 0.9)
        p = {0: (cx - w / 2 + t * w, cy - d / 2), 1: (cx + w / 2, cy - d / 2 + t * d), 2: (cx - w / 2 + t * w, cy + d / 2), 3: (cx - w / 2, cy - d / 2 + t * d)}[side]
        hgt = RNG.uniform(2, 6)
        rx = RNG.uniform(-0.3, 0.3)
        ry = RNG.uniform(-0.3, 0.3)
        shell.box((p[0], p[1], rz + hgt / 2), (0.35, 0.35, hgt), M["rust"], rot=(rx, ry, 0))
        rec["rebar"].append([round(p[0], 3), round(p[1], 3), round(hgt, 3), round(rx, 4), round(ry, 4)])
    obs = [shell.finish(f"{name}_Shell", "03_Buildings")]
    if inner.bm.faces:
        obs.append(inner.finish(f"{name}_Interior", "04_Interiors"))
    else:
        inner.bm.free()
    for mbx, nm, cn in ((glass, "Glass", "03_Buildings"), (lit, "LitWindows", "11_Lighting")):
        if mbx.bm.faces:
            obs.append(mbx.finish(f"{name}_{nm}", cn))
        else:
            mbx.bm.free()
    cob = col.finish(f"{name}_Collision", "13_Collision_Meshes")
    cob.hide_render = True
    for o in obs:
        o["building"] = name
        o["enterable"] = bool(enterable)
    return obs


def facility_extras(M):
    """B-14 main facility: roof silo, hazard band, QUARANTINE ZONE B-14 sign, basement lab under a ramp."""
    (cx, cy), (w, d) = L.BUILDINGS[0][1], L.BUILDINGS[0][2]
    mb = wk.MeshBuilder()
    rz = 0.4 + 2 * 16
    mb.cyl((cx + 18, cy + 6, rz + 10), 18, 20, M["steel"], sides=24)
    mb.cyl((cx + 18, cy + 6, rz + 20.6), 19, 1.2, M["yellow_metal"], sides=24)
    mb.cyl((cx + 18, cy + 6, rz + 3), 18.6, 2.0, M["hazard"], sides=24)
    for k in range(4):   # silo legs / braces
        a = k * math.pi / 2 + 0.4
        mb.box((cx + 18 + math.cos(a) * 17, cy + 6 + math.sin(a) * 17, rz + 1), (2, 2, 2.4), M["rust"])
    # hazard band at street level along the front
    mb.box((cx, cy - d / 2 - 0.75, 2.0), (w, 0.4, 2.0), M["hazard"])
    # cooling stacks
    for k in range(3):
        mb.cyl((cx - w / 2 + 16 + k * 12, cy + d / 2 - 14, rz + 6), 3, 12, M["rust"], sides=12)
    ob = mb.finish("B14_MainFacility_Roofworks", "06_Industrial_Props")
    sign(M, "QUARANTINE ZONE B-14", (cx - 30, cy - d / 2 - 1.0, 22), 0.0, 4.5)
    # basement: a ramp down from the main hall floor to a sub-level lab
    bm = wk.MeshBuilder()
    (bx, by), (bw, bd) = L.BASEMENT_ROOM
    bz = L.BASEMENT_FLOOR
    bh = 12
    rx0, ry0, rx1, ry1 = L.BASEMENT_RAMP
    floor_top = 0.7                       # the hall floor (top of the ground slab)
    bm.box((bx, by, bz - 0.5), (bw, bd, 1), M["concrete_dark"])
    # walls; the south one has a doorway where the ramp comes in
    for (p, s) in (((bx, by + bd / 2, bz + bh / 2), (bw, T, bh)),
                   ((bx - bw / 2, by, bz + bh / 2), (T, bd, bh)), ((bx + bw / 2, by, bz + bh / 2), (T, bd, bh))):
        bm.box(p, s, M["concrete"])
    sy = by - bd / 2
    for (a, b) in ((bx - bw / 2, rx0), (rx1, bx + bw / 2)):
        if b - a > 0.05:
            bm.box(((a + b) / 2, sy, bz + bh / 2), (b - a, T, bh), M["concrete"])
    # the ramp (gentle enough for R15 walking), with walls down both sides of its pit
    rl = ry1 - ry0
    pitch = math.atan2(0.4 - bz, rl)
    bm.box(((rx0 + rx1) / 2, (ry0 + ry1) / 2, (0.4 + bz) / 2), (rx1 - rx0, rl / math.cos(pitch), 0.8), M["concrete_dark"], rot=(-pitch, 0, 0))
    for x in (rx0 - T / 2, rx1 + T / 2):
        bm.box((x, (ry0 + sy) / 2, (bz - 0.5 + floor_top) / 2), (T, sy - ry0, floor_top - bz + 0.5), M["concrete"])
    # safety rail round the pit on the hall floor (open at the top of the ramp)
    def rail(a, b):
        A, B = V((a[0], a[1], 0)), V((b[0], b[1], 0))
        D = B - A
        yaw = math.atan2(D.y, D.x)
        n = max(1, int(math.ceil(D.length / 4)))
        for k in range(n + 1):
            p = A.lerp(B, k / n)
            bm.box((p.x, p.y, floor_top + 1.8), (0.4, 0.4, 3.6), M["yellow_metal"])
        for zb in (1.9, 3.5):
            m = (A + B) / 2
            bm.box((m.x, m.y, floor_top + zb), (D.length, 0.25, 0.25), M["yellow_metal"], rot_z=yaw)
        m = (A + B) / 2
        bm.box((m.x, m.y, floor_top + 0.15), (D.length, 0.2, 0.3), M["hazard"], rot_z=yaw)
    rail((rx0 - T / 2, ry0), (rx0 - T / 2, ry1 + T / 2))
    rail((rx1 + T / 2, ry0), (rx1 + T / 2, ry1 + T / 2))
    rail((rx0 - T / 2, ry1 + T / 2), (rx1 + T / 2, ry1 + T / 2))
    bm.finish("B14_Basement", "04_Interiors")
    return ob


def sign(M, text, pos, yaw, size):
    """Painted stencil sign: yellow board with black text (Blender text converted to mesh)."""
    cu = bpy.data.curves.new("SignText", "FONT")
    cu.body = text
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.extrude = 0.05
    tob = bpy.data.objects.new("SignText_" + text[:10], cu)
    wk.link(tob, "03_Buildings")
    tob.location = V(pos) + V((0, -0.4, 0))
    tob.rotation_euler = (math.pi / 2, 0, yaw)
    tob.data.materials.append(M["black"])
    width = len(text) * size * 0.62
    mb = wk.MeshBuilder()
    mb.box(pos, (width + 3, 0.3, size * 2.2), M["fabric_yellow"], rot_z=yaw)
    board = mb.finish("SignBoard_" + text[:10], "03_Buildings")
    bpy.context.view_layer.objects.active = tob
    bpy.ops.object.select_all(action="DESELECT")
    tob.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return board


def round_structure(M, name, c, r, h, style):
    cx, cy = c
    mb = wk.MeshBuilder()
    if style == "watertower":
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            mb.box((cx + math.cos(a) * r * 0.7, cy + math.sin(a) * r * 0.7, h * 0.35), (1.6, 1.6, h * 0.7), M["rust"])
        for zz in (h * 0.25, h * 0.5):
            for k in range(4):
                a = k * math.pi / 2 + math.pi / 4
                b = a + math.pi / 2
                p = V((cx + (math.cos(a) + math.cos(b)) * r * 0.35, cy + (math.sin(a) + math.sin(b)) * r * 0.35, zz))
                mb.box(p, (r * 1.0, 0.6, 0.6), M["rust"], rot_z=(a + b) / 2 + math.pi / 2)
        mb.cyl((cx, cy, h * 0.82), r, h * 0.36, M["steel"], sides=20)
        mb.cyl((cx, cy, h * 0.7), r + 1.2, 0.6, M["steel"], sides=20)   # walkway ring
        mb.box((cx + r * 0.7, cy - r * 0.7, h * 0.35), (0.8, 2.2, h * 0.7), M["yellow_metal"])  # ladder
    elif style == "silo":
        mb.cyl((cx, cy, h / 2), r, h, M["steel"], sides=24)
        mb.cyl((cx, cy, h * 0.9), r + 0.4, 2.4, M["hazard"], sides=24)
        mb.cyl((cx, cy, h + 1), r * 0.5, 2, M["rust"], sides=16)
        for k in range(int(h // 4)):
            mb.box((cx + r + 0.6, cy, 2 + k * 4), (1.2, 2.4, 0.3), M["yellow_metal"])
    else:  # bunker: thick round wall with slit windows, a door and a dome roof
        segs = 20
        for k in range(segs):
            a0, a1 = 2 * math.pi * k / segs, 2 * math.pi * (k + 1) / segs
            p0 = V((cx + math.cos(a0) * r, cy + math.sin(a0) * r, 0))
            p1 = V((cx + math.cos(a1) * r, cy + math.sin(a1) * r, 0))
            mid = (p0 + p1) / 2
            seg_len = (p1 - p0).length + 0.4
            yaw = math.atan2(p1.y - p0.y, p1.x - p0.x)
            if k == 0:          # doorway
                mb.box((mid.x, mid.y, h - 1.5), (seg_len, 2, 3), M["concrete_dark"], rot_z=yaw)
                continue
            if k % 3 == 1:      # firing slit
                mb.box((mid.x, mid.y, 2.5), (seg_len, 2, 5), M["concrete_dark"], rot_z=yaw)
                mb.box((mid.x, mid.y, h - 2.25), (seg_len, 2, 4.5), M["concrete_dark"], rot_z=yaw)
            else:
                mb.box((mid.x, mid.y, h / 2), (seg_len, 2, h), M["concrete_dark"], rot_z=yaw)
        mb.cyl((cx, cy, h + 0.5), r + 1, 1.2, M["concrete_dark"], sides=segs)
        mb.box((cx + r * 0.95, cy, 1.2), (3, 10, 0.4), M["hazard"], rot_z=0)
    ob = mb.finish(name, "03_Buildings")
    col = wk.MeshBuilder()
    col.cyl((cx, cy, h / 2), r, h, M["marker"], sides=10)
    cob = col.finish(name + "_Collision", "13_Collision_Meshes")
    cob.hide_render = True
    return ob


def extraction_pad(M):
    (ex, ey), r = L.EXTRACTION
    mb = wk.MeshBuilder()
    mb.cyl((ex, ey, 3.8), r, 7.6, M["concrete_dark"], sides=32)
    mb.cyl((ex, ey, 7.75), r - 1, 0.4, M["steel"], sides=32)
    mb.cyl((ex, ey, 7.98), r * 0.62, 0.1, M["black"], sides=32)
    mb.cyl((ex, ey, 8.02), r * 0.55, 0.1, M["yellow_metal"], sides=32)
    mb.cyl((ex, ey, 8.06), r * 0.5, 0.1, M["black"], sides=32)
    # big "H"
    mb.box((ex - 6, ey, 8.12), (2.4, 16, 0.1), M["yellow_metal"])
    mb.box((ex + 6, ey, 8.12), (2.4, 16, 0.1), M["yellow_metal"])
    mb.box((ex, ey, 8.12), (12, 2.4, 0.1), M["yellow_metal"])
    # railing ring with a gap for the ramp
    for k in range(32):
        a = 2 * math.pi * k / 32
        if abs(math.atan2(math.sin(a + 2.4), math.cos(a + 2.4))) < 0.35:
            continue
        mb.box((ex + math.cos(a) * (r - 0.6), ey + math.sin(a) * (r - 0.6), 9.2), (r * 2 * math.pi / 32, 0.3, 0.3), M["yellow_metal"], rot_z=a + math.pi / 2)
        mb.box((ex + math.cos(a) * (r - 0.6), ey + math.sin(a) * (r - 0.6), 8.6), (0.3, 0.3, 1.4), M["steel"])
    # ramp down to the extraction road (south-west side)
    a = -2.4
    rl = 30
    pitch = math.atan2(7.6, rl)
    rc = V((ex + math.cos(a) * (r + rl / 2 - 2), ey + math.sin(a) * (r + rl / 2 - 2), 3.8))
    mb.box(rc, (rl / math.cos(pitch), 14, 0.8), M["concrete"], rot=(0, pitch, a))
    ob = mb.finish("Extraction_Helipad", "05_Bridges_and_Platforms")
    col = wk.MeshBuilder()
    col.cyl((ex, ey, 3.8), r, 7.6, M["marker"], sides=16)
    col.box(rc, (rl / math.cos(pitch), 14, 0.8), M["marker"], rot=(0, pitch, a))
    col.finish("Extraction_Helipad_Collision", "13_Collision_Meshes").hide_render = True
    return ob


def gate(M, name, pos, yaw, z):
    """Reinforced quarantine gate (West Gate Entrance shot): concrete frame, hazard lintel, floodlight,
    with a guard tower each side."""
    x, y = pos
    mb = wk.MeshBuilder()
    R = lambda dx, dy: V((x + math.cos(yaw) * dx - math.sin(yaw) * dy, y + math.sin(yaw) * dx + math.cos(yaw) * dy, z))
    for s in (-1, 1):
        mb.box(R(0, s * 16) + V((0, 0, 9)), (6, 5, 18), M["concrete_dark"], rot_z=yaw)
        mb.box(R(0, s * 16) + V((0, 0, 1.5)), (6.2, 5.2, 3), M["hazard"], rot_z=yaw)
    mb.box(R(0, 0) + V((0, 0, 19)), (7, 37, 4), M["concrete_dark"], rot_z=yaw)
    mb.box(R(-3.6, 0) + V((0, 0, 19)), (0.3, 30, 2.4), M["hazard"], rot_z=yaw)
    mb.box(R(1.5, 0) + V((0, 0, 20.5)), (6, 37, 0.5), M["rust"], rot_z=yaw)
    for s in (-1, 1):   # gate leaves left half-open
        mb.box(R(4 + s * 0, s * 9) + V((0, 0, 6)), (0.6, 10, 12), M["steel"], rot_z=yaw + s * 0.9)
    lamp = mb.finish(f"Gate_{name}", "07_Military_Props")
    wk.point_light(f"GateLight_{name}", R(-4, 0) + V((0, 0, 17)), (1.0, 0.72, 0.4), 6000, 3, "SPOT", target=R(-16, 0) + V((0, 0, 0)), spot=100)
    return lamp


def build(M, phase):
    # ---------------- phase 2: architecture (replaces the blockout massing)
    _remove_prefix("Mass_")
    for (name, c, size, floors, fh, style, enter) in L.BUILDINGS:
        building(M, name, c, size, floors, fh, style, enter)
    facility_extras(M)
    for (name, c, r, h, style) in L.ROUNDS:
        round_structure(M, name, c, r, h, style)
    extraction_pad(M)
    for gname, ((x, y), yaw) in L.GATES.items():
        import b14_map
        gate(M, gname, (x, y), yaw, max(b14_map.ground_z(x, y), 0))
    if phase >= 3:
        import b14_props
        b14_props.build(M, phase)
