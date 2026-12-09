# Hunter Stalker — fast melee predator. Built from reference sheet "HUNTER STALKER".
# Lean, low crouched insectoid: long raptorial front arms with hooked talons, spiky red-brown
# armour, glowing toxic sacs along the segmented abdomen, large compound eyes, hooked jaws,
# very long antennae, long thin spiky legs.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
from bw_kit import V

NAME = "HunterStalker"
CENTER = (0, -0.5, 2.8)
RADIUS = 6.0
FLOOR = 9


def build():
    K.reset()
    K.ACTIVE_COL = K.collection("COL_" + NAME)
    dark = K.mat_chitin("HS_Chitin", base="#24130e", edge="#8c3a1e", rough=0.45, scale=10)
    red = K.mat_chitin("HS_RedChitin", base="#5a1f14", edge="#c06a2a", rough=0.42, scale=10, edge_amt=0.9)
    sac = K.mat_glow("HS_ToxicSac", "#b4f01a", 2.6, cells=3.0)
    eye = K.mat_glow("HS_Eye", "#b8ff2a", 6.0, sss=False, cells=9)
    claw = K.mat_chitin("HS_Claw", base="#7a4a22", edge="#d8a060", rough=0.4, scale=12, edge_amt=0.6)
    flesh = K.mat_plain("HS_Flesh", "#5a2a1c", rough=0.35)
    rig = K.Rig(NAME)

    TH = V((0, -1.0, 3.2)); THR = (1.3, 2.0, 1.15)
    HD = V((0, -3.6, 3.4)); HDR = (0.9, 1.25, 0.8)
    ABC = [V((0, 1.2, 3.3)), V((0, 3.0, 3.1)), V((0, 4.6, 2.7)), V((0, 5.9, 2.2))]
    ABR = [(1.45, 1.2, 1.15), (1.35, 1.15, 1.1), (1.1, 1.0, 0.9), (0.7, 0.85, 0.6)]

    rig.bone("Root", (0, 0, 0), (0, 0, 1))
    rig.bone("Body", (0, 0.4, 3.2), (0, -2.6, 3.3), "Root")
    rig.bone("Abdomen", (0, 0.4, 3.3), (0, 6.6, 2.0), "Body")
    rig.bone("Neck", (0, -2.6, 3.3), (0, -2.9, 3.4), "Body")
    rig.bone("Head", (0, -2.9, 3.4), (0, -4.9, 3.3), "Neck")
    rig.bone("Jaw", HD + V((0, -0.8, -0.5)), HD + V((0, -1.5, -0.7)), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bone(f"Mandible_{sd}", HD + V((s * 0.4, -1.0, -0.4)), HD + V((s * 0.2, -2.0, -1.1)), "Head")
        rig.bone(f"Antenna_{sd}1", HD + V((s * 0.35, -0.7, 0.6)), HD + V((s * 0.8, -0.2, 3.2)), "Head")
        rig.bone(f"Antenna_{sd}2", HD + V((s * 0.8, -0.2, 3.2)), HD + V((s * 1.6, 3.2, 4.5)), f"Antenna_{sd}1", connect=True)
    # leg 1 = raptorial arms reaching forward; legs 2-4 long walking legs
    leg_pts = {}
    for s, sd in ((1, "L"), (-1, "R")):
        hip = V((s * 0.8, -2.0, 3.0))
        shoulder = V((s * 1.6, -2.4, 3.6))
        elbow = V((s * 2.9, -3.2, 4.4))
        wrist = V((s * 3.4, -5.0, 2.0))
        tip = V((s * 3.2, -6.1, 0.2))
        leg_pts[(0, sd)] = [hip, shoulder, elbow, wrist, tip]
        rig.chain(f"Leg1_{sd}_", leg_pts[(0, sd)], "Body")
        for idx, (hy, splay, reach) in enumerate([(-1.0, -0.8, 4.4), (-0.2, 1.4, 4.6), (0.6, 3.6, 4.4)], start=1):
            hip = V((s * 0.85, hy, 2.9))
            coxa = V((s * 1.5, hy + splay * 0.1, 3.3))
            knee = V((s * 3.0, hy + splay * 0.45, 4.9))
            ankle = V((s * reach, hy + splay * 0.85, 1.4))
            tip = V((s * (reach + 0.5), hy + splay * 1.05, 0.0))
            leg_pts[(idx, sd)] = [hip, coxa, knee, ankle, tip]
            rig.chain(f"Leg{idx + 1}_{sd}_", leg_pts[(idx, sd)], "Body")
    rig.finish()

    # thorax: narrow, armoured, a crest of back-swept spines
    rig.bind(K.ellipsoid("Thorax", TH, THR, dark, segs=14, rings=10), "Body")
    for i, (ph, sp) in enumerate([(25, 60), (55, 95), (90, 130)]):
        rig.bind(K.band(f"ThoraxPlate{i}", TH, THR, (ph, sp), (-82, 82), red if i % 2 == 0 else dark, thick=0.1, teeth=4, tooth_len=1.3, offset=1.08 + i * 0.02, seed=i, lift=0.12), "Body")
    for i, ph in enumerate((45, 75, 110)):
        for s in (-1, 1):
            p, n = K.surface_point(TH, THR, ph, s * 40, 1.12)
            rig.bind(K.horn(f"ThoraxSpine{i}{s}", p, n + V((s * 0.3, 1.0, 0.4)), 1.1 - i * 0.15, 0.13, red, bend=V((0, 0.4, 0.1))), "Body")

    # abdomen: four segments, each with dark plates over glowing toxic side sacs
    for k, (c, r) in enumerate(zip(ABC, ABR)):
        rig.bind(K.ellipsoid(f"AbdSeg{k}", c, r, dark, segs=14, rings=10), "Abdomen")
        rig.bind(K.band(f"AbdPlate{k}", c, r, (20, 160), (-58, 58), red if k % 2 else dark, thick=0.1, nu=10, teeth=3, tooth_len=1.0, offset=1.1, seed=10 + k, lift=0.06), "Abdomen")
        if k < 3:
            for s in (-1, 1):
                p, n = K.surface_point(c, r, 95, s * 70, 0.9)
                rig.bind(K.ellipsoid(f"Sac{k}{s}", p, (r[0] * 0.55, r[1] * 0.7, r[2] * 0.6), sac, segs=12, rings=8, lumpy=0.06, seed=k), "Abdomen")
        if k < 3:
            p, n = K.surface_point(c, r, 85, 0, 1.12)
            rig.bind(K.horn(f"AbdSpine{k}", p, n + V((0, 0.9, 0)), 0.9, 0.16, red, bend=V((0, 0.3, 0))), "Abdomen")
    rig.bind(K.horn("Stinger", ABC[-1] + V((0, 0.6, -0.1)), V((0, 1, -0.35)), 1.4, 0.3, sac, bend=V((0, 0, -0.3))), "Abdomen")

    # head: long armoured head, big compound eyes, hooked jaws, very long antennae
    rig.bind(K.ellipsoid("Head", HD, HDR, dark, rot=(math.radians(-6), 0, 0), segs=14, rings=10), "Head")
    rig.bind(K.band("HeadCrest", HD, HDR, (35, 140), (-60, 60), red, thick=0.08, teeth=4, tooth_len=1.6, offset=1.1, seed=70, lift=0.15), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bind(K.ellipsoid(f"Eye_{sd}", HD + V((s * 0.7, -0.6, 0.25)), (0.42, 0.62, 0.42), eye, rot=(0, 0, math.radians(s * -15)), segs=14, rings=10), "Head")
        rig.bind(K.horn(f"Brow_{sd}", HD + V((s * 0.25, -1.0, 0.6)), V((s * 1.0, 0.8, 0.5)), 1.1, 0.14, red, bend=V((0, 0.3, 0.2)), flat=0.5), "Head")
        rig.bind(K.horn(f"Mandible_{sd}", HD + V((s * 0.4, -1.0, -0.4)), V((s * 0.2, -0.7, -0.8)), 1.3, 0.17, claw, bend=V((-s * 0.5, -0.2, 0.2)), flat=0.6), f"Mandible_{sd}")
        for k in range(2):
            rig.bind(K.horn(f"Fang_{sd}{k}", HD + V((s * (0.15 + k * 0.2), -1.25 + k * 0.15, -0.5)), V((0, -0.2, -1)), 0.45, 0.06, claw), "Jaw")
        rig.bind(K.tube(f"Antenna_{sd}1", [HD + V((s * 0.35, -0.7, 0.6)), HD + V((s * 0.6, -0.8, 1.9)), HD + V((s * 0.8, -0.2, 3.2))], [0.06, 0.05, 0.045], dark, sides=5, tip=False), f"Antenna_{sd}1")
        rig.bind(K.tube(f"Antenna_{sd}2", [HD + V((s * 0.8, -0.2, 3.2)), HD + V((s * 1.2, 1.5, 4.4)), HD + V((s * 1.6, 3.2, 4.5))], [0.045, 0.035, 0.02], dark, sides=5, tip=True), f"Antenna_{sd}2")
    rig.bind(K.ellipsoid("Jaw", HD + V((0, -0.95, -0.55)), (0.45, 0.5, 0.2), flesh, segs=10, rings=6), "Jaw")

    # limbs
    for (idx, sd), (hip, a, knee, ankle, tip) in leg_pts.items():
        s = 1 if sd == "L" else -1
        b = f"Leg{idx + 1}_{sd}_"
        out = V((s, 0, 0))
        if idx == 0:
            # raptorial arm: thick upper arm with spines, long forearm, three hooked talons
            rig.bind(K.tube(f"{b}Shoulder", [hip, a], [0.35, 0.32], dark, sides=8, tip=False), b + "1")
            rig.bind(K.tube(f"{b}UpperArm", [a, a.lerp(knee, 0.5) + V((0, 0, 0.3)), knee], [0.46, 0.42, 0.32], red, sides=9, flat=0.7, tip=False), b + "2")
            for k in range(3):
                c = a.lerp(knee, 0.25 + k * 0.25)
                rig.bind(K.horn(f"{b}ArmSpine{k}", c + V((0, 0, 0.25)), V((s * 0.3, 0.4, 1)), 0.6, 0.09, red, bend=V((0, 0.3, 0))), b + "2")
            rig.bind(K.ellipsoid(f"{b}Elbow", knee, (0.3,) * 3, dark, segs=8, rings=6), b + "2")
            rig.bind(K.tube(f"{b}Forearm", [knee, knee.lerp(ankle, 0.5) + out * 0.2 + V((0, -0.3, 0)), ankle], [0.36, 0.32, 0.26], dark, sides=9, flat=0.7, tip=False), b + "3")
            rig.bind(K.tube(f"{b}ForearmBlade", [knee + V((0, -0.1, 0.2)), knee.lerp(ankle, 0.5) + V((0, -0.5, 0.2)) + out * 0.15, ankle + V((0, -0.4, 0.2))], [0.22, 0.42, 0.02], red, sides=6, flat=0.3, up=out, tip=True), b + "3")
            for k, ang in enumerate((-0.45, 0.0, 0.45)):
                d = (tip - ankle).normalized()
                d = V((d.x * math.cos(ang) - d.y * math.sin(ang), d.x * math.sin(ang) + d.y * math.cos(ang), d.z))
                rig.bind(K.horn(f"{b}Talon{k}", ankle, d, 1.9 - abs(ang), 0.19, claw, bend=V((0, -0.35, -0.1)), segs=5), b + "4")
            continue
        rig.bind(K.tube(f"{b}Coxa", [hip, a], [0.32, 0.28], dark, sides=8, tip=False), b + "1")
        rig.bind(K.tube(f"{b}Femur", [a, a.lerp(knee, 0.5) + V((0, 0, 0.25)), knee], [0.29, 0.27, 0.2], red, sides=8, flat=0.75, tip=False), b + "2")
        rig.bind(K.horn(f"{b}KneeSpine", knee + V((0, 0, 0.12)), V((s * 0.2, 0.3, 1)), 0.6, 0.08, red, bend=V((0, 0.3, 0))), b + "2")
        rig.bind(K.ellipsoid(f"{b}Knee", knee, (0.19,) * 3, dark, segs=8, rings=6), b + "2")
        rig.bind(K.tube(f"{b}Tibia", [knee, knee.lerp(ankle, 0.5) + out * 0.25, ankle], [0.22, 0.19, 0.14], dark, sides=8, flat=0.8, tip=False), b + "3")
        for k in range(2):
            c = knee.lerp(ankle, 0.35 + k * 0.3) + out * 0.15
            rig.bind(K.horn(f"{b}TibiaSpine{k}", c, out + V((0, 0.3, 0.2)), 0.4, 0.05, red), b + "3")
        rig.bind(K.tube(f"{b}Claw", [ankle, ankle.lerp(tip, 0.5) + out * 0.2, tip], [0.11, 0.08, 0.01], claw, sides=6, tip=True), b + "4")
    return rig


def specials(rig):
    T = K.TAU
    def pounce(p):
        # crouch low, then spring forward with the talons raised
        pose = K.gait(rig, 0, 0, 0)
        crouch = math.sin(math.pi * min(1, p / 0.4)) if p < 0.4 else 0
        leap = math.sin(math.pi * (p - 0.4) / 0.4) if 0.4 <= p < 0.8 else 0
        K.add(pose, "Body", (-0.2 * crouch + 0.2 * leap, 0, 0), rig)
        for sd in ("L", "R"):
            K.add(pose, f"Leg1_{sd}_2", (0.8 * leap + 0.2 * crouch, 0, 0), rig)
            K.add(pose, f"Leg1_{sd}_3", (-0.6 * leap, 0, 0), rig)
            for n in (2, 3, 4):
                K.add(pose, f"Leg{n}_{sd}_2", (-0.3 * crouch + 0.3 * leap, 0, 0), rig)
        K.add(pose, "Jaw", (0.5 * leap, 0, 0), rig)
        return pose, (0, -0.6 * crouch + 1.6 * leap, 0)
    def slash(p):
        # alternating scythe strikes with both raptorial arms
        pose = K.gait(rig, 0, 0, 0)
        for sd, off in (("L", 0.0), ("R", 0.5)):
            k = max(0, math.sin(T * (p + off)))
            K.add(pose, f"Leg1_{sd}_2", (0.9 * k, 0, 0), rig)
            K.add(pose, f"Leg1_{sd}_3", (-0.9 * k, 0, 0), rig)
        K.add(pose, "Body", (0.1 * math.sin(T * p * 2), 0, 0.08 * math.sin(T * p)), rig)
        return pose, (0, 0, 0)
    return {"Pounce": (30, pounce), "ClawCombo": (30, slash)}


if __name__ == "__main__":
    K.run(NAME, build, specials, sys.argv[1], budget=12000, glow_budget=3000, height=2.4,
          center=CENTER, radius=RADIUS, action_shot=("Pounce", 22, (-0.8, -0.9, 0.3)), floor_size=FLOOR)
