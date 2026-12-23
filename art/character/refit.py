"""Stage 4: fit the finished character to the game's own R15 body.
Reads <OUT>.blend. Writes <OUT>_Game.blend/.fbx (one bending body: joints where the game has them, head and hands apart),
<OUT>_Pieces.fbx (the same body cut into the 15 limbs, standing in the game's rest pose) and game_fit.json (where each limb goes)."""
import sys,os,math,json; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, bmesh, numpy as np, cfg
from mathutils import Vector, Matrix
S=6.27/1.8; R15=json.load(open(H+"/r15.json")); rb=lambda p:Vector((-p[0],p[2],p[1]))/S     # Roblox studs -> Blender metres
bpy.ops.wm.open_mainfile(filepath=H+f"/{cfg.OUT}.blend"); ao=bpy.data.objects["Armature"]; ao.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
for b in ao.pose.bones: b.matrix_basis=Matrix(); [b.constraints.remove(c) for c in list(b.constraints)]
OB={o.name:o for o in bpy.data.objects if o.type=="MESH"}; B=ao.data.bones; hd={b.name:b.head_local.copy() for b in B}; tl={b.name:b.tail_local.copy() for b in B}; zx={b.name:b.matrix_local.to_3x3().col[2].copy() for b in B}
SIDES=(("_l","Left",1),("_r","Right",-1)); SKIP="PlayerBase_"
# ---------------------------------------------------------------- lengths: knees, hips and elbows where the game has them
KZ=np.array([0,.15,.41,hd["calf_l"].z*S,hd["thigh_l"].z*S,3.93,4.4,7]); KT=np.array([0,.15,.41,R15["joints"]["LeftKnee"][1],R15["joints"]["LeftHip"][1],3.93,4.4,7])
def pchip(x,y):
    h=np.diff(x); d=np.diff(y)/h; m=np.zeros(len(x)); m[0],m[-1]=d[0],d[-1]
    for i in range(1,len(x)-1): w1,w2=2*h[i]+h[i-1],h[i]+2*h[i-1]; m[i]=(w1+w2)/(w1/d[i-1]+w2/d[i])
    def f(q):
        i=np.clip(np.searchsorted(x,q)-1,0,len(h)-1); t=(q-x[i])/h[i]
        return y[i]*(1+2*t)*(1-t)**2+h[i]*m[i]*t*(1-t)**2+y[i+1]*t*t*(3-2*t)+h[i]*m[i+1]*t*t*(t-1)
    return f
zf=pchip(KZ,KT)
def zwarp(P): P=P.copy(); P[:,2]=zf(P[:,2]*S)/S; return P
ARM={}; FT=R15["joints"]
for s,n,k in SIDES:
    h,e,w=hd["upperarm"+s],hd["lowerarm"+s],hd["hand"+s]; a=(e-h); b=(w-e); E=rb(FT[n+"Elbow"]); W=rb(FT[n+"Wrist"]); sh=Vector((h.x,0,h.z))
    ARM[s]=(h,a.normalized(),a.length,(E-sh).length/a.length,e,b.normalized(),b.length,(W-E).length/b.length)
    print("arm",s,"upper x%.3f lower x%.3f"%(ARM[s][3],ARM[s][7]))
def armwarp(P,s,seg):
    h,a,la,s1,e,b,lb,s2=ARM[s]; ha,a_,ea,b_=map(np.array,(h,a,e,b)); de=a_*la*(s1-1); dw=de+b_*lb*(s2-1)
    if seg==0: t=np.maximum((P-ha)@a_,0); return P+np.outer(t*(s1-1),a_)
    if seg==1: t=np.maximum((P-ea)@b_,0); return P+de+np.outer(t*(s2-1),b_)
    return P+dw
FING=("thumb","index","middle","ring","pinky")
def seg(b):
    for s,_,_ in SIDES:
        if b.endswith(s):
            c=b[:-2]
            if c=="upperarm": return s,0
            if c.startswith("lowerarm"): return s,1
            if c=="hand" or c.startswith(FING): return s,2
    return None
def warp(P,W,G):
    Z=zwarp(P); out=np.zeros_like(P); done=np.zeros(len(P))
    for j,g in enumerate(G):
        if W[:,j].max()<=0: continue
        q=seg(g); X=Z if q is None else armwarp(P,*q); out+=W[:,j:j+1]*X; done+=W[:,j]
    return out/done[:,None]
def weights(o):
    G=[g.name for g in o.vertex_groups]; W=np.zeros((len(o.data.vertices),len(G)))
    for v in o.data.vertices:
        for g in v.groups: W[v.index,g.group]=g.weight
    return W,G
co=lambda o:np.array([v.co[:] for v in o.data.vertices])
DATA={}
for n,o in OB.items(): W,G=weights(o); P=warp(co(o),W,G); o.data.vertices.foreach_set("co",P.ravel()); o.data.update(); DATA[n]=(P,W,G)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT")
for e in ao.data.edit_bones:
    q=seg(e.name); X=np.array([hd[e.name][:],tl[e.name][:]]); X=zwarp(X) if q is None or e.name=="root" else armwarp(X,*q); e.head,e.tail=X; e.align_roll(zx[e.name])
bpy.ops.object.mode_set(mode="OBJECT"); hd={b.name:b.head_local.copy() for b in B}; tl={b.name:b.tail_local.copy() for b in B}
# ---------------------------------------------------------------- where each limb goes on the game's body, standing at rest
def frame(axis,side): a=axis.normalized(); x=(side-a*side.dot(a)).normalized(); return Matrix((x,a,x.cross(a))).transposed()
def place(p,q,R): M=R.to_4x4(); M.translation=q-R@p; return M
DEPTH=Vector((0,.05/S,0)); T={k:Matrix.Translation(DEPTH) for k in("LowerTorso","UpperTorso","Head")}; FWD=Vector((0,-1,0))
for s,n,k in SIDES:
    E,W=rb(FT[n+"Elbow"]),rb(FT[n+"Wrist"]); h,e,w=hd["upperarm"+s],hd["lowerarm"+s],hd["hand"+s]; sh=Vector((h.x,0,h.z)); flex=-B["lowerarm"+s].matrix_local.to_3x3().col[2]
    fl=B["lowerarm"+s].matrix_local.to_3x3().col[2]
    ix,pk=hd["index_01"+s],hd["pinky_01"+s]; thumb=(ix-pk); mid=hd["middle_01"+s]
    fa=fl if fl.y<0 else -fl
    T[n+"UpperArm"]=place(h,sh,frame(E-sh,FWD)@frame(e-h,fa).transposed()); T[n+"LowerArm"]=place(e,E,frame(W-E,FWD)@frame(w-e,fa.lerp(thumb.normalized(),.5)).transposed())
    T[n+"Hand"]=place(w,W,frame(Vector((0,0,-1)),FWD)@frame(mid-w,thumb).transposed())
    x=.345*k/S; Hp,Kn,An=rb(FT[n+"Hip"]),rb(FT[n+"Knee"]),rb(FT[n+"Ankle"]); Hp.x=Kn.x=An.x=x
    a,c,f=hd["thigh"+s],hd["calf"+s],hd["foot"+s]; t=(c.z-.41/S)/(c.z-f.z); an=c.lerp(f,t)
    T[n+"UpperLeg"]=place(a,Hp,frame(Kn-Hp,FWD)@frame(c-a,FWD).transposed()); T[n+"LowerLeg"]=place(c,Kn,frame(An-Kn,FWD)@frame(an-c,FWD).transposed())
    T[n+"Foot"]=Matrix.Translation(An-an)
    print(n,"twist arm deg",round(math.degrees(fa.angle(FWD)),1),"knee meets",round(((T[n+'LowerLeg']@c)-(T[n+'UpperLeg']@c)).length*S,3),"ankle",round(((T[n+'LowerLeg']@an)-An).length*S,3),"elbow",round(((T[n+'UpperArm']@e)-E).length*S,3),"wrist",round(((T[n+'LowerArm']@w)-W).length*S,3))
def limb(b):
    for s,n,_ in SIDES:
        if b.endswith(s):
            c=b[:-2]
            for a,l in(("upperarm","UpperArm"),("lowerarm","LowerArm"),("hand","Hand"),("thigh","UpperLeg"),("calf","LowerLeg"),("foot","Foot"),("ball","Foot")):
                if c.startswith(a): return n+l
            if c.startswith(FING): return n+"Hand"
            if c=="eye": return "Head"
            return "UpperTorso"
    return {"root":"LowerTorso","pelvis":"LowerTorso","spine_01":"LowerTorso","neck_01":"Head","head":"Head"}.get(b,"UpperTorso")
C=Matrix(((-1,0,0),(0,0,1),(0,1,0)))      # Blender axes -> Roblox axes
def roblox(M): R=C@M.to_3x3()@C.transposed(); t=C@M.translation*S; return [round(v,6) for v in(*t,*R[0],*R[1],*R[2])]
json.dump({"studs_per_metre":S,"limb_of":{b.name:limb(b.name) for b in B if b.name!="root"},"place":{k:roblox(M) for k,M in T.items()}},open(H+"/game_fit.json","w"),indent=1)
REST={}
for n,(P,W,G) in DATA.items():
    out=np.zeros_like(P)
    for j,g in enumerate(G):
        if W[:,j].max()<=0: continue
        M=np.array(T[limb(g)]); out+=W[:,j:j+1]*(P@M[:3,:3].T+M[:3,3])
    REST[n]=out/W.sum(1,keepdims=True)
np.savez(H+f"/work/rest_pose{cfg.T}.npz",**REST)
# ---------------------------------------------------------------- head and hands apart
o=OB["PlayerBase_HeadHands"]; col=o.users_collection[0]
def part(o,name,keep):
    c=o.copy(); c.data=o.data.copy(); c.name=c.data.name=name; col.objects.link(c); bm=bmesh.new(); bm.from_mesh(c.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if not keep(f)],context="FACES"); bm.to_mesh(c.data); bm.free(); return c
hx=.15; HE=part(o,"PlayerBase_Head",lambda f:abs(f.calc_center_median().x)<hx); HA=part(o,"PlayerBase_Hands",lambda f:abs(f.calc_center_median().x)>=hx)
print("head faces",len(HE.data.polygons),"hands",len(HA.data.polygons),"was",len(o.data.polygons)); assert len(HE.data.polygons)+len(HA.data.polygons)==len(o.data.polygons)
# ---------------------------------------------------------------- the 15 pieces
def dome(bm,loops,out,k,uv):
    """close each open ring; k = how far the lid bulges out, as a share of the ring's radius"""
    for ring in loops:
        for a_,b_ in zip(ring,ring[1:]+ring[:1]):
            e_=bm.edges.get((a_,b_)); e_.smooth=False      # the lid has its own shading
        c=sum((v.co for v in ring),Vector())/len(ring); r=sum((v.co-c).length for v in ring)/len(ring); cur=ring; n=len(ring)
        tex=[next(l[uv].uv.copy() for l in v.link_loops) for v in ring]; d=out.normalized() if out else Vector()
        for a in((30,60) if k else ()):
            q=math.radians(a); new=[bm.verts.new(c+(v.co-c)*math.cos(q)+d*r*k*math.sin(q)) for v in ring]
            for i in range(n):
                j=(i+1)%n; f=bm.faces.new((cur[i],cur[j],new[j],new[i])); f.smooth=True
                for l,t in zip(f.loops,(i,j,j,i)): l[uv].uv=tex[t]
            cur=new
        tip=bm.verts.new(c+d*r*k)
        for i in range(n):
            j=(i+1)%n; f=bm.faces.new((cur[i],cur[j],tip)); f.smooth=True
            for l,t in zip(f.loops,(i,j,i)): l[uv].uv=tex[t]
def rings(bm):
    es={e for e in bm.edges if e.is_boundary}; out=[]
    while es:
        e=es.pop(); r=[e.verts[0],e.verts[1]]
        while r[-1]!=r[0]:
            nx=next((x for x in r[-1].link_edges if x in es),None)
            if nx is None: break
            es.discard(nx); r.append(nx.other_vert(r[-1]))
        if r[-1]==r[0] and len(r)>3: out.append(r[:-1])
    return out
J=lambda n:rb(FT[n]); V=Vector; CUT={}
for s,n,k in SIDES:
    CUT[n+"UpperArm"]=[(V((hd["upperarm"+s].x+.012*k,0,hd["upperarm"+s].z)),V((k*.93,0,-.36)))]; CUT[n+"LowerArm"]=[(J(n+"Elbow"),V((.14*k,0,-1)))]
    CUT[n+"UpperLeg"]=[(V((.13*k,0,.905)),V((.55*k,0,-1)))]; CUT[n+"LowerLeg"]=[(J(n+"Knee"),V((0,0,-1)))]; CUT[n+"Foot"]=[(J(n+"Ankle"),V((0,0,-1)))]
WAIST=V((0,0,3.93/S))
def biggest(bm):
    """drop scraps that hang loose after a cut"""
    left=set(bm.faces); best=set()
    while left:
        st=[left.pop()]; g=set(st)
        while st:
            f=st.pop()
            for e in f.edges:
                for q in e.link_faces:
                    if q in left: left.discard(q); g.add(q); st.append(q)
        if len(g)>len(best): best=g
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if f not in best],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
def slim(bm):
    """even out the ragged edge of the neck that sits under the collar"""
    for _ in range(6):
        N={v:sum((e.other_vert(v).co for e in v.link_edges if e.is_boundary),Vector())/2 for v in bm.verts if sum(e.is_boundary for e in v.link_edges)==2 and v.co.z<1.56}
        for v,c in N.items(): v.co=v.co.lerp(c,.5)
def piece(src,steps,sel,tidy=None):
    """sel(limb weights of a face) says which faces belong; steps = (point, normal kept side, bulge) in order"""
    o=OB[src]; bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    for v,p in zip(bm.verts,REST[src]): v.co=p
    uv=bm.loops.layers.uv.active; LW=LIMBW[src]; bmesh.ops.delete(bm,geom=[f for f in bm.faces if not sel(np.mean([LW[v.index] for v in f.verts],0),f.calc_center_median())],context="FACES")
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
    if tidy: tidy(bm)
    for p,nn,k in steps:
        nn=nn.normalized(); old={id(v) for r in rings(bm) for v in r}; bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],dist=1e-5,plane_co=p,plane_no=nn,clear_inner=True)
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
        dome(bm,[r for r in rings(bm) if all(abs((v.co-p).dot(nn))<2e-4 for v in r)],-nn,k,uv)
    dome(bm,rings(bm),None,0,uv); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    return bm
LN=["LowerTorso","UpperTorso","Head"]+[n+l for n in("Left","Right") for l in("UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot")]; LI={n:i for i,n in enumerate(LN)}; LIMBW={}
for n,(P,W,G) in DATA.items():
    L=np.zeros((len(P),len(LN)))
    for j,g in enumerate(G): L[:,LI[limb(g)]]+=W[:,j]
    LIMBW[n]=L
arm=lambda L,n:L[LI[n+"UpperArm"]]+L[LI[n+"LowerArm"]]+L[LI[n+"Hand"]]
leg=lambda L,n:L[LI[n+"UpperLeg"]]+L[LI[n+"LowerLeg"]]+L[LI[n+"Foot"]]
P_={}
def armpit(bm):
    """even out the stepped edge the sleeve was picked with"""
    biggest(bm)
    for _ in range(12):
        N={v:sum((e.other_vert(v).co for e in v.link_edges if e.is_boundary),Vector())/2 for v in bm.verts if sum(e.is_boundary for e in v.link_edges)==2}
        for v,c in N.items():
            if v.co.z>1.27: v.co=v.co.lerp(c,.5)
def put(n,*bms): P_[n]=bms
allarm=lambda L:arm(L,"Left")+arm(L,"Right")
fl=lambda c:(c[0],-c[1])
for s,n,k in SIDES:
    U,Lw=CUT[n+"UpperArm"][0],CUT[n+"LowerArm"][0]; side=lambda c,k=k:c.x*k>0
    put(n+"UpperArm",piece("PlayerBase_Shirt",[(*U,.55),(*fl(Lw),.55)],lambda L,c,n=n:arm(L,n)>.30 and c.x*k>.06,armpit))
    put(n+"LowerArm",piece("PlayerBase_Shirt",[(*Lw,.55)],lambda L,c,n=n:L[LI[n+"LowerArm"]]+L[LI[n+"Hand"]]+L[LI[n+"UpperArm"]]>.6))
    put(n+"Hand",piece("PlayerBase_HeadHands",[],lambda L,c,n=n:arm(L,n)>.5))
    U,Lw,Fo=CUT[n+"UpperLeg"][0],CUT[n+"LowerLeg"][0],CUT[n+"Foot"][0]
    put(n+"UpperLeg",piece("PlayerBase_Trousers",[(*U,.4),(*fl(Lw),.5)],lambda L,c,k=k:c.x*k>0))
    put(n+"LowerLeg",piece("PlayerBase_Trousers",[(*Lw,.5)],lambda L,c,k=k:c.x*k>0),piece("PlayerBase_Boots",[(*fl(Fo),.4)],lambda L,c,k=k:c.x*k>0))
    put(n+"Foot",piece("PlayerBase_Boots",[(*Fo,.5)],lambda L,c,k=k:c.x*k>0))
put("Head",piece("PlayerBase_HeadHands",[],lambda L,c:allarm(L)<.5,slim))
def torso(o):
    bm=piece_open(o); return bm
def halves(src,keepside):
    """the shirt without its sleeves"""
    o=OB[src]; bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    for v,p in zip(bm.verts,REST[src]): v.co=p
    uv=bm.loops.layers.uv.active; LW=LIMBW[src]
    for s,n,k in SIDES:
        p,nn=CUT[n+"UpperArm"][0]; nn=nn.normalized(); lay={f for f in bm.faces if all(v.index>=0 and v.index<len(LW) and arm(LW[v.index],n)>.30 for v in f.verts) or(f.calc_center_median()-p).dot(nn)>0 and f.calc_center_median().x*k>.06 and any(0<=v.index<len(LW) and arm(LW[v.index],n)>.30 for v in f.verts)}
        g=set(lay); [g.update(f.verts) for f in lay]; [g.update(f.edges) for f in lay]
        bmesh.ops.bisect_plane(bm,geom=list(g),dist=1e-5,plane_co=p,plane_no=nn,clear_outer=True); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
        dome(bm,[r for r in rings(bm) if sum(abs((v.co-p).dot(nn))<2e-4 for v in r)>.8*len(r)],nn,.35,uv)
    return bm,uv
for n,sg in(("UpperTorso",1),("LowerTorso",-1)):
    bm,uv=halves("PlayerBase_Shirt",0); nn=V((0,0,sg)); g=[f for f in bm.faces if abs(f.calc_center_median().x)<.24]; bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],dist=1e-5,plane_co=WAIST,plane_no=nn,clear_inner=True)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); dome(bm,[r for r in rings(bm) if all(abs(v.co.z-WAIST.z)<2e-4 for v in r)],-nn,.25,uv); dome(bm,rings(bm),None,0,uv); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    if n=="UpperTorso": put(n,bm); continue
    o=OB["PlayerBase_Trousers"]; b2=bmesh.new(); b2.from_mesh(o.data); b2.verts.ensure_lookup_table(); u2=b2.loops.layers.uv.active
    for v,p in zip(b2.verts,REST[o.name]): v.co=p
    for s,nm,k in SIDES:
        p,q=CUT[nm+"UpperLeg"][0]; q=q.normalized(); lay=[f for f in b2.faces if f.calc_center_median().x*k>0]; g=set(lay); [g.update(f.verts) for f in lay]; [g.update(f.edges) for f in lay]
        bmesh.ops.bisect_plane(b2,geom=list(g),dist=1e-5,plane_co=p,plane_no=q,clear_outer=True); bmesh.ops.delete(b2,geom=[v for v in b2.verts if not v.link_faces],context="VERTS")
    dome(b2,rings(b2),None,0,u2); bmesh.ops.recalc_face_normals(b2,faces=b2.faces[:])
    be=bmesh.new(); be.from_mesh(OB["PlayerBase_Belt"].data); be.verts.ensure_lookup_table()
    for v,p in zip(be.verts,REST["PlayerBase_Belt"]): v.co=p
    put(n,bm,b2,be)
PIECES=[]
pcol=bpy.data.collections.new("Pieces"); bpy.context.scene.collection.children.link(pcol)
for n,bms in P_.items():
    me=bpy.data.meshes.new(n)
    tmp=bmesh.new(); tmp.loops.layers.uv.new("UVMap")
    for b in bms:
        m2=bpy.data.meshes.new("t");
        for l in list(b.loops.layers.uv): pass
        b.to_mesh(m2); m2.uv_layers[0].name="UVMap"; tmp.from_mesh(m2); bpy.data.meshes.remove(m2); b.free()
    for f in tmp.faces: f.material_index=0; f.smooth=True
    op=sum(e.is_boundary for e in tmp.edges); tmp.to_mesh(me); tmp.free(); ob=bpy.data.objects.new(n,me); pcol.objects.link(ob); PIECES.append(ob)
    skin=n=="Head" or n.endswith("Hand"); src=OB["PlayerBase_HeadHands" if skin else "PlayerBase_Shirt"]; me.materials.append(src.data.materials[0])
    c=co(ob); print(f"piece {n:14s} tris {sum(len(p.vertices)-2 for p in me.polygons):5d} open edges {op}  studs x {-c[:,0].max()*S:.2f}..{-c[:,0].min()*S:.2f}  y {c[:,2].min()*S:.2f}..{c[:,2].max()*S:.2f}  z {c[:,1].min()*S:.2f}..{c[:,1].max()*S:.2f}")
for s in("_L","_R"):
    o=OB["PlayerBase_Eye"+s]; me=o.data.copy(); me.vertices.foreach_set("co",REST[o.name].ravel()); ob=bpy.data.objects.new("Eye"+s,me); pcol.objects.link(ob); PIECES.append(ob)
bpy.data.objects.remove(OB.pop("PlayerBase_HeadHands"))
KW=dict(use_selection=True,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",mesh_smooth_type="OFF",use_mesh_modifiers=False,bake_anim=False,path_mode="STRIP")
def select(L): bpy.ops.object.select_all(action="DESELECT"); [x.select_set(True) for x in L]; bpy.context.view_layer.objects.active=L[0]
select([ao]+[o for o in bpy.data.objects if o.type=="MESH" and o.name.startswith("PlayerBase_")])
bpy.ops.export_scene.fbx(filepath=H+f"/{cfg.OUT}_Game.fbx",object_types={"ARMATURE","MESH"},add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",use_armature_deform_only=False,**KW)
select(PIECES); bpy.ops.export_scene.fbx(filepath=H+f"/{cfg.OUT}_Pieces.fbx",object_types={"MESH"},**KW)
bpy.ops.wm.save_as_mainfile(filepath=H+f"/{cfg.OUT}_Game.blend",compress=True); print("saved",cfg.OUT)
