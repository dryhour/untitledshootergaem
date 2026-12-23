"""Mesh checks on both _Game files, then re-import every FBX and compare it with its .blend."""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, bmesh, numpy as np
BN={}
for OUT in("PlayerBase","PlayerBaseFemale"):
    bpy.ops.wm.open_mainfile(filepath=f"{H}/{OUT}_Game.blend"); A={}; tot=[0,0]; ao=bpy.data.objects["Armature"]
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        bm=bmesh.new(); bm.from_mesh(o.data); skin=o.name.startswith("PlayerBase_"); w=[[g.weight for g in v.groups] for v in o.data.vertices]
        bad=dict(loose=sum(not v.link_faces for v in bm.verts),multi=sum(len(e.link_faces)>2 for e in bm.edges),zero=sum(f.calc_area()<1e-10 for f in bm.faces),nan=int((~np.isfinite(np.array([v.co[:] for v in bm.verts]))).sum()),uv=len(o.data.uv_layers)-1)
        if skin: bad.update(infl=sum(len(x)>4 for x in w),weight=sum(abs(sum(x)-1)>1e-3 for x in w))
        else: bad["open"]=sum(e.is_boundary for e in bm.edges)
        tot[0 if skin else 1]+=sum(len(f.verts)-2 for f in bm.faces); bm.free()
        if any(bad.values()): print("  !",OUT,o.name,{k:v for k,v in bad.items() if v})
        A[o.name]=np.array([(o.matrix_world@v.co)[:] for v in o.data.vertices])
    bones={b.name:np.array([*b.head_local,*b.tail_local,*np.array(b.matrix_local.to_3x3()).ravel()]) for b in ao.data.bones}; par={b.name:b.parent and b.parent.name for b in ao.data.bones}; BN[OUT]=bones
    print(OUT,"objects",len(A),"tris bending",tot[0],"pieces",tot[1],"bones",len(bones))
    for sfx in("Game","Pieces"):
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f"{H}/{OUT}_{sfx}.fbx"); w=0; n=0
        for o in bpy.data.objects:
            if o.type=="MESH":
                q=np.array([(o.matrix_world@v.co)[:] for v in o.data.vertices]); a=A[o.name]; n+=1; assert len(q)==len(a),(o.name,len(q),len(a)); w=max(w,np.abs(q-a).max())
            elif o.type=="ARMATURE": print("   bones",len(o.data.bones),"same parents",{b.name:b.parent and b.parent.name for b in o.data.bones}==par,"head diff mm",round(max(np.abs(np.array((o.matrix_world@b.head_local)[:])-bones[b.name][:3]).max() for b in o.data.bones)*1000,4))
        print("  ",sfx,"meshes",n,"worst difference mm",round(w*1000,4))
a,b=BN.values(); print("male vs female skeleton, most:",max(np.abs(a[k]-b[k]).max() for k in a), "same names",a.keys()==b.keys())
