"""Operator picture: A Main on Nuked Town. An enemy flat against the wall at its corner, rifle up, looking round it, about to peek; Zemlya already has him: her Scan has split the ground and lit him yellow, and she walks up the way with her sight on that corner.
blender -b ../towers/towers.blend --python op_zemlya.py -- out.exr width samples      (op_zemlya.sh does it all; it makes the wave, wave.py, and draws the outline, ping.py)
Places are map studs. The wall is y 257, its corner x -117; the walkway runs down from there, x -140 to -117."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
import m4,ak
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); town(); rad=math.radians
ex,ey,eh,yaw,pit,roll,fov=num("EYE","-118.5,279,1.38,-88.4,-1.7,0,21.4"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); toE=eye.to; Z0=eye.Z0; WY,CX=257.0,-117.0
zp=V((*num("ZEM","-120.8,254.0"),Z0)); fp=V((*num("FOE","-115.75,258.6"),Z0)); rk=V((*num("ROCK","-118.9,256.6"),Z0)); print("FLOOR",[round(ground(q)-Z0,2) for q in(zp,fp,rk)])
black=bpy.data.materials.new("Kalash black"); black.use_nodes=True; b_=black.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.030,.031,.035,1); b_.inputs["Roughness"].default_value=.5
# ---------------------------------------------------------------- the enemy: his back on the wall, rifle up against his chest, looking round the corner (his left)
fe,fa,fm=person("water/sailor.blend","Sailor",fp,V((0,1,0))); skin.paint(fm,"water","Sailor",1.1,1.15); p=pose.Pose(fa)
p.move("pelvis",(.02,-.05,.88)); p.turn("pelvis","X",-10); p.turn("spine_01","X",-2); p.turn("spine_03","X",3); p.turn("spine_02","Y",float(E_("LEAN","3"))); hz_,hx_,hy_=num("FHEAD","62,-2,3"); p.turn("neck_01","Z",hz_*.4); p.turn("head","Z",hz_*.6); p.turn("neck_01","X",6); p.turn("head","X",hx_+4); p.turn("head","Y",hy_)
p.reach("thigh_l","calf_l","foot_l",(.13,-.30,.135),(.45,-1,0),(0,-1,0)); p.turn("foot_l","Z",24); p.reach("thigh_r","calf_r","foot_r",(-.12,-.16,.135),(-.25,-1,0),(0,-1,0)); p.turn("foot_r","Z",-14)
fg=m4.build(); fg[0].parent=fe; fg[0].location=p.at("spine_03")+V(num("FGUN","-.066,-.309,.020")); fg[0].rotation_euler=[rad(v) for v in num("FGUNR","-27.1,9,46.1")]; up(); print("arms miss",round(hold(fg[0],fe,p,"_r","m4 right",num("FELB","-1,-.07,.08")),3),round(hold(fg[0],fe,p,"_l","m4 left",(.9,.2,-.9)),3)); SA=(fe,fa,fm,p,fg[0])
if E_("SEARCH"):
    from mathutils.bvhtree import BVHTree
    import time; st0=random.Random(int(E_("SEARCH"))); t0=time.time(); best=[]; cl=[o for o in fm if o.name.split("PlayerBase_")[-1].startswith(("Shirt","Trousers","Vest","Gear"))]; pts=[(g,[V(f.center) for f in g.data.polygons][::4]) for g in fg[0].children]
    while time.time()-t0<45:
        G_=[st0.uniform(-.17,-.03),st0.uniform(-.42,-.28),st0.uniform(-.14,.02)]; A=[st0.uniform(-42,-20),st0.uniform(-12,12),st0.uniform(34,56)]; L_=(-1,st0.uniform(-.2,1.4),st0.uniform(-.9,.2)); fg[0].location=p.at("spine_03")+V(G_); fg[0].rotation_euler=[rad(v) for v in A]; up(); a_,b_=hold(fg[0],fe,p,"_r","m4 right",L_),hold(fg[0],fe,p,"_l","m4 left",(.9,.2,-.9))
        if max(a_,b_)>.003: continue
        dg=bpy.context.evaluated_depsgraph_get(); worst=0
        for o in cl:
            e=o.evaluated_get(dg); me=e.to_mesh(); t=BVHTree.FromPolygons([o.matrix_world@v.co for v in me.vertices],[tuple(f.vertices) for f in me.polygons])
            for g,c in pts:
                for q in c:
                    c_=g.matrix_world@q; h_=t.find_nearest(c_,.4)
                    if h_[0] is not None and (c_-h_[0]).dot(h_[1])<0 and grip.inside(t,c_): worst=max(worst,h_[3]/S*1000)
        best.append((round(worst,1),[round(v,3) for v in G_],[round(v,1) for v in A],[round(v,2) for v in L_]))
    print("through search",len(best)); [print("through",b) for b in sorted(best)[:4]]; sys.exit()
def points(ms,g):
    dg=bpy.context.evaluated_depsgraph_get(); P=[]
    for o in list(ms)+[c for c in g.children_recursive if c.type=="MESH"]: e=o.evaluated_get(dg); P+=[e.matrix_world@v.co for v in e.to_mesh().vertices]
    return P
fe.location.y+=WY+.03-min(v.y for v in points(fm,fg[0]) if v.x>CX-.1); up(); P=points(fm,fg[0]); print("on the wall:",round(min(v.y for v in P if v.z>Z0+1)-WY,2),"studs from it; feet miss the skirting by",round(min(v.y for v in P if v.z<Z0+.9)-WY-.6,2),"; lowest",round(min(v.z for v in P)-Z0,2),"; past the corner",round(CX-min(v.x for v in P),2))
# ---------------------------------------------------------------- Zemlya: walking, the Kalash in her shoulder, her right eye behind its sight, the sight on the corner
def sighted():
    """her Kalash with the game's holographic sight (the M4's) on its rail; its line lies `up_` above the bore"""
    g=ak.build12(black); mz=V((0,-.335,0)); pt=V((-.03,.17,.02)); d,_,_=m4.build(); up(); C=[c for c in d.children if c.type=="MESH"]; gl=next(c for c in C if any(m and m.name.startswith("M4T glass") for m in c.data.materials)); box=lambda o:[(min(k),max(k)) for k in zip(*[v.co for v in o.data.vertices])]; b=box(gl); y0,z0=sum(b[1])/2,b[2][0]-.024; n=0
    for c in C:
        k=box(c)
        if k[1][0]>y0-.062 and k[1][1]<y0+.045 and k[2][0]>z0-.0045 and k[0][1]<.03: c.parent=g; c.location=V((0,.235-y0,.0450-z0)); n+=1
        else: bpy.data.objects.remove(c)
    print("SIGHT parts through",n); return g,mz,pt,.0450+.042
to=V((*num("AIM","-117.15,257.0"),Z0+1.50*S)); W=float(E_("BLADE","-26")); ze,za,zm=person("scanner/scanner.blend","Zemlya",zp,turned(to-zp,-W*.55)); skin.paint(zm,"scanner","Zemlya",.95,1.1); p=pose.Pose(za)
p.move("pelvis",(0,.02,float(E_("LOW",".90")))); p.turn("pelvis","X",7); p.turn("pelvis","Z",W*.35); [p.turn(b,"Z",W*.2) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","X",5); p.turn("spine_03","X",5)
p.reach("thigh_l","calf_l","foot_l",(.10,-.36,.115),(.10,-1,0),(0,-1,0)); p.turn("foot_l","X",-13); p.reach("thigh_r","calf_r","foot_r",(-.10,.36,.17),(-.10,-1,0),(0,-1,0)); p.turn("foot_r","X",36); p.turn("ball_r","X",-26)
p.turn("clavicle_l","Z",-14); p.turn("clavicle_r","Y",6); hz_,hx_,hy_=num("HEAD","0,4,-9"); p.turn("neck_01","Z",-W*.25); p.turn("neck_01","X",hx_); p.turn("head","Z",-W*.22+hz_); p.turn("head","X",hx_); p.turn("head","Y",hy_)
gun,muz,port,UP=sighted(); gun.parent=ze; q=za.matrix_world@p.at("eye_r"); far=q+(to-q)*12      # far down the line, so that aiming does not chase the eye
for _ in range(6): R=gun.rotation_euler.to_matrix(); gun.location=p.at("eye_r")+V((0,-float(E_("PUPIL",".012")),0))-R@V((0,float(E_("RELIEF",".555")),UP)); up(); aim(gun,ze,far,float(E_("CANT","-4")),UP)
up()
if E_("GRIP"): K_["k12 left"]=grip.fit(grip.Hand(p,zm,"_l"),grip.Field(gun,(-.09,-.06,-.14),(.12,.26,.09)),num("LAT",".052,.150,-.042"),(-.72,-.66,.10),(-.30,.05,1),(35,55,35),(0,0,0,15,15)); keep(); sys.exit()
print("Zemlya's right arm misses",round(hold(gun,ze,p,"_r","k12 right",num("ELB","-1,.1,-.9")),3),"left arm misses",round(hold(gun,ze,p,"_l","k12 left",(.6,.1,-1)),3)); L=lambda q:tuple(round(v,3) for v in gun.matrix_world.inverted()@(za.matrix_world@q)); print("AT the gun: shoulder",L(p.at("upperarm_r")),"eye",L(p.at("eye_r")))
if E_("CHECK"):
    from mathutils.bvhtree import BVHTree
    dg=bpy.context.evaluated_depsgraph_get()
    for g_,ms,k,key in((gun,zm,"her","k12"),(fg[0],fm,"his","m4")):
        F_=grip.Field(g_,(-.09,-.30,-.18),(.09,.56,.09),.004,.02); [print("through",k,"hand",s,"(mm, below 0 is inside)",grip.through(ms,F_,g_.matrix_world.inverted(),s)) for s in("_r","_l")]
        for o in ms:
            n_=o.name.split("PlayerBase_")[-1]; e=o.evaluated_get(dg); me=e.to_mesh(); t=BVHTree.FromPolygons([o.matrix_world@v.co for v in me.vertices],[tuple(f.vertices) for f in me.polygons]); d=[]
            if n_.startswith(("Hand","Glove","Eye")): continue
            for g in g_.children:
                for f in g.data.polygons:
                    c_=g.matrix_world@f.center; h_=t.find_nearest(c_,.6)
                    if h_[0] is not None and (c_-h_[0]).dot(h_[1])<0 and grip.inside(t,c_): d.append((h_[3]/S*1000,tuple(round(v,2) for v in g_.matrix_world.inverted()@c_)))
            if d: print("CUTS through",k,n_,len(d),"deepest mm",round(max(d)[0]),"at",max(d)[1])
Wb=lambda b:za.matrix_world@p.at(b); hd=Wb("head"); ch=Wb("spine_03"); fh=fa.matrix_world@SA[3].at("head"); fc=fa.matrix_world@SA[3].at("spine_03")
if E_("VIEW"): v=num("VIEW",""); q=dict(z=hd,f=fh,g=gun.matrix_world@V((0,.2,0)),h=fg[0].matrix_world@V((0,.0,0)))[E_("OF","z")]; eye.look(q+V(v[:3])*S,q,v[3])
# ---------------------------------------------------------------- the Scan: the ground split from where the rock broke, round the corner, to his feet
end=V((*num("END","-115.2,259.2"),Z0)); lane=(end-rk); far_=lane.length; lane.normalize(); side=V((-lane.y,lane.x,0))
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
    for a,l,w,k in((0,far_,.20,6),(9,far_*1.35,.13,4),(38,4.6,.12,2),(-52,2.6,.10,1),(95,4.2,.12,2),(140,3.4,.10,1),(-150,3.0,.10,1),(-105,3.0,.10,1)): split(rk,rk+Matrix.Rotation(rad(a),3,"Z")@lane*l,w,k)
    st=bpy.data.materials.new("Slab"); st.use_nodes=True; t=st.node_tree; b_=t.nodes["Principled BSDF"]; N=t.nodes.new; Lk=t.links.new; co=N("ShaderNodeTexCoord").outputs["Object"]
    c_=N("ShaderNodeTexNoise"); c_.inputs["Scale"].default_value=2.2; c_.inputs["Detail"].default_value=10; c_.inputs["Roughness"].default_value=.68; Lk(co,c_.inputs[0]); cr=N("ShaderNodeValToRGB"); el=cr.color_ramp.elements; el[0].position=.34; el[0].color=(.055,.045,.036,1); el[1].position=.70; el[1].color=(.30,.255,.20,1); Lk(c_.outputs[0],cr.inputs[0]); Lk(cr.outputs[0],b_.inputs["Base Color"]); b_.inputs["Roughness"].default_value=.92
    z=N("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=6; z.inputs["Detail"].default_value=9; Lk(co,z.inputs[0]); bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.55; bu.inputs["Distance"].default_value=.08; Lk(z.outputs[0],bu.inputs["Height"]); Lk(bu.outputs[0],b_.inputs["Normal"])
    import bmesh
    def rock(c,size,flat_=1.0,tilt=None):
        bm=bmesh.new(); [bm.verts.new(V((rnd(-1,1),rnd(-1,1),rnd(-1,1)*flat_)).normalized()*rnd(.75,1.1) if flat_==1 else V((*[(lambda a,r:(math.cos(a)*r,math.sin(a)*r))(rnd(0,6.28),rnd(.6,1.1))][0],random.choice((-1,1))*flat_))) for _ in range(16)]; bmesh.ops.convex_hull(bm,input=bm.verts); me=bpy.data.meshes.new("rock"); bm.to_mesh(me); bm.free(); me.materials.append(st); o=bpy.data.objects.new("rock",me); link(o); o.location=c; o.scale=(size,)*3; o.rotation_euler=tilt or (rnd(0,6),rnd(0,6),rnd(0,6)); b=o.modifiers.new("b","BEVEL"); b.width=.05; b.segments=2; return o
    for i in range(16): s=rnd(.03,1)**.8; q=rk+lane*s*far_+side*random.choice((-1,1))*rnd(.18,.5)*(1+.4*s); q.z=Z0+rnd(-.05,.10); rock(q,rnd(.16,.42)*(1-.3*s),.22,(rnd(-.5,.5),rnd(-.6,.6),rnd(0,6)))
    for i in range(70): d=(V((rnd(-1,1),rnd(-1,1),rnd(.35,2.1)))+lane*rnd(-.1,1.0)).normalized(); l=rnd(.25,1)**.8*5.2; rock(rk+d*l+V((0,0,.1)),rnd(.04,.13)*(1.4-l/6))
    for i in range(50): s=rnd(.15,1); q=rk+lane*(s*far_)+side*rnd(-1.5,1.5); q.y=max(q.y,WY+.8) if q.x>CX-.3 else q.y; rock(q+V((0,0,rnd(.1,1.9)*(1.1-s*.5))),rnd(.03,.09))
    lamp("POINT",rk+V((0,0,.7)),float(E_("ROCKK","420")),(1,.70,.24),.35)
    for l in(.45,.95): lamp("POINT",rk+lane*l*far_+V((0,0,.7)),float(E_("LANEK","260")),(1,.68,.22),.5)
    for i in range(60): s=rnd(-.3,1); q=rk+lane*s*far_+side*rnd(-1,1)*(.6+s)+V((0,0,rnd(.4,5.2))); q.y=max(q.y,WY+.7) if q.x>CX-.3 else q.y; d=(V((rnd(-1,1),rnd(-.2,1),rnd(.6,2)))+lane*.6).normalized(); line([q,q+d*rnd(.06,.26)],rnd(.005,.011),HOT)
if not E_("NOWAVE"):
    X=firekit(); m=bpy.data.materials.new("Dust"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; Lk=t.links.new; v_=N("ShaderNodeVolumePrincipled"); v_.inputs["Color"].default_value=(.72,.58,.43,1); v_.inputs["Anisotropy"].default_value=.2; a1=N("ShaderNodeAttribute"); a1.attribute_name="dens"; mu=N("ShaderNodeMath"); mu.operation="MULTIPLY"; mu.inputs[1].default_value=float(E_("DUST","3.2")); Lk(a1.outputs["Fac"],mu.inputs[0]); Lk(mu.outputs[0],v_.inputs["Density"]); v_.inputs["Density Attribute"].default_value=""; a2=N("ShaderNodeAttribute"); a2.attribute_name="heat"; mv=N("ShaderNodeMath"); mv.operation="MULTIPLY"; mv.inputs[1].default_value=float(E_("DUSTK","26")); Lk(a2.outputs["Fac"],mv.inputs[0]); Lk(mv.outputs[0],v_.inputs["Emission Strength"]); v_.inputs["Emission Color"].default_value=(1,.56,.10,1); Lk(v_.outputs[0],N("ShaderNodeOutputMaterial").inputs[1])
    wv=num("WAVE","-2.2,.34,.30,.33"); X["gas"](E_("WAVEF"),rk+lane*wv[0]+V((0,0,-.1)),math.atan2(lane.y,lane.x),tuple(wv[1:]),m,1)
sc.cycles.volume_bounces=3
nm=bpy.data.collections.new("Not the map"); [nm.objects.link(o) for o in sc.objects if o.type in("MESH","CURVE","VOLUME") and o not in MAP]
wet(); w=dusk(float(E_("SKYK","1.0")))
# ---------------------------------------------------------------- light: the last sun on his wall, the walkway in shade, her picked out of it
s_=num("SUN","12,-14,-20"); lamp("SUN",(0,0,50),float(E_("SUNK","3.6")),(1,.72,.46),look=V((0,0,50))+V(s_))
def on(q,p_,e,col,size): o=lamp("AREA",p_,e,col,size,q); o.light_linking.receiver_collection=nm; return o
hs=(to-hd).normalized(); on(hd-V((0,0,.2*S)),hd+toE(hd)*1.6*S-eye.r*.7*S+V((0,0,.6*S)),float(E_("KEY","580")),(1,.82,.62),1.2)
on(ch,ch-toE(ch)*1.2*S+eye.r*.9*S+V((0,0,1.0*S)),float(E_("RIM","1100")),(.50,.68,1),.8); on(ch,ch-toE(ch)*1.0*S-eye.r*1.0*S+V((0,0,.9*S)),float(E_("RIM2","260")),(1,.66,.36),.8)
on(ch-V((0,0,.5*S)),(rk+zp)/2+V((0,0,.5)),float(E_("UP","110")),(1,.70,.25),.8)      # the ground's light on her front
on(fh,fh+V((-1.5,1.6,.5))*S,float(E_("FKEY","240")),(1,.88,.70),1.0)
vo=bpy.data.collections.new("Dust alone"); [vo.objects.link(o) for o in sc.objects if o.type=="VOLUME"]
for x in(-118.0,-119.5,-121.0): lamp("POINT",V((x,258.4,Z0+1.3)),float(E_("AMBER","260")),(1,.50,.06),.5).light_linking.receiver_collection=vo      # the scan's light in the wave
for l in(40,85): q=V((-126,250-l,Z0+9)); lamp("AREA",q+V((0,0,14)),float(E_("STREET","2600")),(1,.70,.46),9,q-V((0,0,9)))      # the way behind her
for o in sc.objects:
    if o.type=="LIGHT" and o.data.type!="SUN": o.visible_glossy=False
picture(eye,OUT,width,samples,(hd-eye.P).length*.92,float(E_("FSTOP","7")),w,[("her head",hd),("his head",fh),("rock",rk),("her muzzle",gun.matrix_world@muz),("his feet",end),("corner",V((CX,WY,Z0))),("her foot",Wb("foot_l")),("his foot",fa.matrix_world@SA[3].at("foot_l"))])
# ---------------------------------------------------------------- the shape of everyone it caught, for ping.py: nothing hides them but Zemlya herself
ours=set(zm)|set(gun.children_recursive); red=[]
for i,q in enumerate((SA,)):
    m=glow("mask",tuple(1.0 if j==i else 0 for j in range(3)),1)
    for o in list(q[2])+list(q[4].children_recursive):
        if o.type not in("MESH","CURVE"): continue
        red.append(o); o.hide_render=False; [s_l.__setattr__("link","OBJECT") or s_l.__setattr__("material",m) for s_l in o.material_slots] or o.data.materials.append(m)
for o in sc.objects:
    if o.type in("MESH","CURVE","VOLUME","LIGHT"): o.hide_render=o.hide_render or (o not in red and o not in ours); o.is_holdout=o in ours
rr=sc.render; rr.film_transparent=True; eye.cam.data.dof.use_dof=False; w.node_tree.nodes["Background"].inputs[1].default_value=0; sc.cycles.samples=16; sc.cycles.use_denoising=False; sc.view_settings.view_transform="Standard"; sc.view_settings.look="None"; sc.view_settings.exposure=0; rr.image_settings.file_format="PNG"; rr.image_settings.color_depth="8"; rr.image_settings.color_mode="RGB"; rr.filepath=OUT[:-4]+"_mask.png"; bpy.ops.render.render(write_still=True)
