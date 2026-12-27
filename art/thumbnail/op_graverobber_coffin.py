"""Graverobber's Coffin as the match game draws it (CoffinController there): two walls of grave earth side by side, the right one with its lid to us,
the left one turned round, their last boards, bones and skulls still flying in; and the ground it broke out of. From the dense models of
../gadgets/grave.blend and hand.blend, in studs. `from opkit import *` first."""
from opkit import *
from mathutils import noise as NZ
G_=H+"../gadgets/"; STEP=9.6      # GadgetLooks.coffin: how far apart the two stand
f3=lambda p,s,o=0:NZ.noise(V(p)*s+V((o,o*1.7,-o)))
class Nodes:
    """a material written as sums"""
    def __init__(s,name):
        s.m=bpy.data.materials.new(name); s.m.use_nodes=True; s.t=s.m.node_tree; s.b=s.t.nodes["Principled BSDF"]; s.P=s.n("ShaderNodeTexCoord").outputs["Object"]; g=s.n("ShaderNodeNewGeometry"); s.up=s.ss(s.sep(g.outputs["Normal"])[2],.35,.95); s.edge=s.ss(g.outputs["Pointiness"],.515,.58); s.crev=s.ss(g.outputs["Pointiness"],.49,.42)
    def n(s,k,**a):
        x=s.t.nodes.new(k); [setattr(x,i,j) for i,j in a.items()]; return x
    def put(s,v,i):
        if hasattr(v,"links"): s.t.links.new(v,i)
        else: i.default_value=(*v,1) if hasattr(v,"__len__") else v
    def op(s,k,a,b=0): x=s.n("ShaderNodeMath",operation=k); s.put(a,x.inputs[0]); s.put(b,x.inputs[1]); return x.outputs[0]
    def A(s,a,b): return s.op("ADD",a,b)
    def K(s,a,b): return s.op("MULTIPLY",a,b)
    def ss(s,a,x0,x1): x=s.n("ShaderNodeMapRange",interpolation_type="SMOOTHSTEP"); s.put(a,x.inputs[0]); s.put(x0,x.inputs[1]); s.put(x1,x.inputs[2]); return x.outputs[0]
    def sep(s,a): x=s.n("ShaderNodeSeparateXYZ"); s.put(a,x.inputs[0]); return x.outputs
    def noise(s,k,d=5,r=.6,sc=None):
        x=s.n("ShaderNodeTexNoise"); p=s.P
        if sc: q=s.n("ShaderNodeMapping"); q.inputs["Scale"].default_value=sc; s.put(p,q.inputs[0]); p=q.outputs[0]
        s.put(p,x.inputs[0]); x.inputs["Scale"].default_value=k; x.inputs["Detail"].default_value=d; x.inputs["Roughness"].default_value=r; return x.outputs[0]
    def mix(s,a,b,f): x=s.n("ShaderNodeMix",data_type="RGBA"); s.put(f,x.inputs[0]); s.put(a,x.inputs[6]); s.put(b,x.inputs[7]); return x.outputs[2]
    def done(s,c,ro,h=None,dist=.05,k=.6,me=0.):
        s.put(c,s.b.inputs["Base Color"]); s.put(ro,s.b.inputs["Roughness"]); s.put(me,s.b.inputs["Metallic"]); s.b.inputs["Specular IOR Level"].default_value=.3
        if h is not None: b=s.n("ShaderNodeBump"); b.inputs["Strength"].default_value=k; b.inputs["Distance"].default_value=dist; s.put(h,b.inputs["Height"]); s.t.links.new(b.outputs[0],s.b.inputs["Normal"])
        return s.m
def mats(L=1.45):
    """the colours of bake_grave.py, `L` lighter: the picture's curve is much steeper than the game's"""
    M_={}; c_=lambda *v:tuple(min(.9,x*L) for x in v)
    g=Nodes("Soil.grave"); big,mid,fine=g.noise(1.1,4),g.noise(9,6,.65),g.noise(48,4,.7); st=g.n("ShaderNodeAttribute",attribute_name="stone").outputs["Fac"]; st=g.ss(st,.35,.65); vo=g.n("ShaderNodeTexVoronoi"); g.put(g.P,vo.inputs[0]); vo.inputs["Scale"].default_value=7; peb=g.K(g.op("LESS_THAN",vo.outputs["Distance"],.17),g.ss(mid,.52,.60))
    c=g.mix(c_(.040,.0265,.0165),c_(.105,.070,.043),g.ss(g.A(big,g.K(mid,.5)),.45,1.0)); c=g.mix(c,c_(.165,.115,.072),g.K(g.edge,.6)); c=g.mix(c,c_(.018,.012,.008),g.K(g.ss(fine,.55,.75),.55)); c=g.mix(c,c_(.17,.15,.125),g.K(peb,.8)); s=g.mix(c_(.13,.120,.105),c_(.235,.215,.185),mid); s=g.mix(s,c_(.05,.034,.022),g.K(g.ss(g.A(big,g.K(fine,.4)),.55,.85),.65)); c=g.mix(c,s,st); c=g.mix(c,c_(.010,.007,.005),g.K(g.crev,.7)); v1,v2=[g.n("ShaderNodeTexVoronoi") for _ in(0,1)]; [(g.put(g.P,x.inputs[0]),setattr(x.inputs["Scale"],"default_value",k)) for x,k in((v1,13.),(v2,37.))]; d1,d2=v1.outputs["Distance"],v2.outputs["Distance"]; c=g.mix(c,c_(.012,.008,.005),g.K(g.ss(d1,.45,.75),.6)); wet=g.ss(big,.62,.40); M_["Soil"]=g.done(c,g.op("SUBTRACT",.95,g.K(wet,.30)),g.A(g.A(mid,g.K(fine,.6)),g.A(g.K(d1,-1.1),g.K(d2,-.45))),.085,.9)
    g=Nodes("Wood.grave"); rn=g.n("ShaderNodeObjectInfo").outputs["Random"]; of=g.n("ShaderNodeVectorMath",operation="ADD"); g.put(g.P,of.inputs[0]); cb=g.n("ShaderNodeCombineXYZ"); [g.put(g.K(rn,k),cb.inputs[i]) for i,k in enumerate((37.,19.,83.))]; g.put(cb.outputs[0],of.inputs[1]); P0=g.P; g.P=of.outputs[0]      # every board cut from another place
    bend=g.noise(.9,3,.5,(1,1,.35)); ring=g.op("SINE",g.K(g.A(g.K(g.sep(g.P)[0],1.),g.K(bend,1.5)),46.)); ring=g.ss(ring,-.6,1.); gr,fi,ff=g.noise(7,6,.7,(5,5,.22)),g.noise(24,5,.75,(6,6,.10)),g.noise(70,3,.7,(6,6,.08)); big,mid,fine=g.noise(.8,5),g.noise(8,7,.7),g.noise(55,4,.7)
    split=g.ss(g.noise(3.2,6,.72,(6,6,.13)),.635,.665); kn=g.n("ShaderNodeTexVoronoi"); q=g.n("ShaderNodeMapping"); q.inputs["Scale"].default_value=(1.5,1.5,.62); g.put(g.P,q.inputs[0]); g.put(q.outputs[0],kn.inputs[0]); kn.inputs["Scale"].default_value=.9; knot=g.ss(g.A(kn.outputs["Distance"],g.K(mid,.10)),.17,.08)
    c=g.mix(c_(.026,.014,.008),c_(.118,.070,.038),g.ss(g.A(g.K(gr,.75),g.A(g.K(fi,.45),g.K(ring,.22))),.50,.98)); c=g.mix(c,c_(.125,.112,.094),g.K(g.ss(g.A(big,g.K(fi,.35)),.55,.85),.70)); c=g.mix(c,c_(.16,.080,.036),g.K(rn,.35)); c=g.mix(c,c_(.05,.028,.015),g.K(g.ss(ff,.58,.75),.55)); c=g.mix(c,c_(.035,.018,.010),g.K(knot,.9)); c=g.mix(c,(.004,.003,.002),g.K(split,.95))
    c=g.mix(c,c_(.24,.16,.095),g.K(g.edge,.7)); foot=g.ss(g.A(g.sep(P0)[2],g.K(mid,3.0)),3.9,1.2); mud=g.op("MAXIMUM",g.K(foot,.85),g.op("MAXIMUM",g.K(g.crev,.85),g.K(g.ss(g.A(big,g.K(mid,.7)),.84,1.02),.85))); c=g.mix(c,c_(.060,.038,.023),mud); c=g.mix(c,(.010,.006,.004),.34); M_["Wood"]=g.done(c,g.A(.58,g.K(fi,.35)),g.A(g.A(g.K(gr,.9),g.K(fi,.8)),g.A(g.K(ff,.35),g.A(g.K(split,-2.2),g.K(knot,-.5)))),.045,.95)
    c_=lambda *v:tuple(x*L*.62 for x in v); g=Nodes("Bone.grave"); ao=g.n("ShaderNodeAmbientOcclusion",samples=4,only_local=True); ao.inputs["Distance"].default_value=.10; ao=g.ss(ao.outputs["AO"],.72,.22); big,mid,fine=g.noise(2.4,4),g.noise(11,6,.65),g.noise(60,4,.7); c=g.mix(c_(.40,.32,.205),c_(.62,.54,.40),g.ss(g.A(big,g.K(mid,.6)),.5,1.05)); c=g.mix(c,c_(.060,.038,.023),g.op("MAXIMUM",g.op("MAXIMUM",g.K(g.crev,.75),g.K(ao,.93)),g.K(g.ss(g.A(mid,g.K(big,.5)),.72,.97),.75))); M_["Bone"]=g.done(c,.62,g.A(g.K(mid,.5),g.K(fine,.25)),.012,.4)
    c_=lambda *v:tuple(min(.9,x*L) for x in v); g=Nodes("Root.grave"); mid=g.noise(11,6,.65); M_["Root"]=g.done(g.mix(c_(.060,.036,.020),c_(.150,.098,.056),mid),.9,mid,.02,.5)
    g=Nodes("Rust.grave"); mid,fine=g.noise(9,6,.65),g.noise(50,4,.7); c=g.mix(c_(.040,.034,.030),c_(.13,.052,.024),g.ss(mid,.42,.62)); c=g.mix(c,c_(.21,.085,.030),g.K(g.ss(fine,.5,.7),.5)); M_["Rust"]=g.done(c,.66,g.A(mid,fine),.02,.5,.45)
    g=Nodes("Pit.grave"); M_["Pit"]=g.done((.004,.003,.0025),1.); return M_
def dress(o,M_): [o.data.materials.__setitem__(i,M_[x.name.split(".")[0]]) for i,x in enumerate(list(o.data.materials)) if x and x.name.split(".")[0] in M_]
def fetch(blend,names):
    with bpy.data.libraries.load(G_+blend) as(s,d): d.objects=list(names)
    [link(o) for o in d.objects]; [setattr(o,"hide_render",False) for o in d.objects]; return d.objects
def parted(o):
    """the wall's object as its earth and its loose pieces: [(object, kind)]"""
    bpy.ops.object.select_all(action="DESELECT"); o.hide_viewport=False; o.hide_set(False); o.select_set(True); bpy.context.view_layer.objects.active=o; kind=lambda q:q.data.materials[q.data.polygons[0].material_index].name.split(".")[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT"); out=[]
    for q in list(bpy.context.selected_objects):
        k=kind(q)
        if k not in("Bone","Wood","Rust"): out.append((q,k)); continue
        bpy.ops.object.select_all(action="DESELECT"); q.select_set(True); bpy.context.view_layer.objects.active=q; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.separate(type="LOOSE"); bpy.ops.object.mode_set(mode="OBJECT"); out+=[(x,k) for x in bpy.context.selected_objects]
    return out
# how each kind flies: from when to when they set out, how long, how far out they come up, how far out as they turn in, how far round (FLIGHTS of the game)
FLY=dict(Wood=(.2,.4,.4,2.2,2.4,2.6),Rust=(.44,.52,.36,2.2,2.6,3.4),Ribs=(.32,.52,.44,2.4,2.6,4),Bone=(.32,.56,.44,2.6,2.8,6),Skull=(.36,.58,.46,2.6,3,5))
def wall(W,M_,time,bones,keep=lambda p:True,later=lambda p:False,score=None,seeds=60):
    """both halves, `time` seconds after it began to come up (its bones and skulls at one of the times `bones`); W: the middle of its foot, X along it, -Y toward us.
    keep(place): False sends a piece home; later(home): True leaves a bone in the ground a little longer; score(kind, place): how well one is seen there: the best of `seeds` throws is taken"""
    src,=fetch("grave.blend",["CoffinWall_hi"]); dress(src,M_); ps=parted(src); halves=((STEP/2,0),(-STEP/2,math.pi)); L=[]
    for half,(along,turn) in enumerate(halves):
        T_=Matrix.Translation((along,0,0))@Matrix.Rotation(turn,4,"Z")
        for q,k in ps:
            o=q if half==0 else bpy.data.objects.new(q.name,q.data)
            if half: link(o)
            o.matrix_world=W@T_; lo=[min(v[i] for v in q.bound_box) for i in range(3)]; hi=[max(v[i] for v in q.bound_box) for i in range(3)]; size=[b-a for a,b in zip(lo,hi)]; c=V([(a+b)/2 for a,b in zip(lo,hi)])
            if k in("Soil","Root","Pit") or (k=="Wood" and max(size)>7.5) or (k=="Rust" and max(size)<.3): continue
            kind="Skull" if k=="Bone" and len(q.data.polygons)>5000 else "Ribs" if k=="Bone" and size[1]<.75 and len(q.data.polygons)<400 else k
            if kind in("Skull","Bone") and abs(c.x)<1: continue      # who lies in the coffin came up in it
            L.append((o,kind,c,T_@c,V(size).length/2,Matrix.Rotation(turn,4,"Z")))
    def throw(seed,tb):
        u=random.Random(seed).uniform; out=[]
        for o,kind,c,h_,big,R in L:
            t0,t1,flies,ups,out_,turns=FLY[kind]; side=-1 if h_.y<0 else 1; ax=V((u(-1,1),u(-1,1),u(-1,1))).normalized()
            a=V((h_.x+u(-1.6,1.6),side*u(.5,1)*ups,-big-.2)); b=V((h_.x+(a.x-h_.x)*1.6,side*out_*u(1,1.5),min(h_.z*.8+ups,9.1))); c1=V((h_.x+u(-.4,.4),h_.y+side*out_,min(h_.z+u(.3,1),9.1))); st=t0+(t1-t0)*max(0,min(1,h_.z/7.7+u(-.25,.25))); t=max(0,min(1,((tb if kind in("Skull","Bone","Ribs") else time)-st)/flies)); t=1-(1-t)**1.7; l=1-t; tw=turns*u(.7,1.2)*l
            p=a*l**3+b*3*l*l*t+c1*3*l*t*t+h_*t**3; out.append((o,kind,c,W@h_,W@p,W@Matrix.Translation(p)@Matrix.Rotation(tw,4,ax)@R@Matrix.Translation(-c),t))
        return out
    best=max(((sum(score(k,p) for _,k,_,_,p,_,t in throw(s,tb) if 0<t<.999 and keep(p)),s,tb) for s in range(seeds) for tb in bones),key=lambda q:q[0]) if score else (0,3,bones[0]); print("pieces",len(ps),"throw",best); n=0
    for o,kind,c,h_,p,m,t in throw(*best[1:]):
        if t<.999 and keep(p): o.matrix_world=m; n+=1
        elif kind in("Skull","Bone","Ribs") and later(h_): o.hide_render=True
    print("still flying",n)
def clip(poly,p,n):
    out=[]
    for i,a in enumerate(poly):
        b=poly[(i+1)%len(poly)]; da,db=(a[0]-p[0])*n[0]+(a[1]-p[1])*n[1],(b[0]-p[0])*n[0]+(b[1]-p[1])*n[1]
        if da<=0: out.append(a)
        if (da<=0)!=(db<=0): t=da/(da-db); out.append((a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t))
    return out
def paving(p):
    """the map's own ground at a place: its material and how its picture lies on it"""
    dg=bpy.context.evaluated_depsgraph_get(); _,q,_,i,o,m=sc.ray_cast(dg,V((p.x,p.y,p.z+3)),V((0,0,-1))); me=o.data; f=me.polygons[i]; uv=me.uv_layers.active.data; P=[(m@me.vertices[me.loops[l].vertex_index].co,uv[l].uv.copy()) for l in f.loop_indices][:3]
    A_=np.array([[v.x,v.y,1] for v,_ in P]); B_=np.array([tuple(u) for _,u in P]); X=np.linalg.solve(A_,B_); print("ground",o.name,me.materials[f.material_index].name); return me.materials[f.material_index],lambda x,y:tuple(np.array([x,y,1])@X)
def broken(W,M_,Z0,half=11.2,seed=5):
    """the ground along its foot: slabs of the map's own paving pushed up and over, and a bank of earth coming through them"""
    rg=random.Random(seed); mt,uvof=paving(W@V((0,-3,0))); under=bpy.data.materials.new("Broken paving"); under.use_nodes=True; b=under.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(.20,.185,.165,1); b.inputs["Roughness"].default_value=.95; out=[]
    pts=[]; y=-3.7
    while y<3.7:
        x=-half
        while x<half: pts.append((x+rg.uniform(-.34,.34),y+rg.uniform(-.30,.30))); x+=rg.uniform(.62,1.15)
        y+=.72
    mt=mt.copy(); t=mt.node_tree; bc=next(n for n in t.nodes if n.type=="BSDF_PRINCIPLED").inputs["Base Color"]; old=bc.links[0].from_socket; ge=t.nodes.new("ShaderNodeNewGeometry"); nn=t.nodes.new("ShaderNodeTexNoise"); nn.inputs["Scale"].default_value=1.3; nn.inputs["Detail"].default_value=9; nn.inputs["Roughness"].default_value=.68; t.links.new(ge.outputs["Position"],nn.inputs[0]); r=t.nodes.new("ShaderNodeMapRange"); r.inputs[1].default_value=.36; r.inputs[2].default_value=.62; r.inputs[3].default_value=.92; r.inputs[4].default_value=.30; t.links.new(nn.outputs[0],r.inputs[0]); hs=t.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Value"].default_value=.88; t.links.new(old,hs.inputs["Color"]); mx=t.nodes.new("ShaderNodeMix"); mx.data_type="RGBA"; t.links.new(r.outputs[0],mx.inputs[0]); t.links.new(hs.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(.060,.038,.023,1); t.links.new(mx.outputs[2],bc); b.inputs["Base Color"].default_value=(.10,.085,.068,1)      # earth has run over it
    vs=[];fs=[];uv=[];mi=[]
    for i,(x,y) in enumerate(pts):
        reach=2.75+.75*f3((x,0,0),.45,2 if y<0 else 8)
        if abs(y)<1.0 or abs(y)>reach: continue
        poly=[(x-1.6,y-1.6),(x+1.6,y-1.6),(x+1.6,y+1.6),(x-1.6,y+1.6)]
        for j,(u,v) in enumerate(pts):
            if j!=i and abs(u-x)<3 and abs(v-y)<3: poly=clip(poly,((x+u)/2,(y+v)/2),(u-x,v-y))
        if len(poly)<3: continue
        near=1-(abs(y)-1.0)/(reach-1.0); s=-1 if y<0 else 1; far=max(abs(p[1]) for p in poly)*s; tilt=math.radians((8+42*near)*rg.uniform(.55,1.25)); th=rg.uniform(.16,.30); R=Matrix.Rotation(rg.uniform(-.22,.22),3,"Z")@Matrix.Rotation(rg.uniform(-.16,.16),3,"Y")@Matrix.Rotation(-s*tilt,3,"X"); c=V((x,far,0)); lift=.02+.34*near*rg.uniform(.3,1); b0=len(vs)
        for k,z in((.965,0),(.90,-th)):
            for p in poly: q=V((x+(p[0]-x)*k,y+(p[1]-y)*k,0)); g=W@q; vs.append(tuple(W@(R@(q+V((0,0,z))-c)+c+V((0,0,lift))))); uv.append(uvof(g.x,g.y))
        n=len(poly); fs.append(tuple(range(b0,b0+n))); mi.append(0); fs.append(tuple(range(b0+2*n-1,b0+n-1,-1))); mi.append(1)
        for k in range(n): fs.append((b0+k,b0+n+k,b0+n+(k+1)%n,b0+(k+1)%n)); mi.append(1)
    me=bpy.data.meshes.new("slabs"); me.from_pydata(vs,[],fs); me.materials.append(mt); me.materials.append(under); me.polygons.foreach_set("material_index",mi); l=me.uv_layers.new(name="UVMap"); [setattr(l.data[a.index],"uv",uv[a.vertex_index]) for a in me.loops]; me.validate(); o=bpy.data.objects.new("slabs",me); link(o); bm=o.modifiers.new("b","BEVEL"); bm.width=.022; bm.segments=1; out.append(o); print("slabs",sum(1 for k in mi if k==0))
    vs=[];fs=[]; nx,ny=int(half*2/.075),int(7/.075)
    for i in range(nx+1):
        for j in range(ny+1):
            x,y=-half+i*.075,-3.5+j*.075; a=abs(y); e=2.55+.75*f3((x,0,0),.45,2 if y<0 else 8)-a; w=max(0,min(1,e/1.5)); w=w*w*(3-2*w); z=w*(.62+.42*f3((x,y,0),.55,4))+w*(.26*f3((x,y,0),1.5,7)+.13*f3((x,y,0),3.6,1)+.06*f3((x,y,0),9,3))-.10*(1-w)-.03
            vs.append(tuple(W@V((x,y,z))))
    fs=[(i*(ny+1)+j,(i+1)*(ny+1)+j,(i+1)*(ny+1)+j+1,i*(ny+1)+j+1) for i in range(nx) for j in range(ny)]; me=bpy.data.meshes.new("bank"); me.from_pydata(vs,[],fs); me.materials.append(M_["Soil"]); me.polygons.foreach_set("use_smooth",[True]*len(fs)); o=bpy.data.objects.new("bank",me); link(o); out.append(o); return out
def crumbs(M_,L=1.45,seed=31,k=10):
    """k broken lumps of earth, no two alike: a ball cut by random planes, its faces crumbled; about as big as the game's chunks, whose dense models are all one long knobbly shape and look like pine cones side by side"""
    rg=random.Random(seed); c_=lambda *v:tuple(min(.9,x*L) for x in v); C=fetch("grave.blend",["CoffinChunkB_hi","CoffinChunkC_hi"]); R=sum(max(o.dimensions) for o in C)/4; [bpy.data.objects.remove(o) for o in C]
    g=Nodes("Clod.grave"); rn=g.n("ShaderNodeObjectInfo").outputs["Random"]; of=g.n("ShaderNodeVectorMath",operation="ADD"); g.put(g.P,of.inputs[0]); cb=g.n("ShaderNodeCombineXYZ"); [g.put(g.K(rn,q),cb.inputs[i]) for i,q in enumerate((41.,17.,73.))]; g.put(cb.outputs[0],of.inputs[1]); g.P=of.outputs[0]      # each stained in its own places
    big,mid,fine=g.noise(1.3/R,4),g.noise(4.5/R,7,.72),g.noise(17/R,5,.75)
    c=g.mix(c_(.034,.022,.0135),c_(.098,.064,.039),g.ss(g.A(g.K(big,.8),g.K(mid,.6)),.45,.95)); c=g.mix(c,c_(.140,.096,.060),g.K(g.edge,.45)); c=g.mix(c,c_(.014,.009,.006),g.K(g.ss(fine,.54,.72),.6)); c=g.mix(c,c_(.013,.009,.006),g.K(g.crev,.6)); c=g.mix(c,c_(.03,.02,.012),g.K(rn,.45)); m=g.done(c,.96,g.A(mid,g.K(fine,.55)),.11*R,.8); out=[]
    for i in range(k):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5,radius=1,location=(0,0,-900)); o=bpy.context.object; o.name="clodshape"; cut=[(V([rg.gauss(0,1) for _ in range(3)]).normalized(),rg.uniform(.42,.80)) for _ in range(rg.randint(7,12))]; asp=(1,rg.uniform(.68,.95),rg.uniform(.52,.85)); w=rg.uniform(0,90)
        for v in o.data.vertices:
            p=v.co.copy(); n=p.normalized(); t=min([1.]+[d/max(1e-3,n.dot(a)) for a,d in cut if n.dot(a)>1e-3])      # how far out the cut ball reaches this way
            t*=1+.20*f3(n,1.7,w)+.11*f3(n,4.3,w+7)+.055*f3(n,9.7,w+13)+.03*f3(n,21,w+19)-.10*max(0,f3(n,3.1,w+29)-.25)
            v.co=V((n.x*t*asp[0],n.y*t*asp[1],n.z*t*asp[2]))*R*1.25
        [setattr(q,"use_smooth",True) for q in o.data.polygons]; o.data.materials.clear(); o.data.materials.append(m); out.append(o)
    return out
def dirt(W,M_,Z0,free,n=900,time=.8,seed=9,width=20,L=1.45):
    """clods thrown up along the seam as the game's emitter throws them (6 to 15 studs a second, 38 degrees about, pulled down at 45), and what has already come down. free(place, size): may one be there?"""
    rg=random.Random(seed); C=crumbs(M_,L); out=[]
    def one(p,k):
        q=bpy.data.objects.new("clod",rg.choice(C).data); link(q); q.location=p; q.scale=[k*rg.uniform(.8,1.1) for _ in range(3)]; q.rotation_euler=[rg.uniform(0,6.3) for _ in range(3)]; out.append(q)
    for _ in range(n):
        s=rg.choice((-1,-1,1)); v=V((rg.gauss(0,.34),s*abs(rg.gauss(.12,.34)),1)).normalized()*rg.uniform(6,20); t=rg.uniform(.04,.72); p=W@V((rg.uniform(-.53,.53)*width,s*rg.uniform(.9,1.6),.2)); p+=W.to_3x3()@v*t+V((0,0,-22.5*t*t)); k=.040+.34*rg.random()**4.2
        if p.z>Z0+k and free(p,k): one(p,k)
    for _ in range(int(n*.75)):
        y=-1.6-abs(rg.gauss(0,1.7)); p=W@V((rg.uniform(-.58,.58)*width,y,0)); k=.025+.16*rg.random()**3
        if y<-2.4 and free(p,k): p.z=Z0+k*.30; one(p,k)
    print("clods",len(out)); return out
def lumps(W,M_,n=1500,seed=2,L=1.45):
    """clods and stones stuck in the face of the wall, so that it is earth and not a painted slab"""
    rg=random.Random(seed); C=crumbs(M_,L,77,8); dg=bpy.context.evaluated_depsgraph_get(); made=0
    for _ in range(n):
        p=W@V((rg.uniform(-10,10),-4,rg.uniform(.1,7.7))); d=W.to_3x3()@V((0,1,0)); h=sc.ray_cast(dg,p,d,distance=5)
        if not h[0] or not h[4].name.startswith("CoffinWall") or h[4].data.materials[h[4].data.polygons[h[3]].material_index].name.split(".")[0]!="Soil": continue
        k=.05+.24*rg.random()**3; q=bpy.data.objects.new("clod",rg.choice(C).data); link(q); q.location=h[1]+h[2]*k*.10; q.scale=[k*rg.uniform(.8,1.15) for _ in range(3)]; q.rotation_euler=[rg.uniform(0,6.3) for _ in range(3)]; made+=1
    print("clods in the wall",made)
def skull(M_):
    o,=fetch("hand.blend",["Skull_hi"]); dress(o,M_); return o
