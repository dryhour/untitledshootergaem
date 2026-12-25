"""The sea's surface, for Oilrig: colour, normal and roughness of a square of open water that repeats.
  python tex.py      writes tex/Water_Color|_Normal|_Rough.png
The waves are a wind sea made the usual way for film and games (a spectrum of many small waves, summed with an FFT, their crests
pulled sharp). Foam breaks where the crests fold over, and is left behind them as a net that thins out. The mesh (sea.py) has the
big swell: what is here is only what is shorter than that, so the triangles can be few."""
import os
import numpy as np
import scipy.fft as sf
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tex', '')
N, W = 2048, 1024               # painted at, saved at
SIZE = 512 / 5 ** .5            # studs it covers (sea.py lays it at a slant, so that it still repeats every 512)
WIND = np.array([-.707, .707])  # the way it blows, right and down in the picture (sea.py: the same way as the swell)
LONG = 44                       # studs: hardly a wave here is longer
STEEP = .15                     # how steep the waves are, as a mean
SHARP = 1.2                     # how far the crests are pulled together
rng = np.random.default_rng(2024)
k1 = (np.fft.fftfreq(N, SIZE / N) * 2 * np.pi).astype(np.float32)
KX, KY = np.meshgrid(k1, k1); K = np.hypot(KX, KY); K[0, 0] = 1
ALONG = KX * WIND[0] + KY * WIND[1]
px = N / SIZE                   # pixels to a stud
fft = lambda a: sf.fft2(a.astype(np.float32), workers=4)
real = lambda f: sf.ifft2(f, workers=4).real.astype(np.float32)
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
soft = lambda a, studs: real(fft(a) * np.exp(-(KX ** 2 + KY ** 2) * studs ** 2 / 2))
unit = lambda a: (a - a.mean()) / a.std()
noise = lambda studs: unit(soft(rng.standard_normal((N, N)), studs))

# the waves
f = fft(rng.standard_normal((N, N))) * K ** -2.35 * np.sqrt(.05 + .95 * np.clip(ALONG / K, 0, 1) ** 3) * (1 - np.exp(-(K * LONG / 6.28) ** 6)) * np.exp(-(K * .2 / 6.28) ** 2)
f[0, 0] = 0; f *= STEEP / np.sqrt((real(1j * KX * f) ** 2 + real(1j * KY * f) ** 2).mean())
h = real(f); dx, dy = real(1j * KX / K * f) * SHARP, real(1j * KY / K * f) * SHARP
broad = np.exp(-(K * .5) ** 2 / 2)      # (foam goes by the waves, not by the ripples on them)
xx, yy, xy = (real(-a * b / K * f * SHARP * broad) for a, b in ((KX, KX), (KY, KY), (KX, KY)))
fold = 1 - ((1 + xx) * (1 + yy) - xy * xy)      # how far the water is pressed together
y, x = np.mgrid[0:N, 0:N].astype(np.float32); at = [y, x]
take = lambda a: ndi.map_coordinates(a, at, order=1, mode='grid-wrap')
for _ in range(5): at = [y - take(dy) * px, x - take(dx) * px]     # where the water that is now here came from
h, fold = unit(take(h)) * h.std(), unit(take(fold))

# the foam
gusts, fine, some = noise(14), noise(.12), noise(3.5)
fold /= np.sqrt(soft(fold ** 2, 22)).clip(.3)                       # (as much of it everywhere, or one great patch shows that the picture repeats)
bend = lambda studs, far: np.stack([noise(studs), noise(studs)], -1) * far
def cells(many, wobble):    # the water shows through foam in rounded holes
    d = cKDTree(rng.uniform(0, SIZE, (many, 2)), boxsize=SIZE).query((np.stack([y, x], -1) / px + wobble) % SIZE, k=2, workers=4)[0]
    return d[..., 1] - d[..., 0]
wobble = bend(.5, .22) + bend(1.6, .5)
net = np.maximum(1 - ss(cells(26000, wobble), .0, .34), .75 * (1 - ss(cells(5000, wobble), .0, .6))) + .16 * fine
crest = ss(fold + .30 * gusts + .30 * some + .15 * fine, 2.25, 3.3)
def behind(a, studs): return np.clip(real(fft(a) / (1 - 1j * ALONG * studs) * np.exp(-(KX ** 2 + KY ** 2) * .1)), 0, None)   # drawn out against the wind
old = behind(crest, 5.5); q = bend(2.2, 1.5) + bend(.7, .35)
old = ndi.map_coordinates(old, [y + q[..., 0] * px, x + q[..., 1] * px], order=1, mode='grid-wrap'); old = np.clip(old / np.percentile(old, 98.5), 0, 1)
foam = np.clip(np.maximum(crest * (.62 + .38 * net), ss(old * 1.15 + .55 * net + .10 * some, .80, 1.55) * .8), 0, 1)
haze = np.clip(old * .55, 0, 1)                                      # air in the water under it

# colour: dark; lighter and greener to the tops, where light comes through
u = unit(h); C = lambda *c: np.array(c, np.float32) / 255; M = lambda a: a[..., None]
c = C(16, 36, 44) + (C(33, 70, 76) - C(16, 36, 44)) * M(ss(u + .25 * fold, -1.2, 3.4))
c = c + (C(58, 104, 108) - c) * M(haze * .7); c = c * M(1 + .03 * gusts)
c = c + (C(196, 208, 210) * M(1 + .03 * fine) - c) * M(foam)

z = h + .12 * soft(foam, .15)           # the foam stands a little proud
gx, gy = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) * px / 2, (np.roll(z, -1, 0) - np.roll(z, 1, 0)) * px / 2
half = lambda a: a.reshape(W, N // W, W, N // W, -1).mean((1, 3)).squeeze()
n = np.stack([-half(gx), half(gy), np.ones((W, W))], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
rough = .11 + .60 * foam + .06 * haze
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    png = lambda a, name: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(OUT + name + '.png')
    png(half(c), 'Water_Color'); png(n * .5 + .5, 'Water_Normal'); png(half(rough), 'Water_Rough')
    print('mean colour', (half(c).mean((0, 1)) * 255).round(), 'foam %.3f' % foam.mean(), 'slope %.3f' % np.sqrt((gx ** 2 + gy ** 2).mean()), 'height +-%.2f studs' % np.abs(h).max())
