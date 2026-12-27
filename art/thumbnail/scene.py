"""The sniper thumbnail: Jumper prone on Nuked Town's catwalk, the bullet on its way to Sailor, who runs and looks back at it; the street burns behind them.
   nice -n 19 blender -b ../towers/towers.blend -t 4 --python scene.py -- out.png width samples [save.blend]      (NOFX=1: people and map only)
Everything of a person is in metres in its own space (facing -Y); the map is in studs. fx.py holds the shot, the electricity and the fire; burn.py simulated the fire and smoke in the .npz files."""
import bpy,sys,os,math,random
import numpy as np
from mathutils import Vector as V,Matrix,noise
from bpy_extras.object_utils import world_to_camera_view as wcv
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); import gun,skin,pose,scared
a=sys.argv[sys.argv.index("--")+1:]; out,width,samples=a[0],int(a[1]),int(a[2]); S=3.483333; sc=bpy.context.scene; random.seed(11); rnd=random.uniform
up=lambda:bpy.context.view_layer.update()
def ground(x,y,z=20): return sc.ray_cast(bpy.context.evaluated_depsgraph_get(),V((x,y,z)),V((0,0,-1)))[1].z
for i in bpy.data.images:
    f=H+"../towers/tex/"+os.path.basename(i.filepath)
    if os.path.exists(f): i.filepath=f; i.reload()
[bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type in("LIGHT","CAMERA")]
MAP=[o for o in bpy.data.objects if o.type=="MESH"]
# ---------------------------------------------------------------- places: Mid, below the catwalk ("heaven")
C=V((-6.3,334.6,1+1.06*S)); YAW=17; PITCH=12; ROLL=-6; FOV=66; F=1.0
def spot(bear,d,z=F): b=math.radians(bear-YAW); return V((C.x+math.sin(b)*d*S,C.y+math.cos(b)*d*S,z))
JP=V((-13.9,345.4,9.5)); TP=spot(18,1.55)
cam=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); sc.collection.objects.link(cam); sc.camera=cam; cam.location=C; cam.rotation_euler=(Matrix.Rotation(math.radians(YAW),3,"Z")@Matrix.Rotation(math.radians(90+PITCH),3,"X")@Matrix.Rotation(math.radians(ROLL),3,"Z")).to_euler(); cam.data.angle=math.radians(FOV); cam.data.clip_start=.05; cam.data.clip_end=3000
sc.render.resolution_x=width; sc.render.resolution_y=width*9//16; sc.render.resolution_percentage=100
def person(blend,name,at,face):
    """an agent's rig under an empty that stands at `at` looking along `face`"""
    with bpy.data.libraries.load(H+"../"+blend) as(s,d): d.objects=[n for n in s.objects if n=="Armature" or n.startswith("PlayerBase_")]
    e=bpy.data.objects.new(name,None); sc.collection.objects.link(e); [sc.collection.objects.link(o) for o in d.objects]; ao=next(o for o in d.objects if o.type=="ARMATURE"); ms=[o for o in d.objects if o.type=="MESH"]
    for o in d.objects:
        if o.parent is None: o.parent=e
    e.location=at; e.scale=(S,)*3; e.rotation_euler=(0,0,math.atan2(face.x,-face.y)); up(); return e,ao,ms
flat=lambda v:V((v.x,v.y,0)).normalized()
# ---------------------------------------------------------------- the one about to be hit: running for it, looking back at the bullet
toC=flat(C-TP); face=Matrix.Rotation(math.radians(34),3,"Z")@toC; te,ta,tm=person("water/sailor.blend","Target",TP,face); scared.make(next(o for o in tm if o.name.startswith("PlayerBase_Head")),ta); tm=[o for o in sc.objects if o.type=="MESH" and o.parent==ta]; skin.paint(tm,"water","Sailor"); q=pose.Pose(ta)
q.move("pelvis",(0,0,.93)); q.turn("pelvis","X",12); q.turn("pelvis","Z",14); q.turn("spine_01","Z",-9); q.turn("spine_02","X",5); q.turn("spine_02","Z",-13); q.turn("spine_03","Z",-14); q.turn("neck_01","Z",-15); q.turn("neck_01","X",-8); q.turn("head","Z",-20); q.turn("head","X",-6); q.turn("head","Y",6)
q.reach("thigh_l","calf_l","foot_l",(.10,-.36,.36),(.1,-1,.55),(0,-1,0)); q.turn("foot_l","X",-14); q.reach("thigh_r","calf_r","foot_r",(-.12,.62,.30),(-.1,-1,-.5),(0,-1,0)); q.turn("foot_r","X",38)
q.reach("upperarm_r","lowerarm_r","hand_r",(-.20,-.45,1.16),(-.75,.25,-1),(0,1,0)); q.hand("_r",(.25,-.35,.9),(1,.1,-.1)); q.curl("_r",(55,70,45),(10,25,20)); q.reach("upperarm_l","lowerarm_l","hand_l",(.36,.16,1.02),(.35,1,.25),(0,1,0)); q.hand("_l",(-.05,-.9,-.35),(-1,0,0)); q.curl("_l",(50,65,45),(10,25,20))
[q.turn(b,"Z",-14) for b in("eye_l","eye_r") if b in q.P]
hd=ta.matrix_world@q.at("head"); hit=hd+V((0,0,.085*S))
# ---------------------------------------------------------------- Jumper, flat on the edge of the catwalk, facing us
BIG=1.35; d=flat(hit-JP); je,ja,jm=person("jumper/jumper.blend","Jumper",JP,d); je.scale=(S*BIG,)*3; up(); skin.paint(jm,"jumper","Jumper"); p=pose.Pose(ja)
R=Matrix.Rotation(math.radians(90),4,"X")                                  # flat on his front, head toward -y
pv=p.P["pelvis"]; OFF=-34; m=Matrix.Rotation(math.radians(OFF),4,"Z")@R@p.R["pelvis"]; m.translation=V((.30,.92,.17)); pv.matrix=m; up(); ax=Matrix.Rotation(math.radians(OFF),3,"Z")@V((1,0,0))
for b,k in(("spine_01",-1),("spine_02",-3),("spine_03",-6),("neck_01",-27),("head",-33)): p.turn(b,ax,k); p.turn(b,"Z",dict(spine_01=2,spine_02=3,spine_03=4,neck_01=5,head=6)[b]); ax=Matrix.Rotation(math.radians(dict(spine_01=2,spine_02=3,spine_03=4,neck_01=5,head=6)[b]),3,"Z")@ax
p.turn("head","Y",-9)
for s_,k in(("_r",-1),("_l",1)): p.turn("clavicle"+s_,"X",-10)
eye=p.at("eye_r"); root=gun.build(); root.parent=je
def aim(pt,yw=0): root.rotation_euler=(pt,0,yw); root.location=eye-Matrix.Rotation(pt,3,"X")@V((0,.095,.125)); up()
to=je.matrix_world.inverted()@hit-eye; m=math.atan2(-to.z,-to.y); aim(m); GM=Matrix.Translation(root.location)@Matrix.Rotation(m,4,"X"); G=lambda x,y,z:GM@V((x,y,z)); D=lambda x,y,z:GM.to_3x3()@V((x,y,z)); print("GUN pitch",round(math.degrees(m),1),"eye",[round(x,2) for x in eye])
e1=p.reach("upperarm_r","lowerarm_r","hand_r",G(-.036,.088,-.062),(-1,.1,-.75),(0,1,0)); p.hand("_r",D(.02,-.93,-.36),D(1,0,-.12)); p.curl("_r",dict(index=(22,30,18),middle=(48,62,40),ring=(50,64,42),pinky=(52,66,42)),(10,20,20))
e2=p.reach("upperarm_l","lowerarm_l","hand_l",G(.066,-.245,-.066),(1,.1,-.75),(0,1,0)); p.hand("_l",D(-.62,-.78,.06),D(.05,-.05,1)); p.curl("_l",(28,42,30),(-12,-8,-5)); print("ARMS miss",round(e1,3),round(e2,3))
for s_,k in(("_l",1),("_r",-1)): p.reach("thigh"+s_,"calf"+s_,"foot"+s_,p.at("pelvis")+Matrix.Rotation(math.radians(OFF),3,"Z")@V((k*.17,.87,-.05)),(k*.4,0,-1),(0,-1,0))
# ---------------------------------------------------------------- light things: bolts, bullet, flash
def glow(name,col,k):
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; t.links.new(e.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m
core=glow("Bolt core",(.50,.80,1),7); thin=glow("Bolt thin",(.20,.55,1),4)
def line(pts,r,m,taper=True):
    c=bpy.data.curves.new("bolt","CURVE"); c.dimensions="3D"; c.bevel_depth=1; c.bevel_resolution=1; s=c.splines.new("POLY"); s.points.add(len(pts)-1); n=len(pts)-1
    for i,(b,x) in enumerate(zip(s.points,pts)): b.co=(*x,1); b.radius=r*((1-(i/n)**1.5*.85) if taper else 1)
    c.materials.append(m); o=bpy.data.objects.new("bolt",c); sc.collection.objects.link(o); o.visible_shadow=False; return o
def jag(A,B,amp,n=6):
    P=[A,B]
    for _ in range(n):
        Q=[]
        for x,y in zip(P,P[1:]): w=(y-x); o=V((rnd(-1,1),rnd(-1,1),rnd(-1,1))); o-=w*(o.dot(w)/max(w.length_squared,1e-9)); Q+=[x,(x+y)/2+o*amp]
        P=Q+[P[-1]]; amp*=.53
    return P
def bolt(A,B,r=.022,amp=None,kids=4,m=None,n=6):
    L=(B-A).length; P=jag(A,B,amp or L*.13,n); line(P,r,m or core)
    for _ in range(kids):
        i=random.randrange(len(P)//6,len(P)*4//5); w=(B-A).normalized()+V((rnd(-1,1),rnd(-1,1),rnd(-.8,.8)))*.9; bolt(P[i],P[i]+w.normalized()*L*rnd(.15,.38),r*.5,None,max(kids-3,0),thin,max(n-1,3))
J=lambda b:ja.matrix_world@p.at(b); W=lambda x,y,z:je.matrix_world@V((x,y,z)); mz=root.matrix_world@V((0,-1.02,.036)); shot=(hit-mz).normalized()
if "NOFX" not in os.environ: exec(open(H+"fx.py").read())
# ---------------------------------------------------------------- the street after rain: patches of sheen on brick, stone and ground that catch the lightning and the fire
for m in bpy.data.materials:
    if not m.use_nodes or not any(o.type=="MESH" and o.parent is None and m.name in o.data.materials for o in MAP): continue
    t=m.node_tree; b=next((n for n in t.nodes if n.type=="BSDF_PRINCIPLED"),None)
    if b is None: continue
    ge=t.nodes.new("ShaderNodeNewGeometry"); n=t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=.42; n.inputs["Detail"].default_value=6; t.links.new(ge.outputs["Position"],n.inputs[0]); k=t.nodes.new("ShaderNodeMapRange"); k.inputs[1].default_value=.40; k.inputs[2].default_value=.62; k.inputs[4].default_value=.85; t.links.new(n.outputs[0],k.inputs[0]); t.links.new(k.outputs[0],b.inputs["Coat Weight"]); b.inputs["Coat Roughness"].default_value=.24
    nm=b.inputs["Normal"]
    if nm.links: t.links.new(nm.links[0].from_socket,b.inputs["Coat Normal"])
# ---------------------------------------------------------------- light, sky, picture
w=bpy.data.worlds.new("Sky"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; tc=t.nodes.new("ShaderNodeTexCoord"); sx=t.nodes.new("ShaderNodeSeparateXYZ"); t.links.new(tc.outputs["Generated"],sx.inputs[0]); r=t.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color=(.95,.56,.30,1); r.color_ramp.elements[0].position=.0; r.color_ramp.elements[1].color=(.035,.075,.17,1); r.color_ramp.elements[1].position=.62; e_=r.color_ramp.elements.new(.22); e_.color=(.26,.30,.42,1); t.links.new(sx.outputs[2],r.inputs[0])
mp=t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1.6,1.6,5.5); t.links.new(tc.outputs["Generated"],mp.inputs[0]); n=t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=1.7; n.inputs["Detail"].default_value=9; n.inputs["Roughness"].default_value=.58; n.inputs["Distortion"].default_value=.4; t.links.new(mp.outputs[0],n.inputs[0]); cr=t.nodes.new("ShaderNodeValToRGB"); cr.color_ramp.elements[0].position=.44; cr.color_ramp.elements[1].position=.66; t.links.new(n.outputs[0],cr.inputs[0]); x=t.nodes.new("ShaderNodeMix"); x.data_type="RGBA"; t.links.new(cr.outputs[0],x.inputs[0]); t.links.new(r.outputs[0],x.inputs[6]); x.inputs[7].default_value=(.10,.10,.13,1); sky=x.outputs[2]
def skyglow(sky,to,col,wide,k,cloudy):
    """light in the sky round the direction of `to`: strongest there, gone `wide` degrees away, and it catches the clouds"""
    d_=(V(to)-C).normalized(); dt=t.nodes.new("ShaderNodeVectorMath"); dt.operation="DOT_PRODUCT"; dt.inputs[1].default_value=d_; nv=t.nodes.new("ShaderNodeVectorMath"); nv.operation="NORMALIZE"; t.links.new(tc.outputs["Generated"],nv.inputs[0]); t.links.new(nv.outputs[0],dt.inputs[0]); ac=t.nodes.new("ShaderNodeMath"); ac.operation="ARCCOSINE"; t.links.new(dt.outputs["Value"],ac.inputs[0])
    fa=t.nodes.new("ShaderNodeMapRange"); fa.inputs[1].default_value=math.radians(wide); fa.inputs[2].default_value=0; t.links.new(ac.outputs[0],fa.inputs[0]); pw=t.nodes.new("ShaderNodeMath"); pw.operation="POWER"; pw.inputs[1].default_value=2.2; t.links.new(fa.outputs[0],pw.inputs[0])
    cm=t.nodes.new("ShaderNodeMapRange"); cm.inputs[1].default_value=.36; cm.inputs[2].default_value=.66; cm.inputs[3].default_value=1-cloudy; cm.inputs[4].default_value=1+cloudy; t.links.new(n.outputs[0],cm.inputs[0]); mu=t.nodes.new("ShaderNodeMath"); mu.operation="MULTIPLY"; t.links.new(pw.outputs[0],mu.inputs[0]); t.links.new(cm.outputs[0],mu.inputs[1])
    ad=t.nodes.new("ShaderNodeMix"); ad.data_type="RGBA"; ad.blend_type="ADD"; ad.clamp_factor=False; t.links.new(mu.outputs[0],ad.inputs[0]); t.links.new(sky,ad.inputs[6]); ad.inputs[7].default_value=tuple(q_*k for q_ in col)+(1,); return ad.outputs[2]
num_=lambda k_,d_:float(os.environ.get(k_,d_))      # knobs to try things with
dk=t.nodes.new("ShaderNodeMix"); dk.data_type="RGBA"; dk.blend_type="MULTIPLY"; dk.inputs[0].default_value=1; dk.inputs[7].default_value=(.30,.34,.46,1); t.links.new(sky,dk.inputs[6]); day=sky; sky=dk.outputs[2]      # what we see is a darker sky than the one that lights the street, so the glow shows
sky=skyglow(sky,(J("head")+mz)/2+V((0,0,2.2)),(.04,.25,1),34,num_("GLOWB",2.1),.85); sky=skyglow(sky,TP+(TP-C)*3+V((0,0,24)),(1,.20,.02),36,num_("GLOWF",2.0),.7)      # blue by the lightning, orange over the fire
lp=t.nodes.new("ShaderNodeLightPath"); sw=t.nodes.new("ShaderNodeMix"); sw.data_type="RGBA"; t.links.new(lp.outputs["Is Camera Ray"],sw.inputs[0]); t.links.new(day,sw.inputs[6]); t.links.new(sky,sw.inputs[7]); t.links.new(sw.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=num_("SKYK",.45)
def lamp(kind,at,e,col,size=.3,look=None):
    d=bpy.data.lights.new("l",kind); d.energy=e; d.color=col; o=bpy.data.objects.new("l",d); sc.collection.objects.link(o); o.location=at
    if kind=="AREA": d.size=size
    elif kind=="POINT": d.shadow_soft_size=size
    else: d.angle=.02
    if look is not None: o.rotation_euler=(V(look)-V(at)).to_track_quat("-Z","Y").to_euler()
    return o
lamp("SUN",(.62,-.50,.72),num_("SUNK",1.15),(1,.76,.54),look=(0,0,0)); W1=lambda x,y,z:te.matrix_world@V((x,y,z)); f_=flat(C-TP); s_=V((-f_.y,f_.x,0))          # s_: to the right of the picture
lamp("AREA",hd+f_*1.3*S+s_*1.1*S+V((0,0,.55*S)),240,(1,.88,.76),1.8,hd-V((0,0,1))); lamp("AREA",hd-f_*.9*S-s_*1.0*S+V((0,0,.6*S)),480,(.36,.66,1),1.1,hd); lamp("AREA",hd-f_*1.0*S+s_*1.1*S+V((0,0,.3*S)),num_("RIM",1000),(1,.42,.10),1.1,hd)
lamp("AREA",hd+f_*1.0*S-s_*1.0*S+V((0,0,.1*S)),120,(.80,.90,1),1.0,hd); [setattr(o,"visible_glossy",False) for o in sc.objects if o.type=="LIGHT" and o.data.type=="AREA"]; jh=J("head"); lamp("AREA",jh+(C-jh)*.42+V((0,0,1.5))-s_*2.2,210,(.86,.93,1),1.6,jh-V((0,0,.6))); lamp("POINT",jh+V((1.2,-.6,2.4)),420,(.35,.68,1),.5); lamp("POINT",jh+V((-2.5,1.5,3.2)),520,(.30,.62,1),.5)
lamp("POINT",W(.25,-.55,-.55),560,(.32,.62,1),.35); lamp("POINT",V((-9.5,346.0,5.2)),600,(1,.36,.08),.8)      # the bolts and the fire on the wall
sc.render.engine="CYCLES"; c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=5; c.transparent_max_bounces=24; c.volume_bounces=2; c.volume_step_rate=3; c.volume_max_steps=256; c.sample_clamp_indirect=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.02; sc.render.use_persistent_data=False
sc.view_settings.view_transform="AgX"; sc.view_settings.look="AgX - High Contrast"; sc.view_settings.exposure=.25
cam.data.dof.use_dof=True; cam.data.dof.focus_distance=(hd-C).length; cam.data.dof.aperture_fstop=5
vl=sc.view_layers[0]; vl.use_pass_mist=vl.use_pass_ambient_occlusion=True; w.mist_settings.start=2; w.mist_settings.depth=60; w.mist_settings.falloff="LINEAR"; w.light_settings.distance=2.2
if "CROP" in os.environ: r_=sc.render; r_.use_border=r_.use_crop_to_border=True; r_.border_min_x,r_.border_max_x,r_.border_min_y,r_.border_max_y=[float(v) for v in os.environ["CROP"].split(",")]      # only a part, to check it at full size
raw=os.path.splitext(out)[0]+".exr"; sc.render.image_settings.file_format="OPEN_EXR_MULTILAYER"; sc.render.image_settings.color_depth="16"; sc.render.filepath=raw
for n_,q_ in(("head",hd),("jumper",J("head")),("muzzle",mz)): w_=wcv(sc,cam,q_); print("AT",n_,round(w_.x,3),round(1-w_.y,3),round(w_.z/S,2))
if len(a)>3: bpy.ops.wm.save_as_mainfile(filepath=a[3],copy=True)
bpy.ops.render.render(write_still=True)
import grade; grade.grade(raw,out,(w_.x,w_.y),punch=True)
