"""The AK thumbnail on La Vida: the Kalash-200 across the picture in Ghost's hands, the map's crates for cover, Recruit behind one with his eyes on us.
   nice -n 19 blender -b TOWN.blend -t 4 --python cover.py -- raw.exr width samples      then grade.py -- raw.exr out.png day      (cover.sh does both)
TOWN.blend is art/skyline/look/town.blend of the branch claude/skyline-map-7eb37f (run.sh build makes it). Map in studs, people and guns in metres under an empty scaled by S."""
import bpy,sys,os,math,random
from mathutils import Vector as V,Matrix
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); import ak,rifle,crate,skin,pose
OUT,width,samples=sys.argv[sys.argv.index("--")+1:][:3]; width,samples=int(width),int(samples); S=3.483333; sc=bpy.context.scene; link=sc.collection.objects.link; up=lambda:bpy.context.view_layer.update(); E_=os.environ.get
FLOOR=1.0; EYE=V((1.7,-155.9,FLOOR+1.60*S)); TO=V((73.2,-131.5,0)); f0=V((TO.x-EYE.x,TO.y-EYE.y,0)).normalized(); PITCH=math.radians(5); LOOK=(f0*math.cos(PITCH)+V((0,0,math.sin(PITCH)))); view=LOOK.to_track_quat("-Z","Y").to_matrix(); right,upv,back=[view@V(a) for a in((1,0,0),(0,1,0),(0,0,1))]; T=.7536
sp=lambda nx,ny,d:EYE+(LOOK+right*nx*T+upv*ny*T*9/16)*d*S      # a place in the picture (-1..1 each way), d metres off
gr=lambda nx,d:V((*(EYE+(f0+right*nx*T)*d*S).xy,FLOOR))      # the same on the ground
# ---------------------------------------------------------------- crates for cover, as on the map
r2=V((right.x,right.y,0)).normalized(); yaw=math.degrees(math.atan2(f0.y,f0.x))-90
A=gr(1.07,2.30); crate.crate(A,yaw+14,3.9,"fruit",3,((0,5),(0,6))); crate.crate(gr(1.22,4.3),yaw-9,4.4,"plain",5); crate.crate(gr(1.22,4.3)+V((0,0,4.4)),yaw+7,4.0,"fish",6)
B=gr(-1.02,4.9); crate.crate(B,yaw-16,4.4,"fish",8,((0,2),)); crate.crate(B+V((0,0,4.4)),yaw+6,3.9,"fruit",9); crate.crate(gr(-.62,5.5),yaw+24,3.4,"plain",12)
# ---------------------------------------------------------------- people
def person(blend,name,at,face):
    with bpy.data.libraries.load(H+"../"+blend) as(s,d): d.objects=[n for n in s.objects if n=="Armature" or n.startswith("PlayerBase_")]
    e=bpy.data.objects.new(name,None); link(e); [link(o) for o in d.objects]; ao=next(o for o in d.objects if o.type=="ARMATURE")
    for o in d.objects:
        if o.parent is None: o.parent=e
    e.location=at; e.scale=(S,)*3; e.rotation_euler=(0,0,math.atan2(face.x,-face.y)); up(); return e,ao,[o for o in d.objects if o.type=="MESH"]
flat=lambda v:V((v.x,v.y,0)).normalized()
def stare(head,ao):
    """eyes open and fixed on you, brows drawn down"""
    import numpy as np; sys.path.insert(0,H+"../agents"); import mouth
    P=mouth.coords(head); sk=np.zeros(len(P),bool); sk[[i for f in mouth.skin_faces(head) for i in f.vertices]]=True; ex,_,ez=mouth.eye_at(ao); x,y,z=P.T; ax=abs(x); sg=np.sign(x); fr=np.clip((-.18-y)/.10,0,1)*sk; g=lambda cx,cz,sx,sz:np.exp(-((ax-cx)/sx)**2-((z-cz)/sz)**2)*fr
    P[:,2]+=.011*g(ex,ez+.026,.050,.015)-.012*g(ex*.55,ez+.095,.045,.030); P[:,0]-=sg*.007*g(ex*.6,ez+.095,.04,.04); P[:,1]-=.004*g(.02,ez+.095,.03,.04); head.data.vertices.foreach_set("co",(P/mouth.S).astype(np.float32).ravel()); head.data.update()
# Recruit, stepping out from behind the wall with his rifle up
ex=gr(float(E_("ENX",".655")),2.75); re_,ra,rm=person("recruit/recruit.blend","Recruit",ex,flat(EYE-ex)); skin.paint(rm,"recruit","Recruit",1.05,1.35); q=pose.Pose(ra); q.move("pelvis",(-.02,0,.86)); q.turn("pelvis","X",8); q.turn("spine_01","Y",-3); q.turn("spine_02","Y",-3); q.turn("spine_03","X",6); q.turn("neck_01","X",-6); q.turn("head","X",-9); q.turn("head","Y",4); [q.turn(b,"X",-3) for b in("eye_l","eye_r") if b in q.P]; stare(next(o for o in rm if "Head" in o.name),ra)
q.reach("thigh_l","calf_l","foot_l",(.14,-.26,.10),(.2,-1,0),(0,-1,0)); q.reach("thigh_r","calf_r","foot_r",(-.16,.24,.10),(-.3,-1,0),(0,-1,0))
gg,_=rifle.build(1.0); gg.parent=re_; gg.location=(-.075,-.38,1.265); gg.rotation_euler=(math.radians(-1),math.radians(6),math.radians(-4)); up()
import grip,json; KEPT=H+"grips.json"; K_=json.load(open(KEPT)); I=re_.matrix_world.inverted()@gg.matrix_world; G=lambda c:I@V(c); D=lambda c:I.to_3x3()@V(c)      # hands closed round the guns by grip.py; GRIP=left, right or 1 (both) searches Recruit's again, else as kept
if E_("GRIP") or E_("CHECK"): ZL=grip.Field(gg,(-.08,-.36,-.06),(.08,-.06,.12)); ZR=grip.Field(gg,(-.08,-.08,-.18),(.08,.21,.08))
if E_("GRIP") in("1","left"): K_["rifle left"]=grip.fit(grip.Hand(q,rm,"_l"),ZL,(.050,-.200,-.014),(-.72,-.66,.10),(-.30,.05,1),(35,55,35),(0,0,0,15,15))
if E_("GRIP") in("1","right"): K_["rifle right"]=grip.fit(grip.Hand(q,rm,"_r"),ZR,(-.060,.160,-.060),(.159,-.960,-.22),(.985,.132,.113),(55,65,40),(-60,0,0,25,25),free=(.010,10),own=dict(index=(0,8,14,10),middle=(0,50,50,42)),aim=dict(thumb=(.026,.070,-.048)))
if E_("GRIP"): json.dump(K_,open(E_("KEEP",KEPT),"w"),indent=1)
a=grip.put(q,"_r",G,D,K_["rifle right"],(-1,.25,-.8)); b=grip.put(q,"_l",G,D,K_["rifle left"],(1,.1,-.9)); print("arms miss",round(a,3),round(b,3))
if E_("CHECK"): print("Recruit through (mm)",grip.through(rm,ZL,gg.matrix_world.inverted(),"_l"),grip.through(rm,ZR,gg.matrix_world.inverted(),"_r"))
hd=re_.matrix_world@q.at('head'); d=bpy.data.lights.new('key','AREA'); d.energy=210; d.size=1.8; d.color=(1,.94,.85); o=bpy.data.objects.new('key',d); link(o); o.location=hd+(EYE-hd).normalized()*4.5-r2*3.2+V((0,0,2.2)); o.rotation_euler=(hd-o.location).to_track_quat('-Z','Y').to_euler(); d=bpy.data.lights.new('rim','AREA'); d.energy=260; d.size=1.5; d.color=(1,.90,.72); o=bpy.data.objects.new('rim',d); link(o); o.location=hd-(EYE-hd).normalized()*5+r2*3+V((0,0,3.5)); o.rotation_euler=(hd-o.location).to_track_quat('-Z','Y').to_euler()      # the eye goes to him
# ---------------------------------------------------------------- the AK, laid across the picture, and Ghost's arms
P1=sp(-.24,.27,.82); P2=sp(.52,-1.0,.31); ax=(P1-P2).normalized(); ROLL=math.radians(float(E_("ROLL","0"))); u=(upv-ax*upv.dot(ax)).normalized(); u=Matrix.Rotation(ROLL,3,ax)@u; x=u.cross(ax).normalized()      # muzzle, back of the receiver; his left is +x
k=ak.build(); R=Matrix((x,-ax,u)).transposed(); k.matrix_world=Matrix.Translation(P2)@R.to_4x4()@Matrix.Scale(S,4)@Matrix.Translation((0,-.262,0)); up(); GW=k.matrix_world; print("GUN hand",[round(v,2) for v in x])
ge,ga,gm=person("ghost/ghost.blend","Ghost",EYE,f0); skin.paint(gm,"ghost","Ghost",1.05,1.15); sk=bpy.data.materials["Ghost painted"]; t=sk.node_tree; b_=t.nodes["Principled BSDF"]; z=t.nodes.new("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=420; z.inputs["Detail"].default_value=4; tc=t.nodes.new("ShaderNodeTexCoord"); t.links.new(tc.outputs["Object"],z.inputs[0]); bu=t.nodes.new("ShaderNodeBump"); bu.inputs["Strength"].default_value=.28; bu.inputs["Distance"].default_value=.0016; t.links.new(z.outputs[0],bu.inputs["Height"]); t.links.new(b_.inputs["Normal"].links[0].from_socket,bu.inputs["Normal"]); t.links.new(bu.outputs[0],b_.inputs["Normal"]); b_.inputs["Subsurface Weight"].default_value=.06; b_.inputs["Subsurface Radius"].default_value=(.012,.004,.002)      # pores
p=pose.Pose(ga); eye=p.at("head")+V((0,-.09,.07)); BX,BY,BZ=[float(v) for v in E_("BODY","0,.20,.02").split(",")]
ge.matrix_world=Matrix.Translation(EYE+(r2*BX+f0*BY+V((0,0,BZ)))*S)@Matrix.Rotation(math.atan2(f0.x,-f0.y),4,"Z")@Matrix.Scale(S,4)@Matrix.Translation(-eye); up()
for b,s in(("_l",-1),("_r",1)): p.turn("clavicle"+b,"Z",s*12)
I=ge.matrix_world.inverted()@GW; G=lambda c:I@V(c); D=lambda c:I.to_3x3()@V(c); a=grip.put(p,"_r",G,D,K_["right"],(-1,.25,-.8)); b=grip.put(p,"_l",G,D,K_["left"],(1,.2,-.8)); print("arms miss",round(a,3),round(b,3))      # found by icon.py
if E_("CHECK"): print("through (mm, below 0 is inside)",*[grip.through(gm,grip.Field(k,*z),GW.inverted(),h) for h,z in(("_l",((-.075,-.25,-.10),(.075,.02,.075))),("_r",((-.075,.08,-.19),(.075,.33,.05))))])
[setattr(o,"hide_render",True) for o in gm if any(n in o.name for n in("Head","Eye","Mouth","Trousers","Boots"))]
# ---------------------------------------------------------------- a bright day
w=bpy.data.worlds.new("Day"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; N=t.nodes.new; L=t.links.new; tc=N("ShaderNodeTexCoord"); sx=N("ShaderNodeSeparateXYZ"); L(tc.outputs["Generated"],sx.inputs[0]); r=N("ShaderNodeValToRGB"); e=r.color_ramp.elements; e[0].position=.0; e[0].color=(.30,.58,.93,1); e[1].position=.75; e[1].color=(.035,.16,.55,1); m=e.new(.22); m.color=(.075,.30,.80,1); L(sx.outputs[2],r.inputs[0])
# clouds on a flat ceiling: direction over height
dv=N("ShaderNodeVectorMath"); dv.operation="DIVIDE"; cm=N("ShaderNodeCombineXYZ"); mz=N("ShaderNodeMath"); mz.operation="ADD"; mz.inputs[1].default_value=.16; L(sx.outputs[2],mz.inputs[0]); [L(mz.outputs[0],cm.inputs[i]) for i in range(3)]; L(tc.outputs["Generated"],dv.inputs[0]); L(cm.outputs[0],dv.inputs[1]); mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1,1,0); mp.inputs["Location"].default_value=tuple(float(v) for v in E_("SKY","5.3,2.2,0").split(",")); L(dv.outputs[0],mp.inputs[0])
n=N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=1.05; n.inputs["Detail"].default_value=12; n.inputs["Roughness"].default_value=.56; n.inputs["Distortion"].default_value=.25; L(mp.outputs[0],n.inputs[0]); c1=N("ShaderNodeMapRange"); c1.interpolation_type="SMOOTHSTEP"; c1.inputs[1].default_value=.53; c1.inputs[2].default_value=.68; c1.inputs[4].default_value=.95; L(n.outputs[0],c1.inputs[0]); sh=N("ShaderNodeMapRange"); sh.inputs[1].default_value=.58; sh.inputs[2].default_value=.80; sh.inputs[3].default_value=1.15; sh.inputs[4].default_value=.72; L(n.outputs[0],sh.inputs[0]); cc=N("ShaderNodeCombineColor"); L(sh.outputs[0],cc.inputs[0]); L(sh.outputs[0],cc.inputs[1]); L(sh.outputs[0],cc.inputs[2]); mx=N("ShaderNodeMix"); mx.data_type="RGBA"; L(c1.outputs[0],mx.inputs[0]); L(r.outputs[0],mx.inputs[6]); L(cc.outputs[0],mx.inputs[7]); L(mx.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=1.05
sl=bpy.data.lights.new("Sun","SUN"); sl.energy=5.2; sl.angle=.012; sl.color=(1,.93,.82); so=bpy.data.objects.new("Sun",sl); link(so); a_=[float(v) for v in E_("SUN","-.72,-.16,.66").split(",")]; so.rotation_euler=(f0*a_[0]+r2*a_[1]+V((0,0,a_[2]))).to_track_quat("Z","Y").to_euler()
d=bpy.data.lights.new("fill","AREA"); d.energy=11; d.size=1.6; d.color=(1,.95,.88); o=bpy.data.objects.new("fill",d); link(o); o.location=EYE+(-right*1.3+upv*.7-back*-.1)*S; o.rotation_euler=(P2*.4+P1*.6-o.location).to_track_quat("-Z","Y").to_euler()      # light the pale houses throw back at the gun
d=bpy.data.lights.new("edge","AREA"); d.energy=20; d.size=.7; d.color=(1,.80,.55); o=bpy.data.objects.new("edge",d); link(o); o.location=EYE+(LOOK*1.25+right*.75+upv*.65)*S; o.rotation_euler=(P2*.5+P1*.5-o.location).to_track_quat("-Z","Y").to_euler()      # a warm edge along the gun
# ---------------------------------------------------------------- picture
cam=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); link(cam); sc.camera=cam; cam.location=EYE; cam.data.clip_start=.05; cam.data.clip_end=6000; cam.rotation_euler=view.to_euler(); cam.data.angle=2*math.atan(T); cam.data.dof.use_dof=False; cam.data.dof.focus_distance=6.5; cam.data.dof.aperture_fstop=9; cam.data.dof.focus_distance=float(E_("FOCUS","3.4"))
rr=sc.render; rr.resolution_x,rr.resolution_y,rr.resolution_percentage=width,width*9//16,100; rr.engine="CYCLES"; c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=5; c.transparent_max_bounces=16; c.sample_clamp_indirect=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.02
vl=sc.view_layers[0]; vl.use_pass_mist=vl.use_pass_ambient_occlusion=True; w.mist_settings.start=22; w.mist_settings.depth=600; w.mist_settings.falloff="LINEAR"; w.light_settings.distance=1.6
rr.image_settings.file_format="OPEN_EXR_MULTILAYER"; rr.image_settings.color_depth="16"
if "CROP" in os.environ: rr.use_border=True; rr.use_crop_to_border=False; rr.border_min_x,rr.border_max_x,rr.border_min_y,rr.border_max_y=[float(v) for v in os.environ["CROP"].split(",")]
rr.filepath=OUT; bpy.ops.render.render(write_still=True)
