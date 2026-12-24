"""After maps.sh: spreads each island's edge into the empty space round it, so nothing black or flat bleeds in at the seams when Roblox shrinks the maps.
python3 fillmaps.py folder Name"""
import os, sys, numpy as np
from PIL import Image
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", sys.argv[1], "tex"); N = sys.argv[2]
load = lambda k: np.array(Image.open(f"{T}/{N}_{k}.png").convert("RGB"))
def grow(m, k):
    for _ in range(k): m = m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
    return m
def fill(a, empty):
    a, have = a.copy(), ~empty
    for step in [1] * 24 + [2, 4, 8, 16, 32, 64, 128]:
        for ax, d in ((0, step), (0, -step), (1, step), (1, -step)):
            h2, a2 = np.roll(have, d, ax), np.roll(a, d, ax); edge = [slice(None)] * 2; edge[ax] = slice(0, d) if d > 0 else slice(d, None); h2[tuple(edge)] = False
            new = h2 & ~have; a[new] = a2[new]; have |= new
    return a
gap = grow(load("Rough").max(2) < 8, 2)
for k in ("Normal", "Rough", "Metal"):
    a = load(k); e = gap if len(a) == len(gap) else np.array(Image.fromarray(gap).resize(a.shape[:2], Image.NEAREST)); Image.fromarray(fill(a, e)).save(f"{T}/{N}_{k}.png", optimize=True)
print("filled", N)
