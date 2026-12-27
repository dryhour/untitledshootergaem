"""What the operator pictures (op_*.py) share: places on the map as the eye sees them, people, light, sky, wet ground, the shot, and the render itself.
Map in studs, people and guns in metres under an empty scaled by S. `from opkit import *` with towers.blend open."""
import bpy,sys,os,math,random,json
import numpy as np
from mathutils import Vector as V,Matrix
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); import skin,pose,grip,fxkit
S=3.483333; sc=bpy.context.scene; link=sc.collection.objects.link; up=lambda:bpy.context.view_layer.update(); E_=os.environ.get; rnd=random.uniform; num=lambda k,d:[float(v) for v in E_(k,d).split(",")]; flat=lambda v:V((v.x,v.y,0)).normalized(); turned=lambda v,a:Matrix.Rotation(math.radians(a),3,"Z")@flat(v)
K_=json.load(open(E_("KEEP") if E_("KEEP") and not E_("GRIP") else H+"grips.json")); MAP=[]
def town():
    for i in bpy.data.images:
        f=H+"../towers/tex/"+os.path.basename(i.filepath)
        if os.path.exists(f): i.filepath=f; i.reload()
    [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type in("LIGHT","CAMERA")]; MAP.extend(o for o in bpy.data.objects if o.type=="MESH")
def ground(p,z=9): return sc.ray_cast(bpy.context.evaluated_depsgraph_get(),V((p.x,p.y,z)),V((0,0,-1)))[1].z
class Eye:
    """a camera at x,y studs, h metres up, looking by yaw and pitch; at(right,ahead,up) in metres is a place as it sees it"""
    def __init__(s,x,y,h,yaw,pit,roll,fov):
        s.f=V((math.cos(math.radians(yaw)),math.sin(math.radians(yaw)),0)); s.r=V((s.f.y,-s.f.x,0)); s.Z0=ground(V((x,y,0))); s.P=V((x,y,s.Z0+h*S)); view=s.f*math.cos(math.radians(pit))+V((0,0,math.sin(math.radians(pit)))); s.cam=c=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); link(c); sc.camera=c
        c.location=s.P; c.matrix_world=Matrix.Translation(s.P)@(view.to_track_quat("-Z","Y").to_matrix()@Matrix.Rotation(math.radians(roll),3,"Z")).to_4x4(); c.data.angle=math.radians(fov); c.data.clip_start=.05; c.data.clip_end=3000
    def at(s,x,y,z=0): return V((*(s.P.xy+(s.r*x+s.f*y).xy*S),s.Z0+z*S))
    def to(s,q): return (s.P-q).normalized()
    def look(s,a,b,deg): s.cam.location=a; s.cam.rotation_euler=(b-a).to_track_quat("-Z","Y").to_euler(); s.cam.data.angle=math.radians(deg)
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
def hold(g,e,p,k,key,pole):
    I=e.matrix_world.inverted()@g.matrix_world; return grip.put(p,k,lambda c:I@V(c),lambda c:I.to_3x3()@V(c),K_[key],pole)
def aim(gun,e,to,cant=0,line=.042):
    """points the gun (its barrel `line` above its origin) at a place in the map"""
    t=e.matrix_world.inverted()@to-gun.location-V((0,0,line)); gun.rotation_euler=(math.atan2(-t.z,math.hypot(t.x,t.y)),math.radians(cant),math.atan2(t.x,-t.y)); up()
def runner(blend,name,folder,p0,to,G,keys,front,blade,off,line,sat=1.0,val=1.0):
    """runs with a gun at the shoulder; G: gun, its muzzle, its port; keys: how left and right hold it; front: the leg ahead"""
    e,a,m=person(blend,name,p0,turned(to-p0,-blade*.45)); skin.paint(m,folder,name,sat,val); p=pose.Pose(a); s="l" if front=="l" else "r"; o="r" if s=="l" else "l"; k=1 if s=="l" else -1
    p.move("pelvis",(0,.02,.88)); p.turn("pelvis","X",15); p.turn("pelvis","Z",blade*.4); [p.turn(b,"Z",blade*.2) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","X",3); p.turn("neck_01","Z",-blade*.3); p.turn("neck_01","X",-9); p.turn("head","Z",-blade*.3); p.turn("head","X",-9); p.turn("head","Y",-7)
    p.reach(f"thigh_{s}",f"calf_{s}",f"foot_{s}",(.12*k,-.48,.14),(.12*k,-1,.25),(0,-1,0)); p.turn(f"foot_{s}","X",-14); p.reach(f"thigh_{o}",f"calf_{o}",f"foot_{o}",(-.12*k,.60,.40),(-.1*k,-1,.05),(0,-1,0)); p.turn(f"foot_{o}","X",52); p.turn(f"ball_{o}","X",-16); p.turn("clavicle_l","Z",-10)
    g=G[0]; g.parent=e; g.location=p.at("upperarm_r")+V(off); up(); aim(g,e,to,-5,line); print(name,"arms miss",round(hold(g,e,p,"_r",keys[1],(-1,.25,-.8)),3),round(hold(g,e,p,"_l",keys[0],(.7,.1,-1)),3)); return e,a,m,p,g,g.matrix_world@G[1],g.matrix_world@G[2]
def keep(): json.dump(K_,open(E_("KEEP",H+"grips.json"),"w"),indent=1)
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
def lamp(kind,p,e,col,size=.3,look=None):
    l=bpy.data.lights.new("l",kind); l.energy=e; l.color=col; o=bpy.data.objects.new("l",l); link(o); o.location=p
    if kind=="AREA": l.size=size
    elif kind=="POINT": l.shadow_soft_size=size
    else: l.angle=.02
    if look is not None: o.rotation_euler=(V(look)-V(p)).to_track_quat("-Z","Y").to_euler()
    if kind=="AREA": o.visible_glossy=False
    return o
def shotkit(eye):
    """flash(), puff(), card(), spun(), put() of fx.py"""
    g=dict(globals()); g["C"]=eye; F_=open(H+"fx.py").read(); exec(F_.split("far=(hit-mz)")[0].split("\n",1)[1],g); exec(F_[F_.index("def spun"):F_.index("B0=mz+shot")],g); return g
def firekit():
    """gas(), fire_mat(), smoke_mat() of fx.py: what burn.py simulated, standing in the map"""
    F_=open(H+"fx.py").read(); g=dict(globals()); g["F"]=0; exec(F_[F_.index("import tempfile"):F_.index("TURN=math.atan2")],g); return g
def wet():
    for m in bpy.data.materials:
        if not m.use_nodes or not any(m.name in o.data.materials for o in MAP): continue
        t=m.node_tree; b=next((x for x in t.nodes if x.type=="BSDF_PRINCIPLED"),None)
        if b is None: continue
        ge=t.nodes.new("ShaderNodeNewGeometry"); z=t.nodes.new("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=.42; z.inputs["Detail"].default_value=6; t.links.new(ge.outputs["Position"],z.inputs[0]); k=t.nodes.new("ShaderNodeMapRange"); k.inputs[1].default_value=.38; k.inputs[2].default_value=.60; k.inputs[4].default_value=.9; t.links.new(z.outputs[0],k.inputs[0]); t.links.new(k.outputs[0],b.inputs["Coat Weight"]); b.inputs["Coat Roughness"].default_value=.16
def dusk(k=.85):
    w=bpy.data.worlds.new("Dusk"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; N=t.nodes.new; L=t.links.new; tc=N("ShaderNodeTexCoord"); sx=N("ShaderNodeSeparateXYZ"); L(tc.outputs["Generated"],sx.inputs[0]); rp=N("ShaderNodeValToRGB"); e=rp.color_ramp.elements; e[0].position=0; e[0].color=(1.0,.46,.20,1); e[1].position=.60; e[1].color=(.030,.060,.17,1); a_=e.new(.10); a_.color=(.74,.34,.24,1); a_=e.new(.26); a_.color=(.20,.20,.36,1); L(sx.outputs[2],rp.inputs[0])
    dv=N("ShaderNodeVectorMath"); dv.operation="DIVIDE"; cm=N("ShaderNodeCombineXYZ"); hz=N("ShaderNodeMath"); hz.operation="ADD"; hz.inputs[1].default_value=.16; L(sx.outputs[2],hz.inputs[0]); [L(hz.outputs[0],cm.inputs[i]) for i in range(3)]; L(tc.outputs["Generated"],dv.inputs[0]); L(cm.outputs[0],dv.inputs[1]); z=N("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=1.3; z.inputs["Detail"].default_value=11; z.inputs["Roughness"].default_value=.57; z.inputs["Distortion"].default_value=.3; L(dv.outputs[0],z.inputs[0]); c1=N("ShaderNodeMapRange"); c1.interpolation_type="SMOOTHSTEP"; c1.inputs[1].default_value=.47; c1.inputs[2].default_value=.66; c1.inputs[4].default_value=.85; L(z.outputs[0],c1.inputs[0]); mx=N("ShaderNodeMix"); mx.data_type="RGBA"; L(c1.outputs[0],mx.inputs[0]); L(rp.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(.16,.11,.15,1); L(mx.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=k
    return w
def picture(eye,out,width,samples,focus,fstop,w,see=()):
    rr=sc.render; rr.resolution_x,rr.resolution_y,rr.resolution_percentage=width,width*9//16,100; rr.engine="CYCLES"; c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=5; c.transparent_max_bounces=40; c.sample_clamp_indirect=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.02
    d=eye.cam.data.dof; d.use_dof=not E_("VIEW"); d.focus_distance=focus; d.aperture_fstop=fstop
    vl=sc.view_layers[0]; vl.use_pass_mist=vl.use_pass_ambient_occlusion=True; w.mist_settings.start=12; w.mist_settings.depth=170; w.mist_settings.falloff="LINEAR"; w.light_settings.distance=1.6; rr.image_settings.file_format="OPEN_EXR_MULTILAYER"; rr.image_settings.color_depth="16"
    if E_("CROP"): rr.use_border=True; rr.use_crop_to_border=False; rr.border_min_x,rr.border_max_x,rr.border_min_y,rr.border_max_y=num("CROP","")
    from bpy_extras.object_utils import world_to_camera_view as wcv
    for n_,q0 in see: u=wcv(sc,eye.cam,q0); print("AT",n_,round(u.x,3),round(u.y,3),round(u.z/S,2))
    if E_("BLEND"): bpy.ops.wm.save_as_mainfile(filepath=E_("BLEND"),copy=True)
    rr.filepath=out; bpy.ops.render.render(write_still=True)
