"""Eyelids that move: bones lid_up_l, lid_lo_l, lid_up_r, lid_lo_r (children of `head`, at the middle of each eye, turning about its left-right axis).
blender -b --factory-startup --python lids.py -- outdir Name [Name ...]      (names below; also look=pictures folder)
Takes the .fbx the game's body came from, gives the points of the lids weights, writes outdir/<Name>_Head.fbx: the skeleton and the head alone (store_lids.luau swaps it in).
Shut, in Blender: lid_up +UP degrees about X, lid_lo -LO. In Roblox the signs are the other way round. Halfway is a half-shut eye.
How: rays into each eye find where it is open; every lid point gets the weight that lands the two edges on one line when the bones are turned all the way."""
import bpy,sys,os,math
from mathutils import Vector as V,Matrix
from mathutils.bvhtree import BVHTree
H=os.path.dirname(os.path.abspath(__file__))+"/"; A=H+"../"; sys.path.insert(0,A+"thumbnail")
UP,LO=36.0,14.0; FINER=("Reaper",); MEET=.24      # degrees of a full turn; how far up the opening the lids meet
SRC={"Jumper":("jumper/out/Jumper_Lite.fbx","jumper","Jumper"),"Pigeon":("pigeon/out/Pigeon_Lite.fbx","pigeon","Pigeon"),"Zemlya":("scanner/out/Zemlya_Lite.fbx","scanner","Zemlya"),"Recruit":("recruit/out/Recruit_Lite.fbx","recruit","Recruit"),"Sailor":("water/out/Sailor_Lite.fbx","water","Sailor"),"Robot":("ace/out/Robot_Lite.fbx","ace","Ace"),"Graverobber":("graverobber/out/Graverobber_Game.fbx","graverobber","Graverobber"),"Reaper":("reaper/out/Reaper_Game.fbx","reaper","Reaper"),"Ghost":("ghost/out/Ghost_Lite.fbx","ghost","Ghost"),"Male":("character/PlayerBase_Game.fbx",None,None),"Female":("character/PlayerBaseFemale_Game.fbx",None,None)}
D=math.degrees; R_=math.radians; smooth=lambda x:(lambda t:t*t*(3-2*t))(max(0,min(1,x)))
ang=lambda q:(D(math.atan2(q.x,-q.y)),D(math.atan2(q.z,math.hypot(q.x,q.y)))); way=lambda a,e:V((math.sin(R_(a))*math.cos(R_(e)),-math.cos(R_(a))*math.cos(R_(e)),math.sin(R_(e))))
def tree(P,F): return BVHTree.FromPolygons(P,F)
class Eye:
    """the opening of one eye: for each azimuth the heights (degrees) of its upper and lower edge"""
    def __init__(s,C,P,F,r,start=.0215):
        s.C=C; s.r=r; t=tree(P,F); s.up={};s.lo={}
        def open_(a,e): d=way(a,e); h=t.ray_cast(C+d*start,-d,start-r*.985); return h[0] is None
        s.open_=open_; mid=next((m for m in(-2,-4,0,2,-6) if open_(0,m)),None); assert mid is not None,"no opening"
        for sg in(1,-1):
            m=mid; a=0
            while a<70:
                if not open_(a*sg,m):
                    m2=next((m+k for k in(1,-1,2,-2,3,-3,4,-4,6,-6) if open_(a*sg,m+k)),None)
                    if m2 is None: break
                    m=m2
                e=m
                while open_(a*sg,e) and e<40: e+=.25
                f=m
                while open_(a*sg,f) and f>-45: f-=.25
                if e>=40 or f<=-45 or e-f<1.5 or (s.up.get((a-1)*sg) is not None and (e>s.up[(a-1)*sg]+5 or f<s.lo[(a-1)*sg]-5)): break      # past the corner, behind the skin
                s.up[a*sg]=e; s.lo[a*sg]=f; m=(e+f)/2; a+=1
        s.a0,s.a1=min(s.up),max(s.up)
    def edge(s,a):
        a=max(s.a0,min(s.a1,a)); i=math.floor(a); j=min(i+1,s.a1); k=a-i; u=s.up[i]*(1-k)+s.up[j]*k; l=s.lo[i]*(1-k)+s.lo[j]*k; return u,l
    def meet(s,a): u,l=s.edge(a); return l+(u-l)*MEET
def turned(q,deg): return Matrix.Rotation(R_(deg),3,"X")@q
def weights(eye,P):
    """{vertex: (weight on the upper lid, on the lower)}"""
    W={}; out=lambda a:max(0,eye.a0-a,a-eye.a1)
    for i,p in enumerate(P):
        q=p-eye.C
        if q.length>.028 or q.y>.003: continue
        a,e=ang(q)
        if out(a)>7: continue
        u,l=eye.edge(a); top=e>(u+l)/2; d=(e-u) if top else (l-e); fall=(1-smooth((d-(3 if top else 2.5))/(13 if top else 9)))*(1-smooth(out(a)/7))
        if fall<=.01: continue
        full=UP if top else -LO; over=-1.2 if top else -.9      # the upper lid comes a little over the lower
        def gap(w): r=q*(1-w)+turned(q,full)*w; a2,e2=ang(r); return (e2-(eye.meet(a2)+(over if top else -over)+(d if top else -d)))*(1 if top else -1)
        lo,hi=0.0,1.0
        if gap(0)<=0: continue
        if gap(1)>0: lo=hi=1.0
        for _ in range(24):
            m=(lo+hi)/2; lo,hi=(m,hi) if gap(m)>0 else (lo,m)
        w=(lo+hi)/2*fall
        if w>.01: W[i]=(w,0) if top else (0,w)
    return W
def posed(P,W,C,k):
    Q=list(P)
    for c,w in zip(C,W):
        for i,(u,l) in w.items(): q=P[i]-c; Q[i]=c+(q*(1-u-l)+turned(q,UP*k)*u+turned(q,-LO*k)*l)
    return Q
LENS=V((.0339,-.1227,1.6809)); BEHIND=.030      # Ace: the middle of a lens, and how far behind it his shutters turn
def shutters(h,ao,C):
    """Ace has no lids: two dark steel blades in each lens ring. Open they are folded up against the ring; the bones draw them out, as they do the skin of the others."""
    N=10; RR=.0150; made=[]
    for s,c in zip("lr",C):
        k=1 if s=="l" else -1; VV=[];FF=[];W=[]
        for top in(True,False):
            rows=(0,.5,1) if top else (0,1); b=len(VV)
            for i in range(N+1):
                x=RR*.985*math.sin((i/N-.5)*math.pi); H_=math.sqrt(max(0,RR*RR-x*x))
                for j in rows:
                    z0=(H_+.0004-.0014*j)*(1 if top else -1); goal=LENS.z+(H_*(1-j)-.46*H_*j if top else -H_*(1-j)-.42*H_*j); front=LENS.y-(.0044 if top else .0038); y=front; full=UP if top else -LO; w=0
                    for _ in range(8 if j else 0):      # shut, all of a blade stands `front`: well before the light, inside the ring
                        q=V((LENS.x*k+x,y,LENS.z+z0))-c; t=turned(q,full); w=max(0,min(1,(goal-LENS.z-z0)/(t.z-q.z))) if abs(t.z-q.z)>1e-6 else 0; y+=front-(c.y+q.y*(1-w)+t.y*w)
                    VV.append(V((LENS.x*k+x,y,LENS.z+z0))); W.append((s,"up" if top else "lo",w))
            n=len(rows)
            for i in range(N):
                for j in range(n-1): f=(b+i*n+j,b+(i+1)*n+j,b+(i+1)*n+j+1,b+i*n+j+1); FF.append(f[::-1] if top else f)
        me=bpy.data.meshes.new("blades"); me.from_pydata(VV,[],[t for f in FF for t in((f[0],f[1],f[2]),(f[0],f[2],f[3]))]); me.update(); uv=me.uv_layers.new(name="UVMap")
        for l in me.loops: p=VV[l.vertex_index]-LENS; uv.data[l.index].uv=(.3288+(VV[l.vertex_index].x-LENS.x*k)*.08,.9620+p.z*.12)
        for f in me.polygons: f.use_smooth=True; assert f.normal.y<0,"a blade faces the wrong way"
        me.materials.append(h.data.materials[0]); o=bpy.data.objects.new("blades",me); bpy.context.scene.collection.objects.link(o); G={n:o.vertex_groups.new(name=n) for n in("head","lid_up_"+s,"lid_lo_"+s)}
        for i,(s_,u,w) in enumerate(W): G["head"].add([i],1-w,"REPLACE"); (w>0) and G[f"lid_{u}_{s_}"].add([i],w,"REPLACE")
        print("LIDS Robot",s,"blades open, before the lens (mm)",round((LENS.y-max(p.y for p in VV))*1000,1),"to",round((LENS.y-min(p.y for p in VV))*1000,1),"most weight",round(max(w for _,u,w in W if u=="up"),2),round(max(w for _,u,w in W if u=="lo"),2)); made.append(o)
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in made+[h]]; bpy.context.view_layer.objects.active=h; bpy.ops.object.join()
def finer(h,C):
    """more points round the eyes (no change of shape), for a head that has too few there"""
    import bmesh
    old=h.copy(); old.data=h.data.copy(); bpy.context.scene.collection.objects.link(old); bm=bmesh.new(); bm.from_mesh(h.data)
    def near(p): return any((p-c).length<.0215 and p.y<c.y-.004 and -40<ang(p-c)[1]<32 for c in C)
    bmesh.ops.subdivide_edges(bm,edges=[e for e in bm.edges if near(e.verts[0].co) and near(e.verts[1].co) and e.calc_length()>.0045],cuts=1); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3]); bm.to_mesh(h.data); bm.free()
    m=h.modifiers.new("n","DATA_TRANSFER"); m.object=old; m.use_loop_data=True; m.data_types_loops={"CUSTOM_NORMAL"}; m.loop_mapping="POLYINTERP_NEAREST"; bpy.context.view_layer.objects.active=h
    bpy.ops.object.modifier_move_to_index(modifier="n",index=0); bpy.ops.object.modifier_apply(modifier="n"); bpy.data.objects.remove(old)
def run(n,out,look=None):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=A+SRC[n][0]); sc=bpy.context.scene; ob={o.name:o for o in sc.objects if o.type=="MESH"}; ao=next(o for o in sc.objects if o.type=="ARMATURE"); h=ob["PlayerBase_Head"]; assert h.matrix_world==Matrix() or max(abs(h.matrix_world[i][j]-(i==j)) for i in range(4) for j in range(4))<1e-4
    C=[ao.matrix_world@ao.data.bones["eye_"+s].head_local for s in "lr"]
    if n=="Robot": C=[V((LENS.x*k,LENS.y+BEHIND,LENS.z)) for k in(1,-1)]
    T0=sum(len(f.vertices)-2 for f in h.data.polygons)
    if n in FINER: finer(h,C)
    P=[v.co.copy() for v in h.data.vertices]; F=[tuple(f.vertices) for f in h.data.polygons]
    if n=="Robot": W=None
    else:
        W=[]
        for s,c in zip("LR",C):
            e=ob.get("PlayerBase_Eye_"+s); r=max((v.co-c).length for v in e.data.vertices) if e else .0148; r=max(r,.0147); FF=F
            if n=="Sailor": keep={i for i,p in enumerate(P) if (p-c).length>.0152}; FF=[f for f in F if all(i in keep for i in f)]
            y=Eye(c,P,FF,r); w=weights(y,P)
            for _ in range(9):      # where the eyeball still shows between them, the upper lid near it comes further
                Q=posed(P,[w],[c],1); t=tree(Q,FF); miss=[(a,k) for a in range(int(y.a0)+1,int(y.a1)) for k in range(-40,40,1) if y.edge(a)[1]-1<k<y.edge(a)[0]+1 and (lambda d:t.ray_cast(c+d*.0225,-d,.0225-r)[0] is None)(way(a,k))]
                if not miss: break
                for i,(u,l) in list(w.items()):
                    if any(abs(ang(P[i]-c)[0]-a)<16 for a,_ in miss): w[i]=(min(1,u*1.05),min(1,l*1.08))
            tot=sum(1 for a in range(int(y.a0)+1,int(y.a1)) for k in range(-40,40) if y.edge(a)[1]-1<k<y.edge(a)[0]+1)
            u=max(v[0] for v in w.values()); l=max(v[1] for v in w.values()); print("LIDS",n,s,"opening",y.a0,"..",y.a1,"middle",y.edge(0),"points",len(w),"most weight",round(u,2),round(l,2),"eyeball seen when shut:",len(miss),"of",tot,miss[:6]); W.append(w)
    # bones
    bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT"); eb=ao.data.edit_bones; inv=ao.matrix_world.inverted(); ln=eb["head"].length*.25
    for s,c in zip("lr",C):
        for k in("up","lo"): b=eb.new(f"lid_{k}_{s}"); m=eb["head"].matrix.copy(); b.head=(0,0,0); b.tail=(0,ln,0); m.translation=inv@c; b.matrix=m; b.length=ln; b.parent=eb["head"]; b.use_connect=False; b.use_deform=True
    bpy.ops.object.mode_set(mode="OBJECT")
    G={f"lid_{k}_{s}":h.vertex_groups.new(name=f"lid_{k}_{s}") for s in "lr" for k in("up","lo")}
    if W is None: shutters(h,ao,C)
    else:
        for s,w in zip("lr",W):
            for i,(u,l) in w.items():
                q=u+l
                for g in h.data.vertices[i].groups: g.weight*=1-q
                G["lid_up_"+s if u else "lid_lo_"+s].add([i],q,"REPLACE")
    bad=[v.index for v in h.data.vertices if len([g for g in v.groups if g.weight>1e-4])>4 or abs(sum(g.weight for g in v.groups)-1)>.01]; print("LIDS",n,"triangles",T0,"->",sum(len(f.vertices)-2 for f in h.data.polygons),"points with wrong weights",len(bad),"| whole agent",sum(len(f.vertices)-2 for o in ob.values() for f in o.data.polygons))
    os.makedirs(out,exist_ok=True); bpy.ops.object.select_all(action="DESELECT"); ao.select_set(True); h.select_set(True); bpy.context.view_layer.objects.active=ao
    bpy.ops.export_scene.fbx(filepath=f"{out}/{n}_Head.fbx",object_types={"ARMATURE","MESH"},add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",use_armature_deform_only=False,use_selection=True,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",mesh_smooth_type="OFF",use_mesh_modifiers=False,bake_anim=False,path_mode="STRIP")
    if look: pictures(n,ob,ao,C,look)
def pictures(n,ob,ao,C,look):
    sc=bpy.context.scene
    if SRC[n][1]: import skin; skin.paint(ob.values(),SRC[n][1],SRC[n][2],1,1)
    c=(C[0]+C[1])/2; s=(C[0]-C[1]).length; w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.8,.85,.9,1); w.node_tree.nodes["Background"].inputs[1].default_value=.7
    cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera=cam; cam.data.clip_start=.001; cam.data.angle=R_(15); l=bpy.data.lights.new("l","SUN"); l.energy=2.5; o=bpy.data.objects.new("l",l); sc.collection.objects.link(o); o.rotation_euler=(R_(50),0,R_(-30))
    r=sc.render; r.engine="CYCLES"; sc.cycles.samples=8; sc.cycles.use_denoising=True; r.use_persistent_data=True; r.resolution_x,r.resolution_y=400,190; r.image_settings.file_format="PNG"; sc.view_settings.view_transform="Standard"
    for i,(k,at) in enumerate(((0,(1.2,-9,.4)),(.55,(1.2,-9,.4)),(1,(1.2,-9,.4)),(1,(6.5,-6.5,.2)))):
        for b in ao.pose.bones:
            if b.name.startswith("lid_"): b.rotation_mode="XYZ"; b.rotation_euler.x=R_((UP if "_up_" in b.name else -LO)*k)
        cam.location=c+V(at)*s; cam.rotation_euler=(c-cam.location).to_track_quat("-Z","Y").to_euler(); r.filepath=f"{look}/{n}_{i}.png"; bpy.ops.render.render(write_still=True)
if __name__=="__main__":
    a=sys.argv[sys.argv.index("--")+1:]; look=next((x[5:] for x in a if x.startswith("look=")),None); a=[x for x in a if not x.startswith("look=")]
    for n in a[1:]: run(n,a[0],look)
