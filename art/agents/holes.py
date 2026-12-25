"""Looks for places where one sees through the character (Studio does not draw a face from behind):  blender -b x.blend --python holes.py -- [min z] [max z]
Prints the share of its outline that is such a hole, and where the worst are (studs)."""
import bpy,math,sys,numpy as np; from mathutils import Vector as V; from mathutils.bvhtree import BVHTree
S=3.483333; vs,fs=[],[]
for o in bpy.data.objects:
    if o.type=="MESH" and o.name.startswith("PlayerBase_"): k=len(vs); vs+=[v.co*S for v in o.data.vertices]; fs+=[[k+i for i in p.vertices] for p in o.data.polygons]
T=BVHTree.FromPolygons(vs,fs); tot=bad=0; G={}
for az in range(0,360,30):
    for el in(-15,5,30):
        a,e=math.radians(az),math.radians(el); d=-V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); r=d.cross(V((0,0,1))).normalized(); u=r.cross(d)
        for i in np.arange(-1.6,1.6,.03):
            for j in np.arange(-3.3,3.4,.03):
                q=V((0,0,3.13))+r*i+u*j-d*5; first=None; ok=False
                for _ in range(40):
                    h=T.ray_cast(q,d,20)
                    if h[0] is None: break
                    if h[1].dot(d)<0: ok=first is None or (h[0]-first).length<.35; break
                    first=first or h[0]; q=h[0]+d*1e-4
                if first is None and h[0] is None: continue
                tot+=1
                if not ok and first: bad+=1; k=tuple(round(x/.3)*.3 for x in first); G[k]=G.get(k,0)+1
print("HOLES %.3f%% of %d"%(100*bad/tot,tot),[(tuple(round(x,1) for x in k),n) for k,n in sorted(G.items(),key=lambda x:-x[1])[:9]])
