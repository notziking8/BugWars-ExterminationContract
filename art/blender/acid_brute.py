# Acid Brute — elite mutant. Built from reference sheet "ACID BRUTE".
# Heavy ant/spider hybrid ~9 studs long: armoured head with big green eyes and dripping fangs,
# hazard-striped armour strapped over the thorax, a huge glowing acid sac with two canisters,
# eight thick plated legs.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
from bw_kit import V

NAME = "AcidBrute"
CENTER = (0, 0, 3.4)
RADIUS = 6.0
FLOOR = 8


def build():
    K.reset()
    K.ACTIVE_COL = K.collection("COL_" + NAME)
    chit = K.mat_chitin("AB_Chitin", base="#241812", edge="#a4501e", rough=0.45, scale=9)
    rust = K.mat_chitin("AB_Rust", base="#4a2612", edge="#d07a34", rough=0.42, scale=9, edge_amt=0.9)
    acid = K.mat_glow("AB_Acid", "#7ee012", 1.8, cells=1.6)
    eye = K.mat_glow("AB_Eye", "#a8ff2a", 7.0, sss=False, cells=4)
    haz = K.mat_hazard("AB_Hazard", scale=0.9)
    metal = K.mat_plain("AB_Metal", "#3a3d38", rough=0.4, metal=0.8)
    flesh = K.mat_plain("AB_Flesh", "#7a3a2a", rough=0.3)
    rig = K.Rig(NAME)

    TH = V((0, -0.6, 3.7)); THR = (1.9, 2.0, 1.45)
    HD = V((0, -3.2, 4.0)); HDR = (1.95, 1.8, 1.55)
    AB = V((0, 2.9, 5.0)); ABR = (3.0, 3.2, 2.8)

    rig.bone("Root", (0, 0, 0), (0, 0, 1))
    rig.bone("Body", (0, 1.0, 3.7), (0, -2.0, 3.7), "Root")
    rig.bone("Abdomen", (0, 0.6, 4.2), (0, 6.0, 5.6), "Body")
    rig.bone("Neck", (0, -1.8, 3.8), (0, -2.2, 4.0), "Body")
    rig.bone("Head", (0, -2.2, 4.0), (0, -5.0, 3.8), "Neck")
    rig.bone("Jaw", HD + V((0, -0.6, -0.7)), HD + V((0, -1.7, -1.0)), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bone(f"Mandible_{sd}", HD + V((s * 0.85, -1.5, -0.7)), HD + V((s * 0.5, -3.0, -2.2)), "Head")
        rig.bone(f"Antenna_{sd}1", HD + V((s * 0.6, -0.9, 0.9)), HD + V((s * 1.3, -1.6, 2.6)), "Head")
        rig.bone(f"Antenna_{sd}2", HD + V((s * 1.3, -1.6, 2.6)), HD + V((s * 2.2, -0.4, 4.8)), f"Antenna_{sd}1", connect=True)
    LEGS = [(-2.0, -3.4), (-1.1, -1.0), (-0.2, 1.3), (0.7, 3.6)]
    leg_pts = {}
    for idx, (hy, splay) in enumerate(LEGS):
        for s, sd in ((1, "L"), (-1, "R")):
            hip = V((s * 1.5, hy, 3.4))
            coxa = V((s * 2.4, hy + splay * 0.12, 4.2))
            knee = V((s * 3.7, hy + splay * 0.5, 5.6 - abs(idx - 1.5) * 0.2))
            ankle = V((s * 4.8, hy + splay * 0.85, 2.0))
            tip = V((s * 5.0, hy + splay * 1.0, 0.0))
            leg_pts[(idx, sd)] = [hip, coxa, knee, ankle, tip]
            rig.chain(f"Leg{idx + 1}_{sd}_", leg_pts[(idx, sd)], "Body")
    rig.finish()

    # thorax: armoured core, rusty layered plates, strapped hazard armour
    rig.bind(K.ellipsoid("Thorax", TH, THR, chit, segs=16, rings=10, lumpy=0.05), "Body")
    for i, (ph, sp) in enumerate([(20, 55), (50, 88), (84, 122), (118, 150)]):
        rig.bind(K.band(f"ThoraxPlate{i}", TH, THR, (ph, sp), (-80, 80), rust if i % 2 else chit, thick=0.16, teeth=4, tooth_len=1.0, offset=1.07 + i * 0.012, seed=i, lift=0.05), "Body")
    rig.bind(K.band("HazardArmour", TH, THR, (60, 112), (-62, 62), haz, thick=0.14, nu=12, offset=1.17, seed=8), "Body")
    for x in (-0.9, 0.9):
        p, n = K.surface_point(TH, THR, 86, x * 40, 1.2)
        rig.bind(K.ellipsoid(f"Rivet{x}", p, (0.14, 0.14, 0.1), metal, segs=8, rings=5), "Body")
    for i, (ph, ln) in enumerate([(50, 1.1), (80, 1.3), (110, 1.1)]):
        for s in (-1, 1):
            p, n = K.surface_point(TH, THR, ph, s * 50, 1.1)
            rig.bind(K.horn(f"ThoraxSpike{i}{s}", p, n + V((s * 0.3, 0.5, 0.4)), ln, 0.22, rust, bend=V((0, 0.4, 0.1))), "Body")

    # acid sac: translucent glowing bulb, armoured cap with hazard band, two canisters
    rig.bind(K.ellipsoid("AcidSac", AB, ABR, acid, segs=22, rings=14, lumpy=0.06, seed=3), "Abdomen")
    for i, (ph, sp, w) in enumerate([(5, 40, 70), (36, 66, 58)]):
        rig.bind(K.band(f"SacCap{i}", AB, ABR, (ph, sp), (-w, w), rust if i else chit, thick=0.2, nu=14, teeth=5, tooth_len=0.7, offset=1.04, seed=20 + i, lift=0.04), "Abdomen")
    rig.bind(K.band("SacHazard", AB, ABR, (20, 34), (-74, 74), haz, thick=0.12, nu=14, offset=1.09, seed=31), "Abdomen")
    for i, ph in enumerate((58, 100, 140)):
        rig.bind(K.band(f"SacRib{i}", AB, ABR, (ph, ph + 7), (-82, 82), chit, thick=0.1, nu=16, nv=2, offset=1.02, seed=40 + i), "Abdomen")
    for i, ph in enumerate((48, 85, 120)):
        p, n = K.surface_point(AB, ABR, ph, 0, 1.03)
        rig.bind(K.horn(f"SacSpike{i}", p, n + V((0, 0.6, 0.2)), 1.3 - i * 0.2, 0.25, rust, bend=V((0, 0.4, 0))), "Abdomen")
    # canister pack on the right flank: two glowing tubes in a steel cradle
    cp, cn = K.surface_point(AB, ABR, 95, -88, 1.0)
    base = cp + V((-0.35, 0, 0))
    rig.bind(K.ellipsoid("CanisterCradle", base, (0.25, 1.1, 1.0), metal, segs=10, rings=6), "Abdomen")
    for k, dy in enumerate((-0.4, 0.4)):
        c = base + V((-0.35, dy, 0))
        rig.bind(K.tube(f"Canister{k}", [c + V((0, 0, -0.95)), c + V((0, 0, 0.95))], [0.32, 0.32], acid, sides=10, tip=False), "Abdomen")
        for z in (-1.0, 1.0):
            rig.bind(K.tube(f"CanisterCap{k}{z}", [c + V((0, 0, z * 0.85)), c + V((0, 0, z * 1.15))], [0.38, 0.34], metal, sides=10, tip=False), "Abdomen")
    for i in range(2):
        rig.bind(K.drip(f"SacDrip{i}", AB + V((0.6 - i * 1.4, 0.8, -ABR[2] * 0.92)), 1.0 + i * 0.4, 0.1, acid), "Abdomen")

    # head: heavy rounded armoured head, big glowing eyes, orange-tipped fangs dripping acid
    rig.bind(K.ellipsoid("Head", HD, HDR, chit, segs=16, rings=10, lumpy=0.06, flatten_bottom=0.2), "Head")
    for i, (ph, sp) in enumerate([(30, 70), (66, 110)]):
        rig.bind(K.band(f"HeadPlate{i}", HD, HDR, (ph, sp), (-70, 70), rust if i else chit, thick=0.14, teeth=4, tooth_len=1.3, offset=1.07 + i * 0.03, seed=50 + i, lift=0.08), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bind(K.ellipsoid(f"Eye_{sd}", HD + V((s * 1.15, -1.25, 0.3)), (0.62, 0.8, 0.42), eye, rot=(math.radians(-10), math.radians(s * -30), math.radians(s * -28)), segs=14, rings=10), "Head")
        rig.bind(K.horn(f"Brow_{sd}", HD + V((s * 0.35, -1.75, 0.95)), V((s * 1.0, 0.6, 0.3)), 1.4, 0.24, rust, flat=0.5, bend=V((0, 0.2, 0.2))), "Head")
        for k in range(2):
            rig.bind(K.horn(f"HeadSpike_{sd}{k}", HD + V((s * (0.4 + k * 0.5), 0.3 + k * 0.2, 1.0)), V((s * 0.4, 0.8, 0.8)), 1.0 - k * 0.2, 0.2, rust, bend=V((0, 0.3, 0))), "Head")
        m = K.horn(f"Mandible_{sd}", HD + V((s * 0.85, -1.5, -0.7)), V((s * 0.25, -0.7, -0.9)), 2.5, 0.36, rust, bend=V((-s * 0.45, -0.1, 0.1)), flat=0.65)
        rig.bind(m, f"Mandible_{sd}")
        rig.bind(K.drip(f"FangDrip_{sd}", HD + V((s * 0.25, -2.25, -1.75)), 1.6 if s > 0 else 2.2, 0.1, acid), f"Mandible_{sd}")
        rig.bind(K.tube(f"Antenna_{sd}1", [HD + V((s * 0.6, -0.9, 0.9)), HD + V((s * 0.9, -1.4, 1.9)), HD + V((s * 1.3, -1.6, 2.6))], [0.09, 0.08, 0.07], rust, sides=6, tip=False), f"Antenna_{sd}1")
        rig.bind(K.tube(f"Antenna_{sd}2", [HD + V((s * 1.3, -1.6, 2.6)), HD + V((s * 1.8, -1.4, 3.9)), HD + V((s * 2.2, -0.4, 4.8))], [0.07, 0.05, 0.03], rust, sides=6, tip=True), f"Antenna_{sd}2")
    rig.bind(K.ellipsoid("Jaw", HD + V((0, -1.1, -0.8)), (0.7, 0.8, 0.3), flesh, rot=(math.radians(20), 0, 0), segs=10, rings=6), "Jaw")

    # legs: thick plated segments, rusty spikes at the joints, sharp claw tips
    for (idx, sd), (hip, coxa, knee, ankle, tip) in leg_pts.items():
        s = 1 if sd == "L" else -1
        b = f"Leg{idx + 1}_{sd}_"
        out = V((s, 0, 0))
        rig.bind(K.tube(f"{b}Coxa", [hip, coxa], [0.5, 0.42], chit, sides=10, tip=False), b + "1")
        rig.bind(K.ellipsoid(f"{b}Joint1", coxa, (0.42,) * 3, rust, segs=10, rings=6), b + "1")
        fm = coxa.lerp(knee, 0.5) + V((0, 0, 0.3))
        rig.bind(K.tube(f"{b}Femur", [coxa, fm, knee], [0.45, 0.42, 0.33], chit, sides=10, flat=0.8, tip=False), b + "2")
        rig.bind(K.tube(f"{b}FemurShell", [coxa + V((0, 0, 0.25)), fm + V((0, 0, 0.35)), knee + V((s * 0.3, 0, 0.6))], [0.3, 0.55, 0.05], rust, sides=8, flat=0.45, up=out, tip=True), b + "2")
        rig.bind(K.horn(f"{b}KneeSpike", knee + V((0, 0, 0.25)), V((s * 0.3, 0.3, 1)), 0.9, 0.17, rust, bend=V((0, 0.4, 0))), b + "2")
        rig.bind(K.ellipsoid(f"{b}Joint2", knee, (0.36,) * 3, rust, segs=10, rings=6), b + "2")
        mid = knee.lerp(ankle, 0.5) + out * 0.35
        rig.bind(K.tube(f"{b}Tibia", [knee, mid, ankle], [0.36, 0.33, 0.26], chit, sides=10, flat=0.8, tip=False), b + "3")
        rig.bind(K.tube(f"{b}TibiaPlate", [knee + out * 0.25, mid + out * 0.4, ankle + out * 0.3 + V((0, 0, -0.4))], [0.25, 0.42, 0.04], rust, sides=8, flat=0.4, up=V((0, 1, 0)), tip=True), b + "3")
        rig.bind(K.tube(f"{b}Claw", [ankle, ankle.lerp(tip, 0.5) + out * 0.25, tip], [0.26, 0.17, 0.01], rust, sides=8, tip=True), b + "4")
    return rig


def specials(rig):
    T = K.TAU
    def splash(p):
        # rears up, the sac heaves, then slams forward splashing acid in an area
        pose = K.gait(rig, 0, 0, 0)
        up = math.sin(math.pi * min(1, p / 0.5)) if p < 0.5 else 0
        slam = max(0, 1 - abs(p - 0.58) / 0.12)
        K.add(pose, "Body", (0.3 * up - 0.15 * slam, 0, 0), rig)
        K.add(pose, "Abdomen", (-0.35 * up + 0.08 * math.sin(T * p * 5) + 0.25 * slam, 0, 0), rig)
        K.add(pose, "Jaw", (0.5 * up, 0, 0), rig)
        for sd, sg in (("L", 1), ("R", -1)):
            K.add(pose, f"Mandible_{sd}", (0, 0, sg * 0.5 * up), rig)
            K.add(pose, f"Leg1_{sd}_2", (0.6 * up - 0.2 * slam, 0, 0), rig)
        return pose, (0, 0.8 * up - 0.3 * slam, 0)
    def spit(p):
        pose = K.gait(rig, 0, 0, 0)
        k = math.sin(math.pi * p)
        K.add(pose, "Head", (0.35 * k, 0, 0), rig)
        K.add(pose, "Jaw", (0.6 * k, 0, 0), rig)
        K.add(pose, "Abdomen", (0.15 * math.sin(T * p * 2), 0, 0), rig)
        return pose, (0, 0, 0)
    return {"AcidSplash": (36, splash), "AcidSpit": (24, spit)}


if __name__ == "__main__":
    K.run(NAME, build, specials, sys.argv[1], budget=14000, glow_budget=4000, height=3.4,
          center=CENTER, radius=RADIUS, action_shot=("AcidSplash", 16, (-0.8, -0.9, 0.35)), floor_size=FLOOR)
