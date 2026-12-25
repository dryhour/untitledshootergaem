"""Graverobber_Game.fbx: the whole woman, eyes and mouth too, on the skeleton with its jaw. Graverobber_Pieces.fbx: the same woman, eyes and all, cut into the 15 limbs, for explosions.
With "game" after --, only the first."""
import bpy,bmesh,sys,os,json,math,numpy as np; from mathutils import Vector as V; H=os.path.dirname(os.path.abspath(__file__)); F=json.load(open(H+"/../character/game_fit.json"))["limb_of"]; F.update(jaw="Head",lip_l="Head",lip_r="Head",**{f"swing_{n}_{q}":l for n,l in(("tail_back","Head"),("chain_wrist","LeftLowerArm"),("chain_ankle","RightLowerLeg")) for q in "abc"}); FT=json.load(open(H+"/../character/r15.json"))["joints"]; S=3.483333
sys.path.insert(0,H+"/../agents"); import lite,agents,mouth; ao=bpy.data.objects["Armature"]; ME=[o for o in bpy.data.objects if o.type=="MESH"]; mat=bpy.data.materials.new("Graverobber"); glow=bpy.data.materials.new("Eyes"); inner=bpy.data.materials.new("Inside")
MAT={o.name:([m for m in o.data.materials],[p.material_index for p in o.data.polygons]) for o in ME}
for o in ME:
    o.data.materials.clear(); o.data.materials.append(glow if "Eye" in o.name else inner if "Mouth" in o.name else mat); [setattr(p,"material_index",0) for p in o.data.polygons]
    for u in [u.name for u in o.data.uv_layers if u.name!="UVMap"]: o.data.uv_layers.remove(o.data.uv_layers[u])
    if "cut" in o.data.attributes: o.data.attributes.remove(o.data.attributes["cut"])
KW=dict(use_selection=True,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",mesh_smooth_type="OFF",use_mesh_modifiers=False,bake_anim=False,path_mode="STRIP")
def sel(L): bpy.ops.object.select_all(action="DESELECT"); [x.select_set(True) for x in L]; bpy.context.view_layer.objects.active=L[0]
sel([ao]+ME); bpy.ops.export_scene.fbx(filepath=H+"/out/Graverobber_Game.fbx",object_types={"ARMATURE","MESH"},add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",use_armature_deform_only=False,**KW)
T=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons); print("EXP game",sum(map(T,ME)),{o.name[11:]:T(o) for o in ME});
if "game" in sys.argv: sys.stdout.flush(); sys.exit()      # only the whole woman
m=bpy.data.objects["PlayerBase_Mouth"]; ME.remove(m); bpy.data.objects.remove(m)      # (a cut-up body keeps its mouth shut)
for o in ME:      # what the cuts add in lids is saved beforehand: hands and small gear lose most
    R=mouth.rows(o)
    for w in R: x=sum(w.pop(k,0) for k in("jaw","lip_l","lip_r")); w["head"]=w.get("head",0)+x
    mouth.write(o,[{k:w for k,w in q.items() if w>0} for q in R]); L,I=MAT[o.name]; o.data.materials.clear(); [o.data.materials.append(q) for q in L]; [setattr(p,"material_index",i) for p,i in zip(o.data.polygons,I)]
lite.run(ME,7900,weight=agents.weight,floors={"PlayerBase_Eye_L":50,"PlayerBase_Eye_R":50},drop=False,cull=False,slit_pairs=6,image=H+"/tex/Graverobber_Color.png")
for o in ME: o.data.materials.clear(); o.data.materials.append(glow if "Eye" in o.name else mat); [setattr(p,"material_index",0) for p in o.data.polygons]; lite.normals(o)
# ------------------------------------------------------------------ the pieces (the cuts are ../character/refit.py's)
rb=lambda p:V((-p[0],p[2],p[1]))/S; SIDES=(("Left",1),("Right",-1)); CUT={}; WAIST=V((0,0,3.93/S)); B=ao.data.bones
for n,k in SIDES:
    h=B["upperarm_l"].head_local; CUT[n+"UpperArm"]=(V((k*(abs(h.x)+.012),0,h.z)),V((k*.93,0,-.36)).normalized()); CUT[n+"LowerArm"]=(rb(FT[n+"Elbow"]),V((.14*k,0,-1)).normalized())
    CUT[n+"UpperLeg"]=(V((.13*k,0,.905)),V((.55*k,0,-1)).normalized()); CUT[n+"LowerLeg"]=(rb(FT[n+"Knee"]),V((0,0,-1))); CUT[n+"Foot"]=(rb(FT[n+"Ankle"]),V((0,0,-1)))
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
def lid(bm,p,nn,k):
    """closes what the cut opened, with a lid that bulges a little"""
    uv=bm.loops.layers.uv.active
    for ring in rings(bm):
        on=sum(abs((v.co-p).dot(nn))<3e-4 for v in ring)/len(ring)
        if on<.3: continue
        c=sum((v.co for v in ring),V())/len(ring); r=sum((v.co-c).length for v in ring)/len(ring); cur=ring; n=len(ring); tex=[next(l[uv].uv.copy() for l in v.link_loops) for v in ring]; k_=k if on>.95 else 0
        for a_,b_ in zip(ring,ring[1:]+ring[:1]): bm.edges.get((a_,b_)).smooth=False
        def face(vs,ts):
            f=bm.faces.new(vs); f.smooth=True
            for l,t in zip(f.loops,ts): l[uv].uv=tex[t]
            f.normal_update()
            if f.normal.dot(nn+(f.calc_center_median()-c).normalized()*.3)<0: f.normal_flip()
        if 0:      # (flat lids: far fewer triangles)
            q=math.radians(45); new=[bm.verts.new(c+(v.co-c)*math.cos(q)+nn*r*k*math.sin(q)) for v in ring]
            for i in range(n): j=(i+1)%n; face((cur[i],cur[j],new[j],new[i]),(i,j,j,i))
            cur=new
        tip=bm.verts.new(c+nn*r*k_)
        for i in range(n): j=(i+1)%n; face((cur[i],cur[j],tip),(i,j,i))
def cut(bm,p,nn,k,geo=None):
    """keeps the side nn points to"""
    geo=geo or bm.verts[:]+bm.edges[:]+bm.faces[:]; bmesh.ops.bisect_plane(bm,geom=geo,dist=1e-5,plane_co=p,plane_no=nn,clear_inner=True); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); lid(bm,p,-nn,k)
P={}
def add(l,bm): me=bpy.data.meshes.new("t"); bm.to_mesh(me); P.setdefault(l,bmesh.new()).from_mesh(me); bpy.data.meshes.remove(me)
LN=sorted(set(F.values())); LI={n:i for i,n in enumerate(LN)}; mixed=[]
for o in ME:
    if "Eye" in o.name: bm=bmesh.new(); bm.from_mesh(o.data); add("Eyes",bm); continue
    W=np.zeros((len(o.data.vertices),len(LN))); g={v.index:LI[F[v.name]] for v in o.vertex_groups}
    for v in o.data.vertices:
        for q in v.groups: W[v.index,g[q.group]]+=q.weight
    D=W.argmax(1); bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); left=set(bm.verts); many=set(); one={}
    while left:
        st=[left.pop()]; c=set(st)
        while st:
            for e in st.pop().link_edges:
                for w in e.verts:
                    if w in left: left.discard(w); c.add(w); st.append(w)
        ls={int(D[v.index]) for v in c}
        if "Head" in o.name: one.setdefault("Head",set()).update(v.index for v in c)
        elif "Hands" in o.name: one.setdefault(("Left" if sum(v.co.x for v in c)>0 else "Right")+"Hand",set()).update(v.index for v in c)
        elif len(ls)==1: one.setdefault(LN[ls.pop()],set()).update(v.index for v in c)
        else: many.update(v.index for v in c)
    bm.free()
    def only(keep,face=None):
        b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b,geom=[v for v in b.verts if v.index not in keep],context="VERTS") if face is None else bmesh.ops.delete(b,geom=[f for f in b.faces if not(all(v.index in keep for v in f.verts) and face(np.mean([W[v.index] for v in f.verts],0),f.calc_center_median()))],context="FACES"); bmesh.ops.delete(b,geom=[v for v in b.verts if not v.link_faces],context="VERTS"); return b
    for l,k in one.items(): add(l,only(k))
    if not many: continue
    def done(l,b): bmesh.ops.triangulate(b,faces=[f for f in b.faces if len(f.verts)>4]); mixed.append((l,sum(e.is_boundary for e in b.edges))); add(l,b)
    A=lambda L,n:sum(L[LI[n+x]] for x in("UpperArm","LowerArm","Hand"))
    for n,k in SIDES:
        U,E,L,K,Q=(CUT[n+x] for x in("UpperArm","LowerArm","UpperLeg","LowerLeg","Foot"))
        if "Shirt" in o.name:
            b=only(many,lambda w,c:A(w,n)>.30 and c.x*k>.06)
            for _ in range(12):
                N={v:sum((e.other_vert(v).co for e in v.link_edges if e.is_boundary),V())/2 for v in b.verts if sum(e.is_boundary for e in v.link_edges)==2 and v.co.z>1.27}
                for v,c in N.items(): v.co=v.co.lerp(c,.5)
            cut(b,*U,.55); cut(b,E[0],-E[1],.55); done(n+"UpperArm",b); b=only(many,lambda w,c:A(w,n)>.6); cut(b,*E,.55); done(n+"LowerArm",b)
        if "Trousers" in o.name:
            b=only(many,lambda w,c:c.x*k>0); cut(b,*L,.4); cut(b,K[0],-K[1],.5); done(n+"UpperLeg",b); b=only(many,lambda w,c:c.x*k>0); cut(b,*K,.5); done(n+"LowerLeg",b)
        if "Boots" in o.name: b=only(many,lambda w,c:c.x*k>0); cut(b,Q[0],-Q[1],.4); done(n+"LowerLeg",b); b=only(many,lambda w,c:c.x*k>0); cut(b,*Q,.5); done(n+"Foot",b)
    if "Boots" in o.name: continue
    b=only(many)
    for n,k in SIDES:
        p,nn=CUT[n+("UpperArm" if "Shirt" in o.name else "UpperLeg")]
        arm={v for v in b.verts if v.index in many} if 0 else None
        if "Shirt" in o.name: b.verts.ensure_lookup_table(); lay=[f for f in b.faces if f.calc_center_median().x*k>.12 and f.calc_center_median().z>3.0/S and ((f.calc_center_median()-p).dot(nn)>-.03) and not(f.calc_center_median().z<4.55/S and f.calc_center_median().x*k<(.60 if f.calc_center_median().z>4.3/S else .71)/S)]
        else: lay=[f for f in b.faces if f.calc_center_median().x*k>0]
        g_=set(lay); [g_.update(f.verts) for f in lay]; [g_.update(f.edges) for f in lay]; cut(b,p,-nn,.35 if "Shirt" in o.name else .2,list(g_))
    if "Shirt" in o.name: lo=b.copy(); cut(b,WAIST,V((0,0,1)),.25); done("UpperTorso",b); cut(lo,WAIST,V((0,0,-1)),.25); done("LowerTorso",lo)
    else: done("LowerTorso",b)
print("EXP cut (limb, open edges)",mixed); R=json.load(open(H+"/../character/r15.json"))["parts"]; OUT=[]
for n,b in P.items():
    me=bpy.data.meshes.new(n); b.to_mesh(me); q=bpy.data.objects.new(n,me); lite.normals(q); bpy.context.scene.collection.objects.link(q); q.name=n; me.materials.append(glow if n=="Eyes" else mat); OUT.append(q); c=np.array([v.co[:] for v in me.vertices])*S
    print(f"EXP {n:14s} tris {sum(len(p.vertices)-2 for p in me.polygons):5d} x {c[:,0].min():.2f}..{c[:,0].max():.2f} y {c[:,1].min():.2f}..{c[:,1].max():.2f} z {c[:,2].min():.2f}..{c[:,2].max():.2f}")
sel(OUT); bpy.ops.export_scene.fbx(filepath=H+"/out/Graverobber_Pieces.fbx",object_types={"MESH"},**KW); print("EXP pieces",len(OUT),sum(map(T,OUT)))
# pulled apart, to look at
import sys
if "look" in sys.argv:
    for o in ME: o.hide_render=True
    for q in OUT: c=np.mean([v.co[:] for v in q.data.vertices],0); q.location=((c[0])*.55,0,(c[2]-.9)*.35); q.color=(.8,.8,.82,1)
    sc=bpy.context.scene; sc.render.engine="BLENDER_WORKBENCH"; sc.display.shading.color_type="OBJECT"; sc.display.shading.show_backface_culling=True; sc.display.shading.show_cavity=True
    for i,a in enumerate((20,200)): cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera=cam; e=math.radians(a); d=V((math.sin(e),-math.cos(e),.25)).normalized(); cam.location=V((0,0,.92))+d*5.2; cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); cam.data.lens=60; sc.render.resolution_x,sc.render.resolution_y=900,1100; sc.render.filepath=f"{sys.argv[-1]}/x_{i}.png"; bpy.ops.render.render(write_still=True)
