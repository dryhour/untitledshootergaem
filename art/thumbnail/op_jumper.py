"""Operator picture 1: Jumper bursts out of his Voltage Rift on Nuked Town's B site, firing his M4-A1 Tactical into Graverobber.
   nice -n 19 blender -b ../towers/towers.blend -t 4 --python op_jumper.py -- raw.exr width samples      then grade.py -- raw.exr out.png clear nofire (op_jumper.sh does both)
   GRIP=left|right|1 closes his hands round the rifle again (kept in grips.json), CHECK=1 says how deep they go into it, VIEW="x,y,z,tx,ty,tz,deg" looks from elsewhere in the rifle's space, NOFX=1 no light effects.
Map in studs, people and guns in metres under an empty scaled by S."""
import bpy,sys,os,math,random,json
import numpy as np
from mathutils import Vector as V,Matrix
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); import m4,ak,rift,skin,pose,grip,fxkit
OUT,width,samples=sys.argv[sys.argv.index("--")+1:][:3]; width,samples=int(width),int(samples); S=3.483333; sc=bpy.context.scene; link=sc.collection.objects.link; up=lambda:bpy.context.view_layer.update(); E_=os.environ.get; random.seed(7); rnd=random.uniform; num=lambda k,d:[float(v) for v in E_(k,d).split(",")]
for i in bpy.data.images:
    f=H+"../towers/tex/"+os.path.basename(i.filepath)
    if os.path.exists(f): i.filepath=f; i.reload()
[bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type in("LIGHT","CAMERA")]; MAP=[o for o in bpy.data.objects if o.type=="MESH"]
def ground(p,z=9): return sc.ray_cast(bpy.context.evaluated_depsgraph_get(),V((p.x,p.y,z)),V((0,0,-1)))[1].z
# ---------------------------------------------------------------- the eye, and places as it sees them: metres to the right, metres ahead
ex,ey,eh,yaw,pit,roll,fov=num("EYE","99,347,1.12,100,3,-3,63.5"); f=V((math.cos(math.radians(yaw)),math.sin(math.radians(yaw)),0)); r=V((f.y,-f.x,0)); Z0=ground(V((ex,ey,0))); EYE=V((ex,ey,Z0+eh*S)); at=lambda x,y,z=0:V((*(EYE.xy+(r*x+f*y).xy*S),Z0+z*S)); print("FLOOR",round(Z0,2))
flat=lambda v:V((v.x,v.y,0)).normalized()
def person(blend,name,p,face):
    if blend.endswith(".fbx"):      # the newest bodies were saved by a newer Blender than ours: what went into the game is read instead
        was=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=H+"../"+blend); obs=[o for o in bpy.data.objects if o not in was]; [o.animation_data_clear() for o in obs]
    else:
        with bpy.data.libraries.load(H+"../"+blend) as(s,d): d.objects=[n for n in s.objects if n=="Armature" or n.startswith("PlayerBase_")]
        obs=list(d.objects); [link(o) for o in obs]
    e=bpy.data.objects.new(name,None); link(e); ao=next(o for o in obs if o.type=="ARMATURE")
    for o in obs:
        if o.parent is None: o.parent=e
    e.location=p; e.scale=(S,)*3; e.rotation_euler=(0,0,math.atan2(face.x,-face.y)); up(); return e,ao,[o for o in obs if o.type=="MESH"]
jx,jy=num("J","-.66,2.30"); tx,ty=num("T","0.96,2.17"); JP,TP=at(jx,jy),at(tx,ty); d=flat(TP-JP); print("APART",round((TP-JP).length/S,2))
# ---------------------------------------------------------------- Graverobber, hit: thrown back off her feet, her rifle flung wide
te,ta,tm=person("graverobber/out/Graverobber_Game.fbx","Graverobber",TP,-d); skin.paint(tm,"graverobber","Graverobber",.98,.78)
q=pose.Pose(ta); q.move("pelvis",(0,.05,.93)); q.turn("pelvis","X",-22); q.turn("pelvis","Z",12); q.turn("spine_01","X",-3); q.turn("spine_02","X",6); q.turn("spine_03","X",12); q.turn("spine_03","Z",10); q.turn("neck_01","X",4); q.turn("head","X",-16); q.turn("head","Z",16); q.turn("head","Y",10)
q.reach("thigh_l","calf_l","foot_l",(.17,-.62,.20),(.15,-1,.35),(0,-1,0)); q.turn("foot_l","X",-34); q.reach("thigh_r","calf_r","foot_r",(-.16,.22,.10),(-.25,-1,.1),(0,-1,0)); q.turn("foot_r","X",10)
q.turn("clavicle_r","Y",10); q.reach("upperarm_l","lowerarm_l","hand_l",q.at("upperarm_l")+V((.40,-.12,.02)),(.7,.5,-1),(0,1,0)); q.hand("_l",(.55,-.45,.70),(-.2,-.8,-.5)); q.curl("_l",dict(index=(12,20,14),middle=(20,28,18),ring=(26,34,22),pinky=(18,26,16)),(-8,6,8))
for b,ax,k in(("swing_tail_back","X",34),("swing_chain_wrist","X",20),("swing_chain_ankle","X",-24)):      # hair and chains lag behind the blow
    for c_ in "abc": q.turn(f"{b}_{c_}",ax,k)
K_=json.load(open(H+"grips.json"))
def hold(g,e,p,k,key,pole):
    I=e.matrix_world.inverted()@g.matrix_world; return grip.put(p,k,lambda c:I@V(c),lambda c:I.to_3x3()@V(c),K_[key],pole)
ga=ak.build(); ga.parent=te; ga.rotation_euler=[math.radians(v) for v in num("AKR","-52,20,-18")]; sh=q.at("upperarm_r"); ga.location=sh+V(num("AKP","-.16,-.44,.20"))-Matrix.Rotation(0,3,"X")@V((0,0,0)); up(); g_=ga.matrix_world.inverted()@te.matrix_world; off=te.matrix_world.inverted()@ga.matrix_world@V((0,.29,-.06))-(sh+V(num("AKP","-.16,-.44,.20"))); ga.location=ga.location-off; up(); print("Graverobber's arm misses",round(hold(ga,te,q,"_r","right",(-.6,.6,-1)),3))
AW=lambda x,y,z:te.matrix_world@V((x,y,z)); hit=ta.matrix_world@(q.at("spine_03")+V((-.03,-.175,.06)))
# ---------------------------------------------------------------- Jumper: one foot still in the rift, the rifle at his shoulder
je,ja,jm=person("jumper/jumper.blend","Jumper",JP,d); skin.paint(jm,"jumper","Jumper",1.05,1.05); p=pose.Pose(ja); BL=float(E_("BLADE","-24"))
p.move("pelvis",(0,.02,.89)); p.turn("pelvis","X",16); p.turn("pelvis","Z",BL*.4); p.turn("spine_01","Z",BL*.2); p.turn("spine_02","Z",BL*.2); p.turn("spine_03","Z",BL*.2); p.turn("spine_02","X",3); p.turn("spine_03","X",3)
p.turn("neck_01","Z",-BL*.35-4); p.turn("neck_01","X",-9); p.turn("head","Z",-BL*.35-6); p.turn("head","X",-10); p.turn("head","Y",float(E_("TILT","-7")))
p.reach("thigh_l","calf_l","foot_l",(.13,-.50,.10),(.12,-1,.25),(0,-1,0)); p.reach("thigh_r","calf_r","foot_r",(-.16,.66,.46),(-.12,-1,.05),(0,-1,0)); p.turn("foot_r","X",48); p.turn("ball_r","X",-18)
p.turn("clavicle_r","X",4); p.turn("clavicle_l","Z",-10)
gun,muz,port=m4.build(); gun.parent=je; sh=p.at("upperarm_r"); lx,ly,lz=num("GUN",".040,-.435,-.012"); gun.location=sh+V((lx,ly,lz)); up(); to=je.matrix_world.inverted()@hit-gun.location-V((0,0,.042)); gun.rotation_euler=(math.atan2(-to.z,math.hypot(to.x,to.y))*1,math.radians(float(E_("CANT","-6"))),math.atan2(to.x,-to.y)); up()
if E_("GRIP") or E_("CHECK"): ZL=grip.Field(gun,(-.085,-.38,-.07),(.085,-.09,.13)); ZR=grip.Field(gun,(-.08,-.08,-.18),(.08,.21,.08))
if E_("GRIP") in("1","left"): K_["m4 left"]=grip.fit(grip.Hand(p,jm,"_l"),ZL,(.052,-.225,-.022),(-.72,-.66,.10),(-.30,.05,1),(35,55,35),(0,0,0,15,15))
if E_("GRIP") in("1","right"): K_["m4 right"]=grip.fit(grip.Hand(p,jm,"_r"),ZR,(-.060,.158,-.062),(.159,-.960,-.22),(.985,.132,.113),(55,65,40),(-60,0,0,25,25),free=(.010,10),own=dict(index=(0,8,14,10),middle=(0,50,50,42)),aim=dict(thumb=(.026,.070,-.048)))
if E_("GRIP"): json.dump(K_,open(E_("KEEP",H+"grips.json"),"w"),indent=1)
if E_("KEEP") and not E_("GRIP"): K_=json.load(open(E_("KEEP")))
kl,kr=("m4 left","m4 right") if "m4 left" in K_ and "m4 right" in K_ else("rifle left","rifle right"); print("Jumper's arms miss",round(hold(gun,je,p,"_r",kr,(-1,.25,-.8)),3),round(hold(gun,je,p,"_l",kl,(.7,.1,-1)),3))
if E_("CHECK"): I=gun.matrix_world.inverted(); print("through (mm, below 0 is inside)",grip.through(jm,ZL,I,"_l"),grip.through(jm,ZR,I,"_r"))
J=lambda b:ja.matrix_world@p.at(b); GW=gun.matrix_world; mz=GW@muz; shot=(hit-mz).normalized(); print("BARREL off by",round(math.degrees(shot.angle((GW.to_3x3()@V((0,-1,0))).normalized())),1),"deg; muzzle to him",round((hit-mz).length/S,2),"m")
# ---------------------------------------------------------------- camera
view=(f*math.cos(math.radians(pit))+V((0,0,math.sin(math.radians(pit))))); cam=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); link(cam); sc.camera=cam; cam.location=EYE; cam.matrix_world=Matrix.Translation(EYE)@(view.to_track_quat("-Z","Y").to_matrix()@Matrix.Rotation(math.radians(roll),3,"Z")).to_4x4(); cam.data.angle=math.radians(fov); cam.data.clip_start=.05; cam.data.clip_end=3000
hd=J("head"); toE=lambda q:(EYE-q).normalized()
if E_("VIEW"): v=num("VIEW",""); a_,b_=GW@V(v[:3]),GW@V(v[3:6]); cam.location=a_; cam.rotation_euler=(b_-a_).to_track_quat("-Z","Y").to_euler(); cam.data.angle=math.radians(v[6])
# ---------------------------------------------------------------- the rift he came through, and the one it began at
rx,ry,rz,rd,rt=num("RIFT","-.74,3.05,1.42,1.46,0"); RP=at(rx,ry,rz); n=(Matrix.Rotation(math.radians(rt),3,"Z")@toE(RP)); n.z=0
core=rim=None; FL_=[ground(RP+r*k_*S) for k_ in(-1.4,-.7,0,.5,.9,1.3)]; print("FLOOR under the rift",[round(z-Z0,2) for z in FL_]); ZF=sorted(FL_)[len(FL_)//2]
def glow(name,col,k):
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; t.links.new(e.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m
def line(pts,r,m,taper=True):
    c=bpy.data.curves.new("bolt","CURVE"); c.dimensions="3D"; c.bevel_depth=1; c.bevel_resolution=1; s=c.splines.new("POLY"); s.points.add(len(pts)-1); n_=len(pts)-1
    for i,(b,x) in enumerate(zip(s.points,pts)): b.co=(*x,1); b.radius=r*((1-(i/n_)**1.5*.85) if taper else 1)
    c.materials.append(m); o=bpy.data.objects.new("bolt",c); link(o); o.visible_shadow=False; return o
def jag(A,B,amp,n=6):
    P=[A,B]
    for _ in range(n):
        Q=[]
        for x,y in zip(P,P[1:]): w=(y-x); o=V((rnd(-1,1),rnd(-1,1),rnd(-1,1))); o-=w*(o.dot(w)/max(w.length_squared,1e-9)); Q+=[x,(x+y)/2+o*amp]
        P=Q+[P[-1]]; amp*=.53
    return P
def bolt(A,B,r=.022,amp=None,kids=4,m=None,n=6):
    L=(B-A).length; P=jag(A,B,amp or L*.13,n); line(P,r,m or BOLT)
    for _ in range(kids): i=random.randrange(len(P)//6,len(P)*4//5); w=(B-A).normalized()+V((rnd(-1,1),rnd(-1,1),rnd(-.8,.8)))*.9; bolt(P[i],P[i]+w.normalized()*L*rnd(.15,.38),r*.5,None,max(kids-3,0),THIN,max(n-1,3))
BOLT=glow("Bolt core",(.42,.68,1),float(E_("BOLTK","17"))); THIN=glow("Bolt thin",(.16,.42,1),float(E_("BOLTK","17"))*.6); HOT=glow("Hot",(1,.55,.16),14); WHITE=glow("White hot",(1,.82,.52),20)
def lamp(kind,p,e,col,size=.3,look=None):
    l=bpy.data.lights.new("l",kind); l.energy=e; l.color=col; o=bpy.data.objects.new("l",l); link(o); o.location=p
    if kind=="AREA": l.size=size
    elif kind=="POINT": l.shadow_soft_size=size
    else: l.angle=.02
    if look is not None: o.rotation_euler=(V(look)-V(p)).to_track_quat("-Z","Y").to_euler()
    if kind=="AREA": o.visible_glossy=False
    return o
if not E_("NOFX"):
    RIM=rift.build(RP,n,rd*S,3,float(E_("RIFTK","1")),float(E_("RIFTP","2600")),float(E_("RING","1.6")),float(E_("SPIN","-10")),floor=ZF,rise=float(E_("RISE","1.45"))); see=lambda q,k:q+toE(q)*k*S
    for a in(1.15,2.6): q0=RIM(a,.88,.05); bolt(q0,RIM(a+rnd(-.4,.4),rnd(1.35,1.6),rnd(.0,.35)),rnd(.012,.018),None,4)
    for a in(-2.2,-1.0): q0=RIM(a,.88,.05); g0=q0+V((rnd(-1,1),rnd(-1,1),0))*2.4; g0.z=Z0+.05; bolt(q0,g0,.022,None,5)      # into the ground
    for b,a in(("foot_r",-2.0),("spine_03",2.2)): bolt(RIM(a,.88,.02),see(J(b),.10),.011,None,3)      # it still has hold of him
    for b0,b1 in(("hand_r","upperarm_r"),("hand_l","upperarm_l"),("lowerarm_r","spine_03"),("upperarm_r","head"),("thigh_l","calf_l")): bolt(see(J(b0),.09),see(J(b1),.11),.010,.30,1)      # electricity up his arms
    for y0,y1,z0 in((-.17,-.42,.085),(-.40,-.66,.060)): bolt(GW@V((-.04,y0,z0)),GW@V((-.035,y1,z0)),.0045,.05,1)
    two=E_("RIFT2","1.25,9.5,1.60"); R2=at(*([float(q) for q in two.split(",")] if two!="0" else (0,0,0))); n2=toE(R2); n2.z=0
    if two!="0": rift.build(R2,n2,1.55*S,8,1.0,700,2.0,6,floor=ground(R2)+float(E_("F2","0")),rise=.55); 0
    # the shot: gas out of the brake, rounds on their way, cases in the air
    C=EYE; F_=open(H+"fx.py").read(); exec(F_.split("far=(hit-mz)")[0].split("\n",1)[1]); exec(F_[F_.index("def spun"):F_.index("B0=mz+shot")]); fi=flash(); fi[...,1]=fi[...,1]**1.6*.62; fi[...,2]*=.55; card(mz+shot*.13*S,.36*S,fi,float(E_("FLASHK","4.5")),look=shot); fxkit.flash(sc,mz+shot*.03*S,EYE,.26*S,3.0)
    lamp("POINT",mz+shot*.12*S+toE(mz)*.10*S,float(E_("MZ","190")),(1,.62,.28),.25)
    cu=fxkit.copper(); far=(hit-mz).length
    for k in(.62,): fxkit.bullet(sc,cu,mz+shot*far*k,shot,.0062*S)
    line([mz+shot*far*.62,mz+shot*far*.12],.009,HOT)
    for i in range(34): dd=(shot+V((rnd(-1,1),rnd(-1,1),rnd(-1,1)))*.42).normalized(); A=mz+dd*rnd(.06,.42)*S; line([A,A+dd*rnd(.03,.13)*S],rnd(.004,.009),HOT)
    br=bpy.data.materials.new("Brass"); br.use_nodes=True; b_=br.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.90,.58,.20,1); b_.inputs["Metallic"].default_value=1; b_.inputs["Roughness"].default_value=.20
    P0=GW@port; out=(GW.to_3x3()@V((-1,.45,.55))).normalized(); ROW=[(-1,.42),(-.92,.42),(-.90,.36),(-.86,.36),(-.84,.42),(.45,.40),(.62,.28),(1,.28),(1,.24),(.6,.24),(-.8,.36)]
    for k,(l_,sd) in enumerate(((.07,1),(.20,2),(.36,3),(.54,4))): random.seed(sd*5); c0=P0+out*l_*S+V((0,0,-1.5*l_*l_))*S*.7; me=spun(ROW,24); put(me,br,c0,V((rnd(-1,1),rnd(-1,1),rnd(-1,1))).normalized(),.024*S)
    # where it lands: sparks and splinters off the rivets of her suit, a wisp of smoke
    nb=-shot; random.seed(21)
    for i in range(110):
        dd=(nb*rnd(.2,1.1)+V((rnd(-1,1),rnd(-1,1),rnd(-.7,1.1)))*.85).normalized(); l0=rnd(.0,.26)*rnd(.2,1); l1=l0+rnd(.02,.13); P=[hit+dd*(l0+(l1-l0)*j/3)*S+V((0,0,-.55*(l0+(l1-l0)*j/3)**2*S)) for j in range(4)]; line(P[::-1],rnd(.0035,.010),HOT if rnd(0,1)<.65 else WHITE)
    fxkit.flash(sc,hit+nb*.05*S+toE(hit)*.05*S,EYE,.18*S,3.0); lamp("POINT",hit+nb*.14*S+toE(hit)*.05*S,45,(1,.55,.20),.15)
    for i in range(16):
        dd=(nb*rnd(.3,1)+V((rnd(-1,1),rnd(-1,1),rnd(-.4,1)))*.8).normalized(); c0=hit+dd*rnd(.10,.50)*S; e_=rnd(.006,.020)*S; me=bpy.data.meshes.new("chip"); me.from_pydata([(rnd(-1,1)*e_,rnd(-1,1)*e_,rnd(-.3,.3)*e_) for _ in range(5)],[],[(0,1,2),(0,2,3),(0,3,4),(0,4,1),(1,4,3),(1,3,2)]); cm=bpy.data.materials.get("Chip") or bpy.data.materials.new("Chip"); cm.diffuse_color=(.05,.06,.04,1); cm.use_nodes=True; cm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.30,.09,.02,1); me.materials.append(cm); o=bpy.data.objects.new("chip",me); link(o); o.location=c0
# ---------------------------------------------------------------- the ground after rain, so it throws the light back
for m in bpy.data.materials:
    if not m.use_nodes or not any(m.name in o.data.materials for o in MAP): continue
    t=m.node_tree; b=next((x for x in t.nodes if x.type=="BSDF_PRINCIPLED"),None)
    if b is None: continue
    ge=t.nodes.new("ShaderNodeNewGeometry"); z=t.nodes.new("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=.42; z.inputs["Detail"].default_value=6; t.links.new(ge.outputs["Position"],z.inputs[0]); k=t.nodes.new("ShaderNodeMapRange"); k.inputs[1].default_value=.38; k.inputs[2].default_value=.60; k.inputs[4].default_value=.9; t.links.new(z.outputs[0],k.inputs[0]); t.links.new(k.outputs[0],b.inputs["Coat Weight"]); b.inputs["Coat Roughness"].default_value=.16
# ---------------------------------------------------------------- dusk
w=bpy.data.worlds.new("Dusk"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; N=t.nodes.new; L=t.links.new; tc=N("ShaderNodeTexCoord"); sx=N("ShaderNodeSeparateXYZ"); L(tc.outputs["Generated"],sx.inputs[0]); rp=N("ShaderNodeValToRGB"); e=rp.color_ramp.elements; e[0].position=0; e[0].color=(1.0,.46,.20,1); e[1].position=.60; e[1].color=(.030,.060,.17,1); a_=e.new(.10); a_.color=(.74,.34,.24,1); a_=e.new(.26); a_.color=(.20,.20,.36,1); L(sx.outputs[2],rp.inputs[0])
dv=N("ShaderNodeVectorMath"); dv.operation="DIVIDE"; cm=N("ShaderNodeCombineXYZ"); hz=N("ShaderNodeMath"); hz.operation="ADD"; hz.inputs[1].default_value=.16; L(sx.outputs[2],hz.inputs[0]); [L(hz.outputs[0],cm.inputs[i]) for i in range(3)]; L(tc.outputs["Generated"],dv.inputs[0]); L(cm.outputs[0],dv.inputs[1]); z=N("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=1.3; z.inputs["Detail"].default_value=11; z.inputs["Roughness"].default_value=.57; z.inputs["Distortion"].default_value=.3; L(dv.outputs[0],z.inputs[0]); c1=N("ShaderNodeMapRange"); c1.interpolation_type="SMOOTHSTEP"; c1.inputs[1].default_value=.47; c1.inputs[2].default_value=.66; c1.inputs[4].default_value=.85; L(z.outputs[0],c1.inputs[0]); mx=N("ShaderNodeMix"); mx.data_type="RGBA"; L(c1.outputs[0],mx.inputs[0]); L(rp.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(.16,.11,.15,1); L(mx.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=float(E_("SKYK",".45"))
s_=num("SUN",".55,-.60,.30"); lamp("SUN",(0,0,50),float(E_("SUNK","1.5")),(1,.62,.36),look=V((0,0,50))-(r*s_[0]+f*s_[1]+V((0,0,s_[2]))))
lamp("AREA",hd+toE(hd)*1.5*S+r*.75*S+V((0,0,.45*S)),float(E_("KEY","95")),(1,.90,.80),1.4,hd-V((0,0,.25*S)))      # his face and the rifle
th=ta.matrix_world@q.at("spine_03"); lamp("AREA",th+toE(th)*1.0*S+r*.9*S+V((0,0,.7*S)),float(E_("KEY2","38")),(1,.80,.62),1.3,th); lamp("AREA",th-toE(th)*1.0*S+r*.9*S+V((0,0,.9*S)),130,(1,.52,.24),1.0,th)      # Graverobber, and a warm edge on her
o=lamp("AREA",at(-.4,6.5,2.6),float(E_("WALL","1700")),(1,.54,.26),3,at(1.2,15,2.0)); o.data.spread=math.radians(110)      # the last sun on the arches
gm=GW@V((0,-.12,.04)); o=lamp("AREA",gm+toE(gm)*.55*S+V((0,0,.75*S))+shot*.25*S,float(E_("GUNK","95")),(.86,.92,1),.55,gm); o.visible_glossy=True; o=lamp("AREA",gm+toE(gm)*.9*S-V((0,0,.35*S))+shot*.55*S,float(E_("GUNK2","75")),(1,.80,.60),.7,gm); o.visible_glossy=True      # his rifle
# ---------------------------------------------------------------- picture
rr=sc.render; rr.resolution_x,rr.resolution_y,rr.resolution_percentage=width,width*9//16,100; rr.engine="CYCLES"; c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=5; c.transparent_max_bounces=40; c.sample_clamp_indirect=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.02
cam.data.dof.use_dof=not E_("VIEW"); cam.data.dof.focus_distance=(hd-EYE).length*.95; cam.data.dof.aperture_fstop=float(E_("FSTOP","5"))
vl=sc.view_layers[0]; vl.use_pass_mist=vl.use_pass_ambient_occlusion=True; w.mist_settings.start=12; w.mist_settings.depth=170; w.mist_settings.falloff="LINEAR"; w.light_settings.distance=1.6
rr.image_settings.file_format="OPEN_EXR_MULTILAYER"; rr.image_settings.color_depth="16"
if E_("CROP"): rr.use_border=True; rr.use_crop_to_border=False; rr.border_min_x,rr.border_max_x,rr.border_min_y,rr.border_max_y=num("CROP","")
from bpy_extras.object_utils import world_to_camera_view as wcv
for n_,q0 in(("head",hd),("muzzle",mz),("hit",hit),("rift",RP),("foe",ta.matrix_world@q.at("head"))): u=wcv(sc,cam,q0); print("AT",n_,round(u.x,3),round(u.y,3),round(u.z/S,2))
if E_("BLEND"): bpy.ops.wm.save_as_mainfile(filepath=E_("BLEND"),copy=True)
rr.filepath=OUT; bpy.ops.render.render(write_still=True)
