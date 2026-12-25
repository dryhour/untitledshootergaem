"""Does any part of the sheet lie on another?  blender -b graverobber.blend --python uvcheck.py"""
import bpy,numpy as np
N=2048; cov=np.zeros((N,N),np.int16)
for o in bpy.data.objects:
    if o.type!="MESH" or "Eye" in o.name or "Mouth" in o.name: continue
    u=np.empty(len(o.data.loops)*2); o.data.uv_layers["UVMap"].data.foreach_get("uv",u); own=np.zeros((N,N),np.int16)
    for t in u.reshape(-1,3,2)*N-.5:
        lo=np.maximum(np.floor(t.min(0)).astype(int),0); hi=np.minimum(np.ceil(t.max(0)).astype(int)+1,N); gx,gy=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1])); f=lambda a,b:(b[0]-a[0])*(gy-a[1])-(b[1]-a[1])*(gx-a[0]); w=np.stack([f(t[0],t[1]),f(t[1],t[2]),f(t[2],t[0])]); ok=(w>.02).all(0)|(w<-.02).all(0); own[gy[ok],gx[ok]]+=1
    print("UVC",o.name,"covers",int((own>0).sum()),"twice",int((own>1).sum())); cov+=own
print("UVC all: used %.2f, twice %d"%((cov>0).mean(),(cov>1).sum()))
