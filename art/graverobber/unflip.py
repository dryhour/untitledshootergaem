"""After bake.sh: puts right the dots of a normal map that were baked inside out, where a ray met the cloth from behind (inner thigh, armpit, folds). In the game and in pictures they are black spots.
What came out exactly the other way round is turned back, so the cloth's own detail stays; the few in between, edge-on, are filled from the good dots next to them.
python3 unflip.py [in.png [out.png]]      (left alone: her own map, in place; run again it finds nothing to do)"""
import os, sys, numpy as np
from PIL import Image
P = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex/Graverobber_Normal.png"); Q = sys.argv[2] if len(sys.argv) > 2 else P
a = np.asarray(Image.open(P).convert("RGB")).astype(float) / 127.5 - 1; b = a.copy(); z = a[..., 2]
def near(m, k=1):
    for _ in range(k):
        r = m.copy(); r[1:] |= m[:-1]; r[:-1] |= m[1:]; r[:, 1:] |= m[:, :-1]; r[:, :-1] |= m[:, 1:]; m = r
    return m
bad = z < 0
if bad.any():
    back = z < -.55; b[back] *= -1
    todo = (near(bad, 2) & ~back & (z < .80)) | bad & ~back; have = ~todo; n = 0
    while todo.any() and n < 200:
        s = np.zeros_like(b); w = np.zeros(z.shape)
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)): h = np.roll(have, d, ax); s += np.roll(b, d, ax) * h[..., None]; w += h
        new = todo & (w > 0); b[new] = s[new] / w[new][:, None]; have |= new; todo &= ~new; n += 1
    fix = near(bad, 2) & (back | (z < .80)); b[fix] /= np.maximum(np.linalg.norm(b[fix], axis=1), 1e-6)[:, None]
    out = np.asarray(Image.open(P).convert("RGB")).copy(); out[fix] = np.clip(np.rint((b[fix] + 1) * 127.5), 0, 255); Image.fromarray(out).save(Q, optimize=True)
    print("inside out", int(bad.sum()), "turned back", int(back.sum()), "filled", int(fix.sum() - back.sum()), "left", int((out[..., 2] < 127).sum()))
else: print("nothing inside out")
