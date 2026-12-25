"""The trouser legs, where they go down into the wraps, drawn in a little so that they do not come through them. build.py calls it last; it moves points only, so the pictures stay right."""
import bpy,numpy as np
S=3.483333
def tuck(o,k=1.,by=.05,top=1.585):
    """k: how many studs one unit of the mesh is"""
    me=o.data; n=[m.name.split(".")[0] for m in me.materials]; T={i for p in me.polygons if n[p.material_index]=="Trousers" for i in p.vertices}; W=np.array([me.vertices[i].co[:] for p in me.polygons if n[p.material_index]=="Wrap" for i in p.vertices])*k; c=0
    for i in T:
        v=me.vertices[i]; z=v.co.z*k
        if z>top: continue
        s=1 if v.co.x>0 else -1; q=W[(W[:,0]*s>0)&(abs(W[:,2]-z)<.12)]; m=(q.min(0)+q.max(0))/2; d=np.array((v.co.x*k-m[0],v.co.y*k-m[1])); d*=max(1-by/np.hypot(*d),.5); v.co.x,v.co.y=(m[0]+d[0])/k,(m[1]+d[1])/k; c+=1
    print("REC trouser points tucked into the wraps",c)
if __name__=="__main__": tuck(bpy.data.objects["PlayerBase_Trousers"],S); bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath,compress=True)
