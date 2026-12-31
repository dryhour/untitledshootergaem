"""The small Oilrig, for Quickplay: the rig of art/oilrig rebuilt on about as much ground as the small Nuked Town (270 x 295 studs with the
outer walls, 240 from spawn to spawn). Units, heights and lists are those of art/oilrig/layout.py; every crate, pillar, dais, doorway, ramp and
wall has the size it has there. What went: the Vent and the long way round A Main, A Link's own hall, the corridor from mid to the B connector,
half of B Main, B's alcove (now a ledge inside the site) and the walkways that stuck out over the sea (now the stairs run along the outer wall)."""
HALL, LINK, LOW, HEAVEN = 6, 3, 0, 10
DAIS, ALCOVE, SILL = 4, 4, 2.2

# where people walk: (x0, y0, x1, y1, height). Everything round it becomes wall. Under a ramp: the height at its foot.
WALK = [
    # defenders
    (503, 86, 609, 150, HALL), (420, 150, 751, 184, HALL), (652, 184, 712, 214, HALL), (355, 150, 420, 200, HEAVEN),
    (482, 184, 512, 216, LINK), (610, 184, 640, 216, LINK), (722, 184, 751, 224, LOW),
    # A Link, CT mid and the B connector
    (470, 222, 482, 244, LINK), (482, 216, 640, 240, LINK), (482, 240, 520, 250, LINK), (552, 240, 640, 250, LINK), (520, 240, 552, 268, LOW),
    (612, 250, 640, 346, LOW), (600, 322, 612, 346, LOW), (640, 286, 652, 312, LOW),
    # A, A Main and A Short
    (341, 212, 470, 326, LINK), (348, 326, 388, 336, LINK), (424, 326, 448, 336, LINK), (341, 336, 385, 424, LINK), (341, 424, 385, 460, LOW),
    (385, 336, 466, 366, LINK), (466, 336, 496, 366, LOW),
    # mid
    (506, 268, 600, 366, LOW), (562, 366, 594, 384, LOW), (500, 384, 594, 446, LOW), (500, 446, 534, 460, LOW),
    # attackers
    (341, 460, 718, 494, LOW), (503, 494, 609, 558, LOW),
    # B and B Main
    (652, 224, 771, 346, LOW), (741, 268, 771, 318, ALCOVE), (734, 346, 762, 356, LOW), (729, 356, 771, 386, LOW), (684, 386, 771, 424, LINK), (684, 424, 718, 460, LOW),
    # behind the breakable walls (BREAKABLES)
    (496, 340, 506, 362, LOW), (686, 214, 706, 224, HALL),
]
WALL = 10
# (x0, y0, x1, y1, height at the foot, height at the top, side that is high)
RAMPS = [
    (482, 184, 512, 212, LINK, HALL, "N"), (610, 184, 640, 212, LINK, HALL, "N"), (722, 184, 751, 222, LOW, HALL, "N"), (420, 150, 448, 184, HALL, HEAVEN, "W"),
    (520, 240, 552, 268, LOW, LINK, "N"), (612, 250, 640, 278, LOW, LINK, "N"),
    (341, 424, 385, 452, LOW, LINK, "N"), (466, 336, 494, 366, LOW, LINK, "W"),
    (729, 358, 771, 386, LOW, LINK, "S"), (684, 424, 718, 452, LOW, LINK, "N"), (741, 247, 757, 268, LOW, ALCOVE, "S"),
]
CORNERS = [(500, 384, 62, 34, 28), (594, 446, -60, -37, 28)]      # mid main
STUBS = [
    (512.6, 166, 521.6, 184), (643.6, 150, 652.6, 158), (643.6, 177, 652.6, 184),
    (469, 460, 478, 468), (469, 487.5, 478, 494), (634, 460, 643, 468), (634, 487.5, 643, 494), (391, 460, 400, 468), (391, 487.5, 400, 494),
    (524, 298, 551, 336), (578, 311, 600, 321),
]
PILLARS = [(381, 251, 415.5, 283), (441, 226, 453, 265), (672, 246, 734.5, 270)]      # blue: full height
SHORT = [(360, 247, 388, 254, DAIS, 7), (360, 254, 368, 299, DAIS, 7), (672, 270, 680, 315, LOW, 7)]      # red: they break
WINDOWS = [(368, 200, 403, 212, HEAVEN), (656, 214, 681, 224, HALL)]
PARAPETS = [(368, 209.5, 403, 212, HEAVEN), (656, 221.5, 681, 224, HALL)]
RAISED = [(360, 232, 430, 302, LINK, DAIS)]                                          # the dais of A
LEDGES = [(553, 268, 598, 281, LOW, 3.6), (515.5, 354.5, 561, 366, LOW, 3.6)]
BLOCKS = [(404, 214, 426, 235, LINK, 5)]
LOWBOX = [
    (461, 276, 470, 300, LINK), (341, 356, 350, 380, LINK), (360, 398, 385, 405.5, LINK), (506, 272, 516, 282, LOW), (560, 296, 564, 300, LOW),
    (676, 150, 693.5, 159.5, HALL), (690, 224, 714, 232, LOW), (690, 386, 714, 395.5, LINK),
]
CRATES = [
    (341, 212, 358, 227, 2, 2, LINK, []), (454, 310, 470, 326, 2, 2, LINK, [(1, 0), (1, 1)]), (576, 86, 592, 101, 2, 2, HALL, []),
    (519.5, 542, 536, 558, 2, 2, LOW, [(0, 1)]), (575.5, 542, 592, 558, 2, 2, LOW, [(1, 1)]),
    (341, 479, 356, 494, 2, 2, LOW, [(0, 1)]), (652, 331, 684, 346, 4, 2, LOW, [(0, 0), (0, 1)]), (755, 302.6, 771, 317.6, 2, 2, ALCOVE, []),
]
BREAKABLES = [(496, 340, 506, 362, LOW, "EW"), (686, 214, 706, 224, HALL, "NS")]      # A Short to mid, B Link to B
OPEN = [
    (520, 76, 592, 86, HALL), (362, 140, 412, 150, HEAVEN), (660, 140, 725, 150, HALL), (331, 234, 341, 300, LINK), (331, 452, 341, 476, LOW),
    (410, 494, 490, 504, LOW), (522, 558, 590, 568, LOW), (650, 494, 708, 504, LOW), (771, 272, 781, 302, ALCOVE), (728, 424, 764, 434, LINK),
]
BULWARK, DOWN, SEA, CEILING = 3.2, -15, -58, 12
# the way to the ziplines: out of A Main and B Main, down along the outer wall, round a corner into a closed pocket. Written for B, mirrored for A
flip = lambda r: (1112 - r[2], r[1], 1112 - r[0], r[3], *r[4:])
both = lambda rows: [r for q in rows for r in (flip(q), q)]
DOORS = both([(771, 396, 781, 418, LINK)])
DECKS = both([(781, 392, 815, 422, LINK), (781, 262, 816, 334, DOWN), (765, 262, 781, 298, DOWN)])
STAIRS = both([(787, 334, 809, 392, DOWN, LINK, "S")])
POCKETS = both([
    (814.5, 260.5, 817.5, 319.5), (765, 260.5, 814.5, 263.5), (765, 296.5, 782.5, 299.5), (779.5, 299.5, 782.5, 319.5), (782.5, 316.5, 800, 319.5), (797, 300, 800, 316.5),
])
POCKET_ROOFS = both([(765, 260.5, 817.5, 299.5), (779.5, 299.5, 817.5, 319.5)])
# their edges, where only people are stopped: x0, y0, x1, y1, floor
EDGES = both([
    (781, 422, 815, 422, LINK), (815, 392, 815, 422, LINK), (781, 392, 787, 392, LINK), (809, 392, 815, 392, LINK), (787, 334, 787, 392, DOWN), (809, 334, 809, 392, DOWN),
    (781, 334, 787, 334, DOWN), (809, 334, 816, 334, DOWN), (816, 262, 816, 334, DOWN), (781, 298, 781, 334, DOWN), (781, 262, 816, 262, DOWN), (765, 262, 781, 262, DOWN), (765, 298, 781, 298, DOWN),
])
CABLES = [("AtoB", (324, 274, 9.4), (784, 274, 7.6)), ("BtoA", (788, 286, 9.4), (328, 286, 7.6))]
SITES = [
    ("ASite", 368, 283, 430, 302, DAIS), ("Site", 368, 254, 381, 283, DAIS), ("Site", 415.5, 235, 430, 283, DAIS), ("Site", 364, 232, 404, 247, DAIS),
    ("BSite", 680, 270, 738, 324, LOW), ("Site", 734.5, 252, 741, 270, LOW),
]
SPAWNS = [("DefenderSpawn", 556, 122), ("AttackerSpawn", 556, 522)]
BARRIERS = [
    ("Attacker", (395.5, 460), (395.5, 494), True), ("Attacker", (562, 374), (594, 374), True), ("Attacker", (684, 456), (718, 456), True),
    ("Defender", (348, 331), (388, 331), True), ("Defender", (424, 331), (448, 331), True), ("Defender", (520, 262), (552, 262), True),
    ("Defender", (606, 322), (606, 346), True), ("Defender", (734, 351), (762, 351), True),
]
CALLOUTS = [
    ("Heaven", 388, 175), ("A Link", 498, 228), ("CT Mid", 575, 228), ("A Short", 430, 351), ("Mid", 565, 340), ("B Link", 682, 196),
    ("B Connector", 626, 300), ("A Main", 363, 390), ("Mid Main", 548, 415), ("B Main", 735, 405), ("Zipline A", 312, 290), ("Zipline B", 800, 290),
]
SPAWN_AREAS = [      # where the buy menu stays open: x0, y0, x1, y1, floor
    ("Attackers", 503, 494, 609, 558, LOW), ("Attackers", 402, 460, 718, 494, LOW), ("Defenders", 503, 86, 609, 150, HALL), ("Defenders", 478, 150, 643, 184, HALL),
]
