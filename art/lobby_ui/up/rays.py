# The light rays behind what comes out of a case (Components/Crates/Opening): white, for the menu to colour. No two are
# alike, so that it looks like light and not like a sign.
import math, os, random
import numpy as np
from PIL import Image
S = 512
random.seed(7)
y, x = np.mgrid[0:S * 2, 0:S * 2]
dx, dy = (x + .5 - S) / S, (y + .5 - S) / S
r, turn = np.hypot(dx, dy), np.arctan2(dy, dx)
light = np.zeros_like(r)
at = 0.0
while at < math.tau - 0.05:
    wide, long, strong = random.uniform(.025, .12), random.uniform(.6, 1), random.uniform(.35, 1)
    off = np.abs((turn - at + math.pi) % math.tau - math.pi)
    side = np.clip(1 - off / wide, 0, 1) ** .7
    light = np.maximum(light, side * np.clip(1 - r / long, 0, 1) ** .9 * strong)
    at += random.uniform(.13, .34)
light *= np.clip(r / .1, 0, 1)
out = np.full((S * 2, S * 2, 4), 255, np.uint8)
out[..., 3] = np.round(light * 235)
Image.fromarray(out, "RGBA").save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "rays.png"), optimize=True)
