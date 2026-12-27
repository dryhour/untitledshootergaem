"""Operator picture: Recruit runs into A site on Nuked Town behind the Flame Wall he has just thrown, his SCAR H in the other hand; Jumper and Zemlya come in behind him, Reaper goes down.
blender -b ../towers/towers.blend --python op_recruit.py -- out.exr width samples      (op_recruit.sh does it all, about 13 min at 1920 and 48 samples; needs fire_rise.npz, see burn.py)
Places are metres as the eye sees them: right, ahead (, up). Bodies are posed in metres, facing -Y, up Z, their left +X."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
import m4,ak,scar
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); town()
ex,ey,eh,yaw,pit,roll,fov=num("EYE","-131,371,1.12,45,1.2,-2,62"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); at,toE=eye.at,eye.to
R_=num("REC","-.08,3.1"); F_=num("FOE","1.66,3.7"); J_=num("JUM","-2.50,4.8"); Z_=num("ZEM","-1.00,4.35"); RP,FP,JP,ZP=[at(*q[:2]) for q in(R_,F_,J_,Z_)]; turned=lambda v,a:Matrix.Rotation(math.radians(a),3,"Z")@flat(v)
curl=dict(index=(14,20,14),middle=(20,28,18),ring=(26,34,22),pinky=(18,26,16))
# ---------------------------------------------------------------- Reaper: hit in the chest, off his feet
fe,fa,fm_=person("reaper/out/Reaper_Game.fbx","Reaper",FP,turned(RP-FP,float(E_("FOET","30")))); skin.paint(fm_,"reaper","Reaper",1.05,1.35); q=pose.Pose(fa); LB=float(E_("LEAN","-46"))
q.move("pelvis",(0,.12,float(E_("FOEZ",".66")))); q.turn("pelvis","X",LB); q.turn("pelvis","Y",8); q.turn("spine_01","X",4); q.turn("spine_02","X",9); q.turn("spine_03","X",12); q.turn("spine_03","Z",-14); q.turn("neck_01","X",14); q.turn("head","X",10); q.turn("head","Z",-14); q.turn("jaw","X",-14) if "jaw" in q.P else 0
q.reach("thigh_l","calf_l","foot_l",(.20,-.70,.52),(.2,-.5,1),(0,-1,0)); q.turn("foot_l","X",-46); q.reach("thigh_r","calf_r","foot_r",(-.17,-.56,.11),(-.25,-.6,1),(0,-1,0)); q.turn("foot_r","X",-26)
q.reach("upperarm_l","lowerarm_l","hand_l",q.at("upperarm_l")+V((.38,-.20,.26)),(.8,.6,-.5),(0,1,0)); q.hand("_l",(.35,-.35,.9),(-.2,-.9,-.3)); q.curl("_l",curl,(-8,6,8)); q.reach("upperarm_r","lowerarm_r","hand_r",q.at("upperarm_r")+V((-.30,-.40,.16)),(-.9,.2,-.6),(0,1,0)); q.hand("_r",(-.25,-.6,.75),(.3,-.7,-.5)); q.curl("_r",curl,(-8,6,8))
for b in q.P:      # cloak and hair stay behind while he goes down
    if b.name.startswith("swing_") and b.name.endswith("_a"): q.turn(b.name,"X",{"loc":-26}.get(b.name.split("_")[1],-12))
FW=lambda b:fa.matrix_world@q.at(b); hit=fa.matrix_world@(q.at("spine_03")+Matrix.Rotation(math.radians(LB+25),3,"X")@V((-.03,-.17,.04)))
fg=ak.build(); fg.scale=(S,)*3; fg.location=FW("hand_r")+(at(0,0)-at(0,0))+V((0,0,float(E_("DROPZ",".50"))*S))+eye.r*float(E_("DROPX",".34"))*S-eye.f*.12*S; fg.rotation_euler=[math.radians(v) for v in num("DROP","38,24,70")]
# ---------------------------------------------------------------- one of ours, running with a gun at the shoulder
def runner(blend,name,folder,p0,to,G,keys,front,blade,off,line,sat=1.0,val=1.0):
    e,a,m=person(blend,name,p0,turned(to-p0,-blade*.45)); skin.paint(m,folder,name,sat,val); p=pose.Pose(a); s="l" if front=="l" else "r"; o="r" if s=="l" else "l"; k=1 if s=="l" else -1
    p.move("pelvis",(0,.02,.88)); p.turn("pelvis","X",15); p.turn("pelvis","Z",blade*.4); [p.turn(b,"Z",blade*.2) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","X",3); p.turn("neck_01","Z",-blade*.3); p.turn("neck_01","X",-9); p.turn("head","Z",-blade*.3); p.turn("head","X",-9); p.turn("head","Y",-7)
    p.reach(f"thigh_{s}",f"calf_{s}",f"foot_{s}",(.12*k,-.48,.14),(.12*k,-1,.25),(0,-1,0)); p.turn(f"foot_{s}","X",-14); p.reach(f"thigh_{o}",f"calf_{o}",f"foot_{o}",(-.12*k,.60,.40),(-.1*k,-1,.05),(0,-1,0)); p.turn(f"foot_{o}","X",52); p.turn(f"ball_{o}","X",-16); p.turn("clavicle_l","Z",-10)
    g=G[0]; g.parent=e; g.location=p.at("upperarm_r")+V(off); up(); aim(g,e,to,-5,line); print(name,"arms miss",round(hold(g,e,p,"_r",keys[1],(-1,.25,-.8)),3),round(hold(g,e,p,"_l",keys[0],(.7,.1,-1)),3)); return e,a,m,p,g,g.matrix_world@G[1],g.matrix_world@G[2]
G=m4.build(); JU=runner("jumper/jumper.blend","Jumper","jumper",JP,hit+V((0,0,.25*S)),G,("m4 left","m4 right"),"l",-22,(.040,-.435,-.012),.042,1.05,1.05)
sk=bpy.data.materials.new("Kalash black"); sk.use_nodes=True; b_=sk.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.030,.031,.035,1); b_.inputs["Roughness"].default_value=.5; G=ak.build12(sk); ZE=runner("scanner/scanner.blend","Zemlya","scanner",ZP,hit+V((0,0,.35*S)),(G,V((0,-.335,0)),V((-.03,.17,.02))),("left","right"),"r",-22,num("ZOFF",".040,-.62,.03"),0,1.0,1.1)
# ---------------------------------------------------------------- Recruit: the ball has just left his left hand, the rifle in his right
BL=float(E_("BLADE","-26")); re_,ra,rm=person("recruit/recruit.blend","Recruit",RP,turned(hit-RP,float(E_("FACE","-34")))); skin.paint(rm,"recruit","Recruit",1.05,1.12); p=pose.Pose(ra)
p.move("pelvis",(0,.02,.87)); p.turn("pelvis","X",16); p.turn("pelvis","Z",BL*.3); [p.turn(b,"Z",BL*.23) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","X",4); p.turn("spine_03","X",3); hz_,hx_,hy_=num("HEAD","22,-9,-3"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_); p.turn("head","Y",hy_)
p.reach("thigh_r","calf_r","foot_r",(-.11,-.50,.15),(-.10,-1,.3),(0,-1,0)); p.turn("foot_r","X",-15); p.reach("thigh_l","calf_l","foot_l",(.13,.60,.44),(.10,-1,.05),(0,-1,0)); p.turn("foot_l","X",54); p.turn("ball_l","X",-18)
gun,muz,port=scar.build(); gun.parent=re_; gun.location=p.at("upperarm_r")+V(num("GUN","-.10,-.20,-.38")); up(); gun.rotation_euler=[math.radians(v) for v in num("GUNR","-8,-10,10")]; up()
ZR=grip.Field(gun,(-.08,-.08,-.18),(.08,.21,.08)) if E_("GRIP") or E_("CHECK") else None
if E_("GRIP"): K_["scar right"]=grip.fit(grip.Hand(p,rm,"_r"),ZR,(-.060,.150,num("GZ","-.034")[0]),(.159,-.960,-.22),(.985,.132,.113),(55,65,40),(-60,0,0,25,25),free=(.014,12),own=dict(index=(0,8,14,10),middle=(0,50,50,42),pinky=(0,58,55,35)),aim=dict(thumb=(.028,.050,-.012),index=(-.012,.004,-.031))); keep()
print("Recruit's right arm misses",round(hold(gun,re_,p,"_r","scar right" if "scar right" in K_ else "m4 right",num("ELB","-1,1,.5")),3))
if E_("CHECK"):      # does the rifle cut into his clothes?
    from mathutils.bvhtree import BVHTree
    dg=bpy.context.evaluated_depsgraph_get()
    for o in rm:
        if not o.name.split("PlayerBase_")[-1].startswith(("Shirt","Trousers")): continue
        e=o.evaluated_get(dg); me=e.to_mesh(); t=BVHTree.FromPolygons([o.matrix_world@v.co for v in me.vertices],[tuple(f.vertices) for f in me.polygons]); d=[0]
        for g in gun.children:
            for f in g.data.polygons:
                c_=g.matrix_world@f.center; h_=t.find_nearest(c_)
                if (c_-h_[0]).dot(h_[1])<0 and grip.inside(t,c_): d.append(h_[3]/S*1000)
        print("CUTS through",o.name,"points",len(d)-1,"deepest mm",round(max(d)))
if E_("CHECK"): print("through (mm, below 0 is inside)",grip.through(rm,ZR,gun.matrix_world.inverted(),"_r"))
p.turn("clavicle_l","Y",-6); lh=V(num("THROW",".02,-.52,.02")); print("left arm misses",round(p.reach("upperarm_l","lowerarm_l","hand_l",p.at("upperarm_l")+lh,(.5,.3,-1),(0,1,0)),3)); p.hand("_l",num("TF",".05,-.88,.48"),num("TN","-.10,-.55,.85")); p.curl("_l",dict(index=(4,10,8),middle=(8,16,10),ring=(12,20,14),pinky=(8,18,12)),(0,4,6))
RW=lambda b:ra.matrix_world@p.at(b); GW=gun.matrix_world; mz=GW@muz; shot=(hit-RW("spine_03")).normalized()
hd=RW("head")
if E_("VIEW"): v=num("VIEW",""); eye.look(GW@V(v[:3]),GW@V(v[3:6]),v[6])
HOT=glow("Hot",(1,.55,.16),14); WHITE=glow("White hot",(1,.82,.52),20); EMB=glow("Ember",(1,.30,.05),7); T=shotkit(eye.P)
# ---------------------------------------------------------------- the wall: high where it began, only just alight behind the ball
wa=num("WALL_","-4.1,7.2,.0,.0"); pal=RW("middle_01_l"); away=(flat(shot)*.9+eye.r*.25-eye.f*.10).normalized(); bz=pal+away*float(E_("OFF",".235"))*S+V((0,0,float(E_("BUP","-.02"))*S)); A=at(*wa[:2]); B=V((bz.x,bz.y,eye.Z0))+at(*wa[2:])-at(0,0); run=(B-A).normalized(); L=(B-A).length; k=L/38.6; hgt=float(E_("HGT","1.0")); up_=lambda s:.10+.90*(lambda q:q*q*(3-2*q))(max(0,min(1,(1-s)/float(E_("RISE",".52"))))); print("wall",round(L/S,1),"m",round(L,1),"studs")
if not E_("NOFIRE"):
    X=firekit(); z_=np.load(H+"fire_rise.npz"); RISE=os.path.join(os.environ.get("TMPDIR","/tmp"),f"rise{os.getpid()}.npz"); D={"size":z_["size"]}      # each slice as tall as the flames have had time to grow there
    for n_ in("heat","dens"):
        a=z_[n_].astype(np.float32); nx_,_,nz_=a.shape; o=np.zeros_like(a)
        for i in range(nx_): zz=np.arange(nz_)/up_(i/(nx_-1)); j=np.minimum(zz.astype(int),nz_-1); g=(zz-j)[None,:]; o[i]=np.where(zz<nz_-1,a[i][:,j]*(1-g)+a[i][:,np.minimum(j+1,nz_-1)]*g,0)
        D[n_]=o
    np.savez(RISE,**D); fo=X["gas"](RISE,(A+B)/2-run*.0+V((0,0,-.05)),math.atan2(run.y,run.x),(k,k*.9,hgt),X["fire_mat"]("Fire",float(E_("FLAME","2.4")),float(E_("THICK","13")),.22),1); fo.visible_diffuse=False; fo.visible_shadow=False
    fo=X["gas"](RISE,(A+B)/2+run*.9+eye.f*2.2+V((0,0,-.05)),math.atan2(run.y,run.x),(k*.97,-k*.9,hgt*.86),bpy.data.materials["Fire"],1); fo.visible_diffuse=False; fo.visible_shadow=False      # a second sheet of it behind, or one sees through
    if not E_("NOSMOKE"): X["gas"](H+"smoke.npz",A+run*L*.30+V((0,0,.55*S))+eye.f*1.3*S,math.atan2(run.y,run.x),(1.5,.8,1.35),X["smoke_mat"]("Wall smoke",1.6,(.42,.39,.37)),1)
    random.seed(4)
    for i in range(9):
        s=(i+.4)/9; e=up_(s); lamp("POINT",A+run*L*s+V((0,0,(.35+1.3*e)*S))+eye.f*float(E_("FIREB",".75"))*S,float(E_("FIREK","1500"))*(.08+e)*rnd(.8,1.2),(1,.36,.08),1.2)
    side=run.cross(V((0,0,1)))
    # burnt ground under it, still alight in places
    gm=bpy.data.materials.new("Scorch"); gm.use_nodes=True; t=gm.node_tree; b_=t.nodes["Principled BSDF"]; out_=next(n for n in t.nodes if n.type=="OUTPUT_MATERIAL"); b_.inputs["Base Color"].default_value=(.008,.007,.006,1); b_.inputs["Roughness"].default_value=.9; ka=t.nodes.new("ShaderNodeAttribute"); ka.attribute_name="keep"; ge=t.nodes.new("ShaderNodeNewGeometry"); nn=t.nodes.new("ShaderNodeTexNoise"); nn.inputs["Scale"].default_value=1.1; nn.inputs["Detail"].default_value=8; t.links.new(ge.outputs["Position"],nn.inputs[0]); ad=t.nodes.new("ShaderNodeMath"); ad.operation="MULTIPLY_ADD"; t.links.new(ka.outputs["Fac"],ad.inputs[0]); ad.inputs[1].default_value=1.5; t.links.new(nn.outputs[0],ad.inputs[2]); mr=t.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value=.95; mr.inputs[2].default_value=1.35; t.links.new(ad.outputs[0],mr.inputs[0])
    em=t.nodes.new("ShaderNodeTexNoise"); em.inputs["Scale"].default_value=5; em.inputs["Detail"].default_value=4; t.links.new(ge.outputs["Position"],em.inputs[0]); er=t.nodes.new("ShaderNodeMapRange"); er.inputs[1].default_value=.58; er.inputs[2].default_value=.70; er.inputs[4].default_value=5; t.links.new(em.outputs[0],er.inputs[0]); t.links.new(er.outputs[0],b_.inputs["Emission Strength"]); b_.inputs["Emission Color"].default_value=(1,.22,.03,1); tr=t.nodes.new("ShaderNodeBsdfTransparent"); ms=t.nodes.new("ShaderNodeMixShader"); t.links.new(mr.outputs[0],ms.inputs[0]); t.links.new(tr.outputs[0],ms.inputs[1]); t.links.new(b_.outputs[0],ms.inputs[2]); t.links.new(ms.outputs[0],out_.inputs[0])
    vs=[];fs=[];kp=[]; n=60
    for i in range(n+1):
        for j in range(7): c0=A+run*L*i/n+side*(j-3)*.75; c0.z=eye.Z0+.04; vs.append(c0); kp.append((1-abs(j-3)/3)*min(1,(n-i)/6+.25))
    fs=[(i*7+j,i*7+j+1,i*7+j+8,i*7+j+7) for i in range(n) for j in range(6)]; me=bpy.data.meshes.new("scorch"); me.from_pydata(vs,[],fs); a=me.attributes.new("keep","FLOAT","POINT"); a.data.foreach_set("value",kp); me.materials.append(gm); link(bpy.data.objects.new("scorch",me))
    # the ball: the game's lump of rock, molten in its cracks, rolling at the head of it
    with bpy.data.libraries.load(H+"../gadgets/rock.blend") as(s0,d0): d0.objects=["Rock"]
    ball=d0.objects[0]; link(ball); ball.location=bz; ball.scale=(float(E_("BALL","1.05")),)*3; ball.rotation_euler=(.6,1.1,.4); bm_=bpy.data.materials.new("Molten"); bm_.use_nodes=True; t=bm_.node_tree; b_=t.nodes["Principled BSDF"]; N=t.nodes.new; Lk=t.links.new; co=N("ShaderNodeTexCoord").outputs["Object"]
    a1=N("ShaderNodeTexNoise"); a1.inputs["Scale"].default_value=2.6; a1.inputs["Detail"].default_value=8; a1.inputs["Roughness"].default_value=.60; a1.inputs["Distortion"].default_value=.9; Lk(co,a1.inputs[0])      # broken crust with fire showing where it has split
    cr=N("ShaderNodeValToRGB"); el=cr.color_ramp.elements; el[0].position=.47; el[0].color=(.012,.002,.001,1); el[1].position=.74; el[1].color=(1.7,.95,.05,1); a_=el.new(.52); a_.color=(.42,.035,0,1); a_=el.new(.60); a_.color=(1.1,.30,.002,1); Lk(a1.outputs[0],cr.inputs[0]); Lk(cr.outputs[0],b_.inputs["Emission Color"]); b_.inputs["Emission Strength"].default_value=float(E_("MOLT","3.4")); b_.inputs["Base Color"].default_value=(.006,.004,.003,1); b_.inputs["Roughness"].default_value=.9; b_.inputs["Specular IOR Level"].default_value=.1
    ball.data.materials.clear(); ball.data.materials.append(bm_); bl=lamp("POINT",bz+V((0,0,.55))-eye.f*.35*S,float(E_("BALLK","34")),(1,.47,.16),.5)
    z_=np.load(H+"fire_tall.npz"); D={"size":z_["size"]}; DROP=RISE.replace("rise","drop")      # flames in the shape of a drop, lying back the way it came
    for n_ in("heat","dens"):
        a=z_[n_].astype(np.float32); u,v_,q_=np.meshgrid(*[(np.arange(m)+.5)/m for m in a.shape],indexing="ij"); wd=np.minimum(np.sqrt(np.clip(q_/.22,0,1)),np.clip((1-q_)/.7,0,1)**.7); D[n_]=a*np.clip((wd-np.hypot(u*2-1,v_*2-1))/.30,0,1)
    np.savez(DROP,**D); bf=X["fire_mat"]("Ball fire",float(E_("BALLF","3.0")),11,.16); lie=(V((0,0,1))-away*.75).normalized().to_track_quat("Z","Y").to_euler()
    for o_,k_,sp in((eye.f*.22,(.078,.24,.175),0),(eye.f*.10,(.070,.22,.13),1.7)): o=X["gas"](DROP,(0,0,0),0,k_,bf,1); o.visible_shadow=False; o.visible_diffuse=False; R=lie.to_matrix()@Matrix.Rotation(sp,3,"Z"); o.rotation_euler=R.to_euler(); o.location=bz+o_-R@V((0,0,1))*.74
    # sparks off the flames, streaming back from the ball
    random.seed(8)
    for i in range(230): s=rnd(0,1)**.8; e=up_(s); c0=A+run*L*s+side*rnd(-.6,.6)*S+V((0,0,rnd(.05,1.25)*(3.4*e+.5)*S)); dd=(V((rnd(-1,1),rnd(-1,1),rnd(.6,2.2)))-run*.6).normalized(); line([c0,c0+dd*rnd(.03,.11)*S],rnd(.006,.014)*(1.3 if s>.6 else 1.8),EMB if rnd(0,1)<.6 else HOT)
    for i in range(30): dd=(V((rnd(-1,1),rnd(-1,1),rnd(.1,1.5)))-away*1.2).normalized(); c0=bz+dd*rnd(.16,.5)*S; line([c0,c0+dd*rnd(.015,.07)*S],rnd(.004,.009),HOT if rnd(0,1)<.5 else EMB)
    # what still trails from his hand
    lamp("POINT",pal+V((0,0,.10*S)),float(E_("PALM",".7")),(1,.46,.15),.2)
    for i in range(26): u=rnd(.35,1); c0=pal+away*u*.25*S+V((rnd(-1,1),rnd(-1,1),rnd(-.4,1)))*.085*S*(1+u); dd=(shot+V((rnd(-1,1),rnd(-1,1),rnd(-.3,1)))*.8).normalized(); line([c0,c0+dd*rnd(.015,.06)*S],rnd(.003,.008),HOT if rnd(0,1)<.6 else EMB)
# ---------------------------------------------------------------- shots
if not E_("NOFX"):
    cu=fxkit.copper(); fl_=lambda m,s,sz,kk:(T["card"](m+s*.13*S,sz*1.3*S,T["flash"](),kk,look=s),fxkit.flash(sc,m+s*.03*S,eye.P,sz*S,3.0),lamp("POINT",m+s*.12*S+toE(m)*.10*S,float(E_("MZ","120")),(1,.62,.28),.25))
    for w_,tg in((JU,hit+V((0,0,.12*S))),(ZE,hit+V((0,0,.55*S))+eye.r*.3*S)): m_=w_[5]; s_=(tg-m_).normalized(); fl_(m_,s_,.21,2.6); ln=(tg-m_).length; [line([m_+s_*ln*b_,m_+s_*ln*a_],.009,HOT) for a_,b_ in((.62,.72),(.84,.93))]
    br=bpy.data.materials.new("Brass"); br.use_nodes=True; b_=br.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.90,.58,.20,1); b_.inputs["Metallic"].default_value=1; b_.inputs["Roughness"].default_value=.20; ROW=[(-1,.42),(-.92,.42),(-.90,.36),(-.86,.36),(-.84,.42),(.45,.40),(.62,.28),(1,.28),(1,.24),(.6,.24),(-.8,.36)]
    for w_ in(JU,ZE):
      for l_,sd in((.08,1),(.22,2),(.38,3)): P0=w_[6]; out=(-eye.f+V((0,0,.8))).normalized(); random.seed(sd*5); T["put"](T["spun"](ROW,24),br,P0+out*l_*S+V((0,0,-1.5*l_*l_))*S*.7,V((rnd(-1,1),rnd(-1,1),rnd(-1,1))).normalized(),.026*S)
    nb=-shot; random.seed(21)      # where it lands: sparks and dust out of his coat
    for i in range(90): dd=(nb*rnd(.2,1.1)+V((rnd(-1,1),rnd(-1,1),rnd(-.6,1.2)))*.85).normalized(); l0=rnd(.0,.26)*rnd(.2,1); l1=l0+rnd(.02,.13); line([hit+dd*(l0+(l1-l0)*j/3)*S+V((0,0,-.55*(l0+(l1-l0)*j/3)**2*S)) for j in range(4)][::-1],rnd(.0035,.009),HOT if rnd(0,1)<.65 else WHITE)
    fxkit.flash(sc,hit+nb*.05*S+toE(hit)*.05*S,eye.P,.10*S,2.2); lamp("POINT",hit+nb*.14*S+toE(hit)*.05*S,60,(1,.55,.20),.15)
wet(); w=dusk(float(E_("SKYK",".5")))
# ---------------------------------------------------------------- light
s_=num("SUN","-.75,.35,.34"); lamp("SUN",(0,0,50),float(E_("SUNK","1.6")),(1,.64,.40),look=V((0,0,50))-(eye.r*s_[0]+eye.f*s_[1]+V((0,0,s_[2]))))
lamp("AREA",hd+toE(hd)*1.35*S+eye.r*.12*S+V((0,0,.45*S)),float(E_("KEY","150")),(1,.85,.70),1.4,hd-V((0,0,.25*S)))
ch=RW("spine_03"); lamp("AREA",ch-toE(ch)*1.0*S-eye.r*1.0*S+V((0,0,1.0*S)),float(E_("RIM","800")),(1,.55,.24),.8,ch+V((0,0,.1*S)))      # the fire on his back and shoulders
th=FW("spine_03"); lamp("AREA",th+toE(th)*1.45*S+eye.r*.35*S+V((0,0,.35*S)),float(E_("KEY2","170")),(.92,.94,1),1.3,th)
gm_=GW@V((0,-.12,.04)); o=lamp("AREA",gm_+toE(gm_)*.8*S+V((0,0,.6*S))+shot*.3*S,float(E_("GUNK","95")),(1,.80,.56),.55,gm_); o.visible_glossy=True
jh=JU[1].matrix_world@JU[3].at("spine_03"); lamp("AREA",jh+toE(jh)*1.6*S+V((0,0,.5*S)),float(E_("KEY3","70")),(1,.92,.84),1.4,jh)
o=lamp("AREA",at(1.6,7.5,2.6),float(E_("BACK","1100")),(1,.56,.30),3,at(2.6,15,1.6)); o.data.spread=math.radians(120)      # the last sun on the walls behind
picture(eye,OUT,width,samples,(hd-eye.P).length*.97,float(E_("FSTOP","6")),w,(("head",hd),("muzzle",mz),("hit",hit),("palm",RW("hand_l")),("ball",bz if not E_("NOFIRE") else hit),("foe head",FW("head")),("jumper",jh),("zemlya",ZE[1].matrix_world@ZE[3].at("head"))))
