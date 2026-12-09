# Quarantine Zone B-14 — layout data traced from the "TOP VIEW (ORTHOGRAPHIC)" and
# "TOP-DOWN LAYOUT (GAMEPLAY DESIGN)" panels of the map reference sheet.
# Reference pixel coords (1110x915 crop) -> studs: X = (px-547)*0.78, Y = (452-py)*0.78.
# +Y is north (top of the sheet). The playable plateau is ~800 x 670 studs.

S = 0.78


def P(px, py):
    return ((px - 547) * S, (452 - py) * S)


# island rim, clockwise from the north-west (traced from the top view)
ISLAND = [P(*p) for p in [
    (230, 40), (330, 30), (420, 45), (500, 60), (560, 45), (640, 40), (700, 35), (780, 30), (860, 40), (940, 55),
    (1000, 90), (1040, 140), (1055, 220), (1050, 300), (1060, 380), (1055, 470), (1045, 560), (1050, 650),
    (1040, 740), (1000, 800), (940, 850), (860, 880), (780, 870), (700, 880), (620, 885), (540, 875), (470, 860),
    (400, 830), (330, 815), (260, 800), (200, 760), (140, 720), (90, 660), (70, 580), (40, 520), (35, 440),
    (45, 360), (40, 290), (60, 220), (110, 180), (170, 150), (210, 90)]]

# entrances / spawns (the four labelled on the gameplay layout); West Gate is the main Quarantine Entrance
GATES = {
    "North": ((-180, 318), 0.0),
    "West": ((-388, 30), -1.5708),
    "South": ((200, -326), 3.1416),
    "East": ((392, -125), 1.5708),
}

# roads: (name, width, polyline). Main loop = the cyan "main path" on the layout.
ROADS = [
    ("Road_NorthGate", 22, [(-180, 330), (-185, 300), (-205, 270), (-220, 240)]),
    ("Road_WestAvenue", 24, [(-220, 280), (-220, 150), (-220, 30), (-220, -110), (-215, -250)]),
    ("Road_WestGate", 24, [(-400, 30), (-300, 30), (-220, 30)]),
    ("Road_South", 24, [(-220, -110), (-130, -112), (0, -108), (150, -110), (240, -108), (300, -112)]),
    ("Road_EastGate", 22, [(300, -112), (350, -122), (405, -126)]),
    ("Road_SouthGate", 22, [(200, -110), (202, -200), (200, -330)]),
    ("Road_North", 22, [(-220, 92), (-130, 92), (0, 90), (70, 88), (110, 70)]),
    ("Road_Center", 18, [(-130, 92), (-128, 0), (-130, -110)]),
    ("Road_Extraction", 18, [(300, -112), (318, -70), (330, -40)]),
]

# toxic rivers (green waterways on the top view): (name, width, polyline)
RIVERS = [
    ("River_Main", 18, [P(630, 235), P(625, 320), P(615, 400), P(585, 460), P(555, 510), P(540, 560), P(520, 610), P(505, 665)]),
    ("River_West", 14, [P(575, 470), P(500, 455), P(440, 440), P(380, 440), P(340, 430), P(330, 370), P(320, 340)]),
    ("River_East", 16, [P(600, 470), P(635, 520), P(700, 540), P(760, 550), P(820, 540), P(870, 515), P(905, 495)]),
    ("River_HiveFeed", 14, [P(630, 240), P(690, 250), P(745, 262)]),
]

HIVE_CENTER = (205, 80)
HIVE_RADIUS = 100

# buildings: name, centre, size (w along X, d along Y), floors, floor height, style, enterable
# style: office | facility | military | warehouse | lab | tower | silo
BUILDINGS = [
    ("B14_MainFacility", (-33, 183), (168, 132), 2, 16, "facility", True),
    ("North_Checkpoint", (-268, 240), (38, 60), 2, 14, "military", True),
    ("NW_Barracks", (-275, 158), (58, 40), 2, 14, "military", True),
    ("West_Office", (-290, -58), (60, 100), 4, 14, "office", True),
    ("Plaza_Office_W", (-178, -62), (48, 50), 3, 14, "office", True),
    ("Plaza_Lab", (-92, -60), (54, 48), 2, 14, "lab", True),
    ("Facility_Annex_W", (-80, 46), (48, 60), 2, 14, "lab", True),
    ("Facility_Annex_E", (-22, 42), (44, 70), 3, 14, "office", False),
    ("SW_Office_A", (-130, -168), (64, 56), 3, 14, "office", True),
    ("SW_Office_B", (-92, -228), (94, 44), 2, 14, "warehouse", True),
    ("South_Tower", (98, -168), (66, 62), 5, 14, "office", True),
    ("South_Storefront", (40, -170), (36, 44), 2, 14, "office", False),
    ("South_Parking", (98, -246), (66, 48), 2, 12, "warehouse", False),
    ("SE_PowerHall", (240, -155), (50, 34), 1, 18, "warehouse", True),
    ("East_Tower", (352, -188), (52, 92), 4, 14, "office", True),
]

# main facility sub-level: a lab room under the north-west of the hall, reached by a
# straight ramp from the main hall floor. Ramp pit (x0, y0, x1, y1): high end at y0,
# opening into the room's south wall at y1.
BASEMENT_ROOM = ((-69, 193), (50, 44))   # centre, size
BASEMENT_FLOOR = -12.0                    # top of the room's floor slab
BASEMENT_RAMP = (-57, 133, -47, 173)

# round structures: name, centre, radius, height, style
ROUNDS = [
    ("West_GuardBunker", (-262, 88), 22, 10, "bunker"),
    ("SW_WaterTower", (-200, -160), 16, 34, "watertower"),
    ("South_ChemSilo", (158, -238), 20, 30, "silo"),
    ("SE_GeneratorDome", (290, -200), 22, 14, "bunker"),
]

EXTRACTION = ((338, -10), 34)   # helipad platform centre, radius

# elevated overpass from the facility's upper floor east along the north rim to the hive ridge
OVERPASS = [(56, 205), (135, 210), (200, 216), (252, 212), (300, 176), (334, 128)]
OVERPASS_Z = 16.0
# raised catwalk between the SW office roof and the South Tower roof (the bridged road on the top view)
CATWALK = [(-98, -205), (-20, -212), (64, -205)]
CATWALK_Z = 28.0

HIVE_MINES = [(-130, 280), (-160, 20), (110, 0), (275, -262)]   # 4 Hive Mine objectives

# Roblox-only: the exterminators' Settlement (safe zone hub) on a plateau just outside
# the West Gate, joined to the gate road by a land bridge. Not part of the Blender meshes.
SAFE_PLATEAU = ((-495, 30), 70)            # centre, radius
SAFE_BRIDGE = ((-392, 30), (-432, 30), 14)  # from the gate to the plateau, half width
