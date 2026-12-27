"""Operator picture: a street of Nuked Town after sundown. Ghost uses Experience: his left hand drawn down before his face, and his ghost form, the glowing blue sheet with hollow eyes, flies out of him and drags its smoke after it.
blender -b ../towers/towers.blend --python op_ghost.py -- out.exr width samples      (op_ghost.sh does it all; SMOKE: what op_ghost_smoke.py worked out)
Places are metres as the eye sees them: right, ahead (, up). Bodies are posed in metres, facing -Y, up Z, their left +X."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); town(); rad=math.radians
ex,ey,eh,yaw,pit,roll,fov=num("EYE","-100,157,.98,2,9,0,52"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); at,toE,Z0=eye.at,eye.to,eye.Z0; GP=at(*num("GHO","-.42,2.36")); print("FLOOR",round(ground(GP,Z0+3)-Z0,2))
BRIGHT,DEEP=(.305,.791,.956),(.009,.162,.392)      # a ghost's smoke in the game, new and thinning (96E6FA, 1870A8)
# ---------------------------------------------------------------- Ghost: as the game has him do it (ActionPose, Experience), the left hand coming down before his face, its palm to himself
ge,ga,gm=person("ghost/ghost.blend","Ghost",GP,turned(eye.P-GP,float(E_("FACE","12")))); skin.paint(gm,"ghost","Ghost",.90,.92); p=pose.Pose(ga); tw=float(E_("TWIST","4"))
p.move("pelvis",(.015,0,.905)); p.turn("pelvis","Y",-2); [p.turn(b,"Z",tw/3) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","X",3); hz_,hx_,hy_=num("HEAD","-6,9,-3"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_*.4); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_*.6); p.turn("head","Y",hy_)
p.reach("thigh_l","calf_l","foot_l",(.15,.06,.095),(.30,-1,0),(0,-1,0)); p.turn("foot_l","Z",16); p.reach("thigh_r","calf_r","foot_r",(-.13,-.12,.095),(-.15,-1,0),(0,-1,0)); p.turn("foot_r","Z",-8)
print("left arm misses",round(p.reach("upperarm_l","lowerarm_l","hand_l",p.at("spine_03")+V(num("DRAWN",".15,-.38,.13")),num("LELB",".85,-.1,-.8"),(0,1,0)),3)); p.hand("_l",num("TF",".20,-.10,.96"),num("TN","-.2,.97,.10")); p.curl("_l",dict(index=(2,14,8),middle=(5,18,10),ring=(8,22,12),pinky=(6,20,12)),(-14,2,4)); [p.turn(g+"_01_l",V(num("TN","-.2,.97,.10")).normalized(),float(E_("SPREAD","9"))*k) for g,k in(("index",1.1),("middle",.25),("ring",-.6),("pinky",-1.6))]      # fingers apart
print("right arm misses",round(p.reach("upperarm_r","lowerarm_r","hand_r",p.at("upperarm_r")+V(num("REST","-.125,-.05,-.505")),(-.5,1,0),(0,1,0)),3)); p.hand("_r",(.02,-.16,-1),(1,.25,0)); p.curl("_r",dict(index=(14,24,14),middle=(20,30,18),ring=(26,34,20),pinky=(30,38,22)),(4,8,8))
RW=lambda b:ga.matrix_world@p.at(b); hd=RW("head"); ch=RW("spine_03"); hand=(RW("middle_01_l")+RW("hand_l"))/2
if E_("CHECK"):
    from mathutils.bvhtree import BVHTree
    dg=bpy.context.evaluated_depsgraph_get(); M_={o.name.split("PlayerBase_")[-1]:o.evaluated_get(dg) for o in gm}; me=M_["Hands"].to_mesh(); hv=[M_["Hands"].matrix_world@v.co for v in me.vertices]; near=[v for v in hv if (v-hand).length<.13*S]
    def trunk(o,m_,f): g=max(m_.vertices[f.vertices[0]].groups,key=lambda q:q.weight,default=None); return g is None or o.vertex_groups[g.group].name.startswith(("spine","clav","neck","head","pelvis"))
    for k in("Shirt","Head"): m_=M_[k].to_mesh(); t=BVHTree.FromPolygons([M_[k].matrix_world@v.co for v in m_.vertices],[tuple(f.vertices) for f in m_.polygons if (M_[k].matrix_world@f.center-hand).length>.02*S and trunk(M_[k],m_,f)]); print("through",k,": the drawn hand is this many cm off it",round(min(t.find_nearest(v)[3] for v in near)/S*100,1))
# ---------------------------------------------------------------- skin and cloth as a camera sees them: light goes into the skin, pores, sweat; the tank is knitted and creased, the trousers woven
def real(m,cloth):
    t=m.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new; src=lambda k:b.inputs[k].links[0].from_socket; col,nor,rou=src("Base Color"),src("Normal"),src("Roughness"); co=N("ShaderNodeTexCoord").outputs["Object"]
    def ma(op,a,c,clamp=False):
        q=N("ShaderNodeMath"); q.operation=op; q.use_clamp=clamp
        for i,v in enumerate((a,c)): L(v,q.inputs[i]) if hasattr(v,"links") else setattr(q.inputs[i],"default_value",v)
        return q.outputs[0]
    def noise(sc_,det,ro=.6,dist=0,st=(1,1,1)): mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=st; L(co,mp.inputs[0]); n=N("ShaderNodeTexNoise"); [setattr(n.inputs[k],"default_value",v) for k,v in(("Scale",sc_),("Detail",det),("Roughness",ro),("Distortion",dist))]; L(mp.outputs[0],n.inputs[0]); return n.outputs[0]
    def ramp(a,x0,x1,y0=0.,y1=1.): r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHSTEP"; L(a,r.inputs[0]); [setattr(r.inputs[i+1],"default_value",v) for i,v in enumerate((x0,x1,y0,y1))]; return r.outputs[0]
    def bump(h,dist,k,n_): q=N("ShaderNodeBump"); q.inputs["Distance"].default_value=dist*S; L(h,q.inputs["Height"]); L(n_,q.inputs["Normal"]); (L(k,q.inputs["Strength"]) if hasattr(k,"links") else setattr(q.inputs["Strength"],"default_value",k)); return q.outputs[0]
    sp=N("ShaderNodeSeparateColor"); L(col,sp.inputs[0]); r,g,bl=sp.outputs[0],sp.outputs[1],sp.outputs[2]; lum=ma("ADD",ma("MULTIPLY",r,.5),ma("MULTIPLY",g,.5)); sk=ma("MULTIPLY",ramp(ma("DIVIDE",r,ma("ADD",g,.0001)),1.9,2.4),ramp(lum,.030,.055)) if not cloth else 0.0; wh=ramp(bl,.35,.55); hair=ramp(lum,.030,.018)
    pores=ma("ADD",noise(620,4,.65),ma("MULTIPLY",noise(230,3),.6)); weave=ma("ADD",noise(900,2,.5,0,(1,1,.35)),noise(900,2,.5,0,(.35,.35,1))); crease=ma("ABSOLUTE",ma("SUBTRACT",noise(7,3,.45,1.2,(1,1,.75)),.5),0)
    n_=bump(crease,.030,ma("MULTIPLY",wh,.55) if not cloth else .60,nor); n_=bump(weave,.0011,.55 if cloth else ma("MULTIPLY",wh,.6),n_)
    if not cloth: n_=bump(pores,.0010,ma("MULTIPLY",sk,.55),n_); n_=bump(noise(420,3,.7),.0030,ma("MULTIPLY",hair,.8),n_)
    L(n_,b.inputs["Normal"]); k=ma("ADD",ma("MULTIPLY",noise(38,5,.65),.44),.78); mx=N("ShaderNodeMix"); mx.data_type="RGBA"; mx.blend_type="MULTIPLY"; mx.inputs[0].default_value=1; L(col,mx.inputs[6]); cb=N("ShaderNodeCombineColor"); tone=ma("MULTIPLY",k,ma("SUBTRACT",1.0,ma("MULTIPLY",wh,float(E_("TANK",".34"))))); [L(tone,cb.inputs[i]) for i in range(3)]; L(cb.outputs[0],mx.inputs[7]); L(mx.outputs[2],b.inputs["Base Color"])
    if cloth: b.inputs["Sheen Weight"].default_value=.25; b.inputs["Sheen Roughness"].default_value=.5; return
    ro=N("ShaderNodeMix"); L(sk,ro.inputs[0]); L(rou,ro.inputs[2]); L(ma("ADD",ma("MULTIPLY",noise(55,4),.30),float(E_("SKINR",".24"))),ro.inputs[3]); L(ro.outputs[0],b.inputs["Roughness"])
    L(ma("MULTIPLY",sk,float(E_("SOFT",".40"))),b.inputs["Subsurface Weight"]); b.inputs["Subsurface Radius"].default_value=(1,.32,.16); b.inputs["Subsurface Scale"].default_value=.010*S; L(ma("MULTIPLY",wh,.35),b.inputs["Sheen Weight"]); L(ma("SUBTRACT",ma("SUBTRACT",.5,ma("MULTIPLY",sk,.20)),ma("MULTIPLY",hair,.38),True),b.inputs["Specular IOR Level"])
sk_=bpy.data.materials["Ghost painted"]; tr_=sk_.copy(); real(sk_,False); real(tr_,True)
for o in gm:
    if "Trousers" in o.name: [setattr(q,"material",tr_) for q in o.material_slots if q.material==sk_]
people=list(gm)
# ---------------------------------------------------------------- his ghost form: the game's own simulated sheet (ghostsheet/shape.py) with its own picture, finer, thin enough for light to go through, glowing
sys.path.insert(0,H+"../ghostsheet"); import shape
P_=shape.load(); R_,S_,_n=P_.shape; vs=[tuple(P_[0].mean(0)+(0,0,.015))]+[tuple(x) for x in P_.reshape(-1,3)]; at__=lambda j,i:1+j*S_+i%S_; vt_=[.004+j/(R_-1)*.985 for j in range(R_)]; F_=[]; U_=[]
for i in range(S_): F_.append((0,at__(0,i),at__(0,i+1))); U_+=[((i+.5)/S_,0),(i/S_,vt_[0]),((i+1)/S_,vt_[0])]
for j in range(R_-1):
    for i in range(S_): F_.append((at__(j,i),at__(j+1,i),at__(j+1,i+1),at__(j,i+1))); U_+=[(i/S_,vt_[j]),(i/S_,vt_[j+1]),((i+1)/S_,vt_[j+1]),((i+1)/S_,vt_[j])]
me=bpy.data.meshes.new("Sheet"); me.from_pydata(vs,[],F_); uv=me.uv_layers.new(name="UVMap"); [setattr(d,"uv",(u,1-v)) for d,(u,v) in zip(uv.data,U_)]; [setattr(f,"use_smooth",True) for f in me.polygons]; sh=bpy.data.objects.new("Ghost form",me); link(sh); q=sh.modifiers.new("s","SUBSURF"); q.levels=q.render_levels=2
m=bpy.data.materials.new("Sheet"); m.use_nodes=True; me.materials.append(m); t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new
def tex(f,cs): n=N("ShaderNodeTexImage"); n.image=bpy.data.images.load(H+"../ghostsheet/tex/"+f,check_existing=True); n.image.colorspace_settings.name=cs; n.interpolation="Cubic"; return n
def mth(op,a,b_=0.0):
    q=N("ShaderNodeMath"); q.operation=op
    for i,v in enumerate((a,b_)): L(v,q.inputs[i]) if hasattr(v,"links") else setattr(q.inputs[i],"default_value",v)
    return q.outputs[0]
ct=tex("Sheet_Color.png","sRGB"); gt=tex("Sheet_Glow.png","Non-Color"); co=N("ShaderNodeTexCoord"); wv=N("ShaderNodeTexNoise"); wv.inputs["Scale"].default_value=75; wv.inputs["Detail"].default_value=3; L(co.outputs["Object"],wv.inputs[0]); cr=N("ShaderNodeTexNoise"); cr.inputs["Scale"].default_value=3.2; cr.inputs["Detail"].default_value=5; cr.inputs["Distortion"].default_value=1.4; mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1.6,1.6,.35); L(co.outputs["Object"],mp.inputs[0]); L(mp.outputs[0],cr.inputs[0])
b1=N("ShaderNodeBump"); b1.inputs["Strength"].default_value=.35; b1.inputs["Distance"].default_value=.10; L(cr.outputs[0],b1.inputs["Height"]); b2=N("ShaderNodeBump"); b2.inputs["Strength"].default_value=.08; b2.inputs["Distance"].default_value=.012; L(wv.outputs[0],b2.inputs["Height"]); L(b1.outputs[0],b2.inputs["Normal"])
df=N("ShaderNodeBsdfDiffuse"); tl=N("ShaderNodeBsdfTranslucent"); gl=N("ShaderNodeBsdfGlossy"); gl.inputs["Roughness"].default_value=.42; [L(b2.outputs[0],q.inputs["Normal"]) for q in(df,tl,gl)]; [L(ct.outputs[0],q.inputs[0]) for q in(df,tl)]; mx=lambda f,a,b_:(lambda q:(L(f,q.inputs[0]) if hasattr(f,"links") else setattr(q.inputs[0],"default_value",f),L(a.outputs[0],q.inputs[1]),L(b_.outputs[0],q.inputs[2]),q)[-1])(N("ShaderNodeMixShader"))
cl=mx(.07,mx(.5,df,tl),gl); em=N("ShaderNodeEmission"); lw=N("ShaderNodeLayerWeight"); lw.inputs[0].default_value=.35; L(b2.outputs[0],lw.inputs["Normal"]); tn=N("ShaderNodeMix"); tn.data_type="RGBA"; tn.blend_type="MULTIPLY"; tn.inputs[0].default_value=.55; L(ct.outputs[0],tn.inputs[6]); tn.inputs[7].default_value=(.305,.913,1,1); ho=N("ShaderNodeMix"); ho.data_type="RGBA"; L(mth("MULTIPLY",mth("POWER",lw.outputs["Facing"],2.5),.55),ho.inputs[0]); L(tn.outputs[2],ho.inputs[6]); ho.inputs[7].default_value=(.75,.96,1,1); L(ho.outputs[2],em.inputs[0])      # its tint in the game: 96F5FF
g2=mth("POWER",gt.outputs[0],1.7); L(mth("MULTIPLY",g2,mth("ADD",mth("MULTIPLY",lw.outputs["Facing"],float(E_("EDGE","4.6"))),float(E_("GLOW","1.3")))),em.inputs[1]); ad=N("ShaderNodeAddShader"); L(cl.outputs[0],ad.inputs[0]); L(em.outputs[0],ad.inputs[1])
dark=mth("SUBTRACT",1.0,mth("MINIMUM",mth("MULTIPLY",gt.outputs[0],8),1.0)); uv_=N("ShaderNodeSeparateXYZ"); L(co.outputs["UV"],uv_.inputs[0]); te=N("ShaderNodeMapRange"); te.interpolation_type="SMOOTHSTEP"; L(mth("ADD",mth("MULTIPLY",uv_.outputs[1],2.6),mth("MULTIPLY",cr.outputs[0],.9)),te.inputs[0]); te.inputs[1].default_value=.45; te.inputs[2].default_value=1.15
th=float(E_("THICK",".42")); vis=mth("MULTIPLY",ct.outputs[1],te.outputs[0]); al=mth("MAXIMUM",mth("MULTIPLY",vis,mth("ADD",th,mth("MULTIPLY",lw.outputs["Facing"],.95-th))),mth("MULTIPLY",dark,ct.outputs[1])); L(mx(al,N("ShaderNodeBsdfTransparent"),ad).outputs[0],N("ShaderNodeOutputMaterial").inputs[0])
FP=at(*num("FORM",".56,2.72,1.70")); fs=float(E_("FORMS",".94")); ft=num("FORMT","-38,20,-7"); fc=flat(eye.P-FP); hl=V((0,0,5.38)); RF=Matrix.Rotation(math.atan2(fc.x,-fc.y)-rad(ft[0]),4,"Z")@Matrix.Rotation(rad(ft[1]),4,"X")@Matrix.Rotation(rad(ft[2]),4,"Y"); sh.matrix_world=Matrix.Translation(FP)@RF@Matrix.Scale(fs,4)@Matrix.Translation(-hl); up()
Mw=np.array(sh.matrix_world); Mi=np.linalg.inv(Mw); co_=np.array([tuple(v.co)+(1,) for v in me.vertices]); wp=(co_@Mw.T)[:,:3]; row=np.concatenate(([0],np.repeat(np.arange(R_),S_)))/(R_-1); st_=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1)); er=np.array(eye.r); FPn=np.array(FP); side=-(wp-FPn)@er/S      # metres from its head toward him
BK=np.array(ch-toE(ch)*num("BACK",".27,.10")[0]*S)+np.array((0,0,num("BACK",".27,.10")[1]*S)); wt=(st_(.22,1.0,row)*st_(-.12,.42,side))**float(E_("DRAWK",".8")); mean=(wp*wt[:,None]).sum(0)/wt.sum(); wp+=(BK+(wp-mean)*np.array((.30,.30,.42))-wp)*wt[:,None]*.96      # its train still hangs on him: it leaves through his back
new=(np.c_[wp,np.ones(len(wp))]@Mi.T)[:,:3]; [setattr(v,"co",tuple(q)) for v,q in zip(me.vertices,new)]; me.update(); up()
if E_("CHECK"):
    ts=BVHTree.FromPolygons([tuple(q) for q in wp],[tuple(f.vertices) for f in me.polygons])
    for k,o in M_.items(): m_=o.to_mesh(); print("through",k,"by the sheet, faces:",len(ts.overlap(BVHTree.FromPolygons([o.matrix_world@v.co for v in m_.vertices],[tuple(f.vertices) for f in m_.polygons]))))
lowest=min((sh.matrix_world@v.co).z for v in me.vertices); print("FLOOR under the ghost form, metres",round((lowest-Z0)/S,2)); mid=sh.matrix_world@V((0,.3,3.6))
if not E_("NOFX"):
    X=firekit(); m=bpy.data.materials.new("Smoke"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; at_=lambda n:(lambda q:(setattr(q,"attribute_name",n),q.outputs["Fac"])[1])(N("ShaderNodeAttribute"))
    he=at_("heat"); rp=N("ShaderNodeValToRGB"); el=rp.color_ramp.elements; el[0].position=0; el[0].color=(*DEEP,1); el[1].position=.75; el[1].color=(.55,.90,1,1); q=el.new(.35); q.color=(*BRIGHT,1); L(he,rp.inputs[0]); e=N("ShaderNodeEmission"); L(rp.outputs[0],e.inputs[0]); L(mth("MULTIPLY",he,float(E_("SMOKEK","5.0"))),e.inputs[1]); a=N("ShaderNodeVolumeAbsorption"); a.inputs[0].default_value=(0,0,0,1); L(mth("MULTIPLY",at_("dens"),float(E_("SMOKEH","1.6"))),a.inputs[1]); ad=N("ShaderNodeAddShader"); L(e.outputs[0],ad.inputs[0]); L(a.outputs[0],ad.inputs[1]); L(ad.outputs[0],N("ShaderNodeOutputMaterial").inputs[1])
    mi=np.load(E_("SMOKE"))["middle"]; sg=X["gas"](E_("SMOKE"),at(*[float(v) for v in mi]),math.atan2(eye.r.y,eye.r.x),S,m,1); sg.visible_shadow=sg.visible_diffuse=False
nm=bpy.data.collections.new("Not the map"); [nm.objects.link(o) for o in sc.objects if o.type in("MESH","CURVE") and o not in MAP]
pc=bpy.data.collections.new("Ghost alone"); [pc.objects.link(o) for o in people]; mp_=bpy.data.collections.new("The street"); [mp_.objects.link(o) for o in MAP]
if E_("VIEW"): v=num("VIEW",""); q_=dict(s=hd,r=RW("hand_r"),l=hand,o=FP)[E_("OF","s")]; eye.look(q_+V(v[:3])*S,q_,v[3])
# ---------------------------------------------------------------- light: the last of dusk, the apparition's pale light on walls, ground and his back, a warm lamp on his face
wet(); w=dusk(float(E_("SKYK",".26"))); lamp("SUN",(0,0,60),float(E_("SUNK",".15")),(.55,.72,1),look=V((0,0,60))+V(num("SUN",".5,-.6,-.7")))
def on(c,q_,p_,e,col,size): o=lamp("AREA",p_,e,col,size,q_); o.light_linking.receiver_collection=c; return o
def pt(c,p_,e,col,size): o=lamp("POINT",p_,e,col,size); o.light_linking.receiver_collection=c; return o
r_=eye.r; COLD=(.24,.72,1); PALE=(.46,.80,1)      # (pure cyan on brown skin comes out grey: on him it is the paler light of its folds)
away=r_*.45*S-toE(mid)*1.0*S+V((0,0,.25*S))      # (behind it: soft skin takes light from a lamp that is not meant for it, so it must be far from him)
for q,k in((mid+away,1.0),(FP+away,.35)): pt(mp_,q,float(E_("SPILL","15000"))*k,COLD,.5)      # what the ghost form throws on the street
pt(mp_,V((mid.x,mid.y,Z0+.35*S))+r_*.4*S-toE(mid)*.7*S,float(E_("POOL","1200")),COLD,.4)
on(pc,ch,mid+r_*.75*S+V((0,0,.45*S))+toE(mid)*.55*S,float(E_("FORML","460")),PALE,.8); on(pc,hand,mid+V((0,0,.1*S))+toE(mid)*.45*S,float(E_("HANDL","8")),PALE,.4)      # and on him, from its side
on(pc,ch,ch-toE(ch)*1.0*S-r_*.85*S+V((0,0,.8*S)),float(E_("RIM","650")),(.46,.76,1),.40); on(pc,ch,ch-toE(ch)*1.0*S+r_*.75*S+V((0,0,.85*S)),float(E_("RIM2","420")),(.30,.75,1),.40)
on(pc,hd-V((0,0,.22*S)),hd+toE(ch)*1.3*S-r_*.75*S+V((0,0,.62*S)),float(E_("KEY","800")),(1,.93,.85),.42)
elb=RW("lowerarm_l"); on(pc,elb,elb+toE(elb)*.9*S+r_*.35*S-V((0,0,.35*S)),float(E_("ARML","50")),(1,.62,.40),.35)      # warm light from below on that arm
for o in sc.objects:
    if o.type=="LIGHT" and o.data.type!="SUN": o.visible_glossy=o.light_linking.receiver_collection==pc
sc.cycles.volume_bounces=0; sc.cycles.volume_step_rate=float(E_("STEP","1"))
picture(eye,OUT,width,samples,(hd-eye.P).length*.97,float(E_("FSTOP","10")),w,[("head",hd),("hand",hand),("ghost's eyes",FP),("knee",RW("calf_l"))])
