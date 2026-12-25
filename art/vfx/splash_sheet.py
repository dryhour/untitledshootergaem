# Puts the frames of splash.py together, and makes the ripple that runs out over the wet floor from it (seen from above).
#   python art/vfx/splash_sheet.py <the folder with the frames>      -> art/vfx/splash/*.png
import os, sys
import numpy as np
from PIL import Image
src, out = sys.argv[1], os.path.join(os.path.dirname(os.path.abspath(__file__)), "splash")

def half(path): # smaller by averaging, the clear pixels' colour not counting
    a = np.asarray(Image.open(path).convert("RGBA"), float) / 255
    p = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]]); h, w = p.shape[0] // 2, p.shape[1] // 2
    return p.reshape(h, 2, w, 2, 4).mean((1, 3))

def save(p, name): # (premultiplied in.) What is clear takes the colour of the water, or dark edges would show
    a = p[..., 3:]; mean = p[..., :3].sum((0, 1)) / a.sum()
    rgb = np.where(a > 0.004, p[..., :3] / np.maximum(a, 0.004), mean)
    Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255).round().astype("uint8"), "RGBA").save(os.path.join(out, name))

for seed, letter in ((1, "A"), (2, "B")):
    sheet = np.zeros((1024, 1024, 4))
    edge = np.clip(np.minimum(np.arange(256), 255 - np.arange(256)) / 10, 0, 1); edge = np.minimum.outer(edge, edge)[..., None]
    for f in range(16):
        y, x = f // 4 * 256, f % 4 * 256
        sheet[y:y + 256, x:x + 256] = half(f"{src}/Crown_{seed}_{f:02d}.png") * edge # nothing is cut off at the edge of a frame
    save(sheet, f"SplashCrown{letter}.png")
save(half(f"{src}/Drop.png"), "SplashDrop.png")

# the ripple: rings that spread, slow and fade; bright where they face the light, dark on the other side
S = 256; g = (np.arange(S) + 0.5) / S * 2 - 1; X, Y = np.meshgrid(g, g); R, A = np.hypot(X, Y), np.arctan2(Y, X)
sheet = np.zeros((1024, 1024, 4)); rng = np.random.default_rng(3); ph = rng.uniform(0, 7, 9)
wob = sum(np.sin(k * A + ph[k]) / k for k in range(2, 9)) * 0.02
for f in range(16):
    t = (f + 0.8) / 16; front = 0.16 + 0.72 * t ** 0.7; r = R + wob * (0.4 + t)
    h = np.zeros_like(R)
    for k, amp in enumerate((1, 0.6, 0.35)):
        c = front - k * 0.12 * (0.6 + t)
        if c > 0.04: h += amp * np.exp(-((r - c) / (0.024 + 0.02 * t)) ** 2)
    gy, gx = np.gradient(h, 2 / S); slope = np.hypot(gx, gy); light = (-gx * 0.5 - gy * 0.85)
    patchy = 0.72 + 0.28 * np.sin(3 * A + ph[0]) * np.sin(5 * A + ph[1])
    a = np.clip(slope / 28, 0, 1) * patchy * (1 - t) ** 1.1 * np.clip((0.97 - R) / 0.08, 0, 1)
    shade = np.clip(0.5 + light / np.maximum(slope, 1e-6) * 0.48, 0, 1)[..., None]
    rgb = np.array([0.1, 0.12, 0.14]) * (1 - shade) + np.array([0.88, 0.93, 0.97]) * shade
    y, x = f // 4 * 256, f % 4 * 256; sheet[y:y + 256, x:x + 256] = np.dstack([rgb * a[..., None], a])
save(sheet, "SplashRipple.png")
