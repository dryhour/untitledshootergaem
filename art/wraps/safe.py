# Versions of three wraps without crosses, stars in circles, sun wheels or square spirals. All tile.
#   Bloodstone Curse: the pack's own thorn vines, with blood-drop gems painted over every star diamond.
#   Astral Compass:   new drawing, dials with a single slanted needle, orbits and constellations of round stars.
#   Sun Temple:       new drawing, plain sun discs ringed with beads between stepped gold terraces.
# Usage: python3 safe.py <folder with the pack's Bloodstone_Curse_C/_N/_E.png> [wrap ...]
# Writes ColorMap, NormalMap (OpenGL) and LuminanceMap (glow) into a folder per wrap next to this file.
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt

N, S = 1024, 3
here = os.path.dirname(os.path.abspath(__file__))
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N


def noise(cells, seed):  # smooth, tiling, -1 to 1
    r = np.random.default_rng(seed).uniform(-1, 1, (cells, cells)).astype(np.float32)
    x, y = xx * cells, yy * cells
    i, j = x.astype(int), y.astype(int)
    f, g = x - i, y - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    a, b = r[j % cells, i % cells], r[j % cells, (i + 1) % cells]
    c, d = r[(j + 1) % cells, i % cells], r[(j + 1) % cells, (i + 1) % cells]
    return (a + (b - a) * f) * (1 - g) + (c + (d - c) * f) * g


def fbm(cells, seed, octaves=5):
    return sum(noise(cells * 2**o, seed + o) * 0.5**o for o in range(octaves)) / 2


def blur(a, s):
    return gaussian_filter(a, s, mode="wrap")


def rgb(*c):
    return np.array(c, np.float32) / 255


def over(base, color, mask):
    return base * (1 - mask[..., None]) + color * mask[..., None]


def normals(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def save(name, color, normal, shine):
    for file, data in (("ColorMap", color), ("NormalMap", normal * 0.5 + 0.5), ("LuminanceMap", shine)):
        Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{here}/{name}/{file}.png", optimize=True)


class Layer:  # shapes in tile units (0 to 1), drawn again on the other side where they cross an edge
    def __init__(self):
        self.im = Image.new("L", (N * S, N * S), 0)
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, fill=255):
        xs, ys = [p[0] for p in pts], [p[1] for p in pts]
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                if max(xs) + ox > 0 and min(xs) + ox < 1 and max(ys) + oy > 0 and min(ys) + oy < 1:
                    self.d.polygon([((x + ox) * N * S, (y + oy) * N * S) for x, y in pts], fill=fill)

    def disc(self, x, y, r, fill=255):
        n = max(24, int(r * 1400))
        self.poly([(x + r * math.cos(2 * math.pi * k / n), y + r * math.sin(2 * math.pi * k / n)) for k in range(n)], fill)

    def ring(self, x, y, r, w, a0=0.0, a1=360.0, squash=1.0, turn=0.0):
        n = max(8, int(abs(a1 - a0) / 2))
        t, c, s = [math.radians(a0 + (a1 - a0) * k / n) for k in range(n + 1)], math.cos(math.radians(turn)), math.sin(math.radians(turn))
        at = lambda q, a: (x + q * math.cos(a) * c - q * squash * math.sin(a) * s, y + q * math.cos(a) * s + q * squash * math.sin(a) * c)
        for a, b in zip(t, t[1:]):
            b += 0.004
            self.poly([at(r + w / 2, a), at(r + w / 2, b), at(r - w / 2, b), at(r - w / 2, a)])

    def line(self, a, b, w):
        dx, dy = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dy)
        nx, ny = -dy / l * w / 2, dx / l * w / 2
        self.poly([(a[0] + nx, a[1] + ny), (b[0] + nx, b[1] + ny), (b[0] - nx, b[1] - ny), (a[0] - nx, a[1] - ny)])

    def get(self):
        return np.asarray(self.im.resize((N, N), Image.BOX), np.float32) / 255


def bloodstone(src):
    C, NM, E = (np.asarray(Image.open(f"{src}/Bloodstone_Curse_{k}.png").convert("RGB"), np.float32) / 255 for k in "CNE")
    E = E.mean(-1)
    # the four-pointed star in the corner: put back what the pattern has there half a tile further along
    corner = np.zeros((N, N), np.float32)
    corner[np.ix_(np.arange(-14, 118) % N, np.arange(-10, 92) % N)] = 1
    corner = blur(corner, 2)
    C, NM = over(C, np.roll(C, -512, 1), corner), over(NM, np.roll(NM, -512, 1), corner)
    E = E * (1 - corner) + np.roll(E, -512, 1) * corner
    # every diamond in the art: middle and half size, in pixels
    gems = [(278, 158, 52, 77), (789, 160, 46, 74), (297, 446, 43, 64), (809, 446, 43, 64), (278, 671, 46, 78), (789, 671, 53, 79), (297, 958, 43, 64), (809, 958, 43, 64),
            (64, 256, 37, 58), (577, 256, 38, 58), (474, 43, 37, 58), (987, 43, 37, 58), (474, 555, 37, 58), (987, 555, 37, 58), (64, 767, 37, 58), (577, 767, 38, 58),
            (138, 53, 13, 28), (650, 51, 13, 24), (345, 99, 13, 21), (857, 99, 13, 21), (452, 333, 18, 30), (964, 333, 18, 30), (190, 451, 14, 23), (701, 451, 14, 23),
            (138, 565, 13, 25), (650, 565, 13, 25), (345, 611, 13, 22), (857, 611, 13, 22), (452, 848, 18, 32), (964, 848, 18, 32), (190, 963, 14, 23), (701, 963, 14, 23)]
    px, py = xx * N, yy * N
    wrap = lambda d: (d + N / 2) % N - N / 2
    hole = np.zeros((N, N), bool)
    for x, y, w, h in gems:
        hole |= np.abs(wrap(px - x)) / (w + 9) + np.abs(wrap(py - y)) / (h + 13) < 1
    # plain cloth to fill the holes: the art's own ground colour, blurred, with its grain
    lum = C.max(-1)
    ground = (lum < 0.30) & ~hole
    weight = blur(ground.astype(np.float32), 14) + 1e-4
    cloth = np.stack([blur(C[..., k] * ground, 14) for k in range(3)], -1) / weight[..., None]
    grain = (fbm(90, 11, 3) * 0.30 + fbm(16, 21, 4) * 0.35)[..., None]
    soft = blur(hole.astype(np.float32), 1.6)
    C = over(C, cloth * (1 + grain), soft)
    NM = over(NM, rgb(128, 128, 255), soft)
    E = E * (1 - soft)
    height = np.zeros((N, N), np.float32)
    for x, y, w, h in gems:
        w, h = w * 0.74, h * 0.80
        u, v = wrap(px - x) / w, wrap(py - y) / h  # a drop: a point at the top, round at the bottom
        t = np.clip((v + 1) / 2, 0, 1)
        half = np.sqrt(np.clip(t, 0, 1)) ** 1.9 * np.sqrt(np.clip(1 - t**3.2, 0, 1)) * 1.12
        inside = (np.abs(u) < half) & (np.abs(v) < 1)
        x0, y0, m = int(x), int(y), int(max(w, h) + 14)
        iy, ix = np.arange(y0 - m, y0 + m) % N, np.arange(x0 - m, x0 + m) % N
        box = np.ix_(iy, ix)
        d = gaussian_filter(distance_transform_edt(inside[box]) - distance_transform_edt(~inside[box]), 1.0)
        rim_w = 5.5 if w > 20 else 2.6
        body, core = np.clip(d + 0.5, 0, 1), np.clip(d - rim_w + 0.5, 0, 1)
        deep = np.clip((d - rim_w) / (w * 0.8), 0, 1)
        U, V = u[box], v[box]
        red = rgb(92, 6, 16) + (rgb(214, 24, 38) - rgb(92, 6, 16)) * (np.clip(0.35 + V * 0.75, 0, 1) * 0.75 + deep * 0.25)[..., None]
        shine = np.exp(-(((U + 0.30) / 0.13) ** 2 + ((V - 0.22) / 0.24) ** 2)) * core * (w > 20)
        bone = rgb(206, 166, 122) * (1 + fbm(60, 31, 3)[box] * 0.5)[..., None]
        shadow = blur(np.roll(body, 5, 0), 4) * (1 - body)
        c = C[box] * (1 - 0.45 * shadow)[..., None]
        c = over(over(c, bone, body), red, core)
        C[box] = over(c, rgb(255, 214, 200), shine * 0.75)
        E[box] = np.maximum(E[box] * (1 - body), np.maximum((body - core) * 0.92, core * np.clip(V * 0.5 + 0.1, 0, 0.5) + shine * 0.5))
        height[box] = np.maximum(height[box], np.clip(d / rim_w, 0, 1) * 1.2 + np.sqrt(deep) * 3)
    g = normals(blur(height, 1.0), 0.5)
    NM = NM * 2 - 1
    NM[..., :2] += g[..., :2] * 0.9
    NM /= np.linalg.norm(NM, axis=-1, keepdims=True)
    save("Bloodstone_Curse", C, NM, E)


def astral():
    copper, violet, dots, faint, ticks = Layer(), Layer(), Layer(), Layer(), Layer()
    for x, y, r, a in ((0.25, 0.22, 0.155, 62), (0.75, 0.72, 0.155, -28), (0.77, 0.20, 0.095, 118), (0.23, 0.74, 0.095, 24), (0.455, 0.63, 0.07, 80)):  # dials
        copper.ring(x, y, r, 0.0075)
        copper.ring(x, y, r * 0.84, 0.0035)
        for k in range(60):  # small marks all the way round, none longer than another
            b = 2 * math.pi * (k + 0.5) / 60
            ticks.line((x + r * 0.87 * math.cos(b), y + r * 0.87 * math.sin(b)), (x + r * 0.955 * math.cos(b), y + r * 0.955 * math.sin(b)), 0.0024)
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        L, W = r * 0.76, r * 0.17
        copper.poly([(x + L * c, y + L * s), (x - W * s, y + W * c), (x + W * s, y - W * c)])  # one needle, half copper, half violet
        violet.poly([(x - L * c, y - L * s), (x - W * s, y + W * c), (x + W * s, y - W * c)])
        dots.disc(x, y, r * 0.085)
    for x, y, r, q, t in ((0.25, 0.22, 0.215, 0.42, 20), (0.75, 0.72, 0.215, 0.42, -24)):  # slanted orbits passing behind the big dials
        faint.ring(x, y, r * 1.12, 0.0032, 0, 360, q, t)
        for a, b in ((8, 0.013), (196, 0.009)):
            c, s, e = math.cos(math.radians(t)), math.sin(math.radians(t)), math.radians(a)
            dots.disc(x + r * 1.12 * (math.cos(e) * c - q * math.sin(e) * s), y + r * 1.12 * (math.cos(e) * s + q * math.sin(e) * c), b)
    chains = [[(0.53, 0.045), (0.575, 0.12), (0.548, 0.205), (0.60, 0.285), (0.575, 0.375), (0.65, 0.425)],
              [(0.03, 0.545), (0.075, 0.62), (0.048, 0.705), (0.10, 0.785), (0.075, 0.875), (0.15, 0.925)],
              [(0.80, 0.375), (0.865, 0.42), (0.93, 0.395), (0.985, 0.455)], [(0.30, 0.895), (0.365, 0.94), (0.43, 0.915), (0.485, 0.975)],
              [(0.33, 0.48), (0.40, 0.445), (0.455, 0.50)], [(0.83, 0.98), (0.90, 0.945), (0.955, 1.00)],
              [(0.575, 0.495), (0.64, 0.525), (0.70, 0.495)], [(0.545, 0.90), (0.60, 0.945), (0.67, 0.93), (0.73, 0.975)]]
    for ch in chains:  # constellations: bent chains of round stars
        for a, b in zip(ch, ch[1:]):
            faint.line(a, b, 0.0026)
        for k, p in enumerate(ch):
            dots.disc(*p, 0.0085 if k % 2 else 0.0055)
    rnd = np.random.default_rng(8)
    dust = Layer()
    for _ in range(150):
        dust.disc(*rnd.uniform(0, 1, 2), rnd.uniform(0.0009, 0.0021))
    big = Layer()  # nothing of the background shows through the dials
    dials = ((0.25, 0.22, 0.155), (0.75, 0.72, 0.155), (0.77, 0.20, 0.095), (0.23, 0.74, 0.095), (0.455, 0.63, 0.07))
    for x, y, r in dials:
        big.disc(x, y, r)
    cu, vi, do, fa, du, bg = copper.get(), violet.get(), dots.get(), faint.get(), dust.get(), big.get()
    marks = Layer()
    for x, y, r in dials:
        marks.disc(x, y, r * 0.86)
    inside = marks.get()
    fa, du = np.maximum(fa * (1 - bg), ticks.get()), du * (1 - bg)
    do = np.maximum(do * (1 - bg), do * inside)
    cloud, grain = fbm(4, 70), fbm(110, 80, 3)
    base = rgb(43, 14, 52) + (rgb(104, 34, 120) - rgb(43, 14, 52)) * np.clip(cloud * 1.3 + 0.28, 0, 1)[..., None] ** 1.5
    base = base * (1 + grain * 0.35)[..., None]
    base = over(base, rgb(30, 9, 40) * (1 + grain * 0.3)[..., None], bg * 0.72)
    solid = np.clip(cu + vi + do + fa, 0, 1)
    base *= (1 - 0.5 * blur(np.roll(solid, 3, 0), 4))[..., None]
    metal = rgb(226, 158, 120) * (1 + fbm(70, 90, 3) * 0.55 + fbm(6, 95) * 0.25)[..., None]
    color = over(base, metal * 0.86, fa)
    color = over(color, rgb(150, 58, 176) * (1 + grain * 0.5)[..., None], vi)
    color = over(over(over(color, metal, cu), rgb(248, 196, 160), do), rgb(236, 206, 240), du)
    height = blur(np.maximum.reduce([cu, vi, do, fa * 0.6]), 1.3)
    save("Astral_Compass", color, normals(height, 1.5), np.clip(cu * 0.82 + do + fa * 0.5 + vi * 0.35 + du * 0.8, 0, 1) * (1 + fbm(40, 99, 3) * 0.4))


def temple():
    gold, orange, line = Layer(), Layer(), Layer()
    steps = 5  # each terrace climbs from under one sun to over the next in this many steps
    lo, hi = 0.186, 0.066

    def terrace(row, shift, w, layer, inset):
        x0 = 0.25 * (row % 2)
        xs = [0.052 + 0.0365 * k for k in range(steps)]
        ys = [lo + (hi - lo) * k / steps for k in range(steps + 1)]
        for n in (-1, 0, 1, 2):
            for side in (-1, 1):
                c, at, y = x0 + 0.5 * n, 0.0, 0.25 * row + shift
                for k in range(steps + 1):
                    end = xs[k] + inset if k < steps else 0.25
                    a, b = sorted((c + side * (at - w / 2 if k else 0), c + side * (end + w / 2 if k < steps else 0.25)))
                    layer.poly([(a, y + ys[k] - w / 2), (b, y + ys[k] - w / 2), (b, y + ys[k] + w / 2), (a, y + ys[k] + w / 2)])
                    if k < steps:
                        e = c + side * end
                        layer.poly([(e - w / 2, y + ys[k + 1] - w / 2), (e + w / 2, y + ys[k + 1] - w / 2), (e + w / 2, y + ys[k] + w / 2), (e - w / 2, y + ys[k] + w / 2)])
                    at = end
    for row in range(-1, 5):
        terrace(row, 0.0, 0.0185, gold, 0.0)
        terrace(row, -0.0235, 0.0075, orange, -0.0165)
    suns, hot, cut = Layer(), Layer(), Layer()
    for row in range(4):
        for n in range(2):
            x, y = 0.25 * (row % 2) + 0.5 * n, 0.25 * row
            hot.disc(x, y, 0.040)
            suns.ring(x, y, 0.0565, 0.015)
            suns.ring(x, y, 0.0775, 0.0055)
            for k in range(22):  # beads, not rays
                a = 2 * math.pi * (k + 0.5) / 22
                suns.disc(x + 0.0965 * math.cos(a), y + 0.0965 * math.sin(a), 0.0082)
            for k, half in enumerate((0.030, 0.056, 0.082)):  # a small stepped pyramid between two suns
                t = y - 0.041 + 0.0245 * k
                orange.poly([(x + 0.25 - half, t), (x + 0.25 + half, t), (x + 0.25 + half, t + 0.0185), (x + 0.25 - half, t + 0.0185)])
    go, orr, su, ho = gold.get(), orange.get(), suns.get(), hot.get()
    go = np.maximum(go, su)
    orr = np.maximum(orr * (1 - go), ho)
    grain, wear = fbm(100, 40, 3), fbm(12, 50, 5)
    base = rgb(70, 36, 22) * (1 + grain * 0.5 + wear * 0.45)[..., None]
    solid = np.clip(go + orr, 0, 1)
    base *= (1 - 0.6 * blur(np.roll(solid, 4, 0), 4))[..., None]
    edge = lambda m, s: np.clip(blur(m, s) * 2 - 1, 0, 1) ** 0.6  # darker towards the edge of each piece
    g = rgb(236, 158, 22) * (0.62 + 0.46 * edge(go, 3.5) + grain * 0.42 + wear * 0.38)[..., None]
    o = rgb(206, 92, 14) * (0.60 + 0.50 * edge(orr, 5) + grain * 0.42 + wear * 0.38)[..., None]
    lift = blur(np.maximum(go, orr * 0.8), 1.4)
    light = np.clip((np.roll(lift, -2, 0) - np.roll(lift, 2, 0)), -1, 1)  # lit from above
    color = over(over(base, o, orr), g, go) * (1 + light * 0.35)[..., None]
    shine = go * np.clip(0.70 + wear * 1.3, 0.12, 1) + orr * np.clip(0.30 + wear * 0.6, 0.05, 0.6)
    save("Sun_Temple", color, normals(lift + (grain * 0.10 + wear * 0.12) * solid, 2.0), shine)


todo = sys.argv[2:] or ["bloodstone", "astral", "temple"]
for t in todo:
    {"bloodstone": lambda: bloodstone(sys.argv[1]), "astral": astral, "temple": temple}[t]()
