# A new "Ashen Seal" weapon wrap without any symbols: burnt stone plates with embers glowing in the cracks. Tiles.
# Writes ColorMap, NormalMap (OpenGL) and LuminanceMap (glow) next to this file, in Ashen_Seal.
import os
import numpy as np
from PIL import Image

N = 1024
rng = np.random.default_rng(41)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Ashen_Seal")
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


def plates(count, seed, wobble):  # how far each spot is from the nearest crack, and which plate it is in
    r, pts = np.random.default_rng(seed), []
    while len(pts) < count:  # none too close together: a plate between two such would be all crack
        p = r.uniform(0, 1, 2).astype(np.float32)
        if all(np.hypot(*np.minimum(np.abs(p - q), 1 - np.abs(p - q))) > 0.62 / count**0.5 for q in pts):
            pts.append(p)
    x, y = xx + fbm(6, seed + 50) * wobble, yy + fbm(6, seed + 60) * wobble
    one, two = np.full((N, N), 9, np.float32), np.full((N, N), 9, np.float32)
    who = np.zeros((N, N), int)
    for k, (px, py) in enumerate(pts):
        dx, dy = np.abs(x - px) % 1, np.abs(y - py) % 1
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        near = d < one
        two = np.where(near, one, np.minimum(two, d))
        who = np.where(near, k, who)
        one = np.where(near, d, one)
    return two - one, who


big, who = plates(46, 3, 0.05)
small, _ = plates(170, 9, 0.03)
grain, soft, heat = fbm(24, 100), fbm(5, 200), np.clip(fbm(3, 300) * 1.6 + 0.55, 0, 1)

crack = np.clip(1 - big / 0.010, 0, 1)
fine = np.clip(1 - small / 0.004, 0, 1) * np.clip(soft * 2 + 0.3, 0, 1)
halo = np.exp(-big / 0.018)
tone = np.random.default_rng(5).uniform(0.6, 1.25, 46).astype(np.float32)[who]

stone = np.stack([np.full((N, N), v, np.float32) for v in (0.215, 0.195, 0.185)], -1)
stone *= (tone * (1 + grain * 0.75 + soft * 0.35))[..., None]
stone *= (1 - 0.55 * fine)[..., None]
ember = np.stack([np.full((N, N), v, np.float32) for v in (1.0, 0.36, 0.06)], -1)
core = np.array([1.0, 0.74, 0.32], np.float32)
glow = np.clip(crack * heat, 0, 1)
color = stone * (1 - np.clip(crack, 0, 1))[..., None] + ember * (halo * heat * 0.42)[..., None]
color = color * (1 - glow)[..., None] + (ember * (1 - glow[..., None]) + core * glow[..., None]) * glow[..., None]

height = np.minimum(big / 0.03, 1) ** 0.6 * 1.0 + tone * 0.25 + grain * 0.22 - fine * 0.35
dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 2.2
dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 2.2
normal = np.stack([-dx, dy, np.ones_like(dx)], -1)
normal /= np.linalg.norm(normal, axis=-1, keepdims=True)

shine = np.clip(glow + halo**2 * heat * 0.25, 0, 1)
for name, data in (("ColorMap", color), ("NormalMap", normal * 0.5 + 0.5), ("LuminanceMap", shine)):
    Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{out}/{name}.png", optimize=True)
