# Swarm Stinger — flying swarm insect. Built from reference sheet "SWARM STINGER".
# Hovering wasp ~3.5 studs tall: black/yellow banded segmented abdomen ending in a glowing
# venom stinger, huge glowing compound eyes, four translucent veined wings, dangling legs.
# Kept light (it appears in swarms).
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
from bw_kit import V

NAME = "SwarmStinger"
CENTER = (0, 0.4, 2.8)
RADIUS = 3.8
FLOOR = 6


def build():
    K.reset()
    K.ACTIVE_COL = K.collection("COL_" + NAME)
    black = K.mat_chitin("SS_Black", base="#161412", edge="#5a4a2a", rough=0.4, scale=14)
    yellow = K.mat_chitin("SS_Yellow", base="#d4a414", edge="#5a3e10", rough=0.45, scale=14, edge_amt=0.5)
    olive = K.mat_chitin("SS_Olive", base="#4a4220", edge="#8a6a2a", rough=0.5, scale=14)
    eye = K.mat_glow("SS_Eye", "#a8ff2a", 6.0, sss=False, cells=18)
    venom = K.mat_glow("SS_Venom", "#9cff1a", 4.0, cells=6)
    wingm = K.mat_wing("SS_Wing")
    claw = K.mat_plain("SS_Claw", "#6a4a20", rough=0.4)
    rig = K.Rig(NAME)

    TH = V((0, 0.0, 3.6)); THR = (0.62, 0.78, 0.66)
    HD = V((0, -1.05, 3.75)); HDR = (0.62, 0.5, 0.58)
    PET = V((0, 0.85, 3.35))
    ABC = [V((0, 1.35, 3.0)), V((0, 1.85, 2.45)), V((0, 2.2, 1.85)), V((0, 2.4, 1.28)), V((0, 2.5, 0.78))]
    ABR = [(0.62, 0.48, 0.6), (0.6, 0.45, 0.58), (0.52, 0.42, 0.5), (0.4, 0.38, 0.4), (0.28, 0.32, 0.28)]

    rig.bone("Root", (0, 0, 0), (0, 0, 1))
    rig.bone("Body", (0, 0.6, 3.6), (0, -0.6, 3.65), "Root")
    rig.bone("Abdomen", (0, 0.8, 3.35), (0, 2.5, 0.9), "Body")
    rig.bone("Stinger", (0, 2.5, 0.9), (0, 2.6, -0.2), "Abdomen", connect=True)
    rig.bone("Neck", (0, -0.6, 3.65), (0, -0.75, 3.7), "Body")
    rig.bone("Head", (0, -0.75, 3.7), (0, -1.6, 3.6), "Neck")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bone(f"Mandible_{sd}", HD + V((s * 0.22, -0.4, -0.3)), HD + V((s * 0.1, -0.7, -0.6)), "Head")
        rig.bone(f"Antenna_{sd}1", HD + V((s * 0.18, -0.4, 0.35)), HD + V((s * 0.35, -0.5, 1.1)), "Head")
        rig.bone(f"Antenna_{sd}2", HD + V((s * 0.35, -0.5, 1.1)), HD + V((s * 0.9, -0.9, 1.7)), f"Antenna_{sd}1", connect=True)
        rig.bone(f"Wing_{sd}1", TH + V((s * 0.35, -0.15, 0.55)), TH + V((s * 3.9, 0.3, 2.4)), "Body")
        rig.bone(f"Wing_{sd}2", TH + V((s * 0.35, 0.35, 0.45)), TH + V((s * 2.7, 1.6, 1.0)), "Body")
    leg_pts = {}
    for idx, (hy, splay) in enumerate([(-0.35, -0.6), (0.05, 0.1), (0.45, 0.9)]):
        for s, sd in ((1, "L"), (-1, "R")):
            hip = TH + V((s * 0.35, hy, -0.45))
            coxa = TH + V((s * 0.75, hy + splay * 0.2, -0.35))
            knee = TH + V((s * 1.35, hy + splay * 0.5, -0.3))
            ankle = TH + V((s * 1.55, hy + splay * 0.8, -1.4))
            tip = TH + V((s * 1.5, hy + splay * 1.0, -2.0))
            leg_pts[(idx, sd)] = [hip, coxa, knee, ankle, tip]
            rig.chain(f"Leg{idx + 1}_{sd}_", leg_pts[(idx, sd)], "Body")
    rig.finish()

    # thorax: black with yellow patches
    rig.bind(K.ellipsoid("Thorax", TH, THR, black, segs=14, rings=10), "Body")
    rig.bind(K.band("ThoraxPatch", TH, THR, (40, 80), (-55, 55), yellow, thick=0.05, nu=10, offset=1.04, seed=1), "Body")
    rig.bind(K.band("ThoraxBack", TH, THR, (90, 140), (-60, 60), olive, thick=0.05, nu=10, teeth=4, tooth_len=0.8, offset=1.05, seed=2), "Body")
    for s in (-1, 1):
        p, n = K.surface_point(TH, THR, 70, s * 60, 1.05)
        rig.bind(K.ellipsoid(f"ThoraxSpot{s}", p, (0.18, 0.22, 0.12), yellow, segs=8, rings=6), "Body")
    rig.bind(K.tube("Petiole", [TH + V((0, 0.6, -0.15)), PET, ABC[0] + V((0, -0.4, 0.1))], [0.22, 0.14, 0.2], black, sides=8, tip=False), "Abdomen")

    # abdomen: banded segments tapering to the venom stinger
    for k, (c, r) in enumerate(zip(ABC, ABR)):
        rig.bind(K.ellipsoid(f"AbdSeg{k}", c, r, yellow if k % 2 == 0 else black, rot=(math.radians(-58), 0, 0), segs=14, rings=10), "Abdomen")
        rig.bind(K.band(f"AbdBand{k}", c, r, (100, 150), (-88, 88), black if k % 2 == 0 else yellow, thick=0.04, nu=12, nv=2, teeth=5 if k % 2 == 0 else 0, tooth_len=0.6, offset=1.03, seed=k), "Abdomen")
    rig.bind(K.horn("StingerShaft", ABC[-1] + V((0, 0.05, -0.2)), V((0, 0.15, -1)), 0.8, 0.15, black), "Stinger")
    rig.bind(K.horn("StingerTip", ABC[-1] + V((0, 0.15, -0.85)), V((0, 0.1, -1)), 0.6, 0.06, venom), "Stinger")
    rig.bind(K.drip("VenomDrip", ABC[-1] + V((0, 0.2, -1.4)), 0.6, 0.04, venom), "Stinger")

    # head: huge glowing compound eyes, yellow face, mandibles, elbowed antennae
    rig.bind(K.ellipsoid("Head", HD, HDR, black, segs=14, rings=10), "Head")
    rig.bind(K.ellipsoid("Face", HD + V((0, -0.32, -0.12)), (0.36, 0.22, 0.4), yellow, segs=10, rings=8), "Head")
    for s, sd in ((1, "L"), (-1, "R")):
        rig.bind(K.ellipsoid(f"Eye_{sd}", HD + V((s * 0.4, -0.25, 0.05)), (0.3, 0.32, 0.46), eye, rot=(0, 0, math.radians(s * -12)), segs=14, rings=10), "Head")
        rig.bind(K.horn(f"Mandible_{sd}", HD + V((s * 0.22, -0.4, -0.3)), V((s * 0.2, -0.6, -0.8)), 0.45, 0.08, claw, bend=V((-s * 0.5, 0, 0)), flat=0.6), f"Mandible_{sd}")
        rig.bind(K.tube(f"Antenna_{sd}1", [HD + V((s * 0.18, -0.4, 0.35)), HD + V((s * 0.3, -0.5, 0.8)), HD + V((s * 0.35, -0.5, 1.1))], [0.04, 0.035, 0.03], black, sides=5, tip=False), f"Antenna_{sd}1")
        rig.bind(K.tube(f"Antenna_{sd}2", [HD + V((s * 0.35, -0.5, 1.1)), HD + V((s * 0.65, -0.75, 1.5)), HD + V((s * 0.9, -0.9, 1.7))], [0.03, 0.028, 0.02], black, sides=5, tip=True), f"Antenna_{sd}2")
        # wings: big front pair, smaller hind pair
        w1 = K.wing(f"Wing_{sd}1", TH + V((s * 0.35, -0.15, 0.55)), V((s * 1.0, 0.1, 0.55)), 4.3, 1.7, wingm, droop=0.04)
        rig.bind(w1, f"Wing_{sd}1")
        rig.bind(K.tube(f"WingVein_{sd}1", [TH + V((s * 0.35, -0.15, 0.58)), TH + V((s * 2.2, 0.08, 1.6)), TH + V((s * 3.9, 0.3, 2.4))], [0.035, 0.03, 0.01], black, sides=4, tip=True), f"Wing_{sd}1")
        w2 = K.wing(f"Wing_{sd}2", TH + V((s * 0.35, 0.35, 0.45)), V((s * 1.0, 0.55, 0.2)), 3.1, 1.15, wingm, droop=0.04)
        rig.bind(w2, f"Wing_{sd}2")

    # legs: thin black legs with yellowed tips, dangling under the hovering body
    for (idx, sd), (hip, coxa, knee, ankle, tip) in leg_pts.items():
        b = f"Leg{idx + 1}_{sd}_"
        rig.bind(K.tube(f"{b}Coxa", [hip, coxa], [0.09, 0.08], black, sides=6, tip=False), b + "1")
        rig.bind(K.tube(f"{b}Femur", [coxa, knee], [0.08, 0.07], black, sides=6, tip=False), b + "2")
        rig.bind(K.tube(f"{b}Tibia", [knee, ankle], [0.07, 0.055], black, sides=6, tip=False), b + "3")
        rig.bind(K.tube(f"{b}Tarsus", [ankle, ankle.lerp(tip, 0.5) + V((0, -0.05, 0)), tip], [0.05, 0.04, 0.01], claw, sides=5, tip=True), b + "4")
    return rig


def specials(rig):
    T = K.TAU
    def flap(p, amp=0.7, rate=10):
        pose = {}
        for sd in ("L", "R"):
            K.add(pose, f"Wing_{sd}1", (amp * math.sin(T * p * rate), 0, 0), rig)
            K.add(pose, f"Wing_{sd}2", (amp * math.sin(T * p * rate + 0.4), 0, 0), rig)
        return pose
    def fly(p):
        # forward flight: body pitched, legs tucked, fast wingbeat
        pose = flap(p, 0.75, 12)
        K.add(pose, "Body", (-0.35, 0, 0.05 * math.sin(T * p)), rig)
        K.add(pose, "Abdomen", (-0.15 + 0.06 * math.sin(T * p * 2), 0, 0), rig)
        for n in (1, 2, 3):
            for sd in ("L", "R"):
                K.add(pose, f"Leg{n}_{sd}_2", (0.5, 0, 0), rig)
                K.add(pose, f"Leg{n}_{sd}_3", (0.6, 0, 0), rig)
        return pose, (0, 0.3 * math.sin(T * p * 2), 0)
    def dive(p):
        # sting dive: rise, then dive with the abdomen curled forward to strike
        pose = flap(p, 0.8, 9)
        rise = math.sin(math.pi * min(1, p / 0.4)) if p < 0.4 else 0
        strike = math.sin(math.pi * (p - 0.4) / 0.4) if 0.4 <= p < 0.8 else 0
        K.add(pose, "Body", (0.2 * rise - 0.6 * strike, 0, 0), rig)
        K.add(pose, "Abdomen", (-0.9 * strike, 0, 0), rig)
        K.add(pose, "Stinger", (-0.6 * strike, 0, 0), rig)
        return pose, (0, 1.2 * rise - 1.4 * strike, 0)
    def spit(p):
        # venom shot: abdomen flicks forward under the body
        pose = flap(p, 0.7, 10)
        k = math.sin(math.pi * p)
        K.add(pose, "Abdomen", (-1.0 * k, 0, 0), rig)
        K.add(pose, "Stinger", (-0.5 * k, 0, 0), rig)
        return pose, (0, 0.4 * math.sin(T * p * 2), 0)
    return {"Fly": (20, fly), "StingDive": (30, dive), "VenomShot": (20, spit)}


if __name__ == "__main__":
    K.run(NAME, build, specials, sys.argv[1], budget=7000, glow_budget=1500, height=0.8,
          center=CENTER, radius=RADIUS, action_shot=("StingDive", 20, (-0.8, -0.9, 0.3)), floor_size=FLOOR)
