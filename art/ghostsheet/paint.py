"""Ghost_Sheet's pictures, painted on the unrolled sheet: u goes round it (0 the front), v from the crown (0) to the hem (1)."""
import numpy as np; from PIL import Image; from scipy.ndimage import map_coordinates, gaussian_filter
from shape import *
T = 1024; rng = np.random.default_rng(5)
p = load(); R, S, _ = p.shape
vv, uu = np.meshgrid(((np.arange(T) + .5) / T - .004) / .985, (np.arange(T) + .5) / T, indexing="ij")
vv = vv.clip(0, 1)
def up(g, order=3):
    g = np.concatenate([g[:, -4:], g, g[:, :5]], 1)
    return map_coordinates(g, [vv * (R - 1), uu * S + 4], order=order, mode="nearest")
P = np.stack([up(p[..., i]) for i in range(3)], 2)
N = normals(p); N = np.stack([up(N[..., i]) for i in range(3)], 2); N /= np.linalg.norm(N, axis=2, keepdims=True)
# how far a place stands out of the folds round it: ridges catch the light, valleys are deep blue
rad = np.hypot(p[..., 0], p[..., 1] - .1); out = np.zeros_like(rad)
for s, w in ((2.2, 1.0), (5, .9), (10, .6)): out += w * (rad - gaussian_filter(rad, (1.5, s), mode=("nearest", "wrap")))
out /= (np.abs(out).mean(1, keepdims=True) * .6 + .04); out *= smooth(3, 18, np.arange(R))[:, None]
fold = up(np.tanh(out * .8))
L1 = np.array([.55, -.45, .7]); L1 /= np.linalg.norm(L1); L2 = np.array([-.75, .5, .4]); L2 /= np.linalg.norm(L2)
lit = np.clip((N * L1).sum(2), 0, 1) ** 1.3 * .75 + np.clip((N * L2).sum(2), 0, 1) ** 2 * .55
def noise(nu, nv, o=4):  # wraps round
    a = np.zeros((T, T)); amp = 1
    for i in range(o):
        g = rng.random((max(int(nv * 2 ** i), 2) + 1, int(nu * 2 ** i))); g = np.concatenate([g[:, -4:], g, g[:, :5]], 1)
        a += amp * map_coordinates(g, [vv * (g.shape[0] - 1), uu * (g.shape[1] - 9) + 4], order=3, mode="nearest"); amp *= .55
    return (a - a.mean()) / a.std()
fibre = noise(70, 3, 3)
down = P[..., 2]; high = smooth(1.2, 5.6, down)
b = .17 + .40 * lit + .23 * fold + .22 * high + .035 * fibre
b = np.clip(b + .25 * smooth(5.4, 6.1, down), 0, 1)
stops = [(0, (3, 34, 62)), (.22, (6, 74, 116)), (.45, (18, 138, 182)), (.68, (78, 200, 228)), (.86, (176, 238, 250)), (1, (240, 254, 255))]
col = np.stack([np.interp(b, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], 2)
# the eyes: two holes, a little higher than wide
front = smooth(.0, -.25, P[..., 1]); eye = np.zeros((T, T))
for s in (-1, 1):
    x, z = P[..., 0] - s * .235, P[..., 2] - 5.38; x, z = x + s * z * .12, z
    d = np.sqrt((x / .125) ** 2 + (z / .185) ** 2); eye = np.maximum(eye, smooth(1.12, .86, d) * front)
col = col * (1 - eye[..., None]) + np.array([2, 6, 11]) * eye[..., None]
# it thins to smoke toward the hem, in long streaks
streak = noise(26, 1.6, 4); big = noise(7, 1.2, 2); body = noise(5, 5, 4)
edge = .74 + .085 * streak + .05 * big
a = smooth(edge + .19, edge - .34, vv) * (.93 - .10 * smooth(.15, .7, vv) + .05 * fold - .04 * body * smooth(.3, .8, vv))
a *= smooth(.985, .9, vv); a = np.clip(a, 0, 1); a = np.maximum(a, eye)
rgba = np.dstack([col, a * 255]).clip(0, 255).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(f"{HERE}/out/Sheet_Color.png")
glow = np.clip(.25 + .75 * b, 0, 1) * (1 - eye); Image.fromarray((glow * 255).astype(np.uint8)).convert("RGB").save(f"{HERE}/out/Sheet_Glow.png")
# a thin curl of smoke, for the ribbons it trails (along = u)
n1 = noise(3, 5, 4); W = np.sin(uu * 2 * np.pi * 1.3 + 1) * .10 + np.sin(uu * 2 * np.pi * 2.7) * .05
al = np.zeros((T, T))
for off, w, s in ((0, .055, .9), (.12, .02, .7), (-.1, .03, .6), (.2, .014, .4)): al = np.maximum(al, s * np.exp(-((vv - .5 - W * (1 + off * 4) - off * np.sin(uu * 5 + off * 20)) / w) ** 2 / 2))
al = al * np.clip(.75 + .25 * n1, 0, 1) + .22 * np.exp(-((vv - .5 - W) / .13) ** 2 / 2) * np.clip(.6 + .5 * n1, 0, 1)
im = np.dstack([np.full((T, T, 3), 255), al * 255]).clip(0, 255).astype(np.uint8); Image.fromarray(im, "RGBA").resize((512, 256), Image.LANCZOS).save(f"{HERE}/out/Wisp.png")
bg = np.zeros((T, T, 3)) + 40; k = rgba[..., 3:] / 255.; Image.fromarray((bg * (1 - k) + rgba[..., :3] * k).astype(np.uint8)).save(f"{HERE}/out/see.png")
