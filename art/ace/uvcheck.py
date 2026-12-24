"""Finds parts that share a spot on the sheet:  blender -b ace.blend --python uvcheck.py"""
import bpy,numpy as np
N=2048; own=np.full((N,N),-1,np.int32); bad={}; names=[]; k=0
for o in bpy.data.objects:
    if o.type!="MESH" or "Glow" in o.name: continue
    uv=o.data.uv_layers[0].data
    for p in o.data.polygons:
        q=np.array([uv[i].uv[:] for i in p.loop_indices])*N; c=q.mean(0); q=c+(q-c)*(1-min(.5,1.5/max(1e-6,np.linalg.norm(q-c,axis=1).min()))); names.append((o.name,o.data.materials[p.material_index].name,tuple(np.round(p.center*3.4833,2))))
        lo=np.maximum(np.floor(q.min(0)).astype(int),0); hi=np.minimum(np.ceil(q.max(0)).astype(int),N-1); x,y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1)); e=[(q[(i+1)%3]-q[i]) for i in range(3)]
        s=[e[i][0]*(y+.5-q[i][1])-e[i][1]*(x+.5-q[i][0]) for i in range(3)]; m=((s[0]>0)&(s[1]>0)&(s[2]>0))|((s[0]<0)&(s[1]<0)&(s[2]<0)); a=own[y[m],x[m]]
        for t in np.unique(a[a>=0]): n=(a==t).sum(); bad[(t,k)]=n
        own[y[m],x[m]]=k; k+=1
print("UVC overlapping pairs",len(bad),"px",sum(bad.values()),"sheet used %.2f"%((own>=0).mean()))
for (a,b),n in sorted(bad.items(),key=lambda t:-t[1])[:12]: print("UVC",n,names[a],names[b])
