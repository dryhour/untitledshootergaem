# The marks a knife leaves on walls, all in one picture (KnifeCuts_Color / _Normal / _Rough). Greyscale: the game tints each
# with the surface's own colour (EffectsController.slash). Eight long cuts lie one under the other, 96 pixels each, running
# left (where the blade goes in) to right (where it leaves): stone, stone, wood, wood, metal, metal, glass, cloth or sand.
# Under them four stabs, 256 pixels square: stone, wood, metal, cloth or sand.
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex"); SS = 2; W = 1024
rgb = np.full((W, W), .8); alpha = np.zeros((W, W)); high = np.zeros((W, W)); rough = np.full((W, W), .85)

def fbm(h, w, sy, sx, seed, octs=4):
    """noise with blobs sy by sx pixels, 0 to 1"""
    r = np.random.default_rng(seed); out = np.zeros((h, w)); amp = 1
    for o in range(octs):
        out += amp * gaussian_filter(r.standard_normal((h, w)), (sy / 2 ** o, sx / 2 ** o), mode="wrap") * np.sqrt(sy * sx) / 2 ** o; amp *= .55
    lo, hi = np.percentile(out, (1, 99)); return np.clip((out - lo) / (hi - lo), 0, 1)
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def line(n, s, seed): return fbm(1, n, .5, s, seed, 3)[0] * 2 - 1

def put(y0, x0, c, a, hgt, ro):
    f = lambda q: q.reshape(q.shape[0] // SS, SS, q.shape[1] // SS, SS).mean((1, 3))
    c, a2, hgt, ro = f(c * a), f(a), f(hgt), f(ro); H, L = a2.shape; s = np.s_[y0:y0 + H, x0:x0 + L]
    rgb[s] = np.where(a2 > .004, c / np.maximum(a2, .004), .8); alpha[s] = a2; high[s] = hgt; rough[s] = ro

def mark(kind, h, w, seed, stab=False):
    y, x = np.mgrid[0:h, 0:w].astype(float); t = x[0] / w; px = SS
    if stab:       # the blade goes straight in: a short slit, wide in the middle
        d = np.clip(1 - np.abs((t - .5) / .30) ** 2.2, 0, 1); wide = dict(stone=8, wood=7, metal=5, cloth=5)[kind] * px * d ** .8 * (1 + .18 * line(w, 9 * px, seed))
        mid = h / 2 + line(w, 40 * px, seed + 1) * 3 * px
    else:          # in at once, then lighter and lighter until it only skips over the surface
        skip = step(.35, .6, fbm(1, w, .5, 14 * px, seed + 2, 2)[0]); late = step(.68, .97, t)
        d = step(.015, .07, t) * (1 - step(.45, .985, t) * .8) * (1 - late * (1 - skip)) * step(.99, .93, t) * (.88 + .12 * line(w, 30 * px, seed + 3))
        wide = dict(stone=5.2, wood=4.2, metal=2.3, glass=1.7, cloth=4.6)[kind] * px * np.clip(d, 0, 1) ** .75 * (1 + .22 * line(w, 10 * px, seed))
        mid = h * .56 - np.sin(np.pi * t) * 9 * px + line(w, 160 * px, seed + 1) * 1.6 * px + line(w, 14 * px, seed + 4) * (.5 if kind in ("metal", "glass") else 1.0) * px
    d = np.clip(d, 0, 1); off = y - mid; e = np.abs(off) / np.maximum(wide, .35 * px)
    groove = np.clip(1 - e, 0, 1); inside = step(1.12, .8, e) * (d > .02); gr = fbm(h, w, 1.2 * px, 1.2 * px, seed + 5)
    fine = fbm(h, w, .7 * px, 60 * px, seed + 6, 2)     # streaks the way the blade went
    if kind == "stone":
        flake = fbm(h, w, 5 * px, 7 * px, seed + 7, 4); near = np.exp(-(np.abs(off) - wide).clip(0) / (np.maximum(wide, 1) * (1.15 if stab else .85) + 1.5 * px)); f = near * d ** .4 + (flake - .5) * 1.0
        chip = step(.66, .74, f) * (d > .06); facet = fbm(h, w, 3 * px, 4 * px, seed + 8, 3)
        dust = np.exp(-(off / (13 * px)) ** 2) * d ** .5 * step(.3, .8, fbm(h, w, 7 * px, 18 * px, seed + 9)) * .30
        hgt = -np.maximum(groove * 1.0 * d, chip * (.22 + .22 * facet)) * 7; c = .80 + .20 * facet; c = np.where(chip > .5, .74 + .26 * facet + (gr - .5) * .16, c)
        c = c * (1 - inside * (.42 + .42 * groove)) + inside * (fine - .5) * .12; a = np.maximum.reduce([inside, chip * .93, dust]); ro = np.full_like(a, .95)
    elif kind == "wood":
        fib = fbm(h, w, .8 * px, 26 * px, seed + 7, 3); lift = fbm(h, w, 1.6 * px, 20 * px, seed + 8, 3)
        tear = step(.60, .70, np.exp(-(np.abs(off) - wide).clip(0) / (np.maximum(wide, 1) * .75 + px)) * d ** .4 + (lift - .5) * .95) * (d > .05)
        hgt = -groove * d * 6 + tear * (1 - inside) * (fib - .35) * 3.2; c = .82 + .18 * fib; c = c * (1 - inside * (.30 + .50 * groove)) + inside * (fine - .5) * .28
        a = np.maximum(inside, tear * (.65 + .35 * fib)); ro = np.full_like(a, .9)
    elif kind == "metal":
        burr = np.exp(-((e - 1.15) / .33) ** 2) * d; graze = step(.74, .92, fine) * np.exp(-(off / (8 * px)) ** 2) * d * (fbm(h, w, 5 * px, 60 * px, seed + 9) > .42) * .55
        hgt = -groove * d * 4 + burr * 2.2; c = .80 + .20 * fine; c = c * (1 - .72 * step(.45, .95, groove) * d); c = np.where(burr > .35, np.maximum(c, .95), c)
        a = np.maximum.reduce([inside, burr * .9, graze]); ro = .22 + .25 * gr
        if stab: dent = np.exp(-(np.hypot(off, (x - w / 2) * .55) / (26 * px)) ** 2); hgt -= dent * 5; a = np.maximum(a, dent * .35 * (1 - inside)); c = np.where((inside < .5) & (burr < .3), .62, c)
    elif kind == "glass":
        shell = fbm(h, w, 4 * px, 5 * px, seed + 7); near = np.exp(-(np.abs(off) - wide).clip(0) / (3.2 * px)); chip = step(.80, .86, near * d ** .4 + (shell - .5) * .85) * (d > .08)
        hgt = -np.maximum(groove * d, chip * .4 * shell) * 4; c = .86 + .14 * gr; a = np.maximum(inside * (.75 + .25 * gr), chip * (.35 + .35 * shell)); ro = .3 + .4 * a
    else:          # cloth, leather, sand: it closes up again, dark inside, a soft raised edge, threads across it
        thr = fbm(h, w, 9 * px, .8 * px, seed + 7, 2); fray = step(.72, .84, np.exp(-(np.abs(off) - wide).clip(0) / (4 * px)) * d ** .4 + (thr - .5) * .75) * (d > .06) * (1 - inside)
        lip = np.exp(-((e - 1.4) / .5) ** 2) * d; hgt = -groove * d * 6 + lip * 2; c = np.full_like(off, .72) + fray * .22; c = c * (1 - inside * (.55 + .35 * groove))
        a = np.maximum.reduce([inside * .96, fray * .6, lip * .28]); ro = np.full_like(a, .97)
    edge = np.minimum(step(0, 5 * px, y), step(h, h - 5 * px, y)) * np.minimum(step(0, 4 * px, x), step(w, w - 4 * px, x))
    return np.clip(c, 0, 1), np.clip(a * edge, 0, 1), hgt * edge * px * .5, np.clip(ro, 0, 1)

for i, k in enumerate(["stone", "stone", "wood", "wood", "metal", "metal", "glass", "cloth"]): put(i * 96, 0, *mark(k, 96 * SS, W * SS, 100 + i * 31))
for i, k in enumerate(["stone", "wood", "metal", "cloth"]): put(768, i * 256, *mark(k, 256 * SS, 256 * SS, 500 + i * 31, True))
gy, gx = np.gradient(gaussian_filter(high, .5)); n = np.dstack([-gx * 1.1, gy * 1.1, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
S8 = lambda q: (np.clip(q, 0, 1) * 255 + .5).astype("uint8")
Image.fromarray(S8(np.dstack([rgb, rgb, rgb, alpha]))).save(os.path.join(T, "KnifeCuts_Color.png"))
Image.fromarray(S8(n * .5 + .5)).save(os.path.join(T, "KnifeCuts_Normal.png")); Image.fromarray(S8(rough)).save(os.path.join(T, "KnifeCuts_Rough.png"))
