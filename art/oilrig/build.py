"""Turns layout.py into build.luau, which makes the map when run in Studio's Edit mode, and draws check.png (the plan by height,
over the picture). It works out the walls itself: whatever is within WALL of where people walk, and every hole between."""
import math, os
from collections import Counter, deque
import layout as L

NAME = "Oilrig"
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
for x0, y0, x1, y1, *_ in L.WALK + L.WINDOWS + L.OPEN + L.DOORS:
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
low, gate = cells(L.OPEN), cells(L.DOORS)
walk.update(gate); near |= set(low) | set(gate); wall = near - open_ - set(low) - set(gate)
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
for *r, base in L.OPEN: block("Walls", "Bulwark", "wall", r, 0, FLOOR + base + L.BULWARK)
for *r, base in L.DECKS: block("Floor" if base < 1 else "Ramps", "Deck", "grate", r, FLOOR + base - 0.8, FLOOR + base)
for x0, y0, x1, y1, foot, high, side in L.STAIRS:
    long, up = (x1 - x0) * S, high - foot; run = math.hypot(long, up); a = math.atan2(up, long)       # a slab lying on the slope, its top in line with both floors
    add("Ramps", "Stairs", "R", "grate", X((x0 + x1) / 2) + 0.4 * math.sin(a), FLOOR + (foot + high) / 2 - 0.4 * math.cos(a), Z((y0 + y1) / 2), run, 0.8, (y1 - y0) * S, math.degrees(a))
over = lambda base: 27 if base >= 0 else 0      # up to the roof barrier, or to the underside of the map
for *r, base in L.OPEN: block("RoofBarriers", "Edge", "", r, FLOOR + base + L.BULWARK, 27)
for x0, y0, x1, y1, base in L.EDGES:
    outside = y0 >= 490 or x1 <= 226 or x0 >= 798 or (x0 >= 758 and y0 >= 464)
    block("RoofBarriers", "Edge", "", (x0 - .5, y0 - .5, x1 + .5, y1 + .5), FLOOR + base - 0.8, 27 if outside else 0)
block("RoofBarriers", "Edge", "", (156, 439.5, 226, 440.5), 0, 27); block("RoofBarriers", "Edge", "", (156, 463.5, 226, 464.5), 0, 27)      # the walkway before it goes under the map
block("RoofBarriers", "Edge", "", (745, 463.5, 758, 464.5), 0, 27)
for r in L.POCKETS: block("Walls", "Pocket", "pocket", r, FLOOR + L.DOWN - 0.8, FLOOR + L.DOWN + L.CEILING)
for r in L.POCKET_ROOFS: block("Shelter", "Roof", "pocket", r, FLOOR + L.DOWN + L.CEILING, FLOOR + L.DOWN + L.CEILING + 0.8)
for name, a, b in L.CABLES:
    for end, p in (("From", a), ("To", b)): add("Ziplines/" + name, end, "Z", "", X(p[0]), FLOOR + L.DOWN + p[2], Z(p[1]), 0.4, 0.4, 0.4)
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
for *r, base, high in L.SHORT: block("Cover", "Breakable", "breakable", r, FLOOR + base, FLOOR + base + high)
for *r, base in L.LOWBOX: block("Cover", "HalfCover", "cover", r, FLOOR + base, FLOOR + base + 3)
for x0, y0, x1, y1, a, d, base, second in L.CRATES:
    w, h = (x1 - x0) / a, (y1 - y0) / d
    for i in range(a):
        for j in range(d):
            for k in range(2 if (i, j) in second else 1):
                block("Cover", "FullCover", "crate", (x0 + i * w, y0 + j * h, x0 + (i + 1) * w, y0 + (j + 1) * h), FLOOR + base + k * 5, FLOOR + base + k * 5 + 5)
for x0, y0, x1, y1, base, way in L.BREAKABLES:   # thinner than the wall they are in, so that one blast goes through; solid wall over them
    xm, ym = (x0 + x1) / 2, (y0 + y1) / 2
    block("Cover", "Breakable", "breakable", (x0, ym - 2, x1, ym + 2) if way == "NS" else (xm - 2, y0, xm + 2, y1), FLOOR + base, FLOOR + base + 11)
    block("Walls", "Building", "wall", (x0, y0, x1, y1), FLOOR + base + 11, TOP)
for name, *r, base in L.SITES: block("Floor", name, "siteA" if r[0] < 556 else "siteB", r, FLOOR + base, FLOOR + base + 0.1)
for team, a, b, _ in L.BARRIERS:
    across = a[0] == b[0]
    add("TeamWalls/" + team, "Barriers", "B", "", X((a[0] + b[0]) / 2), (FLOOR + TOP) / 2, Z((a[1] + b[1]) / 2), math.dist(a, b) * S + 0.6, TOP - FLOOR, 3, 90 if across else 0)
for name, x, y in L.SPAWNS:
    add("Spawns", name, "S", "", X(x), FLOOR + (L.HALL if name[0] == "D" else 0) + 0.1, Z(y), 14, 0.2, 14, 0 if name[0] == "A" else 180)
def height(x, y):
    return max([r[4] for r in L.WALK + L.DECKS if r[0] <= x <= r[2] and r[1] <= y <= r[3]])
for name, x, y in L.CALLOUTS:
    add("Callouts", name, "T", "", X(x), FLOOR + height(x, y) + 2, Z(y), 2, 2, 2)
add("Signs", "Sign A", "G", "siteA", X(215), 19, Z(184) + 0.12, 12, 7, 0.2, 180)
add("Signs", "Sign B", "G", "siteB", X(838), 17, Z(184) + 0.12, 12, 7, 0.2, 180)

# ---- for look/rig.py: every stretch of wall somebody can see, and where the rig is
import json
def ramp_at(x, y): return any(r[0] < x < r[2] and r[1] < y < r[3] for r in L.RAMPS)
def fronts():
    runs = {}
    for i, j in wall:
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (i + di, j + dj); inside = n in walk
            if n in wall or n in sills: continue
            foot = walk[n] if inside else None; x, y = mid(*n) if inside else (0, 0); slope = inside and ramp_at(x, y)
            line, a, b = (xs[i + (di > 0)], ys[j], ys[j + 1]) if di else (ys[j + (dj > 0)], xs[i], xs[i + 1])
            runs.setdefault((di, dj, line, foot, slope), []).append((a, b))
    out = []
    for (di, dj, line, foot, slope), parts in sorted(runs.items(), key=str):
        parts.sort(); joined = [list(parts[0])]
        for a, b in parts[1:]:
            if abs(a - joined[-1][1]) < 1e-6: joined[-1][1] = b
            else: joined.append([a, b])
        for a, b in joined: out.append(((line, a, line, b) if di else (a, line, b, line)) + (di, dj, foot, slope))
    return out
json.dump(dict(fronts=fronts(), under=rects(near | wall), walls=walls), open(os.path.join(here, "look/fronts.json"), "w"))
LOOKS = {  # material (what it sounds like and how bullets go through it), colour, and the MaterialVariant drawn over it (look/install.luau)
    "floor": ("DiamondPlate", (122, 138, 134), "Rig Deck"), "raised1": ("DiamondPlate", (158, 104, 88), "Rig Deck"), "raised2": ("DiamondPlate", (138, 146, 156), "Rig Deck"),
    "raised3": ("DiamondPlate", (164, 168, 172), "Rig Deck"), "dais": ("DiamondPlate", (178, 128, 76), "Rig Deck"), "ramp": ("DiamondPlate", (120, 124, 130), "Rig Deck"),
    "grate": ("DiamondPlate", (176, 180, 186), "Rig Grating"), "wall": ("Metal", (196, 203, 208), "Rig Steel"), "pillar": ("Metal", (58, 108, 164), "Rig Steel"),
    "cover": ("Metal", (190, 160, 70), "Rig Corr"), "pocket": ("Metal", (206, 104, 48), "Rig Corr"), "crate": ("WoodPlanks", (150, 120, 92), ""), "breakable": ("Plaster", (250, 246, 236), "Rig Breach"),
    "siteA": ("DiamondPlate", (206, 128, 66), "Rig Deck"), "siteB": ("DiamondPlate", (84, 138, 196), "Rig Deck"),
}
def num(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s
json.dump(rows, open(os.path.join(here, "look/rows.json"), "w"))
data, last = [], None
for r in rows:
    if r[:4] != last:
        last = r[:4]; data.append("#" + "|".join(last))
    data.append(" ".join(map(num, r[4:] if r[10] else r[4:10])))
code = open(os.path.join(here, "build_template.luau")).read()
code = code.replace("--LOOKS--", "\n".join(f"\t{k} = {{ Enum.Material.{m}, Color3.fromRGB{c}, \"{v}\" }}," for k, (m, c, v) in LOOKS.items()))
code = code.replace("--DATA--", "\n".join(data)).replace("--NAME--", NAME).replace("--SEA--", str(L.SEA)).replace("--MIDDLE--", f"{CX}, 0, {CZ}")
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
for r in L.BREAKABLES: box(r[:4], (230, 150, 40))
for r in L.OPEN: box(r[:4], (110, 210, 230))
for r in L.DECKS + L.STAIRS + L.DOORS: box(r[:4], (190, 170, 230))
for r in L.POCKETS: box(r, (200, 90, 30))
for n, a, b in L.CABLES: d.line((a[0] * k, a[1] * k, b[0] * k, b[1] * k), fill=(20, 20, 20), width=3)
for t, a, b, drawn in L.BARRIERS: d.line((a[0] * k, a[1] * k, b[0] * k, b[1] * k), fill=(170, 0, 200) if drawn else (255, 0, 120), width=8)
for _, x, y in L.SPAWNS: d.ellipse((x * k - 10, y * k - 10, x * k + 10, y * k + 10), fill=(30, 160, 60))
Image.blend(pic, plan, 0.6).crop((220, 60, 1930, 1230)).save(os.path.join(here, "check.png"))
