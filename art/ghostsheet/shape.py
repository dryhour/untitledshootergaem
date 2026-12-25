"""The simulated sheet made fit for the game: round head without pleats, a shorter train. Shared by paint.py and build.py."""
import numpy as np, os
HERE = os.path.dirname(os.path.abspath(__file__))
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def load(name="480_2"):
    p = np.load(f"{HERE}/out/drape_{name}.npy").astype(float); R, S, _ = p.shape
    # around the head only broad shapes stay: fewer waves round it the nearer the top
    f = np.fft.rfft(p, axis=1); k = np.arange(f.shape[1])
    for j in range(R):
        cut = 1.6 + 60 * smooth(4, 40, j) ** 1.5
        f[j] *= (1 / (1 + (k / cut) ** 6))[:, None]
    p = np.fft.irfft(f, S, axis=1)
    for _ in range(3):  # and along it, a little
        q = p.copy(); q[1:-1] = p[1:-1] * .5 + (p[:-2] + p[2:]) * .25; p = q
    # a rounder skull than the cloth was pulled into
    c = np.array([0, .02, 5.42]); r = np.array([.66, .72, .74]); d = (p - c) / r; L = np.linalg.norm(d, axis=2, keepdims=True)
    on = c + d / np.maximum(L, 1e-6) * r
    push = np.clip(1.0 - L, 0, 1) > 0
    p = np.where(push, on, p)
    for _ in range(4):
        q = p.copy(); q[1:-1] = p[1:-1] * .5 + (p[:-2] + p[2:]) * .25; q = q * .5 + (np.roll(q, 1, 1) + np.roll(q, -1, 1)) * .25
        w = smooth(26, 8, np.arange(R))[:, None, None]; p = p * (1 - w) + q * w
    y = p[..., 1]; p[..., 1] = np.where(y > .5, .5 + (y - .5) * .62, y)  # the train
    x = p[..., 0]; p[..., 0] = x - (p[-12:, :, 0].mean()) * smooth(10, 60, np.arange(R))[:, None]  # hanging straight
    return p
def normals(p):
    a = np.roll(p, -1, 1) - np.roll(p, 1, 1); b = np.gradient(p, axis=0); n = np.cross(b, a); n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)
    return n * np.sign((n * (p - [0, .3, 3.5])).sum(2).mean())
