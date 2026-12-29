"""What stands in the small Nuked Town's two corners the big map has no piece for: W, the west side of the attackers' camp, and M, the west
end of the market. The rest of both spawns are the big map's own pieces. blender -b -t 4 -P spawns.py -> spawns.blend, spawns.json
W is built 85 studs to the north, where the camp stands on the big map, so its sand meets the camp's; export.py moves it."""
import os
H = os.path.dirname(os.path.abspath(__file__)) + '/'; T = H + '../towers/spawns/'
import sys; sys.path.insert(0, T)
s = open(T + 'build_spawns.py').read(); s = s[:s.index('# ================================================================== ATTACKERS')] + s[s.index('def finish(coll):'):s.index('for t in TRUCKS:')]
s = s.replace("HERE+'../layout.json'", repr(H + 'layout.json')); g = globals(); __file__ = T + 'build_spawns.py'; exec(compile(s, T + 'build_spawns.py', 'exec'), g)
flat = list(RECT); NORTH = Vector((0, 0, 85)); RECT[:] = [(p + NORTH, r, h) for p, r, h in flat]
E_ = lambda v, a, b: min(v - a, b - v)
sandground('W', -91, -66, -184, -139, lambda x, z: z + 176)
cliff('W', (-90.6, -139.6), (-63, -139.6), (0, -1), 9.5, 24, 14, ends=(0, 1)); cliff('W', (-89.6, -139), (-89.6, -151), (1, 0), 7.5, 20, 21, ends=(0, 1))
for a in ((-70.5, -145.6, 2.4, 8), (-66.6, -143.8, 1.4, 9)): boulder('W', a[0], a[1], a[2], a[3], turn=a[3] * 1.3)
dune('W', (-63, -140.2), (-50, -140.2), (0, -1), 5, 1.6, 16, solid=False); dune('W', (-89.7, -170), (-89.7, -184), (1, 0), 4.5, 1.6, 7)
palm('W', -74, -145, 24, (2.5, -3), 11); palm('W', -58.5, -142.4, 21, (-2.5, -2.5), 19)
R = random.Random(12)
for x0, x1, z0, z1, n in ((-79, -52, -147, -142, 13), (-88, -84, -183, -172, 7)):
    for _ in range(n):
        x, y = R.uniform(x0, x1), R.uniform(z0, z1)
        if not inwall(x, y, .6): grass('W', x, y, R.uniform(.7, 1.35)) if R.random() < .8 else shrub('W', x, y, R.uniform(.9, 1.5), 1, 6)
container('W', -85.0, -162.0, pi / 2); generator('W', -77.0, -149.4, .1); barrel('W', -81.6, -149.6, 0); barrel('W', -82.6, -151.4, 6)
crate('W', -78.6, -157.0, .1); crate('W', -78.8, -160.2, -.1); crate('W', -78.7, -158.6, .25, 3.78); crate('W', -78.5, -168.4, .2, 1, (2.6, 2.2, 4.2)); tyre('W', -78.9, -164.6, 4)
sandbags('W', [(-69, -158), (-62.5, -156.4)], 4); barrel('W', -65.6, -168.2, 0); barrel('W', -63.4, -168.6, 6)
RECT[:] = flat
cc = [(i, j) for i in range(-14, 3) for j in range(-116, -105) if not inwall(i * 4 + 2, j * 4 + 2, -1) and -460 < j * 4 + 2 < -429]
paving('M', [c for c in cc if c[0] < -6], set(cc) | {(i, j) for i in range(-6, 21) for j in range(-116, -107)})
stall('M', -31.5, -459.4, 0, 8.6, 9, fruit=(1, 2, 0)); stall('M', -44.5, -459.0, 0, 8.6, 10, dep=3.9, fruit=(0, 1, 2))
[jar('M', x, z, q) for x, z, q in ((-38.0, -458.2, 1.2), (-51.2, -458.4, 1.15), (-53.0, -457.0, .75), (-24.2, -458.2, 1.2), (-14.0, -431.8, 1.2), (-12.2, -431.4, .8))]
crate('M', -52.3, -446.0, .05); crate('M', -52.4, -442.8, -.1); crate('M', -52.3, -444.4, .3, 3.78); barrel('M', -52.6, -449.4, 6)
banner('M', -30, -429.5, pi, 20.5, 4.2, 8, 1); banner('M', -4, -429.5, pi, 19.5, 4.6, 8.5, 1)
for a, b in (((-34, 18.5, -459.5), (-30, 18.5, -430.5)), ((-48, 18.5, -459.5), (-44, 18.5, -430.5)), ((-10, 18.5, -430.5), (-21, 18.5, -459.5))): rope('M', a, b, 2.2, 'bulb', 9)
bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear(); info = finish('SPAWNS')
json.dump(dict(col=COL, n=len(COL)), open(H + 'spawns.json', 'w'), indent=0); bpy.ops.wm.save_as_mainfile(filepath=H + 'spawns.blend'); print('SOLID', len(COL), max(info.values()))
