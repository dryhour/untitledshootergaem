"""The 1v1 map (Scrims) as rows in the way art/towers/build.py reads them. Scrims is a part of Nuked Town with some of the
ways closed off, 304 studs to its west: OFF puts it back over Nuked Town, so the same places get the same looks."""
import json, math, os
H = os.path.dirname(os.path.abspath(__file__)); OFF = 304
def rows(text):
    town = json.load(open(H + '/../towers/layout.json')); out = []
    for line in text.strip().split('\n'):
        a, p, s, r, more = line.split('|'); f, name, cls = a.rsplit(' ', 2) if a.count(' ') == 2 else (a.split(' ')[0], ' '.join(a.split(' ')[1:-1]), a.split(' ')[-1])
        if f not in ('Floor', 'Walls', 'Cover', 'Ramps', 'Spawns'): continue
        p = [float(v) for v in p.split()]; p[0] = round(p[0] + OFF, 2); s = [float(v) for v in s.split()]; t = math.radians(float(r.split()[1]))
        rot = [round(v, 9) + 0 for v in (math.cos(t), 0, math.sin(t), 0, 1, 0, -math.sin(t), 0, math.cos(t))]
        same = [q for q in town if q['folder'] == f and max(abs(q['pos'][i] - p[i]) for i in range(3)) < .3 and max(abs(q['size'][i] - s[i]) for i in range(3)) < .3]
        out.append(dict(folder=f, name=name, kind='PW' if cls == 'WedgePart' else 'PB', size=s, pos=p, rot=rot, mat=same[0]['mat'] if same else 'Conc', town=bool(same)))
    return out
