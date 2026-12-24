# Fills the empty space between the texture islands with the nearest painted pixel, so that no black bleeds into the seams when Roblox shrinks
# the textures.  python3 fill.py [Color Rough ...]   (reads the bake from tex/raw, run by bake.sh)
import os, sys, numpy as np
from PIL import Image
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex")
load = lambda n: np.array(Image.open(f"{T}/raw/Recruit_{n}.png").convert("RGB"))
def fill(a, empty):
    a, have = a.copy(), ~empty
    for step in [1] * 48 + [2, 4, 8, 16, 32, 64, 128]:          # near rings one pixel at a time, then the big holes
        for ax, d in ((0, step), (0, -step), (1, step), (1, -step)):
            h2, a2 = np.roll(have, d, ax), np.roll(a, d, ax)
            edge = [slice(None)] * 2; edge[ax] = slice(0, d) if d > 0 else slice(d, None); h2[tuple(edge)] = False
            new = h2 & ~have; a[new] = a2[new]; have |= new
    return a, int((~have).sum())
def grow(m, k):
    for _ in range(k): m = m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
    return m
gap = grow(load("Rough").max(2) < 8, 2)                          # the outermost pixels are half black already: drop them too (the bake leaves a margin of six)
gap[0] = gap[-1] = True; gap[:, 0] = gap[:, -1] = True
big = np.array(Image.fromarray(gap).resize((2048, 2048), Image.NEAREST))
for n in sys.argv[1:] or ("Color", "Normal", "Rough", "Metal"):
    a = load(n); e = big if len(a) == 2048 else gap
    if n in ("Color", "Rough"):                                 # and black specks beside a gap; the dark lines inside an island (laces, lips) stay
        e = e | grow((a.max(2) < (14 if n == "Color" else 60)) & grow(e, 8), 1)
    b, left = fill(a, e); print(n, a.shape, "empty %.1f%%" % (e.mean() * 100), "left", left, "darkest", b.max(2).min())
    Image.fromarray(b).save(f"{T}/Recruit_{n}.png", optimize=True)
