# Toxic Hive Stalker — mutated mid-tier assault insect. Built from reference sheet "TOXIC HIVE STALKER".
# Ant/wasp hybrid bloated with toxic fluid: a cluster of huge glowing sacs under cracked
# carapace plates, asymmetrical pustule growths, acid dripping everywhere, glowing eyes,
# hooked mandibles, eight spiky legs.
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
from bw_kit import V

NAME = "ToxicHiveStalker"
CENTER = (0, 0.3, 2.4)
RADIUS = 4.4
FLOOR = 7


def build():
    K.reset()
    K.ACTIVE_COL = K.collection("COL_" + NAME)
    base = K.mat_chitin("TH_Chitin", base="#2a1a16", edge="#7a4a32", rough=0.4, scale=12)
    plate = K.mat_chitin("TH_Plate", base="#5a3a2a", edge="#a06a42", rough=0.38, scale=12, edge_amt=0.8)
    infected = K.mat_chitin("TH_Infected", base="#6a6a34", edge="#a8a050", rough=0.3, scale=14, edge_amt=0.5)
    tissue = K.mat_plain("TH_Tissue", "#9a4a3a", rough=0.25)
    toxic = K.mat_glow("TH_Toxic", "#c8ff1a", 2.4, cells=1.8)
    slime = K.mat_glow("TH_Slime", "#c8d820", 1.6, cells=6)
    eye = K.mat_glow("TH_Eye", "#b0ff2a", 7.0, sss=False, cells=10)
    rig = K.Rig(NAME)

    TH = V((0, -0.6, 2.4)); THR = (0.95, 1.1, 0.8)
    HD = V((0, -2.1, 2.3)); HDR = (0.85, 0.8, 0.7)
    AB = V((0, 1.6, 3.0)); ABR = (1.9, 2.1, 1.7)

    rig.bone("Root", (0, 0, 0), (0, 0, 1))
    rig.bone("Body", (0, 0.4, 2.4), (0, -1.5, 2.4), "Root")
    rig.bone("Abdomen", (0, 0.0, 2.6), (0, 3.8, 3.2), "Body")
    rig.bone("Neck", (0, -1.5, 2.4), (0, -1.7, 2.35), "Body")
    rig.bone("Head", (0, -1.7, 2.35), (0, -3.1, 2.2), "Neck")
    rig.bone("Jaw", HD + V((0, -0.5, -0.45)), HD + V((0, -1.1, -0.6)), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bone(f"Mandible_{sd}", HD + V((s * 0.45, -0.65, -0.3)), HD + V((s * 0.2, -1.6, -0.9)), "Head")
        rig.bone(f"Antenna_{sd}1", HD + V((s * 0.3, -0.5, 0.5)), HD + V((s * 0.9, -1.2, 1.1)), "Head")
        rig.bone(f"Antenna_{sd}2", HD + V((s * 0.9, -1.2, 1.1)), HD + V((s * 1.7, -1.5, 0.9)), f"Antenna_{sd}1", connect=True)
    leg_pts = {}
    for idx, (hy, splay) in enumerate([(-1.2, -1.6), (-0.75, -0.4), (-0.3, 0.8), (0.15, 2.0)]):
        for s, sd in ((1, "L"), (-1, "R")):
            hip = V((s * 0.7, hy, 2.2))
            coxa = V((s * 1.3, hy + splay * 0.12, 2.6))
            knee = V((s * 2.5, hy + splay * 0.5, 3.6))
            ankle = V((s * 3.2, hy + splay * 0.85, 1.0))
            tip = V((s * 3.25, hy + splay * 1.0, 0.0))
            leg_pts[(idx, sd)] = [hip, coxa, knee, ankle, tip]
            rig.chain(f"Leg{idx + 1}_{sd}_", leg_pts[(idx, sd)], "Body")
    rig.finish()

    rng = random.Random(21)
    # thorax: cracked plates over infected flesh
    rig.bind(K.ellipsoid("Thorax", TH, THR, infected, segs=14, rings=10, lumpy=0.08), "Body")
    for i, (ph, sp) in enumerate([(25, 65), (60, 105), (100, 140)]):
        rig.bind(K.band(f"ThoraxPlate{i}", TH, THR, (ph, sp), (-75, 75), plate if i != 1 else base, thick=0.08, teeth=4, tooth_len=1.4, offset=1.1, seed=i, lift=0.1), "Body")
    for i, ph in enumerate((50, 95)):
        for s in (-1, 1):
            p, n = K.surface_point(TH, THR, ph, s * 45, 1.12)
            rig.bind(K.horn(f"ThoraxSpike{i}{s}", p, n + V((s * 0.4, 0.6, 0.3)), 0.8, 0.12, plate, bend=V((0, 0.3, 0.1))), "Body")

    # abdomen: bloated cluster of glowing toxic sacs with cracked carapace on top
    rig.bind(K.ellipsoid("AbdomenCore", AB, (ABR[0] * 0.85, ABR[1] * 0.85, ABR[2] * 0.85), infected, segs=16, rings=10, lumpy=0.1, seed=3), "Abdomen")
    sacs = [(V((0.95, 1.2, 3.6)), 1.35), (V((-1.0, 1.0, 3.5)), 1.25), (V((0.2, 2.6, 3.4)), 1.4), (V((-0.6, 2.9, 2.4)), 1.1), (V((1.1, 2.4, 2.5)), 1.05), (V((0.0, 0.4, 3.7)), 0.9)]
    for k, (c, r) in enumerate(sacs):
        rig.bind(K.ellipsoid(f"ToxicSac{k}", c, (r, r * 1.1, r * 0.95), toxic, segs=14, rings=10, lumpy=0.07, seed=k), "Abdomen")
    # cracked plates riding over the sacs
    for i, (ph, sp, w) in enumerate([(30, 70, 40), (80, 115, 28), (120, 150, 50)]):
        rig.bind(K.band(f"AbdPlate{i}", AB, ABR, (ph, sp), (-w + i * 10, w), plate if i % 2 == 0 else base, thick=0.1, nu=10, teeth=4, tooth_len=1.2, offset=1.22, seed=30 + i, lift=0.08), "Abdomen")
    for k in range(3):
        p, n = K.surface_point(AB, ABR, 50 + k * 35, rng.uniform(-20, 20), 1.25)
        rig.bind(K.horn(f"AbdSpike{k}", p, n + V((0, 0.5, 0)), 1.0, 0.15, plate, bend=V((0, 0.3, 0))), "Abdomen")
    # asymmetrical pustules and growths (right side heavier, like the sheet)
    for k in range(14):
        side = 1 if k < 9 else -1
        p, n = K.surface_point(AB, ABR, rng.uniform(70, 165), side * rng.uniform(40, 88), 1.05)
        r = rng.uniform(0.22, 0.5)
        rig.bind(K.ellipsoid(f"Pustule{k}", p, (r, r, r * 0.9), tissue if k % 3 else infected, segs=10, rings=6, lumpy=0.1, seed=k), "Abdomen")
    # ruptured holes leaking slime, and drips everywhere
    for k in range(6):
        c = sacs[k % len(sacs)][0]
        rig.bind(K.drip(f"SacDrip{k}", c + V((rng.uniform(-0.5, 0.5), rng.uniform(-0.4, 0.4), -sacs[k % len(sacs)][1] * 0.85)), rng.uniform(0.8, 1.8), 0.08, slime), "Abdomen")

    # head: armoured, glowing eyes, hooked mandibles dripping slime
    rig.bind(K.ellipsoid("Head", HD, HDR, base, segs=14, rings=10, lumpy=0.06), "Head")
    rig.bind(K.band("HeadPlate", HD, HDR, (30, 120), (-70, 70), plate, thick=0.07, teeth=4, tooth_len=1.4, offset=1.12, seed=50, lift=0.12), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bind(K.ellipsoid(f"Eye_{sd}", HD + V((s * 0.5, -0.55, 0.2)), (0.3, 0.38, 0.24), eye, rot=(0, math.radians(s * -25), math.radians(s * -25)), segs=12, rings=8), "Head")
        rig.bind(K.horn(f"Brow_{sd}", HD + V((s * 0.2, -0.8, 0.45)), V((s * 1.0, 0.7, 0.4)), 0.9, 0.13, plate, flat=0.5, bend=V((0, 0.3, 0.1))), "Head")
        rig.bind(K.horn(f"Mandible_{sd}", HD + V((s * 0.45, -0.65, -0.3)), V((s * 0.2, -0.8, -0.7)), 1.2, 0.16, plate, bend=V((-s * 0.55, 0, 0.1)), flat=0.65), f"Mandible_{sd}")
        rig.bind(K.drip(f"MandibleDrip_{sd}", HD + V((s * 0.2, -1.55, -0.95)), 0.9, 0.06, slime), f"Mandible_{sd}")
        for k in range(3):
            rig.bind(K.horn(f"Fang_{sd}{k}", HD + V((s * (0.12 + k * 0.15), -0.85 + k * 0.08, -0.45)), V((0, -0.2, -1)), 0.35, 0.05, plate), "Jaw")
        rig.bind(K.tube(f"Antenna_{sd}1", [HD + V((s * 0.3, -0.5, 0.5)), HD + V((s * 0.6, -0.95, 0.95)), HD + V((s * 0.9, -1.2, 1.1))], [0.06, 0.05, 0.045], plate, sides=5, tip=False), f"Antenna_{sd}1")
        rig.bind(K.tube(f"Antenna_{sd}2", [HD + V((s * 0.9, -1.2, 1.1)), HD + V((s * 1.35, -1.45, 1.1)), HD + V((s * 1.7, -1.5, 0.9))], [0.045, 0.035, 0.02], plate, sides=5, tip=True), f"Antenna_{sd}2")
    rig.bind(K.ellipsoid("Jaw", HD + V((0, -0.55, -0.45)), (0.4, 0.4, 0.18), tissue, segs=10, rings=6), "Jaw")

    # legs: spiky, with infected growths at the knees
    for (idx, sd), (hip, coxa, knee, ankle, tip) in leg_pts.items():
        s = 1 if sd == "L" else -1
        b = f"Leg{idx + 1}_{sd}_"
        out = V((s, 0, 0))
        rig.bind(K.tube(f"{b}Coxa", [hip, coxa], [0.32, 0.27], plate, sides=8, tip=False), b + "1")
        rig.bind(K.tube(f"{b}Femur", [coxa, coxa.lerp(knee, 0.5) + V((0, 0, 0.2)), knee], [0.29, 0.26, 0.2], plate, sides=8, flat=0.75, tip=False), b + "2")
        for k in range(2):
            c = coxa.lerp(knee, 0.35 + k * 0.3) + V((0, 0, 0.18))
            rig.bind(K.horn(f"{b}FemurSpike{k}", c, V((s * 0.4, 0.2, 1)), 0.5, 0.07, plate, bend=V((0, 0.3, 0))), b + "2")
        rig.bind(K.ellipsoid(f"{b}KneeGrowth", knee + V((s * 0.08, 0.05, -0.05)), (0.22, 0.2, 0.17), infected, segs=8, rings=6, lumpy=0.15, seed=idx), b + "2")
        rig.bind(K.tube(f"{b}Tibia", [knee, knee.lerp(ankle, 0.5) + out * 0.25, ankle], [0.23, 0.2, 0.14], plate, sides=8, flat=0.8, tip=False), b + "3")
        rig.bind(K.horn(f"{b}TibiaSpike", knee.lerp(ankle, 0.4) + out * 0.2, out + V((0, 0.2, 0.5)), 0.45, 0.06, plate), b + "3")
        rig.bind(K.tube(f"{b}Claw", [ankle, ankle.lerp(tip, 0.5) + out * 0.15, tip], [0.14, 0.1, 0.01], base, sides=6, tip=True), b + "4")
    return rig


def specials(rig):
    T = K.TAU
    def burst(p):
        # toxic burst: the sacs swell and pulse, then it convulses and sprays the area
        pose = K.gait(rig, 0, 0, 0)
        swell = math.sin(math.pi * min(1, p / 0.6)) if p < 0.6 else 0
        spasm = math.sin(T * p * 8) * max(0, p - 0.5) * 0.25
        K.add(pose, "Abdomen", (-0.3 * swell + spasm, 0, 0.1 * math.sin(T * p * 3)), rig)
        K.add(pose, "Body", (0.15 * swell, 0, spasm), rig)
        K.add(pose, "Jaw", (0.4 * swell, 0, 0), rig)
        return pose, (0, 0.3 * swell, 0)
    def lunge(p):
        pose = K.gait(rig, 0, 0, 0)
        k = math.sin(math.pi * p)
        K.add(pose, "Body", (-0.2 * k, 0, 0), rig)
        K.add(pose, "Head", (-0.3 * k, 0, 0), rig)
        for sd, sg in (("L", 1), ("R", -1)):
            K.add(pose, f"Mandible_{sd}", (0, 0, sg * 0.5 * k), rig)
            K.add(pose, f"Leg1_{sd}_2", (0.5 * k, 0, 0), rig)
        return pose, (0, 0.3 * k, 0)
    return {"ToxicBurst": (40, burst), "Lunge": (20, lunge)}


if __name__ == "__main__":
    K.run(NAME, build, specials, sys.argv[1], budget=11000, glow_budget=4000, height=2.0,
          center=CENTER, radius=RADIUS, action_shot=("ToxicBurst", 20, (-0.8, -0.9, 0.3)), floor_size=FLOOR)
