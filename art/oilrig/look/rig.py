"""The oil rig over the solid layout: blender -b -t 3 -P rig.py   writes rig.blend and lamps.json.
Places are studs from the map's middle, y as in the game (x right, y up, z towards the attackers). The solid parts of build.py are drawn
themselves, in the same materials; this is what stands on, hangs from and is bolted to them. Nothing here stops anybody, so nothing low sticks out far."""
import bpy, os, sys, math, json, random
from mathutils import Vector as V, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'; sys.path.insert(0, HERE + '..'); import layout as L
S = .6; X = lambda x: (x - 556) * S; Z = lambda y: (y - 322) * S; FL = 1; TOP = 27; R = random.Random(5); D = json.load(open(HERE + 'fronts.json'))
TILE = dict(Steel=16, Corr=12, Deck=16, Grating=4, Breach=12); bins, LAMPS = {}, []; FAR = [False]
def zone(p): return ('F' if FAR[0] else 'T') + str(min(3, max(0, int((p[0] + 260) // 130)))) + ('N' if p[2] < 0 else 'S')
def face(mat, pts, uv=None, far=None):
    p = [V(q) for q in pts]
    if uv is None:
        n = V((0, 0, 0))
        for a, b in zip(p, p[1:] + p[:1]): n += a.cross(b)
        T = next(t for k, t in TILE.items() if mat.startswith(k)); a = max(range(3), key=lambda i: abs(n[i])); uv = [((q.z, q.y) if a == 0 else (q.x, -q.z) if a == 1 else (q.x, q.y)) for q in p]; uv = [(u / T, v / T) for u, v in uv]
    b = bins.setdefault((zone(p[0]), mat), ([], [], [])); i = len(b[0]); b[0].extend(tuple(q) for q in p); b[1].append(tuple(range(i, i + len(p)))); b[2].extend(uv)
def solid(mat, verts, faces, uv=None):
    v = [V(q) for q in verts]; c = sum(v, V((0, 0, 0))) / len(v)
    for f in faces:
        p = [v[i] for i in f]; n = (p[1] - p[0]).cross(p[2] - p[0]); p = p if n.dot(p[0] - c) >= 0 else p[::-1]; face(mat, p)
BOXF = {'z+': (4, 5, 7, 6), 'z-': (0, 1, 3, 2), 'x+': (1, 3, 7, 5), 'x-': (0, 2, 6, 4), 'y+': (2, 3, 7, 6), 'y-': (0, 1, 5, 4)}
def box(mat, lo, hi, skip=''):
    lo, hi = [min(a, b) for a, b in zip(lo, hi)], [max(a, b) for a, b in zip(lo, hi)]; solid(mat, [(hi[0] if i & 1 else lo[0], hi[1] if i & 2 else lo[1], hi[2] if i & 4 else lo[2]) for i in range(8)], [f for k, f in BOXF.items() if k not in skip])
def bar(mat, a, b, w=.3, h=None, caps=False):
    a, b = V(a), V(b); d = (b - a).normalized(); s = d.cross(V((0, 1, 0))); s = V((1, 0, 0)) if s.length < 1e-3 else s.normalized(); u = s.cross(d); h = h or w; c = [s * (i * w / 2) + u * (j * h / 2) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    solid(mat, [a + q for q in c] + [b + q for q in c], [(i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4) for i in range(4)] + ([(0, 1, 2, 3), (4, 5, 6, 7)] if caps else []))
def tube(mat, pts, r, n=8, caps=False):
    p = [V(q) for q in pts]; rs = r if isinstance(r, (list, tuple)) else [r] * len(p); T = next(t for k, t in TILE.items() if mat.startswith(k)); rings, vs, d0 = [], [0], None
    for i, q in enumerate(p):
        d = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
        if d0 is None: s = d.cross(V((0, 1, 0))); s = V((1, 0, 0)) if s.length < .02 else s.normalized()
        else: s = (s - d * s.dot(d)).normalized()
        d0 = d; u = d.cross(s); rings.append([q + (s * math.cos(t) + u * math.sin(t)) * rs[i] for t in (2 * math.pi * k / n for k in range(n))]); vs.append(vs[-1] + (p[i] - p[i - 1]).length if i else 0)
    vs = vs[1:]; m = max(1, round(2 * math.pi * max(rs) / T)) if max(rs) > 1.2 else 2 * math.pi * max(rs) / T
    for i in range(len(p) - 1):
        for k in range(n):
            o = (k + 1) % n; face(mat, [rings[i][k], rings[i][o], rings[i + 1][o], rings[i + 1][k]], [(k / n * m, vs[i] / T), ((k + 1) / n * m, vs[i] / T), ((k + 1) / n * m, vs[i + 1] / T), (k / n * m, vs[i + 1] / T)])
    if caps: face(mat, rings[0][::-1]); face(mat, rings[-1])
def cyl(mat, x, z, y0, y1, r, n=20, r1=None): tube(mat, [(x, y0, z), (x, y1, z)], [r, r1 or r], n, True)
def pic(k, o, ux, uy, sub=None):       # a picture of the detail sheet: corner, along, up
    o, ux, uy = V(o), V(ux), V(uy); e = .012; a, b = k % 4 / 4, 1 - (k // 4 + 1) / 4; w = .25
    if sub is not None: a += sub % 2 * .125; b += (1 - sub // 2) * .125; w = .125
    face('Kit', [o, o + ux, o + ux + uy, o + uy], [(a + w * e, b + w * e), (a + w * (1 - e), b + w * e), (a + w * (1 - e), b + w * (1 - e)), (a + w * e, b + w * (1 - e))])
def rail(a, b, h=3.4, gap=5, mat='Steel_Yellow'):      # handrail
    a, b = V(a), V(b); n = max(1, round((b - a).length / gap)); up = V((0, 1, 0))
    for i in range(n + 1): p = a.lerp(b, i / n); bar(mat, p, p + up * h, .16)
    for k in (h, h * .55): bar(mat, a + up * k, b + up * k, .18 if k == h else .12)
    bar(mat, a + up * .25, b + up * .25, .08, .5)
def lattice(mat, a, b, w0, w1, step, r=.35, thin=.2):      # a square mast or boom
    a, b = V(a), V(b); d = (b - a).normalized(); s = d.cross(V((0, 1, 0))); s = V((1, 0, 0)) if s.length < 1e-3 else s.normalized(); u = s.cross(d); n = max(2, round((b - a).length / step)); C = lambda i: [a.lerp(b, i / n) + (s * p + u * q) * ((w0 + (w1 - w0) * i / n) / 2) for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for k in range(4): bar(mat, C(0)[k], C(n)[k], r)
    for i in range(n):
        c, e = C(i), C(i + 1)
        for k in range(4): o = (k + 1) % 4; bar(mat, c[k], c[o], thin); bar(mat, c[k] if (i + k) % 2 else c[o], e[o] if (i + k) % 2 else e[k], thin)
    e = C(n); [bar(mat, e[k], e[(k + 1) % 4], thin) for k in range(4)]
def lens(o, ux, uy, warm=True):      # what shines
    o, ux, uy = V(o), V(ux), V(uy); face('Glow_Warm' if warm else 'Glow_Red', [o, o + ux, o + ux + uy, o + uy], [(0, 0)] * 4)
def light(p, n, power=1.0, reach=34, warm=True): LAMPS.append([round(v, 2) for v in p] + [round(v, 2) for v in n] + [power, reach, int(warm)])

# ------------------------------------------------------------------ what is bolted to the walls
PAL = dict(A=['Steel_Orange', 'Steel_Grey', 'Steel_Yellow'], B=['Steel_Blue', 'Steel_Grey', 'Steel_White'], M=['Steel_Green', 'Steel_Grey', 'Steel_Red'], D=['Steel_White', 'Steel_Grey', 'Steel_Blue'], T=['Steel_Yellow', 'Steel_Grey', 'Steel_Orange'])
def district(x, y): return 'D' if y < 184 and x > 400 else 'A' if x < 372 and y < 470 else 'B' if x > 745 else 'T' if y > 440 else 'M'
SIGNS = [0]
def front(x0, y0, x1, y1, nx, ny, foot, slope):
    inside = foot is not None; n = V((nx, 0, ny)); a, b = V((X(x0), 0, Z(y0))), V((X(x1), 0, Z(y1))); u = V((0, 1, 0)).cross(n)      # u: to the right for who looks at the wall
    if (b - a).dot(u) < 0: a, b = b, a
    W = (b - a).length; u = (b - a) / W; up = V((0, 1, 0)); r = random.Random(int(x0 * 7 + y0 * 13 + x1 * 3 + nx * 5 + ny * 11)); k = district((x0 + x1) / 2 + nx * 9, (y0 + y1) / 2 + ny * 9); pal = PAL[k]
    P = lambda s, y, o=0.: a + u * s + up * y + n * o
    def slab(mat, s0, s1, h0, h1, o, skip=''): solid(mat, [P(s, y, d) for d in (0, o) for y in (h0, h1) for s in (s0, s1)], [(4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)])
    f = FL + (foot if inside else 0)
    if not inside:       # the outside: big frames, a belt, a boat now and then
        m = max(1, round(W / 18)); [slab('Steel_Dark', W * i / m - .5, W * i / m + .5, 0, TOP, .9) for i in range(m + 1)]; slab('Steel_Yellow', 0, W, 0, 1.2, 1.0); slab('Steel_Dark', 0, W, 13, 14, .7); return
    if W < 1.3: return
    high = TOP - f; slab('Steel_Dark', 0, W, f if not slope else f, f + .7, .14); slab('Steel_Dark', 0, W, TOP - .8, TOP, .4)
    if W > 9 and high > 12: rail(P(0, TOP, -.5), P(W, TOP, -.5))
    m = max(1, round(W / 11)); bw = W / m
    for i in range(m + 1): s = min(max(W * i / m, .45), W - .45); slab('Steel_Dark', s - .45, s + .45, f, TOP - .8, .38)
    if high > 16:       # pipes along the wall, high up
        q = r.randint(1, 3); y = f + 13.2
        for i in range(q): rr = r.choice([.35, .5, .65]); y += rr; tube(r.choice(pal), [P(.1, y, .95), P(W - .1, y, .95)], rr, 8); y += rr + .25
        [slab('Steel_Dark', W * (i + .5) / m - .15, W * (i + .5) / m + .15, f + 12.9, y, .5) for i in range(m)]
    for i in range(m):
        c = bw * (i + .5); room = bw - 1.4; kinds = ['vent', 'switch', 'pipes', 'plain', 'pipes', 'reel'] + (['door', 'door'] if not slope and room > 5 and foot in (0, 3, 6) else []) + (['window'] * 5 if k == 'D' else []) + (['sign'] if room > 4 else []); t = r.choice(kinds)
        if slope and t in ('switch', 'reel', 'pipes', 'plain'): t = 'vent'
        if room < 3: t = 'plain' if room < 2 or slope else 'pipes'
        if t == 'door':
            w, h = 4.3, 8.4; slab('Steel_Dark', c - w / 2 - .3, c + w / 2 + .3, f, f + h + .3, .16); pic(9, P(c - w / 2, f + .1, .19), u * w, up * h); slab('Steel_Dark', c - .7, c + .7, f + h + .7, f + h + 1.4, .5); lens(P(c - .6, f + h + .78, .52), u * 1.2, up * .5); light(P(c, f + h + 1.0, 1.2), n, .8, 22) if r.random() < .5 else None
        elif t == 'window': [pic(11, P(c + j * 3.6 - 1.5, f + 6.4, .10), u * 3, up * 3.2) for j in ((-1, 0, 1) if room > 9.5 else (-.5, .5) if room > 6.5 else (0,))]
        elif t == 'vent': w = min(5, room - .5); y = f + (8 if not slope else 10); slab('Steel_Grey', c - w / 2 - .2, c + w / 2 + .2, y - .2, y + 3.7, .22); pic(10, P(c - w / 2, y, .25), u * w, up * 3.5)
        elif t == 'switch':
            w = min(3.4, room - .4); slab('Steel_Grey', c - w / 2, c + w / 2, f + 2, f + 5.4, .5); pic(13, P(c - w / 2 + .1, f + 2.1, .53), u * (w - .2), up * 3.2); [tube('Steel_Dark', [P(c + j, f + 5.4, .25), P(c + j, f + 13, .25)], .14, 6) for j in (-.8, -.3, .2, .7)]
        elif t == 'pipes':
            z = c - min(room, 4.5) / 2 + .6
            while z < c + min(room, 4.5) / 2 - .3: rr = r.choice([.28, .4, .52]); tube(r.choice(pal), [P(z + rr, f, .62), P(z + rr, TOP - .8, .62)], rr, 8); z += 2 * rr + .3
            [slab('Steel_Dark', c - min(room, 4.5) / 2 + .4, c + min(room, 4.5) / 2, f + y, f + y + .3, .8) for y in (3.4, 9.5) if f + y < TOP - 2]
        elif t == 'reel': slab('Steel_Red', c - 1.3, c + 1.3, f + 2.2, f + 5, .55); pic(12, P(c - 1, f + 5.5, .06), u * 2, up * 2, 1)
        elif t == 'sign': SIGNS[0] += 1; slab('Steel_Dark', c - 1.75, c + 1.75, f + 5.4, f + 8.9, .10); pic(12, P(c - 1.6, f + 5.55, .13), u * 3.2, up * 3.2, SIGNS[0] % 3)
for f in D['fronts']: front(*f)
for x0, y0, x1, y1 in L.PILLARS:      # the pillars get bands of warning paint and collars
    a, b, c, d = X(x0), X(x1), Z(y0), Z(y1); f = FL + (L.DAIS if x1 < 300 else L.LINK if x1 < 400 else 0)
    for y, h, o, m in ((f, .8, .14, 'Steel_Dark'), (f + 10, .6, .25, 'Steel_Dark'), (TOP - 1, 1, .4, 'Steel_Dark')): box(m, (a - o, y, c - o), (b + o, y + h, d + o))
    for (o, u, w) in (((a, 0, d + .05), (1, 0, 0), b - a), ((b, 0, c - .05), (-1, 0, 0), b - a), ((b + .05, 0, d), (0, 0, -1), d - c), ((a - .05, 0, c), (0, 0, 1), d - c)):
        n = max(1, round(w / 3)); [pic(8, V(o) + V((0, f + 5.6, 0)) + V(u) * (w * i / n), V(u) * (w / n), (0, 2.6, 0)) for i in range(n)]
    for i in range(3): bar('Steel_Dark', (a + (b - a) * (i + .5) / 3, TOP, (c + d) / 2), (a + (b - a) * (i + .5) / 3, TOP + 7, (c + d) / 2), .5)
for *r, base in L.OPEN:       # over the low walls: a handrail and two pipes along the top
    a, b, c, d = X(r[0]), X(r[2]), Z(r[1]), Z(r[3]); y = FL + base + L.BULWARK; wide = b - a > d - c
    out_ = (1 if r[0] > 556 else -1) if not wide else (1 if r[1] > 322 else -1); m = (a + b) / 2 + out_ * ((b - a) / 2 - .5) if not wide else 0; q = (c + d) / 2 + out_ * ((d - c) / 2 - .5) if wide else 0
    p0, p1 = ((a, y, q), (b, y, q)) if wide else ((m, y, c), (m, y, d)); rail(p0, p1, 2.4)
    for k in (1.6, 2.9): e = V((0, .45, -out_ * k)) if wide else V((-out_ * k, .45, 0)); tube('Steel_Grey' if k < 2 else 'Steel_Red', [V(p0) + e, V(p1) + e], .42, 8)
    for e in (p0, p1): box('Steel_Dark', (e[0] - .7, y - .2, e[2] - .7), (e[0] + .7, TOP, e[2] + .7))
    bar('Steel_Dark', (p0[0], TOP - .5, p0[2]), (p1[0], TOP - .5, p1[2]), 1.0, 1.2)
    for i in range(1, 3): e = V(p0).lerp(V(p1), i / 3); box('Steel_Dark', (e.x - .5, TOP - 2, e.z - .5), (e.x + .5, TOP - 1, e.z + .5)); lens((e.x - .4, TOP - 2.02, e.z - .4), (.8, 0, 0), (0, 0, .8)); 
    e = V(p0).lerp(V(p1), .5); light((e.x, TOP - 3, e.z), (0, -1, 0), 1.1, 40)

# ------------------------------------------------------------------ ways between the walls, high over the lanes
def over(x0, y0, x1, y1, y=22.5):
    a, b = V((X(x0), y, Z(y0))), V((X(x1), y, Z(y1))); d = (b - a).normalized(); s = d.cross(V((0, 1, 0)))
    for k in (-1.8, 1.8): bar('Steel_Dark', a + s * k, b + s * k, .5, .9); bar('Steel_Dark', a + s * k + V((0, 3, 0)), b + s * k + V((0, 3, 0)), .35)
    n = max(2, round((b - a).length / 4))
    for i in range(n): p, q = a.lerp(b, i / n), a.lerp(b, (i + 1) / n); [bar('Steel_Dark', p + s * k + V((0, 3 * (i % 2), 0)), q + s * k + V((0, 3 * ((i + 1) % 2), 0)), .22) for k in (-1.8, 1.8)]; bar('Steel_Dark', p - s * 1.8, p + s * 1.8, .3)
    for k, m, r in ((-1.0, 'Steel_Red', .5), (.1, 'Steel_Grey', .4), (1.0, 'Steel_Yellow', .45)): tube(m, [a + s * k + V((0, .9, 0)), b + s * k + V((0, .9, 0))], r, 8)
for o in ((447, 232, 517, 232), (300, 184, 300, 184), (589, 200, 621, 200), (400, 412, 341, 412), (609, 455, 491, 455), (841, 375, 885.5, 375), (570, 498, 570, 498), (480, 490, 480, 524), (640, 490, 640, 524), (415, 285, 382, 285), (492, 340, 621, 340), (236, 330, 276, 330), (769, 292, 906, 292)):
    if o[0] != o[2] or o[1] != o[3]: over(*o)

# ------------------------------------------------------------------ under the deck: girders, legs, the walkway and the cables
def cut(lo, hi, spans):
    out = []
    for a, b in sorted(spans):
        if out and a <= out[-1][1] + .1: out[-1][1] = max(out[-1][1], b)
        else: out.append([a, b])
    return [(max(a, lo), min(b, hi)) for a, b in out if min(b, hi) - max(a, lo) > 2]
for i in range(24):
    x = 172 + i * 34; [box('Steel_Dark', (X(x) - .5, -3.2, Z(a)), (X(x) + .5, 0, Z(b)), 'y+') for a, b in cut(0, 700, [(r[1], r[3]) for r in D['under'] if r[0] < x < r[2]])]
for i in range(14):
    y = 62 + i * 41; [box('Steel_Grey', (X(a), -2.2, Z(y) - .4), (X(b), 0, Z(y) + .4), 'y+') for a, b in cut(0, 1200, [(r[0], r[2]) for r in D['under'] if r[1] < y < r[3]])]
SEA = -58; LEGS = [(215, 245), (470, 178), (650, 178), (865, 245), (262, 385), (420, 520), (690, 520), (835, 372)]
for x, y in LEGS:
    cyl('Steel_Orange', X(x), Z(y), -92, -3, 13, 24); tube('Steel_Dark', [(X(x), -7, Z(y)), (X(x), -5.5, Z(y))], 13.6, 24, True); tube('Steel_Yellow', [(X(x), SEA + 14, Z(y)), (X(x), SEA + 15.5, Z(y))], 13.5, 24, True)
    for k in range(4): t = k * math.pi / 2 + .5; c, s = math.cos(t) * 13.7, math.sin(t) * 13.7; bar('Steel_Yellow', (X(x) + c, SEA - 12, Z(y) + s), (X(x) + c, -4, Z(y) + s), .9)
for i, j in ((0, 1), (1, 2), (2, 3), (0, 4), (4, 5), (5, 6), (6, 7), (7, 3), (4, 7), (1, 5), (2, 6)):
    a, b = LEGS[i], LEGS[j]; A, B_ = V((X(a[0]), 0, Z(a[1]))), V((X(b[0]), 0, Z(b[1]))); tube('Steel_Orange', [A + V((0, -28, 0)), B_ + V((0, -28, 0))], 3.2, 12); tube('Steel_Orange', [A + V((0, -28, 0)), B_ + V((0, SEA + 4, 0))], 2.1, 10); tube('Steel_Orange', [A + V((0, SEA + 4, 0)), B_ + V((0, -28, 0))], 2.1, 10)
for k in range(9): x = 640 + k * 9; tube('Steel_Dark', [(X(x), -90, Z(405 + (k % 3) * 9)), (X(x), 0, Z(405 + (k % 3) * 9))], 1.0, 8)      # the well pipes, under the derrick
W_ = FL + L.DOWN
for x0, y0, x1, y1, base in L.EDGES:
    if abs(x1 - x0) + abs(y1 - y0) < 3 or y0 >= 494 and x0 >= 156 and x1 <= 200 and base == L.DOWN or x0 >= 798 and x1 <= 850 and base == L.DOWN: continue
    rail((X(x0), FL + base, Z(y0)), (X(x1), FL + base, Z(y1)))
for (x0, x1, ya, yb, h0, h1) in ((156, 200, 494, 516, L.DOWN, 0), (798, 850, 478, 500, L.DOWN, L.LINK)):
    for y in (ya, yb): rail((X(x0), FL + h0, Z(y)), (X(x1), FL + h1, Z(y))); bar('Steel_Dark', (X(x0), FL + h0 - .5, Z(y)), (X(x1), FL + h1 - .5, Z(y)), .5, 1.6)
    n = round((x1 - x0) * S / 1.05)
    for i in range(n): t = (i + .5) / n; p = V((X(x0 + (x1 - x0) * t), FL + h0 + (h1 - h0) * t + .06, 0)); bar('Steel_Yellow' if i % 4 == 0 else 'Steel_Dark', p + V((0, 0, Z(ya) + .4)), p + V((0, 0, Z(yb) - .4)), .22, .12)
for *r, base in L.DECKS:      # frames under the platforms
    a, b, c, d = X(r[0]), X(r[2]), Z(r[1]), Z(r[3]); y = FL + base - .8
    for z in (c, d): bar('Steel_Dark', (a, y - .4, z), (b, y - .4, z), .6, 1.6)
    n = max(1, round((b - a) / 9)); [bar('Steel_Dark', (a + (b - a) * i / n, y - .5, c), (a + (b - a) * i / n, y - .5, d), .4, .9) for i in range(n + 1)]
for i in range(16):       # frames under the girders that the cables run through; a lamp at every other one
    x = 172 + i * 34 + 68
    if x > 742: break
    for y in (439, 465): bar('Steel_Dark', (X(x), -3.9, Z(y)), (X(x), -1, Z(y)), .4)
    bar('Steel_Dark', (X(x), -3.6, Z(439)), (X(x), -3.6, Z(465)), .5, .7)
    if i % 2 == 0: box('Steel_Dark', (X(x) - 1.2, -4.7, Z(452) - .35), (X(x) + 1.2, -4, Z(452) + .35)); lens((X(x) - 1.1, -4.72, Z(452) - .28), (2.2, 0, 0), (0, 0, .56)); light((X(x), -5.5, Z(452)), (0, -1, 0), 1.3, 36)
for name, a, b in L.CABLES:
    p, q = V((X(a[0]), FL + L.DOWN + a[2], Z(a[1]))), V((X(b[0]), FL + L.DOWN + b[2], Z(b[1]))); d = (q - p).normalized(); tube('Steel_Dark', [p - d * 2.4, q + d * 2.4], .13, 6)
    for e, s in ((p - d * 2.4, 1), (q + d * 2.4, -1)):       # a frame with the wheel the cable runs over, at both ends
        for k in (-1.7, 1.7): bar('Steel_Yellow', (e.x - s * 1.0, W_, e.z + k), (e.x, e.y + 1.0, e.z + k * .55), .5); bar('Steel_Yellow', (e.x + s * 1.2, W_, e.z + k), (e.x, e.y + 1.0, e.z + k * .55), .4)
        tube('Steel_Red', [(e.x, e.y - .1, e.z - .25), (e.x, e.y - .1, e.z + .25)], 1.0, 14, True); bar('Steel_Dark', (e.x, e.y + .9, e.z - 1.3), (e.x, e.y + .9, e.z + 1.3), .5, caps=True); bar('Steel_Dark', (e.x, e.y - .1, e.z - 1.1), (e.x, e.y - .1, e.z + 1.1), .3)
for e, s in ((172, -1), (743, 1)): [pic(8, (min(X(e), X(e) + s * 1.6), W_ + .07, Z(441.5) + k * 6.3), (0, 0, 6.3), (1.6, 0, 0)) for k in (0, 1)]      # stripes where the platforms end over the sea
def mast(x, z, y, n): bar('Steel_Dark', (x, y, z), (x, y + 11, z), .4); box('Steel_Dark', (x - .8, y + 10.6, z - .5), (x + .8, y + 11.4, z + .5)); lens((x - .7, y + 10.58, z - .4), (1.4, 0, 0), (0, 0, .8)); light((x, y + 10, z), n, 1.5, 44)
mast(X(121.5), Z(514), W_, (0, -1, 0)); mast(X(202), Z(518.5), FL, (0, -1, 0)); mast(X(878), Z(498), FL + 3, (0, -1, 0)); mast(X(796), Z(498), W_, (0, -1, 0))
for x, y in ((138, 472), (150, 452), (786, 452), (765, 468)):      # lamps under the roofs of the pockets
    f = W_ + L.CEILING; box('Steel_Dark', (X(x) - 1.2, f - .5, Z(y) - .4), (X(x) + 1.2, f, Z(y) + .4)); lens((X(x) - 1.1, f - .52, Z(y) - .32), (2.2, 0, 0), (0, 0, .64)); light((X(x), f - 1.3, Z(y)), (0, -1, 0), 1.0, 26)
for x0, x1, y in ((121.5, 134, 481.5), (759.5, 772, 473.5)):      # their way in: a striped frame, and the sign beside it
    f = W_ + L.CEILING; a, b, z = X(x0), X(x1), Z(y); pic(8, (a, f - 2, z + .06), (b - a, 0, 0), (0, 2, 0)); box('Steel_Dark', (a - .2, f - 2.2, z - .3), (b + .2, f, z + .05), 'y-'); pic(12, (b + 1, W_ + 5, z + .06), (3.4, 0, 0), (0, 3.4, 0), 3)
    for x in (a, b): box('Steel_Yellow', (x - .25, W_, z - 1.9), (x + .25, f - 2, z + .25))
# the doorways to the ziplines: a yellow frame, stripes and the sign, on the side people come from
for (x0, x1, y, f, n, u) in ((Z(494), Z(516), X(236), 1, V((1, 0, 0)), V((0, 0, -1))), (X(850), X(872), Z(431), 4, V((0, 0, -1)), V((-1, 0, 0)))):
    side = lambda s, h, o: (V((y, 0, s)) if abs(n.x) else V((s, 0, y))) + V((0, h, 0)) + n * o
    for s, k in ((x0, -1), (x1, 1)): solid('Steel_Yellow', [side(s + q, h, o) for o in (0, .45) for h in (f, f + 12) for q in (0, k * 1.0)], [(4, 5, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5), (2, 3, 7, 6)])
    solid('Steel_Dark', [side(s, h, o) for o in (0, .5) for h in (f + 11.2, f + 16) for s in (x0 - 1, x1 + 1)], [(4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)])
    m = (x0 + x1) / 2; o = side(m, f + 11.5, .55); pic(12, o - u * 2, u * 4, (0, 4, 0), 3); [pic(8, o + u * k - u * 2.1, u * 4.2, (0, 4, 0)) for k in (-4.4, 4.4)]; light(side(m, f + 10, 4), (0, -1, 0), 1.2, 26)

# ------------------------------------------------------------------ what stands on the rig
FAR[0] = True
def container(x, z, y, turn, tint, w=20, h=8.5, d=8):
    lx, lz = (w, d) if not turn else (d, w); box('Corr_' + tint, (x - lx / 2, y, z - lz / 2), (x + lx / 2, y + h, z + lz / 2), 'y-')
    for i in (-1, 1):
        for j in (-1, 1): box('Steel_' + ('Dark' if tint == 'White' else tint), (x + i * lx / 2 - .4, y, z + j * lz / 2 - .4), (x + i * lx / 2 + .4, y + h + .1, z + j * lz / 2 + .4))
def sphere(mat, c, r, n=14):
    pts = [(c[0], c[1] + r * math.sin(t), c[2]) for t in (math.pi * (i / 8 - .5) for i in range(9))]; tube(mat, pts, [max(.02, r * math.cos(math.pi * (i / 8 - .5))) for i in range(9)], n)
def tank(x, z, y, r, h, tint): cyl('Steel_' + tint, x, z, y, y + h, r, 20); tube('Steel_' + tint, [(x, y + h, z), (x, y + h + r * .35, z)], [r, r * .4], 20, True); [tube('Steel_Dark', [(x, y + h * k, z), (x, y + h * k + .5, z)], r + .2, 20) for k in (.3, .65)]; ring(x, z, y + h, r)
def ring(x, z, y, r, n=10): q = [V((x + r * math.cos(2 * math.pi * i / n), y, z + r * math.sin(2 * math.pi * i / n))) for i in range(n + 1)]; [rail(a, b, 3, 9) for a, b in zip(q, q[1:])]
def vessel(x0, x1, y, z, r, tint, turn=False): p = lambda t: (t, y, z) if not turn else (z, y, t); e = r * .6; tube('Steel_' + tint, [p(x0 - e), p(x0 - e * .4), p(x0), p(x1), p(x1 + e * .4), p(x1 + e)], [r * .3, r * .85, r, r, r * .85, r * .3], 16, True); [box('Steel_Dark', (V(p(t)) - V((1, r, 1)) * 1.0), V(p(t)) + V((1, -r * .5, 1))) for t in (x0 + 2, x1 - 2)]
# the derrick, over the big block beside mid
dx, dz, H0, H1 = X(745), Z(360), 48, 172
for i in (-1, 1):
    for j in (-1, 1): bar('Steel_Orange', (dx + i * 17, TOP, dz + j * 17), (dx + i * 15, H0, dz + j * 15), 2.2); bar('Steel_Orange', (dx + i * 17, TOP, dz + j * 17), (dx - i * 15, H0, dz + j * 15), .9); bar('Steel_Orange', (dx + i * 17, TOP, dz + j * 17), (dx + i * 15, H0, dz - j * 15), .9)
box('Steel_Dark', (dx - 20, H0, dz - 20), (dx + 20, H0 + 2, dz + 20)); [rail((dx + a, H0 + 2, dz + b), (dx + c, H0 + 2, dz + d)) for a, b, c, d in ((-20, -20, 20, -20), (20, -20, 20, 20), (20, 20, -20, 20), (-20, 20, -20, -20))]
lattice('Steel_White', (dx, H0 + 2, dz), (dx, H1 - 22, dz), 26, 10, 12, 1.0, .5); lattice('Steel_Red', (dx, H1 - 22, dz), (dx, H1, dz), 10, 7, 9, .9, .45); box('Steel_Red', (dx - 6, H1, dz - 6), (dx + 6, H1 + 1.2, dz + 6)); [rail((dx + a, H1 + 1.2, dz + b), (dx + c, H1 + 1.2, dz + d)) for a, b, c, d in ((-6, -6, 6, -6), (6, -6, 6, 6), (6, 6, -6, 6), (-6, 6, -6, -6))]
for i in (-1, 1): box('Corr_White', (dx + i * 13 - .3, H0 + 2, dz - 13.5), (dx + i * 13 + .3, H0 + 17, dz + 13.5)); box('Corr_Blue', (dx - 12.4, H0 + 50, dz + i * 10.6 - .3), (dx + 12.4, H0 + 64, dz + i * 10.6 + .3)); box('Corr_Blue', (dx + i * 10.6 - .3, H0 + 50, dz - 10.6), (dx + i * 10.6 + .3, H0 + 64, dz + 10.6))
tube('Steel_Dark', [(dx, H0, dz), (dx, H0 + 92, dz)], .7, 8); box('Steel_Yellow', (dx - 2.5, H0 + 84, dz - 1.6), (dx + 2.5, H0 + 94, dz + 1.6)); [bar('Steel_Dark', (dx + k, H0 + 94, dz), (dx + k, H1, dz), .2) for k in (-1.5, -.5, .5, 1.5)]
lens((dx - .8, H1 + 5, dz), (1.6, 0, 0), (0, 1.6, 0), False); lens((dx + .8, H1 + 5, dz), (-1.6, 0, 0), (0, 1.6, 0), False); bar('Steel_Dark', (dx, H1 + 1, dz), (dx, H1 + 5, dz), .4); LAMPS.append([round(dx, 2), H1 + 6, round(dz, 2), 0, 1, 0, 2, 60, 0])
for i in range(5): lens((dx - 9 + i * 4, H0 + 20.1 + i * 14, dz + 13 - i * 1.05), (1.4, 0, 0), (0, .7, 0))
# cranes
def crane(x, z, y0, y1, turn, lift, boom, far_=False):
    cyl('Steel_Orange', x, z, y0, y1, 4.2, 18); cyl('Steel_Dark', x, z, y1, y1 + 1.5, 5.6, 18); d = V((math.cos(turn), 0, math.sin(turn))); s = V((-d.z, 0, d.x)); o = V((x, y1 + 1.5, z)); M_ = lambda f, u, r: o + d * f + V((0, u, 0)) + s * r
    solid('Steel_Red', [M_(f, u, r) for u in (0, 9) for r in (-4.5, 4.5) for f in (-9, 3)], list(BOXF.values())); solid('Steel_White', [M_(f, u, r) for u in (1, 8) for r in (4.6, 8.6) for f in (-1, 5)], list(BOXF.values())); face('Kit', [M_(5.05, 3.5, 5), M_(5.05, 3.5, 8.2), M_(5.05, 7.2, 8.2), M_(5.05, 7.2, 5)][::-1], [(.76, .26), (.99, .26), (.99, .49), (.76, .49)][::-1])
    a = M_(4, 2, 0); e = a + d * (boom * math.cos(lift)) + V((0, boom * math.sin(lift), 0)); n = 5
    for i in range(n): lattice('Steel_Red' if i % 2 == 0 else 'Steel_White', a.lerp(e, i / n), a.lerp(e, (i + 1) / n), 5 - i * .55, 5 - (i + 1) * .55, 6, .55, .28)
    t = M_(-7, 26, 0); [bar('Steel_Red', M_(f, 9, r), t + s * (r * .4), .7) for f in (-8, 1) for r in (-4, 4)]; [bar('Steel_Dark', t + s * k, e + s * k * .4, .22) for k in (-1.4, 1.4)]; [bar('Steel_Dark', t + s * k, M_(-8, 9, k), .22) for k in (-1.4, 1.4)]
    bar('Steel_Dark', e, e - V((0, 38, 0)), .18); box('Steel_Yellow', e - V((1, 41, 1)), e - V((-1, 38, -1))); ring(x, z, y1 + 1.5, 7.2, 8)
crane(X(312), Z(362), TOP, 66, math.radians(205), math.radians(48), 105); crane(X(668), Z(188), TOP, 74, math.radians(-38), math.radians(35), 120); crane(X(925), Z(350), -30, 58, math.radians(35), math.radians(62), 100)
bar('Steel_Orange', (X(925), -10, Z(350)), (X(893), -1, Z(350)), 2.4); bar('Steel_Orange', (X(925), 14, Z(350)), (X(893), 14, Z(350)), 2.4)
# the crew's quarters by the defenders, with the bridge on top
def quarters(x0, y0, x1, y1, floors, tint='White'):
    a, b, c, d = X(x0), X(x1), Z(y0), Z(y1)
    for i in range(floors):
        y = TOP + i * 11; e = i * 1.5; box('Corr_' + tint, (a + e, y, c + e), (b - e, y + 10.2, d - e), 'y-'); box('Steel_Grey', (a + e - .9, y + 10.2, c + e - .9), (b - e + .9, y + 11, d - e + .9)); [rail(p, q) for p, q in (((a + e, y + 11, c + e), (b - e, y + 11, c + e)), ((a + e, y + 11, d - e), (b - e, y + 11, d - e)))] if i == floors - 1 else None
        n = int((b - a - 2 * e) // 6)
        for k in range(n):
            x = a + e + (b - a - 2 * e) * (k + .5) / n; pic(11, (x - 1.7, y + 3.6, d - e + .08), (3.4, 0, 0), (0, 3.8, 0)); pic(11, (x + 1.7, y + 3.6, c + e - .08), (-3.4, 0, 0), (0, 3.8, 0))
    return TOP + floors * 11
q = quarters(449, 168, 587, 194, 3); 
for i, x in enumerate((475, 520, 556)): cyl('Steel_Grey', X(x), Z(181), q, q + 4, 1.4, 10); sphere('Steel_White', (X(x), q + 8 - i, Z(181)), 5 - i)
lattice('Steel_Red', (X(578), q, Z(181)), (X(578), q + 40, Z(181)), 4, 1.6, 5, .35, .2); quarters(740, 159, 779, 182, 1, 'Blue')
# the helideck, out over the sea
hx, hz, hy = X(440), Z(48), 56; oc = [(hx + 38 * math.cos(math.pi * (k + .5) / 4), hz + 38 * math.sin(math.pi * (k + .5) / 4)) for k in range(8)]; face('Deck_Green', [(x, hy, z) for x, z in oc[::-1]]); face('Steel_Dark', [(x, hy - 1.5, z) for x, z in oc]); [face('Steel_White', [(a[0], hy - 1.5, a[1]), (b[0], hy - 1.5, b[1]), (b[0], hy, b[1]), (a[0], hy, a[1])][::-1]) for a, b in zip(oc, oc[1:] + oc[:1])]
for r0, r1, m in ((26, 27.5, 'Steel_White'), (12, 13.2, 'Steel_Yellow')): [face(m, [(hx + r * math.cos(t), hy + .08, hz + r * math.sin(t)) for r, t in ((r1, t0), (r0, t0), (r0, t1), (r1, t1))]) for t0, t1 in ((2 * math.pi * k / 28, 2 * math.pi * (k + 1) / 28) for k in range(28))]
for a in ((-5, 0, 1.6, 14), (5, 0, 1.6, 14), (0, 0, 10, 1.6)): x, z, w, h = a; face('Steel_White', [(hx + x - w / 2, hy + .1, hz + z + h / 2), (hx + x + w / 2, hy + .1, hz + z + h / 2), (hx + x + w / 2, hy + .1, hz + z - h / 2), (hx + x - w / 2, hy + .1, hz + z - h / 2)])
for a, b in zip(oc, oc[1:] + oc[:1]):       # the safety net round it
    c = V((hx, 0, hz)); p, r_ = V((a[0], hy - .5, a[1])), V((b[0], hy - .5, b[1])); o = lambda v: v + (v - V((hx, v.y, hz))).normalized() * 4 + V((0, .8, 0)); bar('Steel_Dark', o(p), o(r_), .3); [bar('Steel_Dark', p.lerp(r_, i / 5), o(p).lerp(o(r_), i / 5), .2) for i in range(6)]
for x, z in ((X(410), Z(110)), (X(470), Z(118)), (X(440), Z(112))): bar('Steel_Orange', (x, 4, z), (hx + (x - hx) * .5, hy - 1.5, hz + 14), 1.6); bar('Steel_Orange', (x, 24, z), (hx + (x - hx) * 1.2, hy - 1.5, hz - 14), 1.2)
# the flare, out to the south-east
fa, fb = V((X(735), TOP - 4, Z(530))), V((X(735) + 105, 112, Z(530) + 105)); lattice('Steel_Grey', fa, fb, 9, 3, 8, .7, .35); tube('Steel_Red', [fa, fb + V((2, 3, 2)), fb + V((3, 9, 3))], .8, 8); LAMPS.append([round(fb.x + 3, 2), round(fb.y + 10, 2), round(fb.z + 3, 2), 0, 1, 0, 9, 60, 2])
# machinery and stores on the blocks
tank(X(298), Z(462), TOP, 8, 26, 'White'); tank(X(325), Z(480), TOP, 6, 20, 'Grey'); tank(X(325), Z(446), TOP, 6, 32, 'White')
for i, (x, y, t, l, c) in enumerate(((425, 440, 0, 0, 'Red'), (460, 440, 0, 0, 'Blue'), (425, 456, 0, 0, 'White'), (460, 456, 0, 0, 'Green'), (425, 472, 0, 0, 'Orange'), (425, 440, 0, 1, 'Blue'), (425, 456, 0, 1, 'Orange'), (460, 456, 0, 1, 'Red'), (355, 330, 0, 0, 'Orange'), (400, 350, 0, 0, 'Blue'), (425, 372, 1, 0, 'White'), (400, 366, 0, 0, 'Red'), (400, 350, 0, 1, 'White'), (640, 350, 1, 0, 'Red'), (656, 350, 1, 0, 'White'), (640, 350, 1, 1, 'Blue'), (640, 420, 1, 0, 'Green'), (662, 430, 1, 0, 'Orange'), (820, 345, 1, 0, 'White'), (804, 345, 1, 0, 'Red'), (820, 345, 1, 1, 'Blue'), (500, 386, 0, 0, 'Green'))): container(X(x), Z(y), TOP + l * 8.6, t, c)
vessel(X(428), X(500), TOP + 8, Z(252), 6, 'White'); vessel(X(428), X(500), TOP + 8, Z(276), 6, 'Grey'); vessel(X(560), X(612), TOP + 5, Z(246), 3.6, 'Green'); vessel(X(690), X(716), TOP + 6, Z(420), 5, 'White') if False else None
for i in range(3): x, z = X(440 + i * 22), Z(296); cyl('Steel_Grey', x, z, TOP, TOP + 40, 2.2, 12); tube('Steel_Dark', [(x, TOP + 38, z), (x, TOP + 41, z)], 2.6, 12); lattice('Steel_Dark', (x, TOP, z + 4), (x, TOP + 34, z + 4), 2, 2, 5, .25, .15) if i == 1 else None
for i in range(3): x, z = X(640 + i * 20), Z(200); box('Steel_White', (x - 5, TOP, z - 5), (x + 5, TOP + 14, z + 5), 'y-'); cyl('Steel_Dark', x, z, TOP + 14, TOP + 44, 2.4, 12)
box('Steel_Dark', (X(700), TOP, Z(388)), (X(835), TOP + 1, Z(394)), 'y-')
for i in range(12): tube('Steel_Grey' if i % 3 else 'Steel_Orange', [(X(790), TOP + 1 + (i // 6) * 1.3, Z(340) + (i % 6) * 1.35), (X(837), TOP + 1 + (i // 6) * 1.3, Z(340) + (i % 6) * 1.35)], .6, 6, True)
# lifeboats on the outer walls
for x, z, t in ((X(395), Z(108) - 9, 0), (X(610) + 24, Z(80), 1), (X(907) + 6, Z(190), 1), (X(152) - 8, Z(225), 1)):
    y = 14; p = lambda k: (x + k, y, z) if not t else (x, y, z + k); tube('Steel_Orange', [p(k) for k in (-11, -9.5, -6, 6, 9.5, 11)], [.5, 2.6, 3.9, 3.9, 2.6, .5], 14, True); box('Steel_White', V(p(-4)) + V((-1.8, 3, -1.8)), V(p(4)) + V((1.8, 5, 1.8)))
    for k in (-7, 7): bar('Steel_White', V(p(k)) + V((0, 12, 0)), V(p(k)) + V((0, 3.4, 0)), .25); bar('Steel_White', V(p(k)) + V((0, 12, 0)), (V((p(k)[0], TOP, Z(122))) if not t and z < Z(122) else V((p(k)[0] - math.copysign(12, x), 26, p(k)[2]))), .9)
# far off: another rig, and a supply ship
def ship(o, s): hull = [(-60, 0), (-60, 11), (30, 11), (46, 18), (62, 19), (50, 0)]; P = lambda x, y, z: o + V((x, y, z)) * s; [face('Steel_Blue', q) for q in ([P(x, y, 10) for x, y in hull][::-1], [P(x, y, -10) for x, y in hull])]; [face('Steel_Red' if i == 5 else 'Steel_Grey', [P(*a, -10), P(*b, -10), P(*b, 10), P(*a, 10)]) for i, (a, b) in enumerate(zip(hull, hull[1:] + hull[:1]))]; box('Steel_White', P(14, 11, -8), P(36, 34, 8)); box('Steel_White', P(18, 34, -7), P(32, 42, 7)); bar('Steel_White', P(25, 42, 0), P(25, 62, 0), .9 * s); [lens(P(16 + i * 5, 37, 8.1), V((2.5, 0, 0)) * s, V((0, 2.5, 0)) * s) for i in range(3)]
ship(V((-520, SEA + 2, 560)), 1.0); o = V((640, SEA, -760)); [cyl('Steel_Orange', o.x + a * 45, o.z + b * 35, SEA - 20, SEA + 55, 9, 10) for a in (-1, 1) for b in (-1, 1)]; box('Steel_Grey', o + V((-70, 55, -55)), o + V((70, 78, 55))); box('Corr_White', o + V((-60, 78, -40)), o + V((-15, 104, 40))); lattice('Steel_White', o + V((20, 78, 0)), o + V((20, 190, 0)), 26, 8, 16, 1.6, .9); [lens(o + V((-65 + i * 18, 66, 55.2)), (5, 0, 0), (0, 3, 0)) for i in range(8)]

# ------------------------------------------------------------------ the sea: the same waves as tex.py paints
def waves(u, v, rr=[0]):
    if not rr[0]: import numpy as np; q = np.random.default_rng(71); rr[0] = [(kx, ky, a, q.uniform(0, 6.28)) for kx, ky, a in ((3, 1, 3.6), (2, 2, 2.6), (4, 0, 2.2), (5, 2, 1.7), (4, -2, 1.5), (7, 1, 1.05), (6, 4, .9), (9, -2, .65), (10, 4, .55), (13, 3, .4), (12, -5, .35), (17, 6, .24), (19, -3, .2))]
    return sum(a * (math.sin(t) + .22 * math.sin(2 * t + 1.57)) for a, t in ((a, 2 * math.pi * (kx * u + ky * v) + p) for kx, ky, a, p in rr[0]))
def sea(name, half, step, hole):
    n = round(2 * half / step); b = bins.setdefault((name, 'Sea'), ([], [], [])); H = {}
    g = lambda i, j: H.setdefault((i, j), waves(i * step / 512, j * step / 512))
    for i in range(-n // 2, n // 2):
        for j in range(-n // 2, n // 2):
            if max(abs(i + .5), abs(j + .5)) * step < hole: continue
            c = [(i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j)]; k = len(b[0]); b[0].extend((x * step, g(x, y), y * step) for x, y in c); b[1].append((k, k + 1, k + 2, k + 3)); b[2].extend((x * step / 512, -y * step / 512) for x, y in c)
sea('S1', 512, 12.8, 0); sea('S2', 1024 - 12.8, 25.6, 512)

# ------------------------------------------------------------------ out
for c in list(bpy.data.objects): bpy.data.objects.remove(c)
col_ = bpy.data.collections.new('RIG'); bpy.context.scene.collection.children.link(col_); B = lambda p: (p[0], -p[2], p[1]); import bmesh
TINT = dict(Orange=(.86, .27, .10), Yellow=(.88, .62, .10), White=(.92, .93, .92), Dark=(.23, .25, .27), Grey=(.58, .61, .63), Blue=(.18, .36, .55), Red=(.66, .14, .10), Green=(.25, .47, .37)); tris = 0
def material(m):
    if m in bpy.data.materials: return bpy.data.materials[m]
    g = bpy.data.materials.new(m); g.use_nodes = True; nt = g.node_tree; b = nt.nodes['Principled BSDF']; src, _, t = m.partition('_')
    if src == 'Glow': b.inputs['Emission Color'].default_value = (1, .7, .35, 1) if t == 'Warm' else (1, .1, .05, 1); b.inputs['Emission Strength'].default_value = 6; return g
    i = nt.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(HERE + 'tex/' + src + '_Color.png'); x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; c = TINT.get(t, (1, 1, 1)); x.inputs[7].default_value = (*[v ** 2.2 for v in c], 1); nt.links.new(i.outputs[0], x.inputs[6]); nt.links.new(x.outputs[2], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .5; return g
for (z, m), (v, f, uv) in sorted(bins.items()):
    me = bpy.data.meshes.new(z); me.from_pydata([B(p) for p in v], [], f); l = me.uv_layers.new(name='UVMap'); l.data.foreach_set('uv', [c for u in uv for c in u]); me.materials.append(material(m)); q = bmesh.new(); q.from_mesh(me); bmesh.ops.remove_doubles(q, verts=q.verts, dist=.0008); bmesh.ops.triangulate(q, faces=[p for p in q.faces if len(p.verts) > 4]); q.to_mesh(me); q.free()
    for p in me.polygons: p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(38)); o = bpy.data.objects.new(z + '_' + m, me); col_.objects.link(o); n = sum(len(p.vertices) - 2 for p in me.polygons); tris += n
    if n > 9000: print('BIG', o.name, n)
json.dump(LAMPS, open(HERE + 'lamps.json', 'w')); print('TRIS', tris, 'MESHES', len(bins), 'LAMPS', len(LAMPS)); bpy.ops.wm.save_as_mainfile(filepath=HERE + 'rig.blend')
