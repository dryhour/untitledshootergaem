"""Small La Vida (quickplay), in the way of the big map's layout (art/skyline/layout.py): picture pixels, x right, y down, .55 studs each,
(557, 321.5) at the map's middle. Nothing is scaled: lanes, doors, crates, wall heights, the window with its ramp, the platform under the
market hall and the B ramp are the big map's own sizes. What is smaller is the town: no far western lane, no lane along the
sea on B, one way instead of two at the defenders' end of B, shorter lanes from the beach.
Run it to look it over: plan.png, leaks, walks, what the spawns see."""
import math

# round the outside: 526 x 520 pixels, 289 x 286 studs
WALLS = [
    (290, 62, 484, 82, "A"), (400, 82, 484, 100, "A"), (290, 82, 308, 330, "A"), (290, 330, 308, 395, "S"), (290, 395, 308, 582, "S"),
    (308, 440, 340, 582, "S"),
    (618, 62, 816, 100, "B"), (798, 100, 816, 326, "B"), (798, 326, 816, 582, "S"), (752, 430, 798, 582, "S"), (756, 360, 798, 430, "S"),
    # A: the bottom of A Back, the house with the window, the house on the site, the one between the site and mid, the one south of it
    (308, 225, 340, 235, "A"), (340, 208, 351, 235, "A"),
    (344, 132, 374, 180, "A"), (403, 132, 484, 180, "A"), (422, 201, 484, 229, "A"), (451, 229, 484, 288, "A"),
    (344, 288, 484, 330, "S"), (356, 330, 484, 353, "S"), (356, 353, 535, 372, "S"),
    # between the lobby of A and the slanted street
    (392, 372, 498, 387, "S"), (392, 387, 461, 402, "S"), (392, 402, 430, 414, "S"),
    # between the slanted street and the beach
    (573, 430, 700, 482, "S"), (573, 408, 642, 430, "S"), (598, 353, 642, 408, "S"), (476, 452, 573, 482, "S"), (440, 466, 476, 482, "S"), (415, 476, 440, 482, "S"),
    (530, 436, 573, 452, "S"), (452, 460, 476, 466, "S"), (430, 470, 440, 476, "S"), (308, 420, 326, 440, "S"),
    # the hotel between the defenders and the platform; what stands under the platform's end; between mid's lane and the lobby of B
    (518, 168, 618, 222, "S"), (618, 160, 647, 222, "S"), (618, 100, 647, 130, "S"), (621, 263, 661, 318, "B"), (682, 318, 706, 392, "S"), (651, 318, 682, 326, "B"),
    # B: the hut, the house over the site, the one by the deck
    (673, 203, 725, 238, "B"), (673, 145, 758, 203, "B"), (730, 285, 766, 326, "B"), (706, 318, 730, 326, "B"),
]
GLASS = [(484, 62, 618, 82), (340, 562, 752, 582)]
# (the face goes from the first point to the second, the wall is `deep` pixels thick away from the walkable side)
DIAGONALS = [
    ((308, 395), (340, 440), 20, "right", "S"),
    ((356, 361), (392, 408), 30, "left", "S"),
    ((398, 428.6), (535, 373), 16, "left", "S"),
    ((392, 482), (573, 408), 9, "right", "S"), ((465, 452.2), (573, 408), 26, "right", "S"),
]
RAISED = [
    (647, 100, 673, 160, 1), (673, 100, 798, 145, 1), (758, 145, 798, 203, 1), (661, 263, 730, 318, 1),
    (515, 222, 647, 246, 3), (535, 246, 647, 263, 3), (647, 222, 676, 263, 3), (374, 164, 403, 180, 2),
]
RAMPS = [(374, 132, 403, 164, 0, 2, "S"), (618, 130, 647, 160, 0, 1, "E"), (647, 160, 673, 222, 1, 3, "S")]
ROOF = (507, 206, 681, 282)
RIDGE = (244, 26.0, 31.0)
POSTS = [(539, 260), (592, 260)]
LAMPS = (552, 602, 655)
SITES = [("ASite", 357, 185, 422, 252), ("Site", 422, 229, 451, 252), ("BSite", 725, 203, 783, 263), ("Site", 676, 238, 725, 263)]
SPAWNS = [("DefenderSpawn", 551, 106), ("AttackerSpawn", 537, 530)]
# footprint, how many across and down, floor level, height of each, and which get a second on top
BOXES = [
    (344, 102, 362, 132, 2, 3, 0, 6, [(0, 2), (1, 2), (0, 1)]),
    (514, 246, 524.5, 263, 1, 2, 0, 3.5, []), (524.5, 246, 535, 263, 1, 2, 0, 7, []),
    (484, 329, 504, 353, 2, 2, 0, 6, [(0, 1)]),
    (535, 350, 553, 369, 2, 2, 0, 6, [(0, 0)]),
    (784, 184, 798, 203, 1, 2, 1, 6, []),
    (786, 262, 798, 283, 1, 2, 0, 3, []),
    (781, 311, 798, 326, 2, 1, 0, 6, []),
]
BARRIERS = [
    ("Attacker", (335, 439), (394, 400)), ("Attacker", (440, 411), (458, 456)), ("Attacker", (700, 455), (752, 455)),
    ("Defender", (349, 235), (349, 288)), ("Defender", (484, 219), (518, 219)), ("Defender", (642, 219), (642, 266)), ("Defender", (766, 292), (798, 292)),
]
CAMERA = (1880 - 98, 60, -309.5 + 178, 1, 1, 1, -20, -32, 0)      # what the loading screen looks from
SIGNS = [("Sign A", 359, 180), ("Sign B", 741.5, 203)]      # the middle of each, on the face of the wall it hangs on
# the floor: only under where people walk (and a little under the walls)
FLOORS = [
    (304, 78, 622, 96), (304, 96, 802, 292), (304, 292, 348, 330), (480, 292, 802, 330), (304, 330, 360, 365), (480, 330, 802, 365),
    (304, 365, 396, 396), (476, 365, 802, 396), (304, 396, 760, 434), (336, 434, 580, 482), (696, 434, 756, 482), (336, 482, 756, 566),
]
# where each team can still buy after the buy phase, until they walk out: side, x0, y0, x1, y1 (inside the barriers)
AREAS = [("Attackers", 340, 482, 752, 562), ("Attackers", 340, 448, 396, 482), ("Attackers", 396, 446, 436, 482), ("Attackers", 700, 457, 752, 482),
         ("Defenders", 484, 82, 618, 168)]
CALLOUTS = [
    ("A Main", 326, 262), ("A Lobby", 332, 362), ("A Window", 388, 172), ("A Back", 326, 130), ("A Link", 500, 191),
    ("Mid", 556, 310), ("Tunnel", 480, 425), ("Catwalk", 585, 242), ("B Deck", 695, 290), ("B Lane", 740, 122),
    ("B Lobby", 731, 385), ("B Main", 782, 345), ("B Side", 787, 235),
]


def diagonal(a, b, deep, side):
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    nx, ny = (-dy / n, dx / n) if side == "right" else (dy / n, -dx / n)
    return [a, b, (b[0] + nx * deep, b[1] + ny * deep), (a[0] + nx * deep, a[1] + ny * deep)]
