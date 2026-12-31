"""layout.py -> parts.txt: the solid parts, made by the big map's own build.py (art/skyline) from the small layout. python3 solids.py"""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)) + '/'; sys.path.insert(0, H)
for BIG in (H + '../skyline/', H + '../../.claude/worktrees/skyline-map-7eb37f/art/skyline/'):
    if os.path.exists(BIG + 'build.py'): break
s = open(BIG + 'build.py').read(); s = s[:s.index('# ---------------------------------------------------------------- the beach round it')]
def sub(a, b, n=1):
    global s
    assert s.count(a) == n, (s.count(a), a); s = s.replace(a, b)
i, j = s.index('FLOORS = ['), s.index('for r in FLOORS:'); s = s[:i] + 'FLOORS = L.FLOORS\n' + s[j:]
sub('"siteA" if r[0] < 600 else "siteB"', '"siteA" if r[0] < 557 else "siteB"')
sub('for px in (585, 640, 695)', 'for px in L.LAMPS'); sub('Z(237), 2.4', 'Z(RIDGE), 2.4')
sub('X(325), 16, Z(188) + 0.45', 'X(L.SIGNS[0][1]), 16, Z(L.SIGNS[0][2]) + 0.45'); sub('X(835), 16, Z(217) + 0.45', 'X(L.SIGNS[1][1]), 16, Z(L.SIGNS[1][2]) + 0.45')
sub('CX - 150, 62, CZ + 215, 1, 1, 1, -16, -32, 0', '*L.CAMERA')
exec(compile(s, BIG + 'build.py', 'exec'))
g = lambda v: '%g' % round(v, 3)
# a crate is a copy of the big map's crate in the same stack: by how much that stack has moved
import importlib.util
q = importlib.util.spec_from_file_location('big', BIG + 'layout.py'); big = importlib.util.module_from_spec(q); q.loader.exec_module(big); move = []
for m, o in zip(L.BOXES, big.BOXES):
    assert m[4:] == o[4:] and abs(m[2] - m[0] - o[2] + o[0]) < .01 and abs(m[3] - m[1] - o[3] + o[1]) < .01, (m, o)
    move += [((m[0] - o[0]) * S, (m[1] - o[1]) * S)] * (m[4] * m[5] + len(m[8]))
rows = [r[:10] + move.pop(0) + (0,) if r[0] == 'Cover' else r for r in rows]; assert not move
open(H + 'parts.txt', 'w').write(';'.join(' '.join([r[0], r[1].replace(' ', '_'), r[2], *map(g, r[4:])]) for r in rows))
from collections import Counter
print(Counter((r[0], r[1]) for r in rows), len(rows), 'parts')
