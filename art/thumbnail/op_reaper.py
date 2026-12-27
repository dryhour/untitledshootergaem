"""Operator picture: A lobby on La Vida at night, in the rain. Reaper walks out of his own Smokescreen with his SCAR L in his hands.
blender -b TOWN.blend --python op_reaper.py -- out.exr width samples      (op_reaper.sh does it all; CLOUD, FRONT = what cloud.py made: the smoke behind him, and what drifts round his legs)
TOWN.blend is art/skyline/look/town.blend of the branch claude/skyline-map-7eb37f. Places are metres as the eye sees them: right, ahead (, up). Bodies are posed in metres, facing -Y, up Z, their left +X."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
import scar,storm,water
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); rad=math.radians
[bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type in("LIGHT","CAMERA")]; MAP.extend(o for o in bpy.data.objects if o.type=="MESH")
ex,ey,eh,yaw,pit,roll,fov=num("EYE","-172,-76,.95,99.5,5.4,0,52"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); at,toE,Z0=eye.at,eye.to,eye.Z0; RP=at(*num("REA",".17,2.24")); CP=at(*num("CLOUDAT","1.0,7.6")); print("FLOOR",round(ground(RP,Z0+6)-Z0,2),round(ground(CP,Z0+6)-Z0,2))
# ---------------------------------------------------------------- his rifle: the SCAR L is the SCAR H in a darker sand, with the curved thirty-round magazine
def scar_l():
    g,mz,pt=scar.build(); g.name="SCAR L"
    for o in list(g.children):
        if o.data.materials[0].name.startswith("SCAR magazine"): bpy.data.objects.remove(o)
    dark=lambda m,k:[n.outputs and [setattr(q,"default_value",(*[a*b for a,b in zip(q.default_value[:3],k)],1)) for q in n.inputs if q.type=="RGBA" and not q.is_linked] for n in m.node_tree.nodes if n.type=="MIX"]
    for m in{o.data.materials[0] for o in g.children}:
        if m.name.startswith("SCAR body"): dark(m,(.27,.285,.31))
    ms=next(m for m in bpy.data.materials if m.name.startswith("SCAR magazine")); dark(ms,(.42,.44,.48)); Y0=scar.by(1190)-1.02*scar.K; Z1=scar.Z(572)+.0081; import bmesh
    def side(w,d0,d1,z0,z1,n=12):
        """the magazine's outline from the side: straight in the well, bending forward below it"""
        c=lambda z:Y0+.012-.030*max(0,(Z1+.030-z)/.132)**1.7; F=[(c(z0+(z1-z0)*i/n)-d0,z0+(z1-z0)*i/n) for i in range(n+1)]; B=[(c(z0+(z1-z0)*i/n)+d1,z0+(z1-z0)*i/n+.008*(1-i/n)) for i in range(n+1)]; P=F+B[::-1]; bm=bmesh.new(); a=[bm.verts.new((-w/2,*q)) for q in P]; b=[bm.verts.new((w/2,*q)) for q in P]; k=len(P)
        for u in(a,b): [bm.faces.new((u[i],u[i+1],u[k-2-i],u[k-1-i])) for i in range(n)]
        [bm.faces.new((a[i],b[i],b[(i+1)%k],a[(i+1)%k])) for i in range(k)]; bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new("mag"); bm.to_mesh(me); bm.free(); me.materials.append(ms); o=bpy.data.objects.new("mag",me); link(o); o.parent=g; q=o.modifiers.new("b","BEVEL"); q.width=.0018; q.segments=2; q.limit_method="ANGLE"; q.angle_limit=rad(35)
    side(.0225,.030,.030,Z1-.0975,Z1+.10); side(.0262,.0325,.0325,Z1-.1016,Z1-.0905,2); [side(.0245,-f+.0022,f+.0022,Z1-.088,Z1+.005) for f in(-.017,0,.017)]; return g,mz,pt
# ---------------------------------------------------------------- Reaper: walking toward us, rifle at the shoulder, its barrel let down so that his face is clear
W=float(E_("BLADE","-32")); re_,ra,rm=person("reaper/out/Reaper_Game.fbx","Reaper",RP,turned(eye.P-RP,float(E_("FACE","-7")))); skin.paint(rm,"reaper","Reaper",.90,float(E_("SKINV","1.0"))); p=pose.Pose(ra)
p.move("pelvis",(.01,.02,.885)); p.turn("pelvis","X",5); p.turn("pelvis","Z",W*.3); [p.turn(b,"Z",W*.233) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","X",4); p.turn("spine_03","X",3)
p.reach("thigh_l","calf_l","foot_l",(.10,-.37,.115),(.12,-1,0),(0,-1,0)); p.turn("foot_l","X",-13); p.reach("thigh_r","calf_r","foot_r",(-.10,.36,.17),(-.10,-1,0),(0,-1,0)); p.turn("foot_r","X",36); p.turn("ball_r","X",-26)
hz_,hx_,hy_=num("HEAD","37,-1,-3"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_-4); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_-4); p.turn("head","Y",hy_); p.turn("clavicle_l","Z",-15)
for b in list(p.P):      # the wet cloak and hair hang back a little as he comes on
    if b.name.startswith("swing_cloak") and b.name.endswith("_a"): p.turn(b.name,"X",float(E_("SWAY","5")))
gun,muz,port=scar_l(); gun.parent=re_; pi_,ca_,ya_=num("GUNR","21,-5,-20"); gun.rotation_euler=(rad(pi_),rad(ca_),rad(ya_)); gun.location=p.at("upperarm_r")+V(num("PAD",".022,-.186,-.035"))-gun.rotation_euler.to_matrix()@V((0,scar.by(1605),scar.Z(480))); up()
KEEP_=E_("KEEP",H+"op_reaper.json"); G_=json.load(open(KEEP_)) if os.path.exists(KEEP_) else {}; new=E_("GRIP") or "scar left" not in G_; ZL=grip.Field(gun,(-.07,-.36,-.06),(.08,-.05,.10)) if new or E_("CHECK") else None
if new: G_["scar left"]=grip.fit(grip.Hand(p,rm,"_l"),ZL,num("LAT",".055,-.095,-.030"),(-.55,-.82,.12),(-.42,.05,1),(35,52,32),(0,0,0,15,15),free=(.020,14)); json.dump(G_,open(KEEP_,"w"),indent=1)
print("right arm misses",round(hold(gun,re_,p,"_r","scar right",num("RELB","-1,.15,-.8")),3)); I=re_.matrix_world.inverted()@gun.matrix_world; print("left arm misses",round(grip.put(p,"_l",lambda c:I@V(c),lambda c:I.to_3x3()@V(c),G_["scar left"],num("LELB",".6,.1,-1")),3)); G_["scar right"]=K_["scar right"]
if E_("CHECK"):
    GI=gun.matrix_world.inverted(); print("through (mm, below 0 is inside) left",grip.through(rm,ZL,GI,"_l")); print("through right",grip.through(rm,grip.Field(gun,(-.08,-.08,-.18),(.08,.21,.08)),GI,"_r"))
    from mathutils.bvhtree import BVHTree
    dg=bpy.context.evaluated_depsgraph_get()
    for o in rm:
        n_=o.name.split("PlayerBase_")[-1]
        if n_.startswith(("Eye","Hands","Mouth")): continue
        e=o.evaluated_get(dg); me=e.to_mesh(); tr=BVHTree.FromPolygons([o.matrix_world@v.co for v in me.vertices],[tuple(f.vertices) for f in me.polygons]); d=[]
        for g in gun.children:
            for f in g.data.polygons:
                c_=g.matrix_world@f.center; h_=tr.find_nearest(c_,.6)
                if h_[0] is not None and (c_-h_[0]).dot(h_[1])<0 and grip.inside(tr,c_): d.append((round(h_[3]/S*1000),tuple(round(v,2) for v in GI@c_)))
        print("rifle through",n_,len(d),"deepest mm",max(d) if d else 0)
RW=lambda b:ra.matrix_world@p.at(b); hd=RW("head"); ch=RW("spine_03"); GW=gun.matrix_world.copy(); held=GW@V((0,-.10,.02)); mz=GW@muz
if E_("VIEW"): v=num("VIEW",""); q_=dict(s=hd,r=held,c=ch,l=RW("hand_l"))[E_("OF","s")]; eye.look(q_+(eye.r*v[0]-eye.f*v[1]+V((0,0,v[2])))*S,q_,v[3])
wm=bpy.data.materials["Reaper painted"].node_tree.nodes["Principled BSDF"]; wm.inputs["Coat Weight"].default_value=float(E_("WET",".45")); wm.inputs["Coat Roughness"].default_value=.22; skin.real(rm,S,float(E_("GRAIN",".8")))      # rained on
him=bpy.data.collections.new("Reaper alone"); [him.objects.link(o) for o in rm+list(gun.children)]
# ---------------------------------------------------------------- the cloud: its light is already in it (cloud.py), here it only gets its colours, the grey of the game's
import tempfile
try: import openvdb as vdb
except ImportError: import pyopenvdb as vdb
def cloud(npz,where,mat,flip=1):
    d_=np.load(npz); D_=d_["size"]; gs=[]
    for n_ in("dens","heat","sky"): A_=d_[n_].astype(np.float32); vx=D_[0]/A_.shape[0]; g_=vdb.FloatGrid(); g_.copyFromArray(A_,tolerance=0 if n_=="dens" else .002); g_.name=n_; g_.gridClass=vdb.GridClass.FOG_VOLUME; g_.transform=vdb.createLinearTransform([[vx,0,0,0],[0,vx,0,0],[0,0,vx,0],[-D_[0]/2+vx/2,-D_[1]/2+vx/2,vx/2,1]]); gs.append(g_)
    f_=tempfile.mkstemp(suffix=".vdb")[1]; vdb.write(f_,grids=gs); vo=bpy.data.volumes.new("cloud"); vo.filepath=f_; vo.materials.append(mat); vo.render.step_size=float(E_("STEP",".15")); o=bpy.data.objects.new("cloud",vo); link(o); o.location=where; o.rotation_euler=(0,0,math.atan2(eye.r.y,eye.r.x)); o.scale=(S,)*3; o.visible_shadow=False; o.visible_diffuse=False; return o
def smoke(name,thick,moon,night,lights):
    """`lights`: lamps in the smoke, each (place, colour, strength, reach in metres)"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; Lk=t.links.new
    def attr(n_): a=N("ShaderNodeAttribute"); a.attribute_name=n_; return a.outputs["Fac"]
    def tint(f_,col,k): c=N("ShaderNodeVectorMath"); c.operation="SCALE"; c.inputs[0].default_value=[v*k for v in col]; Lk(f_,c.inputs["Scale"]); return c.outputs[0]
    def plus(a,b): c=N("ShaderNodeVectorMath"); c.operation="ADD"; Lk(a,c.inputs[0]); Lk(b,c.inputs[1]); return c.outputs[0]
    def calc(op,a,b): c=N("ShaderNodeMath"); c.operation=op; [Lk(v,c.inputs[i]) if hasattr(v,"links") else setattr(c.inputs[i],"default_value",v) for i,v in enumerate((a,b))]; return c.outputs[0]
    sk=attr("sky"); L_=plus(tint(attr("heat"),*moon),tint(sk,*night)); ge=N("ShaderNodeNewGeometry").outputs["Position"]
    for q,col,k,far in lights: d=N("ShaderNodeVectorMath"); d.operation="DISTANCE"; Lk(ge,d.inputs[0]); d.inputs[1].default_value=q; f_=calc("DIVIDE",1,calc("ADD",1,calc("POWER",calc("DIVIDE",d.outputs["Value"],far*S),2.6))); L_=plus(L_,tint(calc("MULTIPLY",f_,calc("ADD",sk,.05)),col,k))
    mu=calc("MULTIPLY",attr("dens"),thick/S); e=N("ShaderNodeEmission"); Lk(L_,e.inputs[0]); Lk(mu,e.inputs[1]); b=N("ShaderNodeVolumeAbsorption"); b.inputs[0].default_value=(0,0,0,1); Lk(mu,b.inputs[1]); a=N("ShaderNodeAddShader"); Lk(e.outputs[0],a.inputs[0]); Lk(b.outputs[0],a.inputs[1]); Lk(a.outputs[0],N("ShaderNodeOutputMaterial").inputs[1]); return m
if not E_("NOFX"):
    MOON=(num("MOON",".62,.80,1"),float(E_("MOONK","1.65"))); NIGHT=(num("NIGHT",".30,.46,.80"),float(E_("NIGHTK",".008"))); LL=[(hd-toE(hd)*3.0*S-eye.r*num("HALOAT",".5,.1")[0]*S+V((0,0,num("HALOAT",".5,.1")[1]*S)),(.80,.91,1),float(E_("HALO",".15")),1.5),(at(4.6,6.2,1.9),(1,.46,.15),float(E_("WARM","2.1")),1.7)]
    cl=cloud(E_("CLOUD"),V((CP.x,CP.y,ground(CP,Z0+6)-.1)),smoke("Smokescreen",float(E_("SMTHICK","15")),MOON,NIGHT,LL))
    if not E_("NOFRONT"): FP=at(*num("FRONTAT",".05,2.0")); cloud(E_("FRONT"),V((FP.x,FP.y,Z0-.1)),smoke("Drift",float(E_("FRTHICK","8")),(MOON[0],MOON[1]*.9),(NIGHT[0],NIGHT[1]*2),LL[1:]))
    random.seed(12); fa_=math.tan(rad(fov/2)); M3=eye.cam.matrix_world.to_3x3(); vf=(M3@V((0,0,-1))).normalized(); vu=(M3@V((0,1,0))).normalized(); storm.rain(eye.P,eye.r,vu,vf,fa_,2.3*S,float(E_("RAIN",".085"))); storm.drops([at(rnd(-3,3),rnd(1.6,8),.02) for _ in range(260)],eye.P)
    dg=bpy.context.evaluated_depsgraph_get(); D=[]      # and breaking on him and on the rifle
    for _ in range(4000):
        if len(D)>=int(E_("SPLASH","55")): break
        q=RP+V((rnd(-.55,.55),rnd(-.75,.55),0))*S; ok,h_,_,_,o_,_=sc.ray_cast(dg,V((q.x,q.y,Z0+2.3*S)),V((0,0,-1)))
        if ok and (o_ in rm or o_.parent is gun) and h_.z<hd.z-.10*S: D.append(h_+V((0,0,.01)))
    B=[]
    for q in D:
        for _ in range(5): d=V((rnd(-1,1),rnd(-1,1),rnd(.3,1.6))); B.append((q+d*rnd(.01,.13),d*1.6,rnd(.0008,.0022)))
    water.spray(B,glow("Beads",(.66,.82,1),.34)); print("AT splashes",len(D))
# ---------------------------------------------------------------- night: a heavy sky, wet cobbles, a cold light high on the left, a warm lantern on the right
wet(); w=storm.sky(float(E_("SKYK",".035")))
o=lamp("SUN",(0,0,60),float(E_("SUNK",".55")),(.62,.80,1)); q_=num("SUND","-.80,.35,.50"); o.rotation_euler=(eye.r*q_[0]+eye.f*q_[1]+V((0,0,q_[2]))).to_track_quat("Z","Y").to_euler()
def on(c,q_,p_,e,col,size): o=lamp("AREA",p_,e,col,size,q_); o.light_linking.receiver_collection=c; o.visible_glossy=False; return o
lamp("POINT",at(3.3,5.2,2.3),float(E_("LANTERN","1500")),(1,.50,.20),.5).visible_glossy=False; lamp("POINT",at(-3.4,5.6,2.6),float(E_("COLD","900")),(.55,.76,1),.6).visible_glossy=False
on(him,ch,ch+toE(ch)*1.3*S+eye.r*.75*S+V((0,0,.55*S)),float(E_("KEY","820")),(1,.96,.92),.55); on(him,ch,ch-toE(ch)*1.0*S-eye.r*.9*S+V((0,0,1.0*S)),float(E_("RIM","8000")),(.70,.86,1),.45); on(him,ch,ch-toE(ch)*.9*S+eye.r*.9*S+V((0,0,.8*S)),float(E_("RIM2","3000")),(1,.66,.38),.45); on(him,hd,hd+toE(hd)*1.2*S-eye.r*.9*S+V((0,0,.2*S)),float(E_("FILL","260")),(.60,.80,1),.8)
sc.cycles.volume_bounces=0; sc.cycles.transparent_max_bounces=40
picture(eye,OUT,width,samples,(hd-eye.P).length*1.0,float(E_("FSTOP","11")),w,[("head",hd),("grip",held),("muzzle",mz),("left hand",RW("hand_l")),("knee",RW("calf_l")),("cloud foot",CP)])
