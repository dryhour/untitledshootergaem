"""The oil rig's surfaces: colour, normal, roughness (and metalness), painted with the tools behind the Towers map.
  python3 tex.py <name>|all      writes tex/<Name>_Color|_Normal|_Rough|_Metal.png. Colours are pale so that a tint paints them."""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'; TOWERS = HERE + '../../towers/'
_a = sys.argv; sys.argv = ['x']
exec(open(TOWERS + 'tex.py').read().split("if __name__=='__main__':")[0])
D = {'__file__': TOWERS + 'depth.py', '__name__': 'd'}; exec(open(TOWERS + 'depth.py').read(), D); sys.argv = _a
C = lambda *c: np.array(c, np.float32); O = HERE + 'tex/'; M = lambda x: x[..., None]
def png(a, name, w): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).resize((w, w), Image.LANCZOS).save(O + name + '.png', optimize=True)
def out(name, c, h, edge=.8, slow=.8, rough=.7, metal=None, cells=1):
    c = c[..., :3]; png(c, name + '_Color', 1024); q = h.reshape(1024, 2, 1024, 2).mean((1, 3)).astype(np.float32)
    if cells == 1: gx, gy = D['slopes'](q, 'wrap', slow)
    else:
        gx, gy = np.zeros_like(q), np.zeros_like(q); s = 1024 // cells
        for a in range(cells):
            for b in range(cells): z = np.s_[a*s:(a+1)*s, b*s:(b+1)*s]; gx[z], gy[z] = D['slopes'](q[z], 'nearest', slow)
    png(D['pack'](gx, gy, edge) * .5 + .5, name + '_Normal', 1024); png(np.broadcast_to(rough, (N, N)), name + '_Rough', 512)
    if metal is not None: png(np.broadcast_to(metal, (N, N)), name + '_Metal', 512)
    print(name, c.mean((0, 1)).round(2))
def drips(seed, src, long=260):     # what has run down from `src`
    r = src.copy(); w = spec(1.0, seed, 1, 30, lo=8); k = np.exp(-np.arange(long) / (long * .38)); k /= k.sum() / 6
    f = np.fft.rfft(np.pad(k, (0, N - long))); d = np.fft.irfft(np.fft.rfft(r, axis=0) * f[:, None], n=N, axis=0); return np.clip(d * ss(w, -.2, 1.4), 0, 1).astype(np.float32)
def paint(c, h, chip, run, seed):   # bare and rusty steel where the paint is off, brown below it
    n = spec(1.2, seed, lo=8); fine = spec(.5, seed + 1, lo=100)
    rust = C(.34, .17, .085) * M(1 + .22 * n + .10 * fine); bare = C(.42, .40, .38) * M(1 + .08 * fine); m = mix(rust, bare, ss(n, .7, 1.5) * .6)
    c = mix(c, c * C(.72, .52, .38), np.clip(run, 0, 1) * .75); c = mix(c, m, chip); return c, h - .10 * chip
lo, mid, hi, fine = spec(1.7, 1), spec(1.25, 2, lo=4), spec(.7, 3, lo=60), spec(.2, 4, lo=200)
def lines(n, m, w):      # distance (studs) to the nearest seam of a grid of n by m plates over 16 studs
    x, y = (xx / N * n) % 1, (yy / N * m) % 1; return np.minimum(np.minimum(x, 1 - x) * 16 / n, np.minimum(y, 1 - y) * 16 / m)
def steel():    # painted plating with weld beads. 16 studs, plates of 8 by 5.3
    d = lines(2, 3, 0) + .012 * spec(1.1, 20, lo=20); bead = 1 - ss(d, .02, .10); near = 1 - ss(d, .05, .7)
    chip = ss(spec(1.35, 21, lo=5) + .55 * hi * .5 + 1.1 * near + .9 * bead, 2.35, 2.6); run = drips(22, np.maximum(chip, .5 * bead * ss(mid, .4, 1.4)))
    dent = spec(1.9, 23, lo=2); h = .5 + .05 * dent + .10 * bead * (1 + .3 * hi) + .006 * fine + .01 * hi
    c = col(.86, .865, .86) * M(1 + .020 * lo + .020 * mid + .012 * hi); c = mix(c, c * C(.80, .79, .77), ss(spec(1.5, 24, lo=3), .5, 2) * .5); c *= M(1 - .16 * bead)
    c = mix(c, c * C(.70, .70, .68), streaks(25) * .35); c, h = paint(c, h, chip, run, 26); c *= M(cavity(h, 10, .6))
    out('Steel', c, h, .55, .45, np.clip(.46 + .05 * mid + .34 * chip + .15 * run, .2, 1), .25 * chip)
def corr():     # a container's side: pressed ribs. 12 studs, a rib each 1.2
    n = 10; x = (xx / N * n) % 1; p = ss(x, .06, .20) - ss(x, .50, .64); h = .15 + .55 * p + .012 * spec(1.8, 31, lo=2) + .004 * fine
    edge = np.exp(-((x - .06) / .03) ** 2) + np.exp(-((x - .64) / .03) ** 2) + .8 * np.exp(-((x - .20) / .02) ** 2) + .8 * np.exp(-((x - .5) / .02) ** 2)
    chip = ss(spec(1.35, 32, lo=6) + .4 * hi + .55 * edge, 2.25, 2.5); run = drips(33, chip); c = col(.84, .845, .84) * M(1 + .025 * lo + .02 * mid + .012 * hi)
    c *= M(.80 + .20 * ss(p, 0, .8)); c = mix(c, c * C(.70, .69, .66), streaks(34) * .4); c, h2 = paint(c, h, chip, run, 35); h = h2 * .4 + h * .6
    out('Corr', c, h, 1.2, 1.0, np.clip(.50 + .04 * mid + .3 * chip + .12 * run, .2, 1), .2 * chip)
def deck():     # wet anti-slip paint on the deck. 16 studs
    grit = ss(spec(.35, 41, lo=160, hi=700), .2, 1.6); d = lines(2, 2, 0); seam = 1 - ss(d + .01 * hi, .02, .09); wear = ss(spec(1.7, 42, lo=2) + .25 * mid, .5, 2.0)
    pud = ss(spec(2.1, 43, lo=1.5) + .06 * mid, .35, 1.7); chip = ss(spec(1.3, 44, lo=5) + .5 * hi + .7 * wear + .8 * seam, 2.3, 2.6); sc = blur(cracks(45, 26, 420, 1.2, .0, wander=.05), .8)
    h = .5 + .06 * grit * (1 - .7 * wear) + .03 * mid * .4 - .10 * seam - .02 * sc - .03 * chip; c = col(.70, .705, .70) * M(1 + .03 * lo + .03 * mid + .05 * (grit - .5) * (1 - wear))
    c = mix(c, c * 1.18, wear * .35); c = mix(c, c * .62, seam); c = mix(c, col(.30, .19, .13) * M(1 + .2 * mid), chip * .8); c = mix(c, c * 1.25, sc * .4); oil = ss(spec(1.6, 46, lo=3), 1.3, 2.2); c = mix(c, c * .5, oil * .6)
    c = mix(c, c * C(.70, .72, .75), pud); h = h * (1 - .85 * pud) + .47 * .85 * pud
    out('Deck', c, h, .9, .5, np.clip(.62 - .10 * wear - .46 * pud + .08 * chip + .02 * hi, .07, 1))
def grating():  # bar grating, dark below. 4 studs, bars each quarter
    x, y = (xx / N * 16) % 1, (yy / N * 6) % 1; bar = 1 - ss(np.abs(x - .5), .13, .17); rod = 1 - ss(np.abs(y - .5), .045, .06); top = np.maximum(bar, rod * .9)
    h = .1 + .75 * np.maximum(bar, rod * .85) + .01 * hi; c = mix(col(.035, .045, .055), col(.60, .61, .61) * M(1 + .05 * mid + .03 * hi), top); r = ss(spec(1.3, 51, lo=3) + .3 * hi, .9, 1.9) * top
    c = mix(c, col(.40, .23, .13) * M(1 + .2 * mid), r * .8); serr = 1 - .25 * bar * (np.sin(yy / N * 2 * np.pi * 64) > .4); out('Grating', c * M(serr), h, 1.3, .3, np.clip(.45 + .3 * r + .4 * (1 - top), 0, 1), .55 * top * (1 - r))
def breach():   # a light partition that breaks: dented panels, two bands of warning paint. 12 studs
    x, y = xx / N * 12, yy / N * 12; px, d = x % 3, 0; d = np.minimum(px, 3 - px); seam = 1 - ss(d + .01 * hi, .03, .09); cover = ss(d, .22, .27)
    dent = spec(1.7, 61, lo=4); ck = blur(cracks(62, 15, 620, 3.0), .8); hole = ss(spec(1.45, 63, lo=6) + .35 * mid, 2.35, 2.45); rim = ss(blur(hole, 14), .02, .4)
    c = col(.90, .87, .79) * M(1 + .02 * lo + .025 * mid + .012 * hi); band = ((np.abs(y - 3) < .62) | (np.abs(y - 9) < .62)); st = ((x + y) % 1.5) < .75
    worn = ss(spec(1.3, 64, lo=8) + .4 * hi, 1.0, 1.7); z = np.where(M(st), C(.88, .42, .07), C(.13, .125, .12)); c = np.where(M(band), mix(z * np.ones_like(c), c, worn), c)
    scr = np.zeros((N, N), np.float32)
    for k in range(8): scr = np.maximum(scr, 1 - ss(np.hypot(d - .14, (y - (k * 1.5 + .75))), .05, .075))
    h = .5 + .02 * dent + .05 * (1 - cover) - .12 * seam + .05 * scr - .12 * ck - .30 * hole; c = mix(c, c * .55, seam); c = mix(c, c * C(.80, .78, .74), (1 - cover) * .6); c = mix(c, col(.45, .44, .42), scr * .8)
    comb = .5 + .5 * np.sin(x * 26) * np.sin(y * 26); c = mix(c, c * .75, rim * .6); c = mix(c, col(.62, .50, .30) * M(.6 + .5 * comb), hole); c *= M(1 - .55 * ck); c = mix(c, c * C(.72, .66, .58), streaks(65) * .45)
    out('Breach', c * M(cavity(h, 9, .7)), h, .9, .6, np.clip(.72 + .05 * mid + .12 * hole, 0, 1))
# ---- the sea: a stretch of 512 studs that repeats. town.py lifts the mesh with the same heights
def waves(n=N):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n * 2 * np.pi; r = np.random.default_rng(71); h = np.zeros((n, n), np.float32)
    for kx, ky, a in ((3, 1, 3.6), (2, 2, 2.6), (4, 0, 2.2), (5, 2, 1.7), (4, -2, 1.5), (7, 1, 1.05), (6, 4, .9), (9, -2, .65), (10, 4, .55), (13, 3, .4), (12, -5, .35), (17, 6, .24), (19, -3, .2)):
        t = kx * x + ky * y + r.uniform(0, 6.28); h += a * (np.sin(t) + .22 * np.sin(2 * t + 1.57) * 1.0)
    return h
def sea():
    w = waves(); k = spec(1.15, 72, 1, 2.2, lo=14); f = spec(.9, 73, 1, 1.6, lo=60); u = (w - w.min()) / (w.max() - w.min()); sl = (np.roll(w, -8, 1) - np.roll(w, 8, 1)); front = ss(-sl, .1, 1.1)
    foam = ss(u * 2.4 + .55 * front + .16 * k + .10 * f, 2.05, 2.55); lace = ss(1 - np.abs(spec(1.35, 74, 1, 1.7, lo=9)) * 3.2 + .25 * f, .55, 1.05) * ss(u + .12 * k, .30, .85); str_ = ss(spec(1.1, 75, 1, 9, lo=10) + .5 * (u - .5), 1.35, 2.3)
    c = mix(col(.030, .062, .080), col(.085, .205, .225), ss(u + .05 * k, .35, .95)); c *= M(1 + .10 * k + .05 * f); wh = np.clip(np.maximum(foam, np.maximum(.55 * lace, .40 * str_)) * (.75 + .25 * ss(f, -1, 1)), 0, 1); c = mix(c, col(.74, .80, .82) * M(1 + .05 * f), wh)
    h = .30 * spec(1.5, 76, 1, 1.8, lo=12) + .10 * k + .05 * f + .25 * wh; out('Sea', c, h.astype(np.float32), 1.0, .5, np.clip(.13 + .60 * wh + .02 * k, .06, 1))
# ---- the detail sheet: 4 by 4 cells
def kit():
    s = N // 4; c = np.zeros((N, N, 3), np.float32); h = np.full((N, N), .5, np.float32); r = np.full((N, N), .5, np.float32); m = np.zeros((N, N), np.float32); font = lambda z: ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial Bold.ttf', z)
    chip = ss(spec(1.3, 81, lo=10) + .45 * hi, 1.75, 2.0); run = drips(82, chip, 160)
    def put(k, cc, hh=None, rr=.5, mm=0., worn=1.):
        z = np.s_[k // 4 * s:(k // 4 + 1) * s, k % 4 * s:(k % 4 + 1) * s]; cc = np.broadcast_to(np.asarray(cc, np.float32), (s, s, 3)) * M(1 + .03 * mid[z] + .02 * hi[z]); hh = np.full((s, s), .5, np.float32) if hh is None else hh.astype(np.float32); p = chip[z] * worn
        q = cc * (1 - M(run[z] * worn * .6)) + cc * C(.70, .50, .36) * M(run[z] * worn * .6); q = q * (1 - M(p)) + C(.33, .18, .10) * M(1 + .2 * mid[z]) * M(p); c[z] = q; h[z] = hh - .05 * p; r[z] = np.clip(rr + .3 * p, 0, 1); m[z] = mm * (1 - p)
    flat = [(0, (.80, .52, .06)), (1, (.55, .075, .05)), (2, (.12, .13, .14)), (3, (.60, .62, .62)), (4, (.74, .24, .05)), (5, (.82, .82, .79)), (6, (.10, .23, .38)), (7, (.12, .30, .22))]      # yellow red dark grey orange white blue green
    for k, v in flat: put(k, v, None, .42)
    g = np.linspace(0, 1, s, dtype=np.float32); X, Y = np.meshgrid(g, g); im = lambda f, sz=s: (lambda i: (f(ImageDraw.Draw(i)), np.asarray(i, np.float32) / 255)[1])(Image.new('RGB', (sz, sz), (0, 0, 0)))
    put(8, np.where(M(((X * 4 + Y * 4) % 1) < .5), C(.84, .56, .05), C(.09, .09, .09)), None, .45, 0, .8)       # warning stripes
    # a watertight door: 4 wide 8 high, squeezed into the cell. Frame, dogs, wheel
    ex, ey = np.minimum(X, 1 - X) * 4, np.minimum(Y, 1 - Y) * 8; e = np.minimum(ex, ey); hh = .35 + .25 * (ss(e, .02, .06) - ss(e, .32, .36)) + .20 * ss(e, .50, .60); R_ = np.hypot((X - .5) * 4, (Y - .5) * 8); hh += .35 * ((np.abs(R_ - .62) < .09) | ((R_ < .62) & ((np.abs((X - .5) * 4) < .06) | (np.abs((Y - .5) * 8) < .06))) | (R_ < .15))
    dog = ((np.abs((Y * 8) % 2 - 1) < .16) & (ex > .22) & (ex < .85)); hh += .2 * dog; cc = np.where(M(e < .38), C(.20, .21, .22), C(.52, .55, .55)); cc = np.where(M((hh > .85) | dog), C(.60, .10, .06), cc); put(9, cc * M(.82 + .18 * ss(e, .4, .7)), hh, .45)
    ly = (Y * 9) % 1; b = np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y)); put(10, np.where(M(b < .06), C(.50, .52, .52), C(.42, .44, .45) * M(.18 + .82 * ss(ly, .1, .9))), np.where(b < .06, .8, .2 + .5 * ly), .5)      # louvre
    w = ss(b, .10, .12); glow = (.86 + .14 * np.cos((X - .4) * 5)) * (1 - .30 * ((np.abs(X - .5) < .012))) * (1 - .45 * (np.abs(Y - .30) < .05)) * (1 - .55 * ss(Y, .74, .78)); put(11, np.where(M(w > .5), C(1.0, .78, .42) * M(glow), C(.70, .71, .70)), .8 - .4 * w, .35, 0, .3)      # a lit window
    def signs(d):       # four signs: danger, no naked flames, muster, zipline
        q = s // 2
        for i, (bg, fg, big, small) in enumerate((((225, 222, 212), (170, 20, 15), 'DANGER', 'HIGH PRESSURE GAS'), ((175, 20, 15), (235, 232, 225), 'NO SMOKING', 'NO NAKED FLAMES'), ((20, 110, 60), (235, 240, 235), 'MUSTER', 'STATION 2'), ((215, 150, 15), (15, 15, 15), 'ZIPLINE', 'CREW TRANSFER'))):
            a, t = i % 2 * q, i // 2 * q; d.rectangle((a, t, a + q - 1, t + q - 1), fill=bg); d.rectangle((a + 10, t + 10, a + q - 11, t + q - 11), outline=fg, width=6)
            z = 60
            while d.textlength(big, font=font(z)) > q - 44: z -= 2
            d.text((a + q / 2, t + q * .40), big, font=font(z), fill=fg, anchor='mm'); z = 34
            while d.textlength(small, font=font(z)) > q - 44: z -= 1
            d.text((a + q / 2, t + q * .72), small, font=font(z), fill=fg, anchor='mm')
    put(12, im(signs), None, .4, 0, .5)
    bx, by = (X * 3) % 1, (Y * 3) % 1; bb = np.minimum(np.minimum(bx, 1 - bx), np.minimum(by, 1 - by)); dial = np.hypot(bx - .5, by - .38) < .17; led = np.hypot(bx - .5, by - .75) < .05; cc = np.where(M(bb < .05), C(.10, .11, .12), C(.46, .49, .48)); cc = np.where(M(dial), C(.85, .84, .78), cc); cc = np.where(M(led), C(.95, .25, .08), cc); put(13, cc, .3 + .4 * ss(bb, .04, .08) - .1 * dial, .45, 0, .6)      # switchgear
    put(14, C(.40, .41, .41), .5 + .04 * hi[:s, :s], .38, .8, .8)     # bare galvanised steel, for ropes and gratings
    Z_ = np.minimum((X * 8) % 1, 1 - (X * 8) % 1); put(15, C(.30, .17, .10) * M(1 + .25 * mid[-s:, -s:] + .1 * hi[-s:, -s:]), .5 + .05 * mid[-s:, -s:], .85, 0, 0)      # rust
    out('Kit', c, h, .9, .6, r, m, 4)
ALL = dict(Steel=steel, Corr=corr, Deck=deck, Grating=grating, Breach=breach, Sea=sea, Kit=kit)
if __name__ == '__main__':
    for n, f in ALL.items():
        if sys.argv[1] in (n, 'all'): f()
