# python3 sheets.py <folder with sheet1..6.png from Chrome> <out folder>: gives the see-through pixels the colour of what is next
# to them, so the game draws no dark rim round the white parts.
import sys
import numpy as np
from PIL import Image
for i in range(1, 7):
    a = np.asarray(Image.open(f"{sys.argv[1]}/sheet{i}.png").convert("RGBA")).astype(float)
    rgb, al = a[..., :3].copy(), a[..., 3:] / 255
    acc, w = rgb * al, al.copy()
    for _ in range(12):
        s, t = acc.copy(), w.copy()
        for ax in (0, 1):
            for d in (1, -1):
                s += np.roll(acc, d, ax); t += np.roll(w, d, ax)
        new = (w[..., 0] <= 0) & (t[..., 0] > 0)
        acc[new], w[new] = s[new] / t[new] * .01, .01
    c = np.where(w > 0, acc / np.maximum(w, 1e-6), 128)
    c = np.where(al > 0, rgb, c)
    Image.fromarray(np.concatenate([c.clip(0, 255), a[..., 3:]], 2).round().astype("uint8"), "RGBA").save(f"{sys.argv[2]}/KillSheet{i}.png")
