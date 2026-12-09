# Armored Beetle — tank class. Built from reference sheet "ARMORED BEETLE".
# Low, wide tank: a dome of overlapping shingle plates (some painted with hazard stripes) with
# green glowing cracks between them, ivory serrated tusk-mandibles, curved horns, slit eyes,
# six short heavily gauntleted legs.
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
from bw_kit import V

NAME = "ArmoredBeetle"
CENTER = (0, -0.5, 3.6)
RADIUS = 7.5
FLOOR = 10


def build():
    K.reset()
    K.ACTIVE_COL = K.collection("COL_" + NAME)
    black = K.mat_chitin("BT_Chitin", base="#1d1a18", edge="#8a4a22", rough=0.5, scale=7)
    red = K.mat_chitin("BT_RedChitin", base="#45201a", edge="#a4602e", rough=0.5, scale=7, edge_amt=0.8)
    haz = K.mat_hazard("BT_Hazard", a="#d4a21a", b_="#1c1815", scale=0.32)
    glow = K.mat_glow("BT_Vent", "#8cff1a", 3.0, cells=1.2)
    eye = K.mat_glow("BT_Eye", "#a8ff2a", 8.0, sss=False)
    bone = K.mat_chitin("BT_Bone", base="#d8c6a0", edge="#8a6a40", rough=0.55, scale=10, edge_amt=0.5)
    flesh = K.mat_plain("BT_Belly", "#4a3326", rough=0.6)
    rig = K.Rig(NAME)

    BD = V((0, 0.6, 3.9)); BDR = (4.6, 5.6, 3.3)
    HD = V((0, -5.2, 3.0)); HDR = (2.3, 1.9, 1.6)

    rig.bone("Root", (0, 0, 0), (0, 0, 1))
    rig.bone("Body", (0, 3.0, 3.8), (0, -3.5, 3.6), "Root")
    rig.bone("Abdomen", (0, 1.5, 4.0), (0, 6.0, 4.0), "Body")
    rig.bone("Neck", (0, -3.5, 3.4), (0, -4.2, 3.2), "Body")
    rig.bone("Head", (0, -4.2, 3.2), (0, -6.8, 3.0), "Neck")
    rig.bone("Jaw", HD + V((0, -1.0, -0.9)), HD + V((0, -2.0, -1.1)), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bone(f"Mandible_{sd}", HD + V((s * 1.2, -1.4, -0.5)), HD + V((s * 0.6, -4.2, -0.2)), "Head")
    LEGS = [(-2.6, -3.0), (0.0, 0.2), (2.6, 3.2)]
    leg_pts = {}
    for idx, (hy, splay) in enumerate(LEGS):
        for s, sd in ((1, "L"), (-1, "R")):
            hip = V((s * 3.0, hy, 2.6))
            coxa = V((s * 4.4, hy + splay * 0.15, 3.0))
            knee = V((s * 6.2, hy + splay * 0.5, 4.0))
            ankle = V((s * 7.3, hy + splay * 0.85, 1.3))
            tip = V((s * 7.5, hy + splay * 1.0, 0.0))
            leg_pts[(idx, sd)] = [hip, coxa, knee, ankle, tip]
            rig.chain(f"Leg{idx + 1}_{sd}_", leg_pts[(idx, sd)], "Body")
    rig.finish()

    # core with glowing vents (shows through the gaps between plates)
    rig.bind(K.ellipsoid("Core", BD, (BDR[0] * 0.93, BDR[1] * 0.93, BDR[2] * 0.93), glow, segs=20, rings=12, flatten_bottom=0.5), "Body")
    rig.bind(K.ellipsoid("Belly", BD + V((0, 0, -1.2)), (BDR[0] * 0.85, BDR[1] * 0.9, 1.6), flesh, segs=18, rings=8), "Body")
    for i in range(6):
        rig.bind(K.band(f"BellyRib{i}", BD + V((0, 0, -1.2)), (BDR[0] * 0.86, BDR[1] * 0.91, 1.62), (190 + i * 25, 200 + i * 25), (-70, 70), black, thick=0.12, nv=2, offset=1.02), "Body")

    # the shingle dome: rows of overlapping plates split into left/centre/right
    rng = random.Random(4)
    rows = [(8, 38), (32, 62), (56, 88), (82, 114), (108, 140), (134, 166)]
    hazard_slots = {(1, 0), (2, 2), (3, 1), (4, 0), (5, 2)}
    for r, (ph, sp) in enumerate(rows):
        for c, (ps0, ps1) in enumerate([(-92, -30), (-34, 34), (30, 92)]):
            mat = haz if (r, c) in hazard_slots else (red if (r + c) % 3 == 0 else black)
            off = 1.05 + 0.04 * math.sin(r * 1.3 + c) + r * 0.012
            b = K.band(f"Shell{r}{c}", BD, BDR, (ph + rng.uniform(-2, 2), sp + rng.uniform(-2, 2)), (ps0 + rng.uniform(-3, 3), ps1 + rng.uniform(-3, 3)),
                       mat, thick=0.3, nu=8, nv=3, teeth=3, tooth_len=1.1, offset=off, seed=r * 7 + c, lift=0.06)
            rig.bind(b, "Abdomen" if ph > 70 else "Body")
    # a dorsal ridge of short spikes
    for i, ph in enumerate((30, 55, 80, 105, 130)):
        p, n = K.surface_point(BD, BDR, ph, 0, 1.12)
        rig.bind(K.horn(f"RidgeSpike{i}", p, n + V((0, 0.5, 0)), 1.0, 0.35, red, bend=V((0, 0.3, 0)), flat=0.5), "Abdomen" if ph > 70 else "Body")

    # head: tucked under the front of the shell
    rig.bind(K.ellipsoid("Head", HD, HDR, black, segs=16, rings=10, lumpy=0.06), "Head")
    rig.bind(K.band("HeadPlate", HD, HDR, (20, 110), (-78, 78), red, thick=0.25, teeth=5, tooth_len=1.0, offset=1.1, seed=60, lift=0.1), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bind(K.ellipsoid(f"Eye_{sd}", HD + V((s * 1.45, -1.25, 0.35)), (0.45, 0.6, 0.22), eye, rot=(0, math.radians(s * -30), math.radians(s * -18)), segs=12, rings=8), "Head")
        rig.bind(K.horn(f"Brow_{sd}", HD + V((s * 0.6, -1.7, 0.9)), V((s * 1.0, 0.5, 0.2)), 1.8, 0.3, black, flat=0.5, bend=V((0, 0.2, 0.1))), "Head")
        # curved horns rising from the head sides
        rig.bind(K.horn(f"Horn_{sd}", HD + V((s * 1.6, -0.4, 1.2)), V((s * 0.4, -0.5, 1.0)), 3.0, 0.45, bone, bend=V((s * -0.2, -0.5, 0)), segs=5), "Head")
        # serrated ivory tusk-mandibles curving inward
        tusk_base = HD + V((s * 1.2, -1.4, -0.5))
        rig.bind(K.horn(f"Mandible_{sd}", tusk_base, V((s * 0.25, -1.0, 0.1)), 3.4, 0.55, bone, bend=V((-s * 0.75, -0.1, 0.05)), flat=0.7, segs=6), f"Mandible_{sd}")
        for k in range(3):
            t = 0.3 + k * 0.2
            p = tusk_base + V((s * 0.25, -1.0, 0.1)).normalized() * 3.4 * t + V((-s * 0.75 * t * t * 3.4 - s * 0.25, 0, 0))
            rig.bind(K.horn(f"TuskTooth_{sd}{k}", p, V((-s, -0.2, 0)), 0.55, 0.14, bone), f"Mandible_{sd}")
    rig.bind(K.ellipsoid("Jaw", HD + V((0, -1.3, -0.9)), (1.0, 0.9, 0.4), flesh, segs=10, rings=6), "Jaw")
    for k in range(4):
        x = -0.6 + k * 0.4
        rig.bind(K.horn(f"Tooth{k}", HD + V((x, -1.8, -0.7)), V((0, -0.2, -1)), 0.45, 0.1, bone), "Jaw")

    # legs: short, thick, gauntleted with layered plates and spiked claws
    for (idx, sd), (hip, coxa, knee, ankle, tip) in leg_pts.items():
        s = 1 if sd == "L" else -1
        b = f"Leg{idx + 1}_{sd}_"
        out = V((s, 0, 0))
        rig.bind(K.tube(f"{b}Coxa", [hip, coxa], [0.85, 0.75], black, sides=10, tip=False), b + "1")
        rig.bind(K.tube(f"{b}Femur", [coxa, coxa.lerp(knee, 0.5) + V((0, 0, 0.3)), knee], [0.8, 0.75, 0.6], black, sides=10, flat=0.75, tip=False), b + "2")
        for k in range(3):
            c = coxa.lerp(knee, 0.2 + k * 0.3) + V((0, 0, 0.35))
            rig.bind(K.band(f"{b}FemurPlate{k}", c, (0.95, 0.75, 0.8), (40, 140), (-80, 80), red if k % 2 else black, thick=0.15, nu=8, nv=3, teeth=2, tooth_len=1.2, offset=1.05, seed=k + idx * 3, lift=0.1), b + "2")
        rig.bind(K.horn(f"{b}KneeSpike", knee + V((0, 0, 0.4)), out + V((0, 0, 1.2)), 1.1, 0.25, red, bend=V((0, 0.3, 0))), b + "2")
        rig.bind(K.tube(f"{b}Tibia", [knee, knee.lerp(ankle, 0.5) + out * 0.3, ankle], [0.65, 0.6, 0.5], black, sides=10, flat=0.8, tip=False), b + "3")
        for k in range(3):
            c = knee.lerp(ankle, 0.15 + k * 0.3) + out * 0.3
            rig.bind(K.band(f"{b}TibiaPlate{k}", c, (0.75, 0.75, 0.75), (30, 150), (-10, 120 if s > 0 else -120) if False else ((-20, 110) if s > 0 else (-110, 20)), red if k == 1 else black, thick=0.14, nu=8, nv=3, teeth=2, tooth_len=1.0, offset=1.05, seed=k + 9), b + "3")
        rig.bind(K.tube(f"{b}Claw", [ankle, ankle.lerp(tip, 0.5) + out * 0.4, tip], [0.5, 0.35, 0.02], red, sides=8, tip=True), b + "4")
        rig.bind(K.horn(f"{b}ClawSpur", ankle + V((0, 0, -0.2)), V((-s * 0.6, 0, -1)), 1.0, 0.2, black), b + "4")
    return rig


def specials(rig):
    T = K.TAU
    def charge(p):
        # head lowered, tusks forward, a fast heavy gallop
        pose = K.gait(rig, p, 0.45, 0.4)
        K.add(pose, "Body", (-0.18, 0.05 * math.sin(T * p * 2), 0), rig)
        K.add(pose, "Head", (-0.25, 0, 0), rig)
        for sd, sg in (("L", 1), ("R", -1)):
            K.add(pose, f"Mandible_{sd}", (0, 0, sg * 0.15), rig)
        return pose, (0, 0.25 * abs(math.sin(T * p * 2)), 0)
    def slam(p):
        # mandible slam: rears its front, tusks wide, then crashes down (AoE)
        pose = K.gait(rig, 0, 0, 0)
        up = math.sin(math.pi * min(1, p / 0.5)) if p < 0.5 else 0
        hit = max(0, 1 - abs(p - 0.58) / 0.1)
        K.add(pose, "Body", (0.3 * up - 0.12 * hit, 0, 0), rig)
        K.add(pose, "Head", (0.3 * up - 0.3 * hit, 0, 0), rig)
        for sd, sg in (("L", 1), ("R", -1)):
            K.add(pose, f"Mandible_{sd}", (0, 0, sg * (0.5 * up - 0.4 * hit)), rig)
            K.add(pose, f"Leg1_{sd}_2", (0.5 * up, 0, 0), rig)
        return pose, (0, 0.9 * up - 0.3 * hit, 0)
    def bash(p):
        # armour bash: a short sideways shell slam
        pose = K.gait(rig, 0, 0, 0)
        k = math.sin(math.pi * p)
        K.add(pose, "Body", (0, 0.35 * k, 0.15 * k), rig)
        K.add(pose, "Abdomen", (0, 0.2 * k, 0), rig)
        return pose, (0, 0.2 * k, 0)
    return {"Charge": (20, charge), "MandibleSlam": (34, slam), "ArmorBash": (22, bash)}


if __name__ == "__main__":
    K.run(NAME, build, specials, sys.argv[1], budget=16000, glow_budget=4000, height=3.0,
          center=CENTER, radius=RADIUS, action_shot=("MandibleSlam", 14, (-0.8, -0.9, 0.35)), floor_size=FLOOR)
