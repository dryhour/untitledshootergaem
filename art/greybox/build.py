"""Turns layout.py into build.luau, which makes the map when run in Studio's Edit mode, and draws check.png (the plan by height,
over the picture). It works out the walls itself: whatever is within WALL of where people walk, and every hole between."""
import math, os
from collections import Counter, deque
import layout as L

NAME = "Greybox"
S = 0.6                      # studs to a unit
CX, CZ, PX, PY = 2500, -310, 556, 322   # the middle of the picture, in the world and in the picture
FLOOR, TOP = 1, 27           # the lowest floor's top, and the top of the walls
here = os.path.dirname(os.path.abspath(__file__))
X, Z = (lambda x: CX + (x - PX) * S), (lambda y: CZ + (y - PY) * S)

rows = []
def add(folder, name, kind, look, x, y, z, sx, sy, sz, turn=0):
    rows.append((folder, name, kind, look, x - CX, y, z - CZ, sx, sy, sz, turn))
def block(folder, name, look, r, y0, y1):
    add(folder, name, "P", look, X((r[0] + r[2]) / 2), (y0 + y1) / 2, Z((r[1] + r[3]) / 2), (r[2] - r[0]) * S, y1 - y0, (r[3] - r[1]) * S)

# ---- the grid all the edges make
xs, ys = set(), set()
for x0, y0, x1, y1, *_ in L.WALK + L.WINDOWS:
    xs |= {x0, x1, x0 - L.WALL, x1 + L.WALL}; ys |= {y0, y1, y0 - L.WALL, y1 + L.WALL}
xs, ys = sorted(xs), sorted(ys)
W, H = len(xs) - 1, len(ys) - 1
mid = lambda i, j: ((xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2)
def cells(rects):
    out = {}
    for r in rects:
        for i in range(W):
            for j in range(H):
                x, y = mid(i, j)
                if r[0] < x < r[2] and r[1] < y < r[3]:
                    out[i, j] = max(out.get((i, j), -9), r[4])
    return out
walk, sills = cells(L.WALK), cells(L.WINDOWS)
open_ = set(walk) | set(sills)
near = {(i, j) for i in range(W) for j in range(H) if any(r[0] - L.WALL < mid(i, j)[0] < r[2] + L.WALL and r[1] - L.WALL < mid(i, j)[1] < r[3] + L.WALL for r in L.WALK)}
wall = near - open_
outside, todo = set(), deque((i, j) for i in range(-1, W + 1) for j in range(-1, H + 1) if i in (-1, W) or j in (-1, H))
while todo:
    c = todo.popleft()
    if c in outside or c in near or not (-1 <= c[0] <= W and -1 <= c[1] <= H): continue
    outside.add(c)
    todo.extend([(c[0] + 1, c[1]), (c[0] - 1, c[1]), (c[0], c[1] + 1), (c[0], c[1] - 1)])
wall |= {(i, j) for i in range(W) for j in range(H)} - near - outside    # the holes in the blocks: nobody sees them

def rects(some):
    """As few rectangles as it takes, the biggest first."""
    left, out = set(some), []
    while left:
        best = None
        for i, j in left:
            if (i - 1, j) in left and (i, j - 1) in left: continue
            wide, k = W, j
            while (i, k) in left:
                n = 0
                while n < wide and (i + n, k) in left: n += 1
                wide = n; k += 1
                area = (xs[i + wide] - xs[i]) * (ys[k] - ys[j])
                if not best or area > best[0]: best = (area, i, j, wide, k - j)
        _, i, j, w, h = best
        left -= {(a, b) for a in range(i, i + w) for b in range(j, j + h)}
        out.append((xs[i], ys[j], xs[i + w], ys[j + h]))
    return out

HIGH = {0: "floor", 3: "raised1", 4: "raised1", 6: "raised2", 6.5: "raised2", 10: "raised3"}
for high in sorted(set(walk.values())):
    for r in rects(c for c in walk if walk[c] == high):
        block("Floor" if high == 0 else "Ramps", "Floor" if high == 0 else "Heaven" if high > 6 else "Raised", HIGH[high], r, 0, FLOOR + high)
walls = rects(wall)
for r in walls: block("Walls", "Building", "wall", r, 0, TOP)
for r in L.STUBS: block("Walls", "Building", "wall", r, 0, TOP)
for r in L.PILLARS: block("Walls", "Pillar", "pillar", r, 0, TOP)
for *r, base in L.WINDOWS: block("Ramps", "Heaven" if base == L.HEAVEN else "Raised", HIGH[base], r, 0, FLOOR + base)
for *r, base in L.PARAPETS: block("Walls", "Parapet", "wall", r, FLOOR + base, FLOOR + base + L.SILL)
for x, y, dx, dy, _ in L.CORNERS:
    add("Walls", "Building", "C", "wall", X(x + dx / 2), TOP / 2, Z(y + dy / 2), dx * S, TOP, dy * S)
for x0, y0, x1, y1, foot, high, side in L.RAMPS:
    wide, long = (x1 - x0) * S, (y1 - y0) * S
    if side in "EW": wide, long = long, wide
    add("Ramps", "Ramp", "W", "ramp", X((x0 + x1) / 2), FLOOR + (foot + high) / 2, Z((y0 + y1) / 2), wide, high - foot, long, {"S": 0, "E": 90, "N": 180, "W": 270}[side])
for *r, base, high in L.RAISED: block("Ramps", "Raised", "dais", r, FLOOR + base, FLOOR + high)
for *r, base, high in L.LEDGES: block("Ramps", "Ledge", "raised1", r, FLOOR + base, FLOOR + base + high)
for *r, base, high in L.BLOCKS: block("Cover", "FullCover", "cover", r, FLOOR + base, FLOOR + base + high)
for *r, base, high in L.SHORT: block("Cover", "HalfCover", "cover", r, FLOOR + base, FLOOR + base + high)
for *r, base in L.LOWBOX: block("Cover", "HalfCover", "cover", r, FLOOR + base, FLOOR + base + 3)
for x0, y0, x1, y1, a, d, base, second in L.CRATES:
    w, h = (x1 - x0) / a, (y1 - y0) / d
    for i in range(a):
        for j in range(d):
            for k in range(2 if (i, j) in second else 1):
                block("Cover", "FullCover", "crate", (x0 + i * w, y0 + j * h, x0 + (i + 1) * w, y0 + (j + 1) * h), FLOOR + base + k * 5, FLOOR + base + k * 5 + 5)
bx0, by0, bx1, by1, base = L.BREAKABLE   # thinner than drawn, so that one blast goes through; solid wall over it
yb = (by0 + by1) / 2
block("Cover", "Breakable", "breakable", (bx0, yb - 2, bx1, yb + 2), FLOOR + base, FLOOR + base + 11)
block("Walls", "Building", "wall", (bx0, by0, bx1, by1), FLOOR + base + 11, TOP)
for name, *r, base in L.SITES: block("Floor", name, "siteA" if r[0] < 556 else "siteB", r, FLOOR + base, FLOOR + base + 0.1)
for team, a, b, _ in L.BARRIERS:
    across = a[0] == b[0]
    add("TeamWalls/" + team, "Barriers", "B", "", X((a[0] + b[0]) / 2), (FLOOR + TOP) / 2, Z((a[1] + b[1]) / 2), math.dist(a, b) * S + 0.6, TOP - FLOOR, 3, 90 if across else 0)
for name, x, y in L.SPAWNS:
    add("Spawns", name, "S", "", X(x), FLOOR + (L.HALL if name[0] == "D" else 0) + 0.1, Z(y), 14, 0.2, 14, 0 if name[0] == "A" else 180)
def height(x, y):
    return max([r[4] for r in L.WALK if r[0] <= x <= r[2] and r[1] <= y <= r[3]])
for name, x, y in L.CALLOUTS:
    add("Callouts", name, "T", "", X(x), FLOOR + height(x, y) + 2, Z(y), 2, 2, 2)
add("Signs", "Sign A", "G", "siteA", X(215), 19, Z(184) + 0.12, 12, 7, 0.2, 180)
add("Signs", "Sign B", "G", "siteB", X(838), 17, Z(184) + 0.12, 12, 7, 0.2, 180)

LOOKS = {  # material, colour
    "floor": ("SmoothPlastic", (95, 97, 102)), "raised1": ("SmoothPlastic", (112, 115, 121)), "raised2": ("SmoothPlastic", (128, 131, 138)),
    "raised3": ("SmoothPlastic", (140, 143, 150)), "dais": ("SmoothPlastic", (122, 125, 132)), "ramp": ("SmoothPlastic", (104, 107, 114)),
    "wall": ("SmoothPlastic", (150, 152, 158)), "pillar": ("SmoothPlastic", (74, 77, 84)), "cover": ("SmoothPlastic", (164, 166, 172)),
    "crate": ("Wood", (108, 88, 75)), "breakable": ("Plaster", (178, 170, 154)),
    "siteA": ("SmoothPlastic", (196, 132, 84)), "siteB": ("SmoothPlastic", (86, 134, 188)),
}
def num(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s
data, last = [], None
for r in rows:
    if r[:4] != last:
        last = r[:4]; data.append("#" + "|".join(last))
    data.append(" ".join(map(num, r[4:] if r[10] else r[4:10])))
code = open(os.path.join(here, "build_template.luau")).read()
code = code.replace("--LOOKS--", "\n".join(f"\t{k} = {{ Enum.Material.{m}, Color3.fromRGB{c} }}," for k, (m, c) in LOOKS.items()))
code = code.replace("--DATA--", "\n".join(data)).replace("--NAME--", NAME).replace("--MIDDLE--", f"{CX}, 0, {CZ}")
size = ((xs[-1] - xs[0]) * S + 20, 52, (ys[-1] - ys[0]) * S + 20)
code = code.replace("--ROOF--", f"{num(X((xs[0] + xs[-1]) / 2))}, {TOP - 1 + 26}, {num(Z((ys[0] + ys[-1]) / 2))}").replace("--ROOFSIZE--", ", ".join(map(num, size)))
open(os.path.join(here, "build.luau"), "w").write(code)
vol = sum(abs(r[7] * r[8] * r[9]) for r in rows)
print(f"volume {vol:.1f}")
print(NAME, len(rows), "parts:", dict(Counter(r[0] for r in rows)), "| walls", len(walls), "| size", [round(v) for v in size], "|", len(code), "bytes")

# ---- the plan by height, over the picture
from PIL import Image, ImageDraw
pic = Image.open(os.path.join(here, "layout_from_user.png")).convert("RGB")
k = 2; pic = pic.resize((int(1165 * k), int(pic.size[1] * L.SCALE * k)))
plan = Image.new("RGB", pic.size, (255, 255, 255)); d = ImageDraw.Draw(plan)
def box(r, c): d.rectangle((r[0] * k, r[1] * k, r[2] * k - 1, r[3] * k - 1), fill=c)
shade = lambda h: (int(255 - h * 9), int(235 - h * 3), int(170 + h * 6))
for r in walls: box(r, (60, 60, 60))
for (i, j), h in walk.items(): box((xs[i], ys[j], xs[i + 1], ys[j + 1]), shade(h))
for *r, h in L.WINDOWS: box(r, (120, 200, 120))
for *r, b, h in L.RAISED: box(r, shade(h))
for x0, y0, x1, y1, f, h, side in L.RAMPS:
    for n in range(12):
        t = (n + 0.5) / 12; hh = f + (h - f) * (t if side in "SE" else 1 - t)
        r = (x0, y0 + (y1 - y0) * n / 12, x1, y0 + (y1 - y0) * (n + 1) / 12) if side in "NS" else (x0 + (x1 - x0) * n / 12, y0, x0 + (x1 - x0) * (n + 1) / 12, y1)
        box(r, shade(hh))
for x, y, dx, dy, _ in L.CORNERS: d.polygon([(x * k, y * k), ((x + dx) * k, y * k), (x * k, (y + dy) * k)], fill=(60, 60, 60))
for r in L.STUBS: box(r, (60, 60, 60))
for r in L.PILLARS: box(r, (0, 120, 220))
for r in L.SHORT: box(r[:4], (220, 40, 40))
for r in L.LEDGES + L.BLOCKS: box(r[:4], (170, 170, 170))
for r in L.LOWBOX: box(r[:4], (215, 215, 215))
for r in L.CRATES: box(r[:4], (150, 105, 70))
box(L.BREAKABLE[:4], (230, 150, 40))
for t, a, b, drawn in L.BARRIERS: d.line((a[0] * k, a[1] * k, b[0] * k, b[1] * k), fill=(170, 0, 200) if drawn else (255, 0, 120), width=8)
for _, x, y in L.SPAWNS: d.ellipse((x * k - 10, y * k - 10, x * k + 10, y * k + 10), fill=(30, 160, 60))
Image.blend(pic, plan, 0.6).crop((290, 60, 1930, 1230)).save(os.path.join(here, "check.png"))
