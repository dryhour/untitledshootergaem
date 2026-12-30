"""python3-in-Blender check of what moves: blender -b -P motion.py -- <blend> . Bolt and handle go back by what GunBuilder says; the magazine goes along ReloadHolds' Out. Reports how deep each goes into any other part on the way (studs), at rest and moving."""
import bpy,sys,json,os
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]); cfg=json.load(open(os.path.dirname(os.path.abspath(__file__))+'/moves.json'))[os.path.basename(a[0])[:-6]]
O={o.name:o for o in bpy.data.objects if o.type=='MESH'}
def tree(o): return BVHTree.FromPolygons([(v.co+o.location)[:] for v in o.data.vertices],[p.vertices[:] for p in o.data.polygons])
T={n:tree(o) for n,o in O.items()}
for name,m in cfg.items():
    d=V((m['dir'][0],-m['dir'][2],m['dir'][1])).normalized(); vs=[v.co+O[name].location for v in O[name].data.vertices]; tr=T[name]; line=[]
    for k in range(6):
        off=d*m['far']*k/5; moved=BVHTree.FromPolygons([(v+off)[:] for v in vs],[p.vertices[:] for p in O[name].data.polygons]); hit=[]
        for n,t in T.items():
            if n==name: continue
            q=moved.overlap(t)
            if q: w=O[n]; C=[w.data.polygons[b].center+w.location for _,b in q]; hit.append(n+(f" (x {min(c.x for c in C):.2f}..{max(c.x for c in C):.2f}, y {min(c.z for c in C):.2f}..{max(c.z for c in C):.2f}, side {max(abs(c.y) for c in C):.3f})" if k==1 else ''))
        line.append(f"{m['far']*k/5:.2f}: {', '.join(hit) or 'free'}")
    print(f'{name} is its own mesh, moves {m["far"]:.3f} studs.  touches '+' | '.join(line))
