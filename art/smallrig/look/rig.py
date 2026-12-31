"""What is bolted to, stands on and hangs from the small Oilrig: blender -b -t 2 -P rig.py   writes rig.blend and lamps.json (after ../build.py).
It is the big rig's own builder (art/oilrig/look/rig.py) run over the small layout; only what it puts at fixed places is put elsewhere here:
the bridges of pipes, the legs, the stairs to the ziplines, the derrick, the cranes, the quarters, the helideck and the stores on the roofs."""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)) + '/'; B = H + '../../oilrig/look/'; sys.path.insert(0, H + '..')
s = open(B + 'rig.py').read()
def sub(a, b, n=1):
    global s
    assert s.count(a) == n, (s.count(a), a[:90]); s = s.replace(a, b)
def cut(start, end, new):       # from the line that starts so up to the line that starts so
    global s
    a, b = s.index('\n' + start) + 1, s.index('\n' + end) + 1; assert a < b, start; s = s[:a] + new + '\n' + s[b:]
sub("HERE + 'tex/'", "HERE + '../../oilrig/look/tex/'")
sub("str(min(3, max(0, int((p[0] + 260) // 130))))", "str(min(2, max(0, int((p[0] + 150) // 100))))")
sub("'D' if y < 184 and x > 400 else 'A' if x < 372 and y < 470 else 'B' if x > 745 else 'T' if y > 440 else 'M'", "'D' if y < 214 and x > 425 else 'T' if y > 440 else 'A' if x < 478 else 'B' if x > 650 else 'M'")
sub("(L.DAIS if x1 < 300 else L.LINK if x1 < 400 else 0)", "(L.DAIS if x1 < 420 else L.LINK if x1 < 500 else 0)")
sub("(TOP - 1, 1, .4, 'Steel_Dark')", "(TOP - 1, 1.05, .4, 'Steel_Dark')")      # (their tops lay in one plane)
sub("0, TOP, .9) for i in range(m + 1)]; slab('Steel_Yellow', 0, W, 0, 1.2, 1.0)", ".08, TOP, .9) for i in range(m + 1)]; slab('Steel_Yellow', 0, W, .04, 1.2, 1.0)")
sub("(e[0] + .7, TOP, e[2] + .7)", "(e[0] + .7, TOP - .05, e[2] + .7)"); sub("f + 2.2, f + 5, .55)", "f + 2.2, f + 4.95, .55)"); sub("pic(8, (a, f - 2, z + .06)", "pic(8, (a, f - 2, z + .1)"); sub("for h in (f, f + 12) for q in (0, k * 1.0)]", "for h in (f, f + 12) for q in (-k * .06, k * 1.0)]")
# the frames of the outer walls stand past the ends of the walls: their backs are seen from inside. And the pipes on the walls get ends.
sub("slab('Steel_Dark', W * i / m - .5, W * i / m + .5, .08, TOP, .9) for i", "(slab('Steel_Dark', W * i / m - .5, W * i / m + .5, .08, TOP, .9), solid('Steel_Dark', [P(s, y, d) for d in (0, .9) for y in (.08, TOP) for s in (W * i / m - .5, W * i / m + .5)], [(0, 1, 3, 2)]) if i in (0, m) else 0) for i")
sub("P(W - .1, y, .95)], rr, 8)", "P(W - .1, y, .95)], rr, 8, True)"); sub("[V(p0) + e, V(p1) + e], .42, 8)", "[V(p0) + e, V(p1) + e], .42, 8, True)")
sub("n, 1.5, 44)", "n, 1.0, 40)"); sub("(0, -1, 0), 1.2, 26)", "(0, -1, 0), .7, 26)")      # (these lamps stand nearer to walls than on the big rig)
cut('for o in ((447, 232', '    if o[0] != o[2]', "for o in ((580, 216, 580, 250), (512, 198, 482, 198), (640, 200, 610, 200), (404, 336, 404, 366), (385, 440, 341, 440), (640, 330, 612, 330), (506, 352, 600, 352), (534, 452, 500, 452), (404, 460, 404, 494), (628, 460, 628, 494), (729, 372, 771, 372), (652, 326, 771, 326), (348, 331, 388, 331), (734, 351, 762, 351), (420, 192, 355, 192)):")
sub("x = 172 + i * 34; [box", "x = 180 + i * 34; [box"); sub("y = 62 + i * 41; [box", "y = 54 + i * 41; [box")
sub("LEGS = [(215, 245), (470, 178), (650, 178), (865, 245), (262, 385), (420, 520), (690, 520), (835, 372)]", "LEGS = [(388, 226), (515, 112), (597, 112), (724, 238), (395, 400), (515, 532), (597, 532), (705, 400)]")
sub("x = 640 + k * 9; tube", "x = 603 + k * 9; tube")
# the walkways: rails, stairs (along z here), frames, stripes, lamps, the way into the pockets
cut('for x0, y0, x1, y1, base in L.EDGES:', 'for *r, base in L.DECKS:', '''for x0, y0, x1, y1, base in L.both([(781, 422, 815, 422, L.LINK), (815, 392, 815, 422, L.LINK), (781, 392, 787, 392, L.LINK), (809, 392, 815, 392, L.LINK), (781, 334, 787, 334, L.DOWN), (809, 334, 816, 334, L.DOWN), (816, 320, 816, 334, L.DOWN), (781, 320, 781, 334, L.DOWN)]):
    rail((X(x0), FL + base, Z(y0)), (X(x1), FL + base, Z(y1)))
for x0, y0, x1, y1, h0, h1, _ in L.STAIRS:
    for x in (x0, x1): rail((X(x), FL + h0, Z(y0)), (X(x), FL + h1, Z(y1))); bar('Steel_Dark', (X(x), FL + h0 - .5, Z(y0)), (X(x), FL + h1 - .5, Z(y1)), .5, 1.6)
    n = round((y1 - y0) * S / 1.05)
    for i in range(n): t = (i + .5) / n; p = V((0, FL + h0 + (h1 - h0) * t + .06, Z(y0 + (y1 - y0) * t))); bar('Steel_Yellow' if i % 4 == 0 else 'Steel_Dark', p + V((X(x0) + .4, 0, 0)), p + V((X(x1) - .4, 0, 0)), .22, .12)''')
cut('for i in range(16):', 'for name, a, b in L.CABLES:', '''for i in range(16):       # frames under the girders that the cables run through; a lamp at every other one
    x = 180 + i * 34
    if not 349 < x < 763: continue
    for y in (264, 296): bar('Steel_Dark', (X(x), -3.9, Z(y)), (X(x), -1, Z(y)), .4)
    bar('Steel_Dark', (X(x), -3.6, Z(264)), (X(x), -3.6, Z(296)), .5, .7)
    if i % 2 == 0: box('Steel_Dark', (X(x) - 1.2, -4.7, Z(280) - .35), (X(x) + 1.2, -4, Z(280) + .35)); lens((X(x) - 1.1, -4.72, Z(280) - .28), (2.2, 0, 0), (0, 0, .56)); light((X(x), -5.5, Z(280)), (0, -1, 0), 1.3, 36)''')
sub("for e, s in ((172, -1), (743, 1)): [pic(8, (min(X(e), X(e) + s * 1.6), W_ + .07, Z(441.5) + k * 6.3), (0, 0, 6.3), (1.6, 0, 0)) for k in (0, 1)]", "for e, s in ((347, -1), (765, 1)): [pic(8, (min(X(e), X(e) + s * 1.6), W_ + .07, Z(263.5) + k * 6.6), (0, 0, 6.6), (1.6, 0, 0)) for k in (0, 1, 2)]")
sub("mast(X(121.5), Z(514), W_, (0, -1, 0)); mast(X(202), Z(518.5), FL, (0, -1, 0)); mast(X(878), Z(498), FL + 3, (0, -1, 0)); mast(X(796), Z(498), W_, (0, -1, 0))", "[mast(X(x), Z(y), h, (0, -1, 0)) for x, y, h in ((296, 334, W_), (296.8, 422.2, FL + 3), (816, 334, W_), (815.2, 422.2, FL + 3))]")
sub("((138, 472), (150, 452), (786, 452), (765, 468))", "((324, 280), (306, 292), (788, 280), (806, 292))")
sub("for x0, x1, y in ((121.5, 134, 481.5), (759.5, 772, 473.5)):", "for x0, x1, y in ((297.5, 312, 319.5), (800, 814.5, 319.5)):"); sub("pic(12, (b + 1, W_ + 5, z + .06)", "pic(12, (b + 1 if a < 0 else a - 4.4, W_ + 5, z + .06)")
sub("((Z(494), Z(516), X(236), 1, V((1, 0, 0)), V((0, 0, -1))), (X(850), X(872), Z(431), 4, V((0, 0, -1)), V((-1, 0, 0))))", "((Z(396), Z(418), X(341), 4, V((1, 0, 0)), V((0, 0, -1))), (Z(396), Z(418), X(771), 4, V((-1, 0, 0)), V((0, 0, 1))))")
# what stands on it
sub("dx, dz, H0, H1 = X(745), Z(360), 48, 172", "dx, dz, H0, H1 = X(639), Z(411), 48, 172")
sub("crane(X(312), Z(362), TOP, 66, math.radians(205), math.radians(48), 105); crane(X(668), Z(188), TOP, 74, math.radians(-38), math.radians(35), 120); crane(X(925), Z(350), -30, 58, math.radians(35), math.radians(62), 100)", "crane(X(478), Z(400), TOP, 66, math.radians(205), math.radians(48), 105); crane(X(704), Z(361), TOP, 74, math.radians(-38), math.radians(35), 110); crane(X(772), Z(500), -30, 58, math.radians(35), math.radians(62), 100)")
sub("bar('Steel_Orange', (X(925), -10, Z(350)), (X(893), -1, Z(350)), 2.4); bar('Steel_Orange', (X(925), 14, Z(350)), (X(893), 14, Z(350)), 2.4)", "bar('Steel_Orange', (X(772), -10, Z(498)), (X(726), -1, Z(498)), 2.4); bar('Steel_Orange', (X(772), 14, Z(498)), (X(727), 14, Z(498)), 2.4)")
sub("quarters(449, 168, 587, 194, 3)", "quarters(515, 187, 597, 213, 3)"); sub("enumerate((475, 520, 556))", "enumerate((530, 553, 573))"); sub("Z(181)", "Z(200)", 4); sub("X(578)", "X(587)", 2); sub("quarters(740, 159, 779, 182, 1, 'Blue')", "quarters(433, 188, 477, 209, 1, 'Blue')")
sub("hx, hz, hy = X(440), Z(48), 56", "hx, hz, hy = X(424), Z(68), 56"); sub("((X(410), Z(110)), (X(470), Z(118)), (X(440), Z(112)))", "((X(394), Z(139)), (X(454), Z(139)), (X(424), Z(139)))")
sub("fa, fb = V((X(735), TOP - 4, Z(530))), V((X(735) + 105, 112, Z(530) + 105))", "fa, fb = V((X(722), TOP - 4, Z(498))), V((X(722) + 105, 112, Z(498) + 105))")
cut('tank(X(298), Z(462)', '# lifeboats on the outer walls', '''tank(X(406), Z(392), TOP, 8, 26, 'White'); tank(X(405), Z(418), TOP, 6, 20, 'Grey'); tank(X(405), Z(442), TOP, 6, 32, 'White')
for x, y, t, l, c in ((440, 444, 0, 0, 'Red'), (476, 444, 0, 0, 'Blue'), (440, 429, 0, 0, 'White'), (476, 429, 0, 0, 'Green'), (440, 444, 0, 1, 'Blue'), (440, 429, 0, 1, 'Orange'), (476, 429, 0, 1, 'Red'), (481, 276, 1, 0, 'White'), (496, 276, 1, 0, 'Red'), (481, 276, 1, 1, 'Blue'), (578, 259, 0, 0, 'Green'), (532, 375, 0, 0, 'Orange'), (668, 361, 0, 0, 'Blue'), (668, 361, 0, 1, 'White')): container(X(x), Z(y), TOP + l * 8.6, t, c)
vessel(X(431), X(459), TOP + 7, Z(388), 5, 'White'); vessel(X(606), X(638), TOP + 5, Z(357), 3.6, 'Green')
for i in range(3): x, z = X(488), Z(302 + i * 14); cyl('Steel_Grey', x, z, TOP, TOP + 40, 2.2, 12); tube('Steel_Dark', [(x, TOP + 38, z), (x, TOP + 41, z)], 2.6, 12); lattice('Steel_Dark', (x + 4, TOP, z), (x + 4, TOP + 34, z), 2, 2, 5, .25, .15) if i == 1 else None''')
cut("for x, z, t in ((X(395), Z(108) - 9, 0)", '# far off: another rig', '''for x, z, t, wx, wz in ((X(640), Z(140) - 11, 0, 0, 1), (X(761) + 11, Z(176), 1, -1, 0), (X(345) - 12, Z(171), 1, 1, 0), (X(369), Z(504) + 11, 0, 0, -1)):      # (wx, wz: which way the wall is)
    y = 14; p = lambda k: (x + k, y, z) if not t else (x, y, z + k); tube('Steel_Orange', [p(k) for k in (-11, -9.5, -6, 6, 9.5, 11)], [.5, 2.6, 3.9, 3.9, 2.6, .5], 14, True); box('Steel_White', V(p(-4)) + V((-1.8, 3, -1.8)), V(p(4)) + V((1.8, 5, 1.8)))
    for k in (-7, 7): bar('Steel_White', V(p(k)) + V((0, 12, 0)), V(p(k)) + V((0, 3.4, 0)), .25); bar('Steel_White', V(p(k)) + V((0, 12, 0)), V(p(k)) + V((wx * 14, 12.4, wz * 14)), .9)''')
sub("sea('S1', 512, 12.8, 0); sea('S2', 1024 - 12.8, 25.6, 512)", '')      # (install.luau takes the sea from the big map)
exec(compile(s, B + 'rig.py', 'exec'))
