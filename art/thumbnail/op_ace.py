"""Operator picture: the defenders' side of Nuked Town at dusk. Ace stands with the radio he calls his Airstrike in on; behind him it comes down: three bombs have gone off, the fourth is about to, the jet climbs away.
blender -b ../towers/towers.blend --python op_ace.py -- out.exr width samples      (op_ace.sh does it all; needs blast_big.npz and blast_new.npz, see blast.py)
Places are metres as the eye sees them: right, ahead (, up). Bodies are posed in metres, facing -Y, up Z, their left +X."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
import strike,flames
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); town(); rad=math.radians
ex,ey,eh,yaw,pit,roll,fov=num("EYE","100,150,1.02,100,9,0,52"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); at,toE,Z0=eye.at,eye.to,eye.Z0; AP=at(*num("ACE",".11,2.10")); print("FLOOR",round(ground(AP,Z0+3)-Z0,2))
GF=E_("GF",H+"op_ace.json"); K_.update(json.load(open(GF)) if os.path.exists(GF) else {})
# ---------------------------------------------------------------- Ace: as the game has him hold it, the radio in his right hand before him, its screen to him
ae,aa,am=person("ace/out/Ace_Game.fbx","Ace",AP,turned(eye.P-AP,float(E_("FACE","-24")))); skin.paint(am,"ace","Ace",1.05,1.25); skin.real(am,S,.4); p=pose.Pose(aa); tw=float(E_("TWIST","8"))
gl=bpy.data.materials["Ace glow"].node_tree.nodes["Principled BSDF"]; gl.inputs["Base Color"].default_value=(.02,.30,.16,1); gl.inputs["Emission Color"].default_value=(.03,1,.42,1); gl.inputs["Emission Strength"].default_value=float(E_("EYEK","5"))      # his lenses are green in the game
p.move("pelvis",(.015,0,.905)); p.turn("pelvis","Y",-2); [p.turn(b,"Z",tw/3) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","Y",2.5); hz_,hx_,hy_=num("HEAD","11,4,2"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_*.4); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_*.6); p.turn("head","Y",hy_)
p.reach("thigh_l","calf_l","foot_l",(.15,.06,.095),(.30,-1,0),(0,-1,0)); p.turn("foot_l","Z",16); p.reach("thigh_r","calf_r","foot_r",(-.13,-.12,.095),(-.15,-1,0),(0,-1,0)); p.turn("foot_r","Z",-8)
RD=bpy.data.objects.new("Radio",None); link(RD); RD.parent=ae
with bpy.data.libraries.load(H+"../gadgets/hand.blend") as(s0,d0): d0.objects=["StrikeRadio"]
ro=d0.objects[0]; link(ro); ro.parent=RD; ro.matrix_parent_inverse.identity(); ro.location=(0,0,0); ro.rotation_euler=(0,0,0); ro.scale=(.85/S,)*3; rm=bpy.data.materials.new("Radio"); rm.use_nodes=True; t=rm.node_tree; b_=t.nodes["Principled BSDF"]
def img(k,cs): n=t.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(H+"../gadgets/tex/Hand_"+k+".png",check_existing=True); n.image.colorspace_settings.name=cs; return n.outputs[0]
co=img("Color","sRGB"); hs=t.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Value"].default_value=float(E_("RVAL","1.3")); t.links.new(co,hs.inputs["Color"]); t.links.new(hs.outputs[0],b_.inputs["Base Color"]); t.links.new(img("Rough","Non-Color"),b_.inputs["Roughness"]); t.links.new(img("Metal","Non-Color"),b_.inputs["Metallic"]); n=t.nodes.new("ShaderNodeNormalMap"); t.links.new(img("Normal","Non-Color"),n.inputs["Color"]); t.links.new(n.outputs[0],b_.inputs["Normal"])
ge=t.nodes.new("ShaderNodeTexCoord"); sx=t.nodes.new("ShaderNodeSeparateXYZ"); t.links.new(ge.outputs["Object"],sx.inputs[0])      # the screen lights up: only what lies on its face
def ma(op,a,b): q=t.nodes.new("ShaderNodeMath"); q.operation=op; [t.links.new(v,q.inputs[i]) if hasattr(v,"links") else setattr(q.inputs[i],"default_value",v) for i,v in enumerate((a,b))]; return q.outputs[0]
sc_=ma("MULTIPLY",ma("MULTIPLY",ma("GREATER_THAN",sx.outputs[1],.0935),ma("LESS_THAN",ma("ABSOLUTE",sx.outputs[0],0),.165)),ma("LESS_THAN",ma("ABSOLUTE",sx.outputs[2],0),.14)); t.links.new(co,b_.inputs["Emission Color"]); t.links.new(ma("MULTIPLY",sc_,float(E_("SCREEN","9"))),b_.inputs["Emission Strength"])
ro.data.materials.clear(); ro.data.materials.append(rm); ro.data.polygons.foreach_set("material_index",np.zeros(len(ro.data.polygons),np.int32))
RD.location=p.at("upperarm_r")+V(num("RADIO","-.03,-.33,.02")); RD.rotation_euler=[rad(v) for v in num("RADR","-14,2,14")]; up()
if E_("GRIP") or E_("CHECK"): FD=grip.Field(RD,(-.13,-.10,-.16),(.12,.10,.17))
if E_("GRIP") or "ace radio" not in K_:      # near the game's own: the palm on its back, fingers up behind it, the thumb round its side
    FD=grip.Field(RD,(-.13,-.10,-.16),(.12,.10,.17)); K_["ace radio"]=grip.fit(grip.Hand(p,am,"_r"),FD,num("GAT","-.070,-.045,-.075"),num("GFI",".60,-.30,.74"),num("GPA",".35,.93,.10"),(16,20,13),num("GTH","0,-12,0,15,14"),free=(.022,14),gap=.002,aim=dict(thumb=num("GTA","-.052,.036,-.012")) if E_("GTA") else {}); json.dump({"ace radio":K_["ace radio"]},open(GF,"w"),indent=1)
print("right arm misses",round(hold(RD,ae,p,"_r","ace radio",num("RELB","-.3,.1,-1")),3)); f_=(p.at("hand_r")-p.at("lowerarm_r")).normalized(); g_=(p.at("middle_01_r")-p.at("hand_r")).normalized(); print("AT the wrist bends",round(math.degrees(f_.angle(g_))),"degrees; radio under the shoulder",round(p.at("upperarm_r").z-RD.location.z,3),"; elbow",[round(v,2) for v in p.at("lowerarm_r")-p.at("upperarm_r")])
if E_("CHECK"): print("through (mm, below 0 is inside)",grip.through(am,FD,RD.matrix_world.inverted(),"_r"))
print("left arm misses",round(p.reach("upperarm_l","lowerarm_l","hand_l",p.at("upperarm_l")+V(num("REST",".15,-.04,-.50")),(.5,1,0),(0,1,0)),3)); p.hand("_l",num("TF","-.02,-.16,-1"),num("TN","-1,.25,0")); p.curl("_l",dict(index=(14,24,14),middle=(20,30,18),ring=(26,34,20),pinky=(30,38,22)),(4,8,8))
RW=lambda b:aa.matrix_world@p.at(b); hd=RW("head"); ch=RW("spine_03"); rp_=RD.matrix_world.translation.copy(); people=list(am)+[ro]
# ---------------------------------------------------------------- the strike: the middle bomb and three round it, 13.75 studs off; they land .09 s apart
TG=at(*num("HIT","-1.35,10.0")); TG.z=ground(TG,Z0+30); wa=rad(float(E_("WAY","18"))); way=eye.f*math.cos(wa)+eye.r*math.sin(wa); ring=lambda i:(lambda a:TG+(eye.r*math.cos(a)+eye.f*math.sin(a))*13.75)(rad(float(E_("TURN","-8"))+i*120)); SPOT=[at(*num("SPOT4","3.95,12.6")),ring(1),ring(2)]; fx=[]
for q in SPOT: q.z=Z0
print("AT strike floor",[round(ground(q,Z0+30)-Z0,1) for q in SPOT],round(TG.z-Z0,1)); TG.z=Z0
past=float(E_("PAST","185")); sh=past/560; JP=TG+Matrix.Rotation(rad(-float(E_("JTURN","9"))),3,"Z")@way*past+V((0,0,60+170*sh*sh)); CLEAR=[(hd,.085),(rp_,.075),(JP,.11)]      # sparks stay off these
LAST=int(E_("LAST","0")); GONE=[q for i,q in enumerate(SPOT) if i!=LAST]
u=float(E_("U",".915")); q=SPOT[LAST]; fr=TG-way*75+V((0,0,63)); bp=V((*(fr.lerp(q,u)).xy,fr.z+(q.z-fr.z)*u*u)); bd=V((*(q-fr).xy,(q.z-fr.z)*2*u)); CLEAR+=[(bp+bd.normalized()*s_,.05) for s_ in(-7,-3.5,0,3.5,7)]
if not E_("NOFX"):
    FIRE=os.environ.get("TORN",os.path.dirname(OUT)+"/"); X=firekit(); fb=strike.fireball("Fireball",float(E_("FLAME",".65")),float(E_("THICK","3.4"))); sm=strike.smoke("Blast smoke",float(E_("SMOKE",".34")),(.16,.155,.16)); BK=float(E_("BIG",".96")); vol=[]
    vol.append(X["gas"](FIRE+"torn_big.npz",TG,rad(float(E_("SPIN","20"))),(BK,BK,BK*1.12),fb,1))
    for q,sp,k in((GONE[0],200,.47),(GONE[1],75,.34)): vol.append(X["gas"](FIRE+"torn_new.npz",q,rad(sp),k,fb,1))
    if not E_("NOSMOKE"): vol+=[X["gas"](H+"blast_new.npz",TG+eye.f*7,rad(140),(1.10,1.10,1.55),sm,1)]+[X["gas"](H+"blast_big.npz",q+eye.f*4.5,rad(sp),k,sm,1) for q,sp,k in((GONE[0],10,(.60,.60,.85)),(GONE[1],250,(.58,.58,.80)))]
    for o in vol: o.visible_shadow=False
    random.seed(5)
    # the blast gives the great shape and the dark; the fine tongues in front of it are simulated flames on sheets (flames.py), all of them behind Ace: from, to (right, ahead), size, where it is tallest, how far it leans to the right
    FG=float(E_("FG",".74")); hump=lambda c,w,lo:(lambda s:lo+(1-lo)*math.exp(-((s-c)/w)**2)*(.90+.10*math.sin(s*23)))
    for nm,a,b,sz,c,w,lo,ln,sh,fl,g in(("wall3",(-4.6,8.6),(1.9,8.3),1.80,.50,.34,.36,.10,.30,False,.85),("wall1",(-4.3,7.7),(1.5,7.5),1.30,.62,.20,.22,-.30,.15,True,.85),("wall2",(-4.0,6.7),(1.0,6.6),1.02,.36,.24,.25,-.35,.62,False,.95),
                                       ("wall1",(-.9,6.1),(1.35,6.3),.74,.45,.40,.35,.40,.40,False,.90),("wall3",(-3.2,5.4),(.2,5.2),.66,.26,.24,.22,-.25,.75,True,1.0),("wall2",(-2.7,4.5),(-.5,4.3),.42,.62,.26,.18,-.15,.20,True,1.0)):
        flames.wall(lambda s,a=a,b=b:at(a[0]+(b[0]-a[0])*s,a[1]+(b[1]-a[1])*s,-.10),hump(c,w,lo),S,nm,sh,sz,fl,lean=eye.r*ln,gain=FG*g,heat=float(E_("FH",".85")),smoke=float(E_("FS",".6")))
    flames.wall(lambda s:at(-3.6+4.4*s,8.0,-.10),hump(.52,.30,.25),S,"wall2",.45,1.62,True,lean=eye.r*-.15,gain=FG*.85,heat=.9,smoke=.6)      # and a tall one for the top; from the ground too, or its straight lower edge shows
    for nm,x,y,z,a,ln,fl,g in(("muzzle2",-.9,7.9,1.3,66,4.2,False,.75),):      # muzzle1 drawn this long shows ripples
        flames.sheet(nm,at(x,y,z),eye.r*math.cos(rad(a))+V((0,0,math.sin(rad(a)))),eye.P,ln*S,(.045,.5),fl,gain=FG*g,heat=.9,smoke=.3)
    def free(near,far,lo,hi,up_):      # a place for a spark, never where it would cross his head, the radio, the bomb or the jet
        def f(rg):
            while True:
                d=rg.uniform(near,far); q=at(d*rg.uniform(lo,hi),d,rg.random()**1.3*up_*d+.05)
                if not any((q-eye.P).normalized().cross((k-eye.P).normalized()).length<a+.015 for k,a in CLEAR): return q
        return f
    out_=lambda k:(lambda rg,p:((p-TG-V((0,0,2))).normalized()+V((rg.uniform(-1,1),rg.uniform(-1,1),rg.uniform(-.5,1)))*.55).normalized()*k)
    flames.sparks(420,free(5,8.5,-.50,.22,.62),out_(.24),S,.0046,31,.22); flames.sparks(60,free(5,8.5,.15,.50,.50),out_(.20),S,.0040,32,.25); flames.sparks(45,free(2.7,4.2,-.50,.50,.62),out_(.13),S,.0024,33,.3)
    B=[]
    for c,far,n,s0 in((TG,30,46,.42),(GONE[0],15,16,.24),(GONE[1],15,16,.24)):
        for _ in range(n): d=V((random.gauss(0,1),random.gauss(0,1),abs(random.gauss(.5,.8)))).normalized(); q=c+d*far*rnd(.45,1); B+=[(q,s0*rnd(.35,1.1))] if (q-eye.P).dot(eye.f)>11 else []
    fx+=strike.rubble([b for b in B if not any((b[0]-eye.P).normalized().cross((k-eye.P).normalized()).length<a+.02 for k,a in CLEAR)],Z0)
    for c,k,z in((TG,1,5.5),(GONE[0],.30,2.6),(GONE[1],.26,2.6)):
        for dz,dn in((z,0),(z*.55,-1)): l_=lamp("POINT",c+V((0,0,dz))-eye.f*(9 if c is TG else 5)*(-dn),float(E_("BLASTK","7500"))*k*(1 if dn==0 else .5),(1,.46,.13),2.5); l_.visible_camera=False; l_.data.volume_factor=(.22 if c is TG else .08)*(dn==0)
# the last bomb, a moment from the ground, its smoke behind it; the jet that dropped them, on its way out
q=SPOT[LAST]; BO=strike.bomb(bp,bd,float(E_("BOMB","3.7"))); fx.append(BO); print("AT bomb over the floor",round(bp.z-Z0,1))
if not E_("NOFX"):
    P_=lambda v:V((*(fr.lerp(q,v)).xy,fr.z+(q.z-fr.z)*v*v)); bn=bd.normalized(); m=strike.soft("Bomb trail",(.62,.60,.60),.55); strike.streaks("trail",[([P_(u*(.62+.38*i/13))-bn*6 for i in range(14)],.55,.6)],m,eye.P,9)
b0=min(1,sh); jo,JM=strike.jet(JP,way+V((0,0,2*170*sh/560)),float(E_("BANK",str(50*b0*b0*(3-2*b0)+34))),3.2,float(E_("BURN","26"))); fx+=jo
if not E_("NOFX"):
    m=strike.soft("Vapour",(.80,.84,.95),.8); T_=[]
    for sx_ in(-1,1): tip=JM@V((sx_*4.7,-3.0,-.5)); T_.append(([tip-way*150*.7*(1-i/11)+V((0,0,-10*(1-i/11))) for i in range(12)],.9,.55))
    strike.streaks("vapour",T_,m,eye.P)
wet(); w=dusk(float(E_("SKYK",".55")))
# ---------------------------------------------------------------- light: the blasts behind him, a cool evening on his front
pc=bpy.data.collections.new("Ace alone"); [pc.objects.link(o) for o in people]; jc=bpy.data.collections.new("The jet"); [jc.objects.link(o) for o in jo+[BO]]
def on(c,q_,p_,e,col,size): o=lamp("AREA",p_,e,col,size,q_); o.light_linking.receiver_collection=c; o.data.volume_factor=0; return o
s_=num("SUN","-.75,.35,.34"); lamp("SUN",(0,0,50),float(E_("SUNK","1.2")),(1,.62,.40),look=V((0,0,50))-(eye.r*s_[0]+eye.f*s_[1]+V((0,0,s_[2]))))
on(pc,ch+V((0,0,.05*S)),ch+toE(ch)*1.5*S+eye.r*.75*S+V((0,0,.70*S)),float(E_("KEY","760")),(.86,.93,1),1.1)
on(pc,ch,ch-toE(ch)*1.0*S-eye.r*1.0*S+V((0,0,.55*S)),float(E_("RIM","3200")),(1,.47,.14),.9); on(pc,ch,ch-toE(ch)*1.0*S+eye.r*.95*S+V((0,0,.75*S)),float(E_("RIM2","1900")),(1,.55,.22),.8)
on(pc,rp_,rp_+toE(rp_)*.9*S-eye.r*.35*S+V((0,0,.15*S)),float(E_("RKEY","42")),(.92,.95,1),.6)
on(jc,JP,JP-V((0,0,60))-eye.f*70,float(E_("JETK","190000")),(1,.62,.36),40)
o=lamp("AREA",at(-1.75,8,5),float(E_("BACK","260")),(1,.50,.20),4,at(-1,22,2)); o.data.spread=rad(150); o.data.volume_factor=0
for o in sc.objects:
    if o.type=="LIGHT" and o.data.type!="SUN": o.visible_glossy=False
sc.cycles.volume_bounces=1; sc.cycles.volume_step_rate=float(E_("STEP","1.2"))
if not E_("ONLYVIEWS"): picture(eye,OUT,width,samples,(hd-eye.P).length*1.02,float(E_("FSTOP","11")),w,[("head",hd),("radio",rp_),("right hand",RW("hand_r")),("knee",RW("calf_l")),("big blast",TG),("left ones",GONE[0]),("",GONE[1]),("last spot",SPOT[LAST]),("bomb",bp),("jet",JP)])
# ---------------------------------------------------------------- close looks from other sides, without the blasts: VIEWS="r:.4,-.5,.1,30;h:0,-.7,0,40" (radio, head, chest; from where, in the body's own axes; angle)
if E_("VIEWS"):
    for o in sc.objects:
        if o.type=="VOLUME" or o.name.startswith(("spark","trail","vapour","fire")): o.hide_render=True
    rr=sc.render; rr.use_border=False; rr.resolution_x,rr.resolution_y=560,420; sc.cycles.samples=5; eye.cam.data.dof.use_dof=False; rr.image_settings.file_format="PNG"; rr.image_settings.color_mode="RGB"; rr.image_settings.color_depth="8"; sc.view_settings.view_transform="AgX"; sc.view_settings.exposure=.6; B3=ae.matrix_world.to_3x3()
    for i,v in enumerate(E_("VIEWS").split(";")):
        k,v=v.split(":"); v=[float(x) for x in v.split(",")]; q=dict(r=rp_,h=hd,c=ch)[k]; eye.look(q+B3@V(v[:3]),q,v[3]); eye.cam.data.clip_start=.02; rr.filepath=OUT[:-4]+f"_v{i}.png"; bpy.ops.render.render(write_still=True)
