# The Broodmother — insect queen boss. Built from reference sheet "THE BROODMOTHER".
# Run headless:  python broodmother.py <outdir> [build|render|full]
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
from bw_kit import V

NAME = "Broodmother"


def build():
    K.reset()
    K.ACTIVE_COL = K.collection("COL_" + NAME)
    chit = K.mat_chitin("BM_Chitin", base="#1d1816", edge="#9a5620", rough=0.42)
    chit2 = K.mat_chitin("BM_ChitinOrange", base="#2b1a10", edge="#c0742e", rough=0.4, edge_amt=0.9)
    acid = K.mat_glow("BM_Acid", "#86e010", 1.6, cells=0.9)
    egg = K.mat_glow("BM_EggGlow", "#a8f020", 2.6, cells=0.7)
    eye = K.mat_glow("BM_Eye", "#b8ff2a", 8.0, sss=False)
    flesh = K.mat_plain("BM_Flesh", "#6e3c3c", rough=0.35)
    rig = K.Rig(NAME)

    # ---------------- proportions (studs): ~32 long, ~16 tall, legs span ~40
    TH = V((0, -3.0, 8.2))        # thorax centre
    THR = (4.4, 5.2, 3.0)
    AB = V((0, 8.2, 10.2))        # abdomen centre
    ABR = (8.6, 10.2, 8.4)
    NECK = [V((0, -7.2, 9.0)), V((0, -9.8, 11.4)), V((0, -11.6, 13.4))]
    HD = V((0, -14.2, 14.0))      # head centre

    # ---------------- skeleton
    rig.bone("Root", (0, 0, 0), (0, 0, 2))
    rig.bone("Body", (0, 2.0, 8.2), (0, -7.0, 8.2), "Root")
    rig.bone("Abdomen", (0, 1.5, 8.6), (0, 15.5, 10.5), "Body")
    rig.bone("Neck", NECK[0], NECK[2], "Body")
    rig.bone("Head", NECK[2], HD + V((0, -4.3, 0.5)), "Neck")
    rig.bone("Jaw", HD + V((0, -1.6, -1.6)), HD + V((0, -4.9, -2.4)), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bone(f"Mandible_{sd}", HD + V((s * 1.8, -3.0, -1.2)), HD + V((s * 1.4, -6.2, -4.6)), "Head")
        rig.bone(f"Antenna_{sd}1", HD + V((s * 1.2, -2.2, 2.2)), HD + V((s * 3.0, 0.7, 8.8)), "Head")
        rig.bone(f"Antenna_{sd}2", HD + V((s * 3.0, 0.7, 8.8)), HD + V((s * 4.3, 9.4, 11.3)), f"Antenna_{sd}1", connect=True)

    # leg layout: (hip y, forward splay of the foot, size scale)
    LEGS = [(-6.4, -15.0, 1.12), (-4.2, -5.5, 1.0), (-1.8, 5.0, 0.98), (0.6, 14.0, 1.06)]
    leg_pts = {}
    for idx, (hy, splay, sc) in enumerate(LEGS):
        for s, sd in ((1, "L"), (-1, "R")):
            hip = V((s * 3.6, hy, 7.6))
            coxa = V((s * 6.0, hy + splay * 0.12, 9.4))
            knee = V((s * 11.0 * sc, hy + splay * 0.45, 15.0 * sc))
            ankle = V((s * 16.5 * sc, hy + splay * 0.85, 6.0))
            tip = V((s * 17.6 * sc, hy + splay * 1.0, 0.0))
            pts = [hip, coxa, knee, ankle, tip]
            leg_pts[(idx, sd)] = pts
            rig.chain(f"Leg{idx + 1}_{sd}_", pts, "Body")
    rig.finish()

    # ---------------- thorax: armoured core + layered dorsal plates
    th = K.ellipsoid("Thorax", TH, THR, chit, segs=18, rings=12, lumpy=0.04)
    rig.bind(th, "Body")
    for i, (ph, sp) in enumerate([(20, 52), (48, 80), (76, 108), (104, 140)]):
        b = K.band(f"ThoraxPlate{i}", TH, THR, (ph, sp), (-78, 78), chit2 if i % 2 else chit, thick=0.35, teeth=5, tooth_len=1.2, offset=1.08 + i * 0.015, seed=i, lift=0.06)
        rig.bind(b, "Body")
    # dorsal thorax spikes
    for i, (ph, ln) in enumerate([(70, 3.0), (100, 3.6)]):
        for s in (-1, 1):
            p, n = K.surface_point(TH, THR, ph, s * 35, 1.08)
            h = K.horn(f"ThoraxSpike{i}{'L' if s > 0 else 'R'}", p, n + V((s * 0.4, 0.6, 0.6)), ln, 0.55, chit2, bend=V((0, 0.5, 0.2)))
            rig.bind(h, "Body")
    # glowing ventral chest and underside flesh
    rig.bind(K.ellipsoid("ChestGlow", TH + V((0, -2.5, -2.0)), (2.2, 2.6, 1.6), acid, lumpy=0.12, seed=4), "Body")
    rig.bind(K.ellipsoid("Underside", TH + V((0, 1.5, -1.6)), (3.6, 4.6, 1.6), flesh, lumpy=0.06), "Body")

    # ---------------- abdomen / egg sac: glowing body caged by dark segments
    sac = K.ellipsoid("EggSac", AB, ABR, acid, segs=24, rings=16, lumpy=0.05, seed=9)
    rig.bind(sac, "Abdomen")
    import random
    rng = random.Random(11)
    placed = 0
    while placed < 22:
        ph = rng.uniform(20, 178)
        ps = rng.uniform(-88, 88)
        if ph < 118 and abs(ps) < 62:
            continue  # under the armour cap
        p, n = K.surface_point(AB, ABR, ph, ps, 0.95)
        r = rng.uniform(1.4, 2.4)
        e = K.ellipsoid(f"Egg{placed}", p, (r, r * 1.1, r * 0.9), egg, segs=10, rings=7, lumpy=0.08, seed=placed)
        rig.bind(e, "Abdomen")
        placed += 1
    cap = [(4, 38, 82), (34, 68, 80), (64, 98, 76), (94, 124, 70), (120, 146, 60)]
    for i, (ph, sp, w) in enumerate(cap):
        b = K.band(f"SacPlate{i}", AB, ABR, (ph, sp), (-w, w), chit2 if i in (1, 3) else chit, thick=0.5, nu=16, nv=4, teeth=7, tooth_len=0.45, offset=1.03 + i * 0.004, seed=20 + i, lift=0.04)
        rig.bind(b, "Abdomen")
    # big curved dorsal spikes along the sac ridge
    for i, (ph, ln) in enumerate([(45, 4.5), (80, 5.5), (112, 4.8), (140, 3.6)]):
        p, n = K.surface_point(AB, ABR, ph, 0, 1.07)
        h = K.horn(f"SacSpike{i}", p, n + V((0, 0.8, 0.3)), ln, 0.9, chit2, bend=V((0, 0.55, -0.1)))
        rig.bind(h, "Abdomen")
        for s in (-1, 1):
            p2, n2 = K.surface_point(AB, ABR, ph + 8, s * 48, 1.07)
            h2 = K.horn(f"SacSpikeSide{i}{s}", p2, n2 + V((0, 0.6, 0.2)), ln * 0.55, 0.55, chit, bend=V((s * 0.2, 0.4, 0)))
            rig.bind(h2, "Abdomen")
    # acid drips from the sac underside
    for i, x in enumerate((-2.5, 1.0, 3.0)):
        rig.bind(K.drip(f"SacDrip{i}", AB + V((x, -1.5 + i, -ABR[2] * 0.9)), 2.2 + i * 0.6, 0.28, acid), "Abdomen")

    # ---------------- neck: rising segmented column, glowing throat
    for i in range(4):
        t = i / 3
        c = NECK[0].lerp(NECK[2], t)
        r = 2.0 - t * 0.45
        seg = K.ellipsoid(f"NeckSeg{i}", c, (r, r * 0.9, r * 0.8), chit, rot=(math.radians(-35), 0, 0), segs=14, rings=8)
        rig.bind(seg, "Neck")
        b = K.band(f"NeckPlate{i}", c, (r, r * 0.9, r * 0.8), (40, 130), (-70, 70), chit2 if i % 2 else chit, thick=0.25, teeth=3, tooth_len=1.0, offset=1.1)
        b.rotation_euler = (math.radians(-35), 0, 0)
        rig.bind(b, "Neck")
    rig.bind(K.tube("Throat", [NECK[0] + V((0, -0.8, -1.2)), NECK[1] + V((0, -1.1, -1.1)), NECK[2] + V((0, -1.2, -1.0))], [1.2, 1.0, 0.8], acid, sides=8, tip=False), "Neck")

    # ---------------- head: angular armoured skull, crown of spikes, glowing eyes, maw, mandibles
    hr = (3.0, 5.0, 2.3)
    skull = K.ellipsoid("Skull", HD, hr, chit, rot=(math.radians(-10), 0, 0), segs=18, rings=12, lumpy=0.05, flatten_bottom=0.3)
    rig.bind(skull, "Head")
    for i, (ph, sp) in enumerate([(25, 60), (55, 92), (86, 125)]):
        b = K.band(f"HeadPlate{i}", HD, hr, (ph, sp), (-74, 74), chit2 if i == 1 else chit, thick=0.3, nu=12, teeth=4, tooth_len=1.6, offset=1.08 + i * 0.02, seed=40 + i, lift=0.08)
        b.rotation_euler = (math.radians(-10), 0, 0)
        rig.bind(b, "Head")
    snout = K.tube("Snout", [HD + V((0, -3.6, -0.2)), HD + V((0, -5.6, -0.9)), HD + V((0, -6.6, -1.6))], [1.9, 1.3, 0.7], chit, sides=10, flat=0.65, tip=False)
    rig.bind(snout, "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        # slanted glowing eyes set under a heavy brow
        e = K.ellipsoid(f"Eye_{sd}", HD + V((s * 1.75, -3.7, 0.55)), (0.85, 1.35, 0.5), eye, rot=(math.radians(-12), math.radians(s * -28), math.radians(s * 28)), segs=14, rings=8)
        rig.bind(e, "Head")
        rig.bind(K.ellipsoid(f"EyeSocket_{sd}", HD + V((s * 1.9, -3.4, 0.4)), (1.1, 1.6, 0.75), flesh, rot=(math.radians(-12), math.radians(s * -28), math.radians(s * 28)), segs=12, rings=8), "Head")
        brow = K.horn(f"Brow_{sd}", HD + V((s * 0.5, -5.0, 1.1)), V((s * 1.0, 1.0, 0.55)), 5.2, 0.8, chit2, bend=V((s * 0.25, 0.3, 0.3)), flat=0.4)
        rig.bind(brow, "Head")
        # cheek frills sweeping back from the jaw hinge
        for k in range(3):
            fr = K.horn(f"Cheek_{sd}{k}", HD + V((s * (2.2 + k * 0.2), -2.4 + k * 1.2, -0.6 + k * 0.3)), V((s * 0.9, 0.8, 0.3 + k * 0.15)), 3.0 - k * 0.4, 0.55, chit2 if k == 0 else chit, bend=V((0, 0.4, 0.3)), flat=0.35)
            rig.bind(fr, "Head")
        # crown of swept-back spikes
        for k, (ox, oz, ln) in enumerate([(0.7, 2.2, 5.0), (1.5, 1.8, 4.4), (2.2, 1.1, 3.8), (2.7, 0.2, 3.0), (0.25, 2.5, 5.8), (1.1, 2.4, 4.0)]):
            h = K.horn(f"Crest_{sd}{k}", HD + V((s * ox, 0.4 + k * 0.45, oz)), V((s * (0.45 + ox * 0.25), 1.0, 0.75 - k * 0.1)), ln, 0.62, chit2 if k % 2 else chit, bend=V((s * 0.12, 0.35, 0.35)))
            rig.bind(h, "Head")
        # fangs in the upper maw
        for k in range(4):
            f = K.horn(f"Fang_{sd}{k}", HD + V((s * (0.3 + k * 0.42), -6.0 + k * 0.6, -1.3)), V((s * 0.1, -0.25, -1)), 1.4 - k * 0.2, 0.22, chit2 if k else flesh)
            rig.bind(f, "Head")
        # big curved mandibles
        m = K.horn(f"Mandible_{sd}", HD + V((s * 1.8, -3.0, -1.2)), V((s * 0.35, -0.8, -0.8)), 5.6, 0.72, chit2, bend=V((-s * 0.45, 0.25, 0.1)), flat=0.6)
        rig.bind(m, f"Mandible_{sd}")
        a = K.tube(f"Antenna_{sd}1", [HD + V((s * 1.2, -2.2, 2.2)), HD + V((s * 2.0, -2.2, 6.0)), HD + V((s * 3.0, 0.7, 8.8))], [0.3, 0.24, 0.2], chit2, sides=6, tip=False)
        rig.bind(a, f"Antenna_{sd}1")
        a2 = K.tube(f"Antenna_{sd}2", [HD + V((s * 3.0, 0.7, 8.8)), HD + V((s * 3.6, 4.7, 11.0)), HD + V((s * 4.3, 9.4, 11.3))], [0.2, 0.15, 0.08], chit2, sides=6, tip=True)
        rig.bind(a2, f"Antenna_{sd}2")
    jaw = K.ellipsoid("Jaw", HD + V((0, -3.8, -1.9)), (1.7, 2.6, 0.7), flesh, rot=(math.radians(22), 0, 0), segs=12, rings=6)
    rig.bind(jaw, "Jaw")
    for k in range(3):
        for s in (-1, 1):
            rig.bind(K.horn(f"JawFang{k}{s}", HD + V((s * (0.5 + k * 0.4), -5.4 + k * 0.6, -2.4)), V((0, -0.2, 1)), 1.0 - k * 0.15, 0.18, chit2), "Jaw")
    for i, x in enumerate((-0.6, 0.5)):
        rig.bind(K.drip(f"MawDrip{i}", HD + V((x, -4.6, -2.4)), 3.0 + i * 2.0, 0.28, acid), "Jaw")

    # ---------------- legs: armoured segments, serrated blades, scythe claws
    for (idx, sd), pts in leg_pts.items():
        s = 1 if sd == "L" else -1
        sc = LEGS[idx][2]
        hip, coxa, knee, ankle, tip = pts
        b = f"Leg{idx + 1}_{sd}_"
        out = V((s, 0, 0))
        rig.bind(K.tube(f"{b}Coxa", [hip, coxa], [1.3 * sc, 1.1 * sc], chit, sides=10, tip=False), b + "1")
        rig.bind(K.ellipsoid(f"{b}Joint1", coxa, (1.05 * sc,) * 3, chit2, segs=10, rings=6, lumpy=0.1, seed=idx), b + "1")
        # femur: thick limb + an armour shell on top + hooked spines
        fm = coxa.lerp(knee, 0.5) + V((0, 0, 0.7))
        rig.bind(K.tube(f"{b}Femur", [coxa, fm, knee], [1.15 * sc, 1.0 * sc, 0.8 * sc], chit, sides=10, flat=0.8, tip=False), b + "2")
        rig.bind(K.tube(f"{b}FemurShell", [coxa + V((0, 0, 0.55)), fm + V((0, 0, 0.75)), knee + V((0, 0, 0.6)), knee + V((s * 0.8, 0, 1.4))], [0.6 * sc, 1.5 * sc, 1.2 * sc, 0.05], chit, sides=8, flat=0.42, up=out, tip=True), b + "2")
        for k in range(4):
            t = 0.25 + k * 0.2
            base = coxa.lerp(knee, t) + V((0, 0, 0.9 + 0.5 * math.sin(t * math.pi)))
            rig.bind(K.horn(f"{b}FemurHook{k}", base, V((s * 0.5, 0.15 * (k - 1.5), 1.0)), (2.3 - k * 0.2) * sc, 0.42 * sc, chit2, bend=V((s * 0.35, 0, -0.3))), b + "2")
        rig.bind(K.blade_plate(f"{b}FemurBlade", coxa + V((0, 0, 1.0)), knee + V((s * 0.4, 0, 1.0)), 0.3, 1.0 * sc, chit2, teeth=4, tooth=1.1 * sc, up=V((s * 0.3, 0, 1)), thick=0.45), b + "2")
        rig.bind(K.ellipsoid(f"{b}Joint2", knee, (0.95 * sc,) * 3, chit2, segs=10, rings=6, lumpy=0.1, seed=idx + 4), b + "2")
        # tibia: limb + long scythe blade along the outer edge, running past the ankle
        mid = knee.lerp(ankle, 0.5) + V((s * 1.0, 0, 0.4))
        rig.bind(K.tube(f"{b}Tibia", [knee, mid, ankle], [0.85 * sc, 0.7 * sc, 0.55 * sc], chit, sides=10, flat=0.75, tip=False), b + "3")
        blade_end = ankle + (ankle - knee).normalized() * 1.8 + out * 0.6
        rig.bind(K.tube(f"{b}TibiaBlade", [knee + out * 0.5 + V((0, 0, 0.3)), mid + out * 0.95, ankle + out * 0.75, blade_end], [0.7 * sc, 1.35 * sc, 0.95 * sc, 0.02], chit, sides=8, flat=0.32, up=V((0, 1, 0)), tip=True), b + "3")
        for k in range(3):
            base = knee.lerp(ankle, 0.22 + k * 0.25) + out * (1.3 + 0.2 * k)
            rig.bind(K.horn(f"{b}TibiaHook{k}", base, out + V((0, 0, 0.6)), 1.6 * sc, 0.34 * sc, chit2, bend=V((0, 0, -0.5))), b + "3")
        rig.bind(K.blade_plate(f"{b}TibiaSaw", knee + out * 1.0, ankle + out * 1.1, 0.3, 0.8 * sc, chit2, teeth=5, tooth=0.9 * sc, up=out + V((0, 0, 0.5)), thick=0.4), b + "3")
        # the long hooked claw
        claw_pts = [ankle, ankle.lerp(tip, 0.45) + V((s * 0.8, 0, 0.3)), tip]
        rig.bind(K.tube(f"{b}Claw", claw_pts, [0.6 * sc, 0.38 * sc, 0.02], chit2, sides=8, flat=0.6, tip=True), b + "4")
        rig.bind(K.horn(f"{b}Hook", ankle + V((s * 0.2, 0, 0.1)), V((-s * 0.6, 0, -1)), 2.0 * sc, 0.32 * sc, chit2, bend=V((-s * 0.3, 0, 0))), b + "4")
    return rig


def specials(rig):
    T = K.TAU
    def slam(p):
        # rear up on the back legs, front legs raised, then crash down
        pose = K.gait(rig, 0, 0, 0)
        up = math.sin(math.pi * min(1, p / 0.55)) if p < 0.55 else 0
        down = max(0, 1 - abs(p - 0.62) / 0.1)
        K.add(pose, "Body", (0.45 * up - 0.12 * down, 0, 0), rig)
        K.add(pose, "Neck", (0.3 * up, 0, 0), rig)
        K.add(pose, "Jaw", (0.5 * up, 0, 0), rig)
        for side in ("L", "R"):
            for n in (1, 2):
                K.add(pose, f"Leg{n}_{side}_2", (0.9 * up - 0.3 * down, 0, 0), rig)
                K.add(pose, f"Leg{n}_{side}_3", (-0.6 * up + 0.3 * down, 0, 0), rig)
        return pose, (0, 2.5 * up - 0.6 * down, 0)
    def summon(p):
        # the egg sac heaves and the abdomen lifts to release the brood
        pose = K.gait(rig, 0, 0, 0)
        k = math.sin(math.pi * p)
        K.add(pose, "Abdomen", (-0.25 * k + 0.06 * math.sin(T * p * 6), 0, 0.05 * math.sin(T * p * 3)), rig)
        K.add(pose, "Body", (-0.08 * k, 0, 0), rig)
        K.add(pose, "Neck", (0.25 * k, 0, 0), rig)
        K.add(pose, "Jaw", (0.4 * k, 0, 0), rig)
        return pose, (0, 0.6 * k, 0)
    def spray(p):
        # head draws back then lunges forward, maw wide, spitting a toxin cone
        pose = K.gait(rig, 0, 0, 0)
        back = math.sin(math.pi * min(1, p / 0.35)) if p < 0.35 else 0
        out = math.sin(math.pi * (p - 0.35) / 0.45) if 0.35 <= p < 0.8 else 0
        K.add(pose, "Neck", (0.35 * back - 0.4 * out, 0, 0.15 * math.sin(T * p * 2) * out), rig)
        K.add(pose, "Head", (0.2 * back - 0.25 * out, 0, 0), rig)
        K.add(pose, "Jaw", (0.2 * back + 0.7 * out, 0, 0), rig)
        for sd, sg in (("L", 1), ("R", -1)):
            K.add(pose, f"Mandible_{sd}", (0, 0, sg * 0.6 * out), rig)
        return pose, (0, 0, 0)
    return {"BossSlam": (40, slam), "Summon": (50, summon), "AcidSpray": (36, spray)}


if __name__ == "__main__":
    K.run(NAME, build, specials, sys.argv[1], budget=17000, glow_budget=6000, height=8.0,
          center=(0, -1, 8), radius=17, split_legs=True, action_shot=("BossSlam", 18, (-0.8, -0.9, 0.35)), floor_size=20)
