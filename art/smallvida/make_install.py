import json, os
H = os.path.dirname(os.path.abspath(__file__)) + '/'
import sys; sys.path.insert(0, H); import layout as L
MODELS = [134796078250830, 70742196485629]      # work/town_1.glb and town_2.glb, uploaded
PASS = (-136.15, -116.193)      # the stall behind A's crates: with it in the way the bots' paths go round by the corner
X = lambda p: 1880 + (p - 557) * .55; Z = lambda p: -309.5 + (p - 321.5) * .55; g = lambda v: '%g' % round(v, 3)
s = open(H + 'install.tpl.luau').read()
for k, v in (('models', ', '.join(map(str, MODELS))), ('parts', open(H + 'parts.txt').read()), ('props', ';'.join(' '.join(map(g, p)) for p in json.load(open(H + 'work/props.json'))['solids'])),
             ('low', ';'.join(' '.join(map(g, p)) + (' 1' if abs(p[0] - PASS[0]) + abs(p[2] - PASS[1]) < .1 else '') for p in json.load(open(H + 'work/props.json'))['low'])),
             ('areas', ';'.join(' '.join([a[0], g(X(a[1])), g(Z(a[2])), g(X(a[3])), g(Z(a[4]))]) for a in L.AREAS))): assert s.count('--' + k + '--') == 1; s = s.replace('--' + k + '--', v)
open(H + 'install.luau', 'w').write(s); print(len(s))
