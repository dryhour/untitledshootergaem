"""Operator picture: B site on Nuked Town. Pigeon stands with the Fire Crackers in her hand, a set of them going off behind her from one side of the picture to the other.
blender -b ../towers/towers.blend --python op_pigeon.py -- out.exr width samples      (op_pigeon.sh does it all; needs crackers.py's gas in $BLASTS: b1 b2 b3 .npz = seeds 11 23 37 at 1.5; f4 f3 .npz = seed 5 frame 15 and seed 37 frame 20 at 2, both made finer)
Places are metres as the eye sees them: right, ahead (, up). Bodies are posed in metres, facing -Y, up Z, their left +X."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
import flames
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); rad=math.radians; GF=H+"op_pigeon.json"
town(); ex,ey,eh,yaw,pit,roll,fov=num("EYE","78,366,.98,24,9,0,52"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); at,toE,Z0=eye.at,eye.to,eye.Z0; PP=at(*num("PIG",".20,1.92")); print("FLOOR",round(ground(PP,Z0+3)-Z0,2))
# ---------------------------------------------------------------- Pigeon: as the game has her hold them, her right hand round the bundle, its fuse up
pe,pa,pm=person("pigeon/pigeon.blend","Pigeon",PP,turned(eye.P-PP,float(E_("FACE","-24")))); skin.paint(pm,"pigeon","Pigeon",1.05,float(E_("VAL","1.1"))); p=pose.Pose(pa); tw=float(E_("TWIST","8")); print("bones",[b.name for b in pa.data.bones if "eye" in b.name.lower() or "jaw" in b.name.lower()])
p.move("pelvis",(.012,0,float(E_("HIP",".90")))); p.turn("pelvis","Y",-2); [p.turn(b,"Z",tw/3) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","Y",2.5); hz_,hx_,hy_=num("HEAD","11,10,3"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_*.4); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_*.6); p.turn("head","Y",hy_)
p.reach("thigh_l","calf_l","foot_l",(.14,.06,.095),(.28,-1,0),(0,-1,0)); p.turn("foot_l","Z",16); p.reach("thigh_r","calf_r","foot_r",(-.12,-.11,.095),(-.15,-1,0),(0,-1,0)); p.turn("foot_r","Z",-8)
with bpy.data.libraries.load(H+"../gadgets/hand.blend") as(s0,d0): d0.objects=["FireCrackers"]
fc=d0.objects[0]; link(fc); T_=H+"../gadgets/tex/Hand_"; m=bpy.data.materials.new("Crackers"); m.use_nodes=True; t=m.node_tree; b_=t.nodes["Principled BSDF"]
def img(k,cs): n=t.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(T_+k+".png",check_existing=True); n.image.colorspace_settings.name=cs; return n.outputs[0]
t.links.new(img("Color","sRGB"),b_.inputs["Base Color"]); t.links.new(img("Rough","Non-Color"),b_.inputs["Roughness"]); t.links.new(img("Metal","Non-Color"),b_.inputs["Metallic"]); n=t.nodes.new("ShaderNodeNormalMap"); t.links.new(img("Normal","Non-Color"),n.inputs["Color"]); t.links.new(n.outputs[0],b_.inputs["Normal"])
fc.data.materials.clear(); fc.data.materials.append(m); fc.data.polygons.foreach_set("material_index",np.zeros(len(fc.data.polygons),np.int32)); fc.data.polygons.foreach_set("use_smooth",np.ones(len(fc.data.polygons),bool)); fc.data.set_sharp_from_angle(angle=rad(42))      # round tubes, sharp rims
g=bpy.data.objects.new("Bundle",None); link(g); g.parent=pe; fc.parent=g; fc.matrix_local=Matrix.Diagonal((*[.75/(S*1.15)]*3,1))@V((.005,.07,.9975)).to_track_quat("Z","Y").to_matrix().to_4x4()@Matrix.Rotation(rad(float(E_("SPIN","25"))),4,"Z")      # .75: AbilityPose; 1.15: how big it draws the arms that hold it
g.location=p.at("upperarm_r")+V(num("BUN",".055,-.375,-.225")); up()
if E_("GRIP") or E_("CHECK"): F_=grip.Field(g,(-.12,-.12,-.13),(.12,.12,.13))
if E_("GRIP"):
    f0=V((.207,-.889,.409)); w0=V((-.0858,-.0075,-.0305))-f0*float(E_("WRIST",".075"))      # AbilityPose.Holds.Crackers, in her own directions
    k_=grip.fit(grip.Hand(p,pm,"_r"),F_,tuple(w0),tuple(f0),(.975,.222,-.011),(14,38,22),num("THUMB","0,0,0,8,15"),own=dict(index=(0,10,37,25),middle=(0,12,43,33),ring=(0,20,34,18),pinky=(0,15,26,16)),free=(.022,14)); json.dump(k_,open(GF,"w"),indent=1)
K_["crackers"]=json.load(open(GF)); print("right arm misses",round(hold(g,pe,p,"_r","crackers",num("RELB","-.45,.5,-.9")),3))
if E_("CHECK"): print("through (mm, below 0 is inside)",grip.through(pm,F_,g.matrix_world.inverted(),"_r"))
print("left arm misses",round(p.reach("upperarm_l","lowerarm_l","hand_l",p.at("upperarm_l")+V(num("REST",".115,-.05,-.475")),(.5,1,0),(0,1,0)),3)); p.hand("_l",num("TF","-.02,-.16,-1"),num("TN","-1,.25,0")); p.curl("_l",dict(index=(14,24,14),middle=(20,30,18),ring=(26,34,20),pinky=(30,38,22)),(4,8,8))
Mi=pa.matrix_world.inverted()
for b in("eye_l","eye_r"):      # she looks at us
    f0=(p.P["head"].matrix.to_3x3()@p.R["head"].to_3x3().inverted()@V((0,-1,0))).normalized(); to=(Mi@eye.P-p.at(b)).normalized(); ax=f0.cross(to); an=math.degrees(f0.angle(to)); print("eye bones turn",round(an,1)); p.turn(b,ax.normalized(),min(an,float(E_("GAZE","22"))))
# her head with eyelids (agents/lids.py on her detailed shape, op_pigeon.sh makes it), on a skeleton that follows hers
hf=E_("BLASTS","")+"/Pigeon_Head.fbx"; hf=hf if os.path.exists(hf) else H+"../agents/out/Pigeon_Head.fbx"; was=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=hf); new=[o for o in bpy.data.objects if o not in was]; [o.animation_data_clear() for o in new]; la=next(o for o in new if o.type=="ARMATURE"); lh=[o for o in new if o.type=="MESH"]; la.parent=pe; up()
old=next(o for o in pm if o.name.startswith("PlayerBase_Head")); pm.remove(old); lh[0].data.materials.clear(); lh[0].data.materials.append(old.data.materials[0]); lh[0].data.polygons.foreach_set("material_index",np.zeros(len(lh[0].data.polygons),np.int32)); print("bones: head's points",len(lh[0].data.vertices),"was",len(old.data.vertices)); bpy.data.objects.remove(old); pm+=lh; q=pose.Pose(la)
for b in la.data.bones:      # parents come first
    if b.name in p.P: q.P[b.name].matrix=p.P[b.name].matrix.copy(); up()
LID=num("LID",".44,.16"); hx=(p.P["head"].matrix.to_3x3()@p.R["head"].to_3x3().inverted()@V((1,0,0))).normalized()
for k in "lr": q.turn("lid_up_"+k,hx,36*LID[0]); q.turn("lid_lo_"+k,hx,-14*LID[1])      # a calm look: not wide open
skin.real(pm,S,float(E_("GRAIN",".45")))
for x in {x for o in pm for x in o.data.materials if x and x.name.split(".")[0].endswith(("painted skin","painted cloth"))}:      # so close, the full strength looks like bark and wet skin
    for n in x.node_tree.nodes:
        if n.type=="NORMAL_MAP": n.inputs[0].default_value=float(E_("FOLDS",".95"))
        if n.type=="BUMP": n.inputs["Strength"].default_value=.75 if x.name.endswith("skin") else .4
        if n.type=="MATH" and n.operation=="MULTIPLY" and x.name.endswith("skin"): n.use_clamp=True; ln=n.inputs[1].links[0].from_node; ln.inputs[3].default_value,ln.inputs[4].default_value=.92,1.22
RW=lambda b:pa.matrix_world@p.at(b); hd=RW("head"); ch=RW("spine_03"); BP=g.matrix_world.translation; people=[o for o in sc.objects if o.type=="MESH" and o not in MAP]
if E_("VIEW"): v=num("VIEW",""); q_=dict(s=hd,b=BP,l=RW("hand_l"))[E_("OF","s")]; eye.look(q_+V(v[:3])*S,q_,v[3])
# ---------------------------------------------------------------- the Fire Crackers going off: the game's bangs, sparks (orange, some pink), smoke and scraps
random.seed(int(E_("SEED","5")))
def streaks(name,rows,m):
    """bent streaks, thin at the tail; rows of (places, thickness)"""
    c=bpy.data.curves.new(name,"CURVE"); c.dimensions="3D"; c.bevel_depth=1; c.bevel_resolution=1; c.materials.append(m); o=bpy.data.objects.new(name,c); link(o); o.visible_shadow=o.visible_diffuse=False
    for P,r in rows:
        s=c.splines.new("POLY"); s.points.add(len(P)-1)
        for i,(b,x) in enumerate(zip(s.points,P)): k=i/(len(P)-1); b.co=(*x,1); b.radius=r*(.12+.88*k**.8)*(1 if i<len(P)-1 else .35)
    return o
def flown(P,v,t,drag,fall): e=(1-math.exp(-drag*t))/drag; return P+v*e+V((0,0,-fall/drag*(t-e)))      # the emitters' own Speed, Drag and Acceleration
BANGS=[tuple(float(x) if i not in(0,) else x for i,x in enumerate(q.split(","))) for q in E_("BANGS","t_h4_15,15,-1.60,3.9,1.02,8.0,20,0;t_h3_20,20,1.66,4.0,1.15,8.2,140,0;t_b2_12,12,-2.8,6.0,2.7,7.4,250,0;t_b1_12,12,3.1,5.8,2.6,8.0,75,0;t_b1_20,20,-.55,5.6,1.35,8.8,200,0;t_b2_20,20,.62,6.2,2.6,9.0,300,0;t_b3_12,12,.62,5.0,.50,7.4,160,0;t_b3_32,32,1.5,7.0,4.2,11,10,0;t_b1_32,32,-1.3,7.0,3.9,11,190,0").split(";")]
up(); CAM=eye.cam.matrix_world.copy() if not E_("VIEW") else None
if E_("PLAN"):
    ab=lambda fr:dict(heat=.80,soot=1.9,flame=1.0); FL=float(E_("FLAME","2.1")); up(); C_=eye.cam.matrix_world; BL=[]
    for nz,fr,x,y,z,sz,tn,tp in BANGS: k=ab(fr); k["flame"]*=FL; BL.append(dict(file=f"{E_('BLASTS')}/{nz}.npz",frame=int(fr),at=list(at(x,y,z)),size=sz,turn=[list(v) for v in (Matrix.Rotation(rad(tn),3,"Z")@Matrix.Rotation(rad(tp),3,"X"))],**k))
    json.dump(dict(eye=list(C_.translation),turn=[list(v) for v in C_.to_3x3()],angle=rad(fov),bangs=BL),open(E_("PLAN"),"w"),indent=1); os._exit(0)
if not E_("NOFX"):
    L_=np.load(E_("LAYER")); h_,w_=L_.shape[:2]; im=bpy.data.images.new("Blasts",w_,h_,alpha=True,float_buffer=True); im.colorspace_settings.name="Non-Color"; im.alpha_mode="CHANNEL_PACKED"; im.pixels.foreach_set(L_[::-1].astype(np.float32).ravel()); im.update()      # crackers.py view: seen from this very eye, so it fits the picture point for point
    m=bpy.data.materials.new("Blasts"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; i_=N("ShaderNodeTexImage"); i_.image=im; i_.extension="EXTEND"; e_=N("ShaderNodeEmission"); L(i_.outputs[0],e_.inputs[0]); e_.inputs[1].default_value=float(E_("LAYK",".95")); v_=N("ShaderNodeMath"); v_.operation="SUBTRACT"; v_.inputs[0].default_value=1; L(i_.outputs[1],v_.inputs[1]); tr=N("ShaderNodeBsdfTransparent"); L(v_.outputs[0],tr.inputs[0]); a_=N("ShaderNodeAddShader"); L(e_.outputs[0],a_.inputs[0]); L(tr.outputs[0],a_.inputs[1]); L(a_.outputs[0],N("ShaderNodeOutputMaterial").inputs[0])
    far=float(E_("FAR","2.75"))*S; hw=far*math.tan(rad(fov/2)); hh=hw*9/16; me=bpy.data.meshes.new("Blasts"); me.from_pydata([(-hw,-hh,-far),(hw,-hh,-far),(hw,hh,-far),(-hw,hh,-far)],[],[(0,1,2,3)]); u_=me.uv_layers.new(name="UVMap"); [setattr(u_.data[k],"uv",c) for k,c in enumerate(((0,0),(1,0),(1,1),(0,1)))]; me.materials.append(m); bl=bpy.data.objects.new("Blasts",me); link(bl); bl.matrix_world=CAM; bl.visible_diffuse=bl.visible_glossy=bl.visible_shadow=False
    for nz,fr,x,y,z,sz,tn,tp in BANGS: fr=int(fr); P=at(x,y,z); lamp("POINT",P+toE(P)*.9*S,float(E_("FIREK","1000"))*(1 if fr<11 else .7 if fr<16 else .35 if fr<25 else .08),(1,.46,.13),1.2)
    O_=[[] for _ in range(6)]      # by how hot they are, as in flames.py; the last lot is the game's pink ones
    for nz,fr,x,y,z,sz,tn,tp in BANGS:
        fr=int(fr); c0=at(x,y,z)
        if fr>20 or y>6.1: continue
        for i in range(int(E_("SPARKS","190"))):
            pink=i%7<2; d=V((rnd(-1,1),rnd(-1,1),rnd(-.55,1.15))).normalized(); v=d*(rnd(18,44) if pink else rnd(26,56)); t_=rnd(.03,.42)*rnd(.5,1); q=[flown(c0,v,max(0,t_-dt),3,40 if pink else 46) for dt in(.022,.016,.010,.004,0)]
            if q[-1].z<Z0+.25 or (q[-1]-eye.P).dot(eye.f)<1.0*S: continue
            u=rnd(0,1); O_[5 if pink else min(4,int(1+2.2*rnd(0,1)+(2 if rnd(0,1)<.2 else 0))) if u>.3 else random.randrange(3)].append((q,.0044*S*(.24+.76*u**4)))
    [streaks(f"sparks {i}",o_,flames.heat(i) if i<5 else glow("Pink spark",(1,.26,.52),float(E_("PINKK","9")))) for i,o_ in enumerate(O_) if o_]
    sm=bpy.data.materials.new("Scrap"); sm.use_nodes=True; b_=sm.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.15,.10,.08,1); b_.inputs["Roughness"].default_value=.9; vs,fs=[],[]
    for nz,fr,x,y,z,sz,tn,tp in BANGS[:6]:
        for i in range(int(E_("SCRAPS","22"))):
            d=V((rnd(-1,1),rnd(-1,1),rnd(.1,1.2))).normalized(); q=flown(at(x,y,z),d*rnd(14,30),rnd(.12,.5),.01,70); R=Matrix.Rotation(rnd(0,6.3),3,V((rnd(-1,1),rnd(-1,1),rnd(-1,1))).normalized()); a,b,c_=rnd(.025,.055),rnd(.015,.035),rnd(.005,.02); i0=len(vs)
            if q.z<Z0+.3 or (q-eye.P).dot(eye.f)<2.2*S: continue
            vs+=[tuple(q+R@V(w)) for w in((-a,-b,0),(0,-b*rnd(.6,1.3),c_),(a,-b,0),(a*rnd(.6,1.2),b,0),(0,b,c_),(-a,b*rnd(.4,1),0))]; fs+=[(i0,i0+1,i0+4,i0+5),(i0+1,i0+2,i0+3,i0+4)]
    me=bpy.data.meshes.new("scraps"); me.from_pydata(vs,[],fs); me.materials.append(sm); link(bpy.data.objects.new("scraps",me))
# ---------------------------------------------------------------- light: dusk, the blasts behind her on both shoulders, a soft light on her face
wet(); w=dusk(float(E_("SKYK",".40"))); s_=num("SUN","-.75,.35,.34"); lamp("SUN",(0,0,50),float(E_("SUNK","1.0")),(1,.64,.40),look=V((0,0,50))-(eye.r*s_[0]+eye.f*s_[1]+V((0,0,s_[2]))))
pc=bpy.data.collections.new("Pigeon alone"); [pc.objects.link(o) for o in people]; bc=bpy.data.collections.new("Bundle alone"); bc.objects.link(fc)
def on(c,q_,p_,e,col,size): o=lamp("AREA",p_,e,col,size,q_); o.light_linking.receiver_collection=c; o.light_linking.blocker_collection=pc; return o
on(pc,hd,hd+toE(hd)*1.35*S+eye.r*.70*S+V((0,0,.45*S)),float(E_("KEY","360")),(1,.90,.80),1.1); on(pc,ch,ch+toE(ch)*1.5*S-eye.r*.9*S-V((0,0,.2*S)),float(E_("FILL","220")),(.72,.84,1),1.4)
on(pc,ch,ch-toE(ch)*1.0*S-eye.r*.95*S+V((0,0,.85*S)),float(E_("RIM","800")),(1,.50,.18),.8); on(pc,ch,ch-toE(ch)*1.0*S+eye.r*.95*S+V((0,0,.75*S)),float(E_("RIM2","1500")),(1,.50,.18),.8)
for o in sc.objects:      # skin that is not wet
    if o.type=="LIGHT" and o.data.type!="SUN": o.data.specular_factor=float(E_("GLOSS",".35"))
on(bc,BP,BP+toE(BP)*.9*S-eye.r*.35*S+V((0,0,.55*S)),float(E_("BKEY","130")),(1,.93,.86),.7)
nb=bpy.data.collections.new("All but the blasts"); [nb.objects.link(o) for o in sc.objects if o.type=="MESH"]      # the soot is lit by its own fire, not by the lamps that stand for it
for o in sc.objects:
    if o.type=="LIGHT" and o.data.type=="POINT": o.light_linking.receiver_collection=o.light_linking.blocker_collection=nb
    if o.type=="LIGHT" and o.data.type!="SUN": o.visible_glossy=o.data.type=="AREA" and o.light_linking.receiver_collection==pc and not E_("DULL")
picture(eye,OUT,width,samples,(hd-eye.P).length*1.02,float(E_("FSTOP","6")),w,[("head",hd),("bundle",BP),("left hand",RW("hand_l")),("knee",RW("calf_l"))])
