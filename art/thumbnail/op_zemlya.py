"""Operator picture: Zemlya has thrown her Scan on Nuked Town: the rock breaks, the ground splits, the wave of dust rolls down the lane and everyone it catches lights up yellow, through the crate too.
blender -b ../towers/towers.blend --python op_zemlya.py -- out.exr width samples      (op_zemlya.sh does it all; it makes the wave, wave.py, and draws the outlines, ping.py)
Places are metres as the eye sees them: right, ahead (, up); the enemies' are map studs."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
import m4,ak
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); town()
ex,ey,eh,yaw,pit,roll,fov=num("EYE","-4,256,1.42,82,-3.5,-2,57"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); at,toE=eye.at,eye.to; Z0=eye.Z0
ZP=at(*num("ZEM","-.80,2.75")); foes=[V((*num(k,d),0)) for k,d in(("FA","4.2,274.6"),("FB","9.6,278"),("FC","3.4,287"))]
for q in foes: q.z=Z0
rk=at(*num("ROCK",".50,4.15")); lane=(at(*num("LANE","2.1,9"))-rk); lane.z=0; lane.normalize(); side=V((-lane.y,lane.x,0)); print("FLOOR",[round(ground(q)-Z0,2) for q in(ZP,rk,rk+lane*8,foes[0])])
# ---------------------------------------------------------------- the three it finds, all coming for her
black=bpy.data.materials.new("Kalash black"); black.use_nodes=True; b_=black.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.030,.031,.035,1); b_.inputs["Roughness"].default_value=.5
K_.setdefault("k12 right",K_["right"]); kal=lambda:(ak.build12(black),V((0,-.335,0)),V((-.03,.17,.02))); KO=num("ZOFF",".040,-.60,.03"); aimed=ZP+V((0,0,1.2*S))
SA=runner("water/sailor.blend","Sailor","water",foes[0],aimed,m4.build(),("m4 left","m4 right"),"l",-22,(.040,-.435,-.012),.042,1.1,1.15)
SB=runner("recruit/recruit.blend","Recruit","recruit",foes[1],aimed+eye.f*4,kal(),("left","k12 right"),"r",-22,KO,0)
SC=runner("jumper/jumper.blend","Jumper","jumper",foes[2],aimed+eye.f*3,m4.build(),("m4 left","m4 right"),"r",-22,(.040,-.435,-.012),.042)
# ---------------------------------------------------------------- Zemlya: the rock has just left her left hand, low and forward; the Kalash in her right
BL=float(E_("BLADE","-24")); ze,za,zm=person("scanner/scanner.blend","Zemlya",ZP,turned(rk-ZP,float(E_("FACE","-52")))); skin.paint(zm,"scanner","Zemlya",.95,1.1); p=pose.Pose(za)
p.move("pelvis",(0,.02,float(E_("LOW",".80")))); p.turn("pelvis","X",18); p.turn("pelvis","Z",BL*.3); [p.turn(b,"Z",BL*.23) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","X",6); p.turn("spine_03","X",5); hz_,hx_,hy_=num("HEAD","-8,-13,-4"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_); p.turn("head","Y",hy_)
p.reach("thigh_r","calf_r","foot_r",(-.13,-.46,.10),(-.14,-1,.3),(0,-1,0)); p.turn("foot_r","X",-3); p.reach("thigh_l","calf_l","foot_l",(.15,.62,.20),(.14,-1,-.1),(0,-1,0)); p.turn("foot_l","X",44); p.turn("ball_l","X",-26)
gun,muz,port=kal(); gun.parent=ze; gun.location=p.at("upperarm_r")+V(num("GUN","-.208,-.478,-.309")); up(); gun.rotation_euler=[math.radians(v) for v in num("GUNR","-4.6,8.2,-7.4")]; up()
if E_("GRIP"): K_["k12 right"]=grip.fit(grip.Hand(p,zm,"_r"),grip.Field(gun,(-.08,.28,-.18),(.08,.56,.08)),(-.060,.484,-.069),(.179,-.954,-.239),(.979,.149,.139),(55,65,40),(-60,0,0,25,25),free=(.016,12),own=dict(index=(0,8,14,10),middle=(0,50,50,42),pinky=(0,50,50,35)),aim=dict(thumb=(.028,.392,-.012),index=(-.012,.330,-.046))); keep(); sys.exit()
print("Zemlya's right arm misses",round(hold(gun,ze,p,"_r","k12 right",num("ELB","-1,.02,.57")),3))
if E_("SEARCH"):
    from mathutils.bvhtree import BVHTree
    st0=random.Random(int(E_("SEARCH"))); best=[]; arm=[b for b in("clavicle_r","upperarm_r","lowerarm_r","hand_r")]; cloth=[o for o in zm if o.name.split("PlayerBase_")[-1].startswith(("Shirt","Trousers","Vest","Gear"))]; pts=[(g,[V(f.center) for f in g.data.polygons][::3]) for g in gun.children]; fld=grip.Field(gun,(-.08,.28,-.18),(.08,.56,.08)); import time; t0=time.time()
    while time.time()-t0<50:
        G=(st0.uniform(-.26,-.04),st0.uniform(-.75,-.25),st0.uniform(-.42,-.12)); A=(st0.uniform(-30,12),st0.uniform(-20,25),st0.uniform(-10,30)); L_=(-1,st0.uniform(0,1.6),st0.uniform(-.6,.8)); gun.location=p.at("upperarm_r")+V(G); gun.rotation_euler=[math.radians(v) for v in A]; up(); ms=hold(gun,ze,p,"_r","k12 right",L_)
        if ms>.004: continue
        dg=bpy.context.evaluated_depsgraph_get(); worst=0
        for o in cloth:
            e=o.evaluated_get(dg); me=e.to_mesh(); t=BVHTree.FromPolygons([o.matrix_world@v.co for v in me.vertices],[tuple(f.vertices) for f in me.polygons])
            for g,c in pts:
                for q in c:
                    c_=g.matrix_world@q; h_=t.find_nearest(c_,.6)
                    if h_[0] is not None and (c_-h_[0]).dot(h_[1])<0 and grip.inside(t,c_): worst=max(worst,h_[3]/S*1000)
        best.append((round(worst,1),[round(v,3) for v in G],[round(v,1) for v in A],[round(v,2) for v in L_]))
    print("through search",len(best)); [print("through",b) for b in sorted(best)[:6]]; sys.exit()
if E_("CHECK"):
    from mathutils.bvhtree import BVHTree
    dg=bpy.context.evaluated_depsgraph_get(); print("through (mm, below 0 is inside)",grip.through(zm,grip.Field(gun,(-.08,.28,-.18),(.08,.56,.08)),gun.matrix_world.inverted(),"_r"))
    for o in zm:
        if not o.name.split("PlayerBase_")[-1].startswith(("Shirt","Trousers")): continue
        e=o.evaluated_get(dg); me=e.to_mesh(); t=BVHTree.FromPolygons([o.matrix_world@v.co for v in me.vertices],[tuple(f.vertices) for f in me.polygons]); d=[0]
        for g in gun.children:
            for f in g.data.polygons:
                c_=g.matrix_world@f.center; h_=t.find_nearest(c_)
                if (c_-h_[0]).dot(h_[1])<0 and grip.inside(t,c_): d.append(h_[3]/S*1000)
        print("CUTS through",o.name,"points",len(d)-1,"deepest mm",round(max(d)))
p.turn("clavicle_l","Y",-6); lh=V(num("THROW",".05,-.50,-.05")); print("left arm misses",round(p.reach("upperarm_l","lowerarm_l","hand_l",p.at("upperarm_l")+lh,(.6,.4,-1),(0,1,0)),3)); p.hand("_l",num("TF",".05,-.96,.10"),num("TN","-.15,-.20,.95")); p.curl("_l",dict(index=(6,14,10),middle=(12,20,14),ring=(16,24,16),pinky=(12,22,14)),(0,4,6))
W=lambda b:za.matrix_world@p.at(b); hd=W("head"); pal=W("middle_01_l")
if E_("VIEW"): v=num("VIEW",""); GW=gun.matrix_world; eye.look(GW@V(v[:3]),GW@V(v[3:6]),v[6])
# ---------------------------------------------------------------- the ground: split along the lane, with the scan's light in the cracks
Yl=(1,.62,.07); CORE=glow("Crack light",(1,.47,.045),float(E_("CRACKK","13"))); HOT=glow("Hot",(1,.62,.10),10); WHITE=glow("White hot",(1,.86,.50),26); T=shotkit(eye.P); random.seed(int(E_("SEED","6")))
dark=bpy.data.materials.new("Crack"); dark.use_nodes=True; b_=dark.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.010,.008,.006,1); b_.inputs["Roughness"].default_value=1
def crack(P,w,h,m,end=.1):
    """a flat strip along P, `w` studs wide at its start, ragged at the edges"""
    n_=len(P)-1; vs=[]
    for i,q in enumerate(P): d=flat(P[min(i+1,n_)]-P[max(i-1,0)]+V((1e-6,0,0))); a=V((-d.y,d.x,0)); k=w*(1-(1-end)*(i/n_)**1.3)*rnd(.6,1.35); vs+=[V((*(q+a*k).xy,Z0+h)),V((*(q-a*k*rnd(.6,1.3)).xy,Z0+h))]
    me=bpy.data.meshes.new("crack"); me.from_pydata(vs,[],[(2*i,2*i+1,2*i+3,2*i+2) for i in range(n_)]); me.materials.append(m); o=bpy.data.objects.new("crack",me); link(o); o.visible_shadow=False
def split(A,B,w,kids):
    P=[V((q.x,q.y,0)) for q in jag(V((*A.xy,0)),V((*B.xy,0)),(B-A).length*.10,6)]; crack(P,w,.035,dark); crack(P,w*.36,.05,CORE,.05); crack(P,w*.13,.065,WHITE,.02)
    for _ in range(kids): i=random.randrange(4,len(P)*4//5); d=flat(B-A)+V((rnd(-1,1),rnd(-1,1),0))*1.1; split(P[i],P[i]+d.normalized()*(B-A).length*rnd(.16,.34),w*.5,max(kids//2-1,0))
if not E_("NOFX"):
    for a,l,w,k in((0,24,.26,7),(16,13,.17,4),(-18,15,.18,4),(50,5,.12,2),(-55,6,.12,2),(110,3.2,.09,1),(-120,3.5,.09,1),(170,3,.09,1)): split(rk,rk+Matrix.Rotation(math.radians(a),3,"Z")@lane*l,w,k)
    # slabs of the paving heaved up along it
    st=bpy.data.materials.new("Slab"); st.use_nodes=True; t=st.node_tree; b_=t.nodes["Principled BSDF"]; N=t.nodes.new; Lk=t.links.new; co=N("ShaderNodeTexCoord").outputs["Object"]
    c_=N("ShaderNodeTexNoise"); c_.inputs["Scale"].default_value=2.2; c_.inputs["Detail"].default_value=10; c_.inputs["Roughness"].default_value=.68; Lk(co,c_.inputs[0]); cr=N("ShaderNodeValToRGB"); el=cr.color_ramp.elements; el[0].position=.34; el[0].color=(.055,.045,.036,1); el[1].position=.70; el[1].color=(.30,.255,.20,1); Lk(c_.outputs[0],cr.inputs[0]); Lk(cr.outputs[0],b_.inputs["Base Color"]); b_.inputs["Roughness"].default_value=.92
    z=N("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=6; z.inputs["Detail"].default_value=9; Lk(co,z.inputs[0]); bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.55; bu.inputs["Distance"].default_value=.08; Lk(z.outputs[0],bu.inputs["Height"]); Lk(bu.outputs[0],b_.inputs["Normal"])
    import bmesh
    def rock(c,size,flat_=1.0,tilt=None):
        bm=bmesh.new(); [bm.verts.new(V((rnd(-1,1),rnd(-1,1),rnd(-1,1)*flat_)).normalized()*rnd(.75,1.1) if flat_==1 else V((*[(lambda a,r:(math.cos(a)*r,math.sin(a)*r))(rnd(0,6.28),rnd(.6,1.1))][0],random.choice((-1,1))*flat_))) for _ in range(16)]; bmesh.ops.convex_hull(bm,input=bm.verts); me=bpy.data.meshes.new("rock"); bm.to_mesh(me); bm.free(); me.materials.append(st); o=bpy.data.objects.new("rock",me); link(o); o.location=c; o.scale=(size,)*3; o.rotation_euler=tilt or (rnd(0,6),rnd(0,6),rnd(0,6)); b=o.modifiers.new("b","BEVEL"); b.width=.05; b.segments=2; return o
    for i in range(26): s=rnd(.02,1)**.8; q=rk+lane*s*17+side*random.choice((-1,1))*rnd(.25,.9)*(1+s); q.z=Z0+rnd(-.05,.16); ax=math.atan2(lane.y,lane.x); rock(q,rnd(.28,.75)*(1-.3*s),.22,(rnd(-.5,.5),rnd(-.6,.6),ax+rnd(-1,1)))
    # what is left of the rock, and the ground thrown up with it
    for i in range(70): d=(V((rnd(-1,1),rnd(-1,1),rnd(.35,2.3)))+lane*rnd(-.1,1.2)).normalized(); l=rnd(.1,1)**.8*4.6; rock(rk+d*l+V((0,0,.15)),rnd(.05,.17)*(1.35-l/8))
    for i in range(110): s=rnd(.25,1); q=rk+lane*(s*19)+side*rnd(-5,5); rock(q+V((0,0,rnd(.2,4.2)*s)),rnd(.05,.20))
    lamp("POINT",rk+V((0,0,.9)),float(E_("ROCKK","170")),(1,.70,.24),.4)
    for l in(5,10,15,19): lamp("POINT",rk+lane*l+V((0,0,1.0)),float(E_("LANEK","300")),(1,.68,.22),.8)
    for i in range(130): s=rnd(0,1); q=rk+lane*s*18+side*rnd(-1,1)*(1+4*s)+V((0,0,rnd(.1,3.4))); d=(V((rnd(-1,1),rnd(-1,1),rnd(.6,2)))+lane*.8).normalized(); line([q,q+d*rnd(.08,.34)],rnd(.007,.016),HOT)
    # grit leaving her hand
    for i in range(34): u=rnd(0,1); q=pal+flat(rk-pal)*u*1.6+V((rnd(-1,1),rnd(-1,1),rnd(-1,1)))*.22*(1+u)+V((0,0,-.9*u*u)); rock(q,rnd(.012,.045))
if not E_("NOWAVE"):
    X=firekit(); m=bpy.data.materials.new("Dust"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; Lk=t.links.new; v_=N("ShaderNodeVolumePrincipled"); v_.inputs["Color"].default_value=(.72,.58,.43,1); v_.inputs["Anisotropy"].default_value=.2; a1=N("ShaderNodeAttribute"); a1.attribute_name="dens"; mu=N("ShaderNodeMath"); mu.operation="MULTIPLY"; mu.inputs[1].default_value=float(E_("DUST","9")); Lk(a1.outputs["Fac"],mu.inputs[0]); Lk(mu.outputs[0],v_.inputs["Density"]); v_.inputs["Density Attribute"].default_value=""; a2=N("ShaderNodeAttribute"); a2.attribute_name="heat"; mv=N("ShaderNodeMath"); mv.operation="MULTIPLY"; mv.inputs[1].default_value=float(E_("DUSTK","2.2")); Lk(a2.outputs["Fac"],mv.inputs[0]); Lk(mv.outputs[0],v_.inputs["Emission Strength"]); v_.inputs["Emission Color"].default_value=(1,.56,.10,1); Lk(v_.outputs[0],N("ShaderNodeOutputMaterial").inputs[1])
    wv=num("WAVE","7.6,.62,1,.40"); X["gas"](E_("WAVEF"),rk+lane*wv[0]+V((0,0,-.1)),math.atan2(lane.y,lane.x),tuple(wv[1:]),m,1)
sc.cycles.volume_bounces=3; dl=rk+lane*10; o=lamp("AREA",dl-lane*9-side*-3+V((0,0,13)),float(E_("DUSTL","1700")),(1,.84,.60),4,dl+V((0,0,1))); DL=o      # lights the head of the wave
nm=bpy.data.collections.new("Not the map"); [nm.objects.link(o) for o in sc.objects if o.type in("MESH","CURVE","VOLUME") and o not in MAP]
wet(); w=dusk(float(E_("SKYK",".85")))
# ---------------------------------------------------------------- light
s_=num("SUN","-.55,.55,.42"); lamp("SUN",(0,0,50),float(E_("SUNK","1.0")),(1,.64,.40),look=V((0,0,50))-(eye.r*s_[0]+eye.f*s_[1]+V((0,0,s_[2]))))
ch=W("spine_03"); lamp("AREA",hd+toE(hd)*1.4*S+eye.r*.35*S+V((0,0,.45*S)),float(E_("KEY","235")),(1,.80,.60),1.3,hd-V((0,0,.25*S)))
lamp("AREA",ch-toE(ch)*1.0*S-eye.r*.9*S+V((0,0,1.0*S)),float(E_("RIM","700")),(.55,.70,1),.8,ch+V((0,0,.1*S)))
lamp("AREA",ch+lane*.9*S-V((0,0,.55*S)),float(E_("UP","190")),(1,.70,.25),.7,ch)      # the ground's light on her front
gp=gun.matrix_world@V((0,.28,-.02)); lamp("AREA",gp+toE(gp)*.9*S+V((0,0,.55*S)),float(E_("GUNK","95")),(1,.82,.62),.6,gp).light_linking.receiver_collection=nm
sa=SA[1].matrix_world@SA[3].at("spine_03"); KL=lamp("AREA",sa+toE(sa)*1.7*S+V((0,0,.7*S)),float(E_("KEY2","150")),(1,.90,.76),1.3,sa)
for q,k in((SB,130),(SC,260)): c_=q[1].matrix_world@q[3].at("spine_03"); lamp("AREA",c_+toE(c_)*1.6*S+V((0,0,.8*S)),k,(1,.90,.76),1.2,c_).light_linking.receiver_collection=nm
for o in sc.objects:
    if o.type=="LIGHT" and o.data.type!="SUN": o.visible_glossy=False      # or the wet crates show them
for o in(DL,KL): o.light_linking.receiver_collection=nm
wl=V((14,283,Z0+7)); o=lamp("AREA",wl+V((-9,-16,9)),float(E_("WALL","1500")),(.30,.48,1),5,wl)      # the house behind them
o=lamp('AREA',at(-3.2,3.2,3.9),float(E_('BACK','900')),(1,.60,.34),2.2,at(-1.6,7,1.5)); o.data.spread=math.radians(130)      # the last sun on the crates
see=[("head",hd),("palm",pal),("rock",rk)]+[(q[0].name,q[1].matrix_world@q[3].at("head")) for q in(SA,SB,SC)]
dg=bpy.context.evaluated_depsgraph_get()      # is anyone inside the map?
for q in(SA,SB,SC):
    n_=0; B_=[V(b_.matrix.translation) for b_ in q[3].P if not b_.name.startswith("swing")]; B_=[q[1].matrix_world@b_ for b_ in B_]+[q[5]]
    for a_,b_ in zip([q[1].matrix_world@q[3].at("pelvis")]*len(B_),B_): h_=[bpy.data.objects.get(o.name) for o in MAP if (lambda I:o.ray_cast(I@a_,(I@b_-I@a_).normalized(),distance=(I@b_-I@a_).length)[0])(o.matrix_world.inverted())] if (b_-a_).length>.01 else []; n_+=bool(h_)
    print("through the map:",q[0].name,n_,"of",len(B_))
picture(eye,OUT,width,samples,(hd-eye.P).length*1.05,float(E_("FSTOP","8")),w,see)
# ---------------------------------------------------------------- the shape of everyone it caught, for ping.py: nothing hides them but Zemlya herself
ours=set(zm)|set(gun.children_recursive); red=[]
for i,q in enumerate((SA,SB,SC)):
    m=glow("mask",tuple(1.0 if j==i else 0 for j in range(3)),1)
    for o in list(q[2])+list(q[4].children_recursive):
        if o.type not in("MESH","CURVE"): continue
        red.append(o); o.hide_render=False; [s_l.__setattr__("link","OBJECT") or s_l.__setattr__("material",m) for s_l in o.material_slots] or o.data.materials.append(m)
for o in sc.objects:
    if o.type in("MESH","CURVE","VOLUME","LIGHT"): o.hide_render=o.hide_render or (o not in red and o not in ours); o.is_holdout=o in ours
rr=sc.render; rr.film_transparent=True; eye.cam.data.dof.use_dof=False; w.node_tree.nodes["Background"].inputs[1].default_value=0; sc.cycles.samples=16; sc.cycles.use_denoising=False; sc.view_settings.view_transform="Standard"; sc.view_settings.look="None"; sc.view_settings.exposure=0; rr.image_settings.file_format="PNG"; rr.image_settings.color_depth="8"; rr.image_settings.color_mode="RGB"; rr.filepath=OUT[:-4]+"_mask.png"; bpy.ops.render.render(write_still=True)
