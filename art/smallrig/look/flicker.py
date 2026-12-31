# blender -b rig.blend -t 2 -P flicker.py : lists faces that lie in one plane over each other (they would flicker), where somebody could see them
import bpy, json, os, collections
H = os.path.dirname(os.path.abspath(__file__)) + '/'; F = collections.defaultdict(list); BOX = []
def put(ax, sg, at, r, who): F[ax, sg, round(at / .05)].append((at, r, who))
for r in json.load(open(H + 'rows.json')):
    folder, name, kind, look, x, y, z, sx, sy, sz, turn = r
    if kind != 'P' or not look: continue
    lo, hi = (x - sx / 2, y - sy / 2, z - sz / 2), (x + sx / 2, y + sy / 2, z + sz / 2); BOX.append((lo, hi))
    for ax in range(3):
        u, v = [i for i in range(3) if i != ax]
        for sg, at in ((1, hi[ax]), (-1, lo[ax])): put(ax, sg, at, (lo[u], lo[v], hi[u], hi[v]), '#' + name)
for o in bpy.data.collections['RIG'].objects:
    me = o.data
    for p in me.polygons:
        q = [me.vertices[i].co for i in p.vertices]; q = [(c.x, c.z, -c.y) for c in q]; n = (p.normal.x, p.normal.z, -p.normal.y); ax = max(range(3), key=lambda i: abs(n[i]))
        if abs(n[ax]) < .9995 or len(q) != 4: continue
        u, v = [i for i in range(3) if i != ax]; us, vs = sorted(c[u] for c in q), sorted(c[v] for c in q)
        if us[1] - us[0] > .01 or vs[1] - vs[0] > .01: continue
        put(ax, 1 if n[ax] > 0 else -1, q[0][ax], (us[0], vs[0], us[3], vs[3]), o.name)
def inside(p): return any(all(lo[i] + .001 < p[i] < hi[i] - .001 for i in range(3)) for lo, hi in BOX)
seen = collections.Counter(); where = {}
for (ax, sg, k), here in F.items():
    more = F.get((ax, sg, k + 1), [])
    for i, (a, r, w) in enumerate(here):
        for b, t, z in here[i + 1:] + more:
            if abs(a - b) > .012 or (w[0] == '#' and z[0] == '#'): continue
            c = (max(r[0], t[0]), max(r[1], t[1]), min(r[2], t[2]), min(r[3], t[3])); d0, d1 = c[2] - c[0], c[3] - c[1]
            if d0 < .1 or d1 < .1 or d0 * d1 < .15: continue
            u, v = [j for j in range(3) if j != ax]; p = [0, 0, 0]; p[ax] = a + sg * .03; p[u], p[v] = (c[0] + c[2]) / 2, (c[1] + c[3]) / 2
            if inside(p) or (p[1] < -14 and ax != 1): continue
            m = tuple(sorted((w.split('_', 1)[-1], z.split('_', 1)[-1]))); m += ('xyz'[ax] + '+-'[sg < 0],); seen[m] += d0 * d1; where.setdefault(m, []).append((round(d0 * d1, 1), [round(q, 1) for q in p]))
for m, v in seen.most_common(40): print('FL', round(v, 1), m, sorted(where[m], reverse=True, key=lambda q: q[0])[:3])
