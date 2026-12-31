"""python3 plan.py : plan.png, and in studs: size, leaks, walks from both spawns, what can be seen from them, the longest views."""
import math, os, sys, heapq
import numpy as np
from PIL import Image, ImageDraw
H = os.path.dirname(os.path.abspath(__file__)) + '/'; sys.path.insert(0, H)
import layout as L
W, Q = 1120, 660; S = .55; STEP = .005
def raster(fn):
    im = Image.new('L', (W, Q), 0); fn(ImageDraw.Draw(im)); return np.array(im) > 0
def walls(d):
    for w in L.WALLS: d.rectangle((w[0], w[1], w[2] - 1, w[3] - 1), fill=255)
    for g in L.GLASS: d.rectangle((g[0], g[1], g[2] - 1, g[3] - 1), fill=255)
    for a, b, k, s, _ in L.DIAGONALS: d.polygon(L.diagonal(a, b, k, s), fill=255)
solid = raster(walls)
play = np.zeros_like(solid); st = [(int(L.SPAWNS[0][2]), int(L.SPAWNS[0][1]))]; play[st[0]] = 1
while st:
    y, x = st.pop()
    for b, a in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
        if 0 <= a < W and 0 <= b < Q and not solid[b, a] and not play[b, a]: play[b, a] = 1; st.append((b, a))
print('leak' if play[5, 5] else 'closed', 'floor pixels', play.sum(), 'studs2', round(play.sum() * S * S), 'holes nobody gets to', int((~solid & ~play)[70:575, 295:810].sum()))
fl = np.zeros_like(solid)
for a, b, c, d in L.FLOORS: fl[b:d, a:c] = 1
print('no floor under', int((play & ~fl).sum()), 'floors on each other', any(max(p[0], q[0]) < min(p[2], q[2]) and max(p[1], q[1]) < min(p[3], q[3]) for i, p in enumerate(L.FLOORS) for q in L.FLOORS[:i]))
LV = {0: 1., 1: 2.5, 2: 9., 3: 11.}
h = np.full((Q, W), 1.)
for r in L.RAISED: h[r[1]:r[3], r[0]:r[2]] = LV[r[4]]
for x0, y0, x1, y1, a, b, hi in L.RAMPS:
    if hi == 'S': h[y0:y1, x0:x1] = (LV[a] + (LV[b] - LV[a]) * (np.arange(y1 - y0) + .5) / (y1 - y0))[:, None]
    else: h[y0:y1, x0:x1] = (LV[a] + (LV[b] - LV[a]) * (np.arange(x1 - x0) + .5) / (x1 - x0))[None, :]
box = np.zeros_like(solid)
for b in L.BOXES:
    x0, y0, x1, y1, n, m, l, hh, two = b; w, d = (x1 - x0) / n, (y1 - y0) / m
    for i in range(n):
        for j in range(m): ys, ye, xs, xe = round(y0 + j * d), round(y0 + (j + 1) * d), round(x0 + i * w), round(x0 + (i + 1) * w); h[ys:ye, xs:xe] = LV[l] + hh * (2 if (i, j) in two else 1); box[ys:ye, xs:xe] = 1
# walking: a body 2 studs round, steps of 1.6 up at most (4 with a jump, counted a bit dearer)
fat = solid.copy()
for _ in range(3): f = fat.copy(); f[1:] |= fat[:-1]; f[:-1] |= fat[1:]; f[:, 1:] |= fat[:, :-1]; f[:, :-1] |= fat[:, 1:]; fat = f
def walk(src):
    D = np.full((Q, W), 1e9); s = (int(src[1]), int(src[0])); D[s] = 0; q = [(0., s)]
    while q:
        d, (y, x) = heapq.heappop(q)
        if d > D[y, x]: continue
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1), (1, 2), (2, 1), (-1, 2), (-2, 1), (1, -2), (2, -1), (-1, -2), (-2, -1)):
            b, a = y + dy, x + dx
            if fat[b, a] or not play[b, a]: continue
            up = h[b, a] - h[y, x]
            if up > 4.01: continue
            e = d + math.hypot(dy, dx) * S + (3 if up > 1.6 else 0)
            if e < D[b, a]: D[b, a] = e; heapq.heappush(q, (e, (b, a)))
    return D
C = {n: ((a + c) / 2, (b + d) / 2) for n, a, b, c, d in L.SITES if n != 'Site'}; C['platform'] = (590, 242); C['mid'] = (556, 310); C['window'] = (388, 170); C['A Back'] = (326, 130); C['A Main'] = (326, 262); C['B Main'] = (782, 345)
WD = {}
for n, x, y in L.SPAWNS: D = WD[n] = walk((x, y)); print(n, {k: round(float(D[int(v[1]), int(v[0])])) for k, v in C.items()})
a, d = L.SPAWNS[1], L.SPAWNS[0]; print('spawn to spawn', round(math.dist(a[1:], d[1:]) * S), 'by foot', round(float(WD['AttackerSpawn'][d[2], d[1]])))
xs = [w[0] for w in L.WALLS] + [w[2] for w in L.WALLS]; ys = [w[1] for w in L.WALLS + L.GLASS] + [w[3] for w in L.WALLS + L.GLASS]; print('size', (max(xs) - min(xs)) * S, 'x', (max(ys) - min(ys)) * S)
def view(x, y, eye=4.6):       # what someone standing there sees of people (their head) on the floor
    out = np.zeros_like(solid); o = h[int(y), int(x)] + eye
    for t in np.arange(0, 2 * math.pi, STEP):
        c, s = math.cos(t), math.sin(t); m = -9.
        for r in range(1, 700):
            a, b = int(x + c * r), int(y + s * r)
            if solid[b, a]: break
            g = (h[b, a] - o) / r
            if (h[b, a] + 5 - o) / r > m: out[b, a] = 1
            if g > m: m = g
    return out
pads = {}
for n, x, y in L.SPAWNS:
    v = np.zeros_like(solid)
    for i in (-12, 0, 12):
        for j in (-12, 0, 12): v |= view(x + i, y + j)
    pads[n] = v
    print(n, 'sees of', {k + str(i): round(float(v[b:d, a:c].mean()), 2) for i, (k, a, b, c, d) in enumerate(L.SITES)}, 'other pad', bool(v[[int(q[2]) for q in L.SPAWNS if q[0] != n][0], [int(q[1]) for q in L.SPAWNS if q[0] != n][0]]))
if 'far' not in sys.argv: L_ = 1
far = []
for y in range(70, 575, 20):
    for x in range(296, 812, 20):
        if play[y, x]:
            v = view(x, y); yy, xx = np.nonzero(v); r = np.hypot(yy - y, xx - x); k = int(r.argmax()); far.append((round(float(r[k]) * S), (x, y), (int(xx[k]), int(yy[k]))))
print('longest views', sorted(far, reverse=True)[:12]); print('median longest', sorted(far)[len(far) // 2][0])
im = Image.new('RGB', (W, Q), (255, 255, 255)); p = np.array(im); p[solid] = (127, 127, 127); p[play & (h > 1.01)] = (190, 170, 140); p[play & (h > 8)] = (110, 90, 70)
for n, a, b, c, d in L.SITES: m = np.zeros_like(solid); m[b:d, a:c] = 1; p[m & play] = (237, 90, 90) if a < 557 else (90, 162, 232)
p[box] = (185, 122, 87); im = Image.fromarray(p); g = ImageDraw.Draw(im)
for n, x, y in L.SPAWNS: g.rectangle((x - 12, y - 12, x + 12, y + 12), fill=(34, 177, 76))
for t, a, b in L.BARRIERS: g.line((*a, *b), fill=(220, 0, 200) if t[0] == 'A' else (0, 60, 255), width=2)
for n, x, y in L.CALLOUTS: g.text((x, y), n, fill=(0, 0, 0), anchor='mm')
im.crop((280, 50, 830, 595)).resize((1100, 1090), 0).save(H + 'plan.png')
if 'views' in sys.argv:
    for n, v in pads.items(): q = p.copy(); q[v] = (q[v] * .5 + np.array((255, 230, 0)) * .5).astype('uint8'); Image.fromarray(q).crop((280, 50, 830, 595)).save(H + f'view_{n}.png')
# the buy phase: with the barriers up, where can each side get to (climbing up to 4), and are its buying places in there
wall = solid.copy(); im2 = Image.new('L', (W, Q), 0); g = ImageDraw.Draw(im2)
for _, a, b in L.BARRIERS: g.line((*a, *b), fill=255, width=7)
shut = solid | (np.array(im2) > 0)
for n, x, y in L.SPAWNS:
    got = np.zeros_like(solid); got[y, x] = 1; st = [(y, x)]
    while st:
        b, a = st.pop()
        for d, c in ((b + 1, a), (b - 1, a), (b, a + 1), (b, a - 1)):
            if not shut[d, c] and play[d, c] and not got[d, c] and h[d, c] - h[b, a] < 4.01: got[d, c] = 1; st.append((d, c))
    side = n[:8]; ar = [q[1:] for q in L.AREAS if side.startswith(q[0][:7])]; m = np.zeros_like(solid)
    for q in ar: m[q[1]:q[3], q[0]:q[2]] = 1
    print(n, 'shut in with', {c[0] for c in L.CALLOUTS if got[c[2], c[1]]}, round(float(got.sum() * S * S)), 'studs2; buying places outside it', int((m & play & ~got & ~shut).sum()))
