"""blender -b -P run.py -- <gun module> <out folder>: builds a gun, lists its triangles, saves <out>/<gun>.blend and its outlines for check.py"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); a=sys.argv[sys.argv.index('--')+1:]
GUNS={'m4':'Klobb M4-A1 TACTICAL'}      # the others bring their own BOX
import bpy,importlib,time,numpy as np
bpy.ops.wm.read_factory_settings(use_empty=True); t=time.time(); os.makedirs(a[1],exist_ok=True); objs,P=importlib.import_module(a[0]).build(); n=0; o={}
import re,json; from mathutils import Vector as V,Matrix; C=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
H=os.path.dirname(os.path.abspath(__file__)); M=sys.modules[a[0]]; inv={n:{'cf':c,'s':s} for n,(c,s) in M.BOX.items()} if hasattr(M,'BOX') else {p['n']:p for g in json.load(open(H+'/data/inventory.json')) if g['gun']==GUNS[a[0]] for p in g['parts']}
for q in P:      # each part to exactly the old one's box, so it can take its place
    p=inv[q.name]; vs=q.obj.data.vertices
    for i,(b,s,k) in enumerate(((0,1,'x'),(2,1,'y'),(1,-1,'z'))):
        l=min(v.co[b]*s for v in vs); h=max(v.co[b]*s for v in vs); c,z=p['cf'][i],p['s'][i]
        if k in getattr(M,'LOOSE',{}).get(q.name,''): z=h-l
        f=z/(h-l); m=abs((l+h)/2-c); assert abs(f-1)<.08,(q.name,k,f)
        if abs(f-1)*(h-l)>.003 or m>.003: print(f'   FIT {q.name} {k}: {f:.3f} times, moved {(l+h)/2-c:+.3f}')     # a big one shifts everything in the part: mend the outline instead
        for v in vs: v.co[b]=s*((v.co[b]*s-(l+h)/2)*f+c)
    if q.name in getattr(M,'LOCAL',()):      # drawn in the old part's own frame, which sits turned in the gun: turn it in place
        r=p['cf'][3:]; T=C@Matrix((r[0:3],r[3:6],r[6:9]))@C.transposed(); m=V((p['cf'][0],-p['cf'][2],p['cf'][1])); q.obj.data.transform(Matrix.Translation(m)@T.to_4x4()@Matrix.Translation(-m))
for q in P:
    me=q.obj.data; c=np.array([(v.co.x,v.co.z,-v.co.y) for v in me.vertices]); lo,hi=c.min(0),c.max(0); n+=q.tris; print(f"{q.name:32s} {q.tris:5d} tris  size {np.round(hi-lo,3)}  middle {np.round((hi+lo)/2,3)}  UVs: {100*q.uvs[1]/q.uvs[0]:.1f}% of the area stretched, {100*q.uvs[2]:.0f}% of edges are seams")
    if 'each' in a: print('   ',sorted(q.each,reverse=True)[:14])
    o[q.name+'|v']=c; o[q.name+'|f']=np.array([p.vertices[:] for p in me.polygons])
np.savez_compressed(f'{a[1]}/{a[0]}_mesh.npz',**o); print('TOTAL',n,'triangles,',round(time.time()-t,1),'s'); bpy.ops.wm.save_as_mainfile(filepath=f'{a[1]}/{a[0]}.blend')
