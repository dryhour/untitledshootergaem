"""The oil rig map (first a grey box), traced from the user's picture (layout_from_user.png). Units: the picture as if it were 1165 wide
(x right, y down); build.py turns them into studs. Heights are studs over the lowest floor."""
SCALE = 1165 / 1152          # units to a pixel of the picture

HALL, LINK, LOW, HEAVEN, LANDING = 6, 3, 0, 10, 6.5
DAIS, ALCOVE, SILL = 4, 4, 2.2

# where people walk: (x0, y0, x1, y1, height). Everything round it becomes wall. Under a ramp: the height at its foot.
WALK = [
    # defenders
    (503, 55.75, 609.5, 122, HALL), (411.75, 122, 810, 156, HALL), (703, 156, 738, 184, HALL), (703, 184, 760, 221, HALL),
    (411.75, 156, 447, 184, LINK), (589, 156, 621, 196.75, LINK), (781, 156, 810, 184, LOW),
    (358, 184, 447, 221, LINK), (447, 196.75, 621, 221, LINK), (517, 221, 621, 236, LINK),
    (621, 212, 684.5, 236, LINK), (633, 236, 686, 259, LINK), (684.5, 237.5, 735, 259, LINK), (686, 259, 735, 269, LINK),
    (517, 221, 549.5, 225, LINK), (686, 269, 715, 272, LINK),
    # Heaven and its stairs
    (359, 150, 387, 184, LINK), (352, 122, 387, 150, LANDING), (318, 122, 352, 150, LANDING), (242, 122, 318, 150, HEAVEN),
    (242, 150, 316, 172.5, HEAVEN),
    # A
    (168, 184, 348, 268, LINK), (205, 268, 348, 302, LINK), (348, 242, 358, 267, LINK), (358, 237.5, 415, 269, LINK),
    (371, 221, 415, 237.5, LINK), (382, 269, 415, 272, LINK), (236, 302, 276, 345, LINK),
    (236, 345, 276, 355, LINK), (236, 355, 309, 430, LINK), (236, 430, 281, 462, LINK),
    # A main, the way round it, and A short
    (236, 462, 281, 518, LOW), (281, 499, 341, 518, LOW), (309, 400, 324, 430, LOW), (324, 397, 400, 430, LOW),
    (341, 430, 400, 490, LOW), (400, 397, 480, 422, LOW), (454, 336, 480, 397, LOW), (382, 272, 415, 307, LOW), (382, 307, 492, 336, LOW),
    # mid
    (517, 225, 549.5, 269, LOW), (492, 269, 621, 374.5, LOW), (621, 305.5, 686, 323, LOW), (686, 272, 715, 323, LOW),
    (563, 374.5, 599.5, 403, LOW), (491, 403, 599.5, 462.5, LOW), (491, 462.5, 522.5, 490, LOW),
    # attackers
    (341, 490, 732.5, 524.5, LOW), (502.5, 524.5, 609, 589, LOW),
    # B
    (735, 237.5, 769.5, 269, LOW), (769.5, 184, 906, 307, LOW), (906, 220, 943, 271.5, ALCOVE), (849, 307, 877, 318, LOW),
    (841.75, 318, 885.5, 350, LOW), (841.75, 350, 885.5, 396, LINK), (696, 396, 885.5, 431, LINK), (696, 431, 732.5, 445, LINK),
    (696, 445, 732.5, 490, LOW),
    # behind the breakable walls (BREAKABLES)
    (348, 192, 358, 214, LINK), (480, 343, 492, 365, LOW), (712, 221, 734, 237.5, HALL),
]
WALL = 10                    # how thick the walls round it are, in units

# (x0, y0, x1, y1, height at the foot, height at the top, side that is high)
RAMPS = [
    (411.75, 156, 447, 184, LINK, HALL, "N"), (589, 156, 621, 184, LINK, HALL, "N"), (781, 156, 810, 184, LOW, HALL, "N"),
    (359, 150, 387, 182, LINK, LANDING, "N"), (318, 122, 352, 150, LANDING, HEAVEN, "W"),
    (517, 225, 549.5, 257, LOW, LINK, "N"), (686, 272, 715, 300, LOW, LINK, "N"), (382, 272, 415, 300, LOW, LINK, "N"),
    (735, 237.5, 769.5, 269, LOW, LINK, "W"),
    (309, 400, 338, 430, LOW, LINK, "W"), (236, 462, 281, 492, LOW, LINK, "N"),
    (841.75, 320, 885.5, 350, LOW, LINK, "S"), (696, 445, 732.5, 475, LOW, LINK, "N"),
    (885, 220, 906, 236, LOW, ALCOVE, "E"),
]
# corners filled by the slanted walls: the right angle, then how far it reaches along x and along y
CORNERS = [
    (684.5, 212, -47, 25.5, 28), (633, 259, 41, -23, 28),      # CT mid to B connector
    (491, 403, 71, 34, 28), (599.5, 462.5, -77, -37.5, 28),    # mid main
]
# walls that stand in the open: (x0, y0, x1, y1)
STUBS = [
    (469, 122, 478, 130), (469, 149, 478, 156), (634, 122, 643, 130), (634, 149, 643, 156),
    (469, 490, 478, 498), (469, 518, 478, 524.5), (634, 490, 643, 498), (634, 518, 643, 524.5),
    (369, 397, 372.5, 447), (519, 298, 546, 336), (583, 324, 621, 334),   # the thin one in A main, the two grey ones in mid
]
PILLARS = [(248, 226, 282.5, 258), (314, 234, 326, 273), (807.5, 205, 870, 229)]      # blue: full height
SHORT = [(225, 222, 253, 229, DAIS, 7), (225, 229, 233, 274, DAIS, 7), (807.5, 229, 815.5, 274, LOW, 7)]  # red: higher than anyone standing, and they break
# openings that look down: (x0, y0, x1, y1, floor), and the low parapet on their edge (SILL high)
WINDOWS = [(262, 172.5, 297, 184, HEAVEN), (760, 190, 769.5, 215, HALL)]
PARAPETS = [(262, 181.5, 297, 184, HEAVEN), (767, 190, 769.5, 215, HALL)]
RAISED = [(225, 207, 299.5, 277, LINK, DAIS)]                                          # the dais of A
LEDGES = [(550, 269, 595, 282, LOW, 3.6), (517.5, 363, 563, 374.5, LOW, 3.6)]           # dotted grey, in mid: jump up
BLOCKS = [(284, 198, 306, 219, LINK, 5)]                                               # dotted grey, on A: a step down from Heaven
LOWBOX = [
    (332, 293, 348, 302, LINK), (236, 351, 245, 375, LINK), (343, 397, 368, 404.5, LOW), (492, 284, 502, 294, LOW),
    (612, 365.5, 621, 374.5, LOW), (559, 300, 563, 304, LOW), (729, 122, 746.5, 131.5, HALL), (856, 184, 880, 192, LOW),
    (876, 351, 885.5, 375, LINK),
]
# crates: footprint, how many across and down, floor, and which get a second on top
CRATES = [
    (205, 184, 239, 199, 4, 2, LINK, [(0, 0), (1, 0)]), (168, 210, 186, 241, 2, 4, LINK, [(0, 0), (0, 1)]),
    (332, 277, 348, 293, 2, 2, LINK, [(1, 0), (1, 1)]), (576, 58, 592, 73, 2, 2, HALL, []),
    (519.5, 572, 536, 588, 2, 2, LOW, [(0, 1)]), (575.5, 572, 592, 588, 2, 2, LOW, [(1, 1)]),
    (341, 455.5, 356, 470, 2, 2, LOW, [(0, 0)]), (770, 292, 802, 307, 4, 2, LOW, [(0, 0), (0, 1)]),
    (927, 257, 943, 271.5, 2, 2, ALCOVE, []),
]
# walls that grenades and bullets open: the gap, its floor, and which way one walks through it. The first is drawn, the others asked for later.
BREAKABLES = [(371, 221, 415, 237.5, LINK, "NS"), (348, 192, 358, 214, LINK, "EW"), (480, 343, 492, 365, LOW, "EW"), (712, 221, 734, 237.5, HALL, "NS")]
# ---- outside the walls (none of it is in the picture): where the outer wall is low and the sea shows, and the way to the ziplines
OPEN = [
    (522, 589, 590, 599, LOW), (360, 524.5, 460, 534.5, LOW), (650, 524.5, 722, 534.5, LOW), (226, 385, 236, 445, LINK), (158, 190, 168, 262, LINK),
    (520, 45.75, 592, 55.75, HALL), (250, 112, 330, 122, HEAVEN), (943, 228, 953, 264, ALCOVE), (885.5, 362, 895.5, 421, LINK),
    (745, 431, 836, 441, LINK), (660, 112, 725, 122, HALL),
]
BULWARK = 3.2                # how high the wall is there, over the floor: seen over standing
DOWN = -15                   # the platforms of the ziplines, under the map; between them there is only the sea
SEA = -58                    # who falls below this drowns (FallService)
DOORS = [(226, 494, 236, 516, LOW), (850, 431, 872, 441, LINK)]      # through the outer wall, at A Main's far end and in B Main
DECKS = [(200, 490, 226, 520, LOW), (120, 440, 156, 516, DOWN), (156, 440, 172, 464, DOWN), (743, 440, 758, 464, DOWN), (758, 440, 798, 500, DOWN), (850, 441, 880, 500, LINK)]
STAIRS = [(156, 494, 200, 516, DOWN, LOW, "E"), (798, 478, 850, 500, DOWN, LINK, "E")]
# the pockets: closed rooms round where one gets on and off, entered round a corner, so that nobody in the doorway, on the stairs or
# at the low walls of A Main and B Main sees who is taking hold or letting go. Walls, then roofs; CEILING over the platforms.
CEILING = 12
POCKETS = [
    (118.5, 438.5, 226, 441.5), (154.5, 462.5, 226, 465.5), (154.5, 465.5, 157.5, 481.5), (134, 478.5, 154.5, 481.5),
    (758, 438.5, 799.5, 441.5), (743, 462.5, 759.5, 465.5), (756.5, 465.5, 759.5, 473.5), (772, 470.5, 799.5, 473.5), (796.5, 441.5, 799.5, 470.5),
]
POCKET_ROOFS = [(118.5, 438.5, 226, 465.5), (118.5, 465.5, 157.5, 481.5), (743, 438.5, 799.5, 465.5), (756.5, 465.5, 799.5, 473.5)]
# their edges, where only people are stopped (the drawn railings don't stop bullets): x0, y0, x1, y1, floor
EDGES = [
    (200, 490, 226, 490, LOW), (200, 520, 226, 520, LOW), (200, 490, 200, 494, LOW), (200, 516, 200, 520, LOW), (156, 494, 200, 494, DOWN), (156, 516, 200, 516, DOWN),
    (120, 440, 156, 440, DOWN), (120, 440, 120, 516, DOWN), (120, 516, 156, 516, DOWN), (156, 464, 156, 494, DOWN),
    (156, 440, 172, 440, DOWN), (743, 440, 798, 440, DOWN), (156, 464, 172, 464, DOWN), (743, 464, 758, 464, DOWN), (758, 464, 758, 500, DOWN), (758, 500, 798, 500, DOWN), (798, 440, 798, 478, DOWN),
    (798, 478, 850, 478, DOWN), (798, 500, 850, 500, DOWN), (850, 441, 850, 478, LINK), (850, 500, 880, 500, LINK), (880, 441, 880, 500, LINK),
]
# the cables: from, to (x, y, studs over the platforms). One each way, a little downhill
CABLES = [("AtoB", (150, 447, 9.4), (786, 447, 7.6)), ("BtoA", (790, 457, 9.4), (142, 457, 7.6))]
# the bomb sites: the open rectangle that carries the letter (bots go to its middle), the rest is "Site"
SITES = [
    ("ASite", 233, 258, 299.5, 277, DAIS), ("Site", 233, 229, 248, 258, DAIS), ("Site", 282.5, 219, 299.5, 258, DAIS),
    ("Site", 229, 207, 284, 222, DAIS), ("BSite", 815.5, 229, 881.5, 283, LOW), ("Site", 870, 212, 881.5, 229, LOW),
]
SPAWNS = [("DefenderSpawn", 556, 95), ("AttackerSpawn", 556, 548)]
# buy-phase barriers. The last flag: True = drawn in the picture, False = added (see README)
BARRIERS = [
    ("Attacker", (341, 484.5), (400, 484.5), True), ("Attacker", (317, 499), (317, 518), True),
    ("Attacker", (563, 380), (599.5, 380), True), ("Attacker", (696, 485.5), (732.5, 485.5), True),
    ("Defender", (236, 307.5), (276, 307.5), True), ("Defender", (517, 264), (549.5, 264), True),
    ("Defender", (849, 312.5), (877, 312.5), True),
    ("Defender", (382, 304), (415, 304), False), ("Defender", (686, 303), (715, 303), False),
]
CALLOUTS = [
    ("Heaven", 278, 145), ("A Link", 400, 201), ("CT Mid", 555, 210), ("Vent", 398, 256), ("A Short", 425, 322), ("Mid", 556, 320),
    ("B Link", 735, 200), ("B Connector", 720, 253), ("A Main", 330, 414), ("Mid Main", 545, 433), ("B Main", 790, 414), ("Zipline A", 138, 468), ("Zipline B", 778, 466),
]
