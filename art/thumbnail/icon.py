"""The square icon: the game's AK in its Case Hardened skin, glowing as it does in the game, held up to the sky by Jumper.
   nice -n 19 blender -b --factory-startup -t 4 --python icon.py -- raw.exr width samples      then grade.py -- raw.exr out.png day clear      (icon.sh does both)
Metres; the camera sits at 0 and looks along +Y."""
import bpy,bmesh,sys,os,math
import numpy as np
from mathutils import Vector as V,Matrix
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); import ak,skin,pose
OUT,width,samples=sys.argv[sys.argv.index("--")+1:][:3]; width,samples=int(width),int(samples); bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; link=sc.collection.objects.link; up=lambda:bpy.context.view_layer.update(); E_=os.environ.get; F=lambda k,d:[float(v) for v in E_(k,d).split(",")]
T=.60; PITCH=math.radians(12); LOOK=V((0,math.cos(PITCH),math.sin(PITCH))); view=LOOK.to_track_quat("-Z","Y").to_matrix(); right,upv,back=[view@V(a) for a in((1,0,0),(0,1,0),(0,0,1))]; sp=lambda x,y,d:(LOOK+right*x*T+upv*y*T)*d
# ---------------------------------------------------------------- the AK, corner to corner: muzzle at P1, butt at P2 (across, up, metres off)
P1=sp(*F("P1","-.87,.87,.72")); P2=sp(*F("P2","1.22,-1.12,.36")); ax=(P1-P2).normalized(); u=(upv-ax*upv.dot(ax)).normalized(); u=Matrix.Rotation(math.radians(F("ROLL","0")[0]),3,ax)@u; x=u.cross(ax).normalized()
def hardened():
    """the game's own pattern and glow map (MaterialService: Hardened), a tile every 2.19 studs, as Roblox lays it on"""
    m=bpy.data.materials.new("Case Hardened"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new; c=N("ShaderNodeTexCoord"); mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1/(2.19*.16),)*3; mp.inputs["Location"].default_value=F("SPOT",".35,.6,.2"); L(c.outputs["Object"],mp.inputs[0])
    def img(f,cs): n=N("ShaderNodeTexImage"); n.image=bpy.data.images.load(H+"hardened/"+f); n.image.colorspace_settings.name=cs; n.projection="BOX"; n.projection_blend=.15; n.interpolation="Cubic"; L(mp.outputs[0],n.inputs[0]); return n.outputs[0]
    k=img("color.png","sRGB"); hs=N("ShaderNodeHueSaturation"); hs.inputs["Saturation"].default_value=float(E_("SAT","1.05")); hs.inputs["Value"].default_value=float(E_("VAL","1.5")); L(k,hs.inputs["Color"]); L(hs.outputs[0],b.inputs["Base Color"]); L(k,b.inputs["Emission Color"]); y=N("ShaderNodeMath"); y.operation="MULTIPLY"; y.inputs[1].default_value=float(E_("GLOW","60")); L(img("glow.png","sRGB"),y.inputs[0]); L(y.outputs[0],b.inputs["Emission Strength"])
    bw=N("ShaderNodeRGBToBW"); L(k,bw.inputs[0]); bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.35; bu.inputs["Distance"].default_value=.0006; L(bw.outputs[0],bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"]); b.inputs["Metallic"].default_value=.75; b.inputs["Roughness"].default_value=.36; return m
g=ak.build12(hardened()); g.matrix_world=Matrix.Translation(P2)@Matrix((x,-ax,u)).transposed().to_4x4()@Matrix.Translation((0,-.66,.02)); up(); GW=g.matrix_world; print("GUN long",round((P1-P2).length,2),"wants 0.99; left side",[round(v,2) for v in x])
# ---------------------------------------------------------------- Jumper's arms
with bpy.data.libraries.load(H+"../jumper/jumper.blend") as(s,d): d.objects=[n for n in s.objects if n=="Armature" or n.startswith("PlayerBase_")]
e=bpy.data.objects.new("Jumper",None); link(e); [link(o) for o in d.objects]; ja=next(o for o in d.objects if o.type=="ARMATURE"); jm=[o for o in d.objects if o.type=="MESH"]
for o in d.objects:
    if o.parent is None: o.parent=e
up(); skin.paint(jm,"jumper","Jumper",1.05,1.0); p=pose.Pose(ja); eye=p.at("head")+V((0,-.09,.07)); e.matrix_world=Matrix.Translation(V(F("BODY","-.20,.36,-.02")))@Matrix.Rotation(math.pi+math.radians(F("TURN","20")[0]),4,"Z")@Matrix.Translation(-eye); up(); I=e.matrix_world.inverted()@GW; G=lambda c:I@V(c); D=lambda c:I.to_3x3()@V(c)
for b,s in(("_l",-1),("_r",1)): p.turn("clavicle"+b,"Z",s*12)
def arm(k,to,pole):
    """reaches for `to`; the shoulder, out of the picture, comes along when the arm is too short"""
    j=["upperarm"+k,"lowerarm"+k,"hand"+k]; a=p.reach(*j,to,pole,(0,1,0))
    if a>.004: h=p.at(j[0]); p.move(j[0],h+(to-h).normalized()*(a+.02)); a=p.reach(*j,to,pole,(0,1,0))
    return a
a=arm("_r",G(F("RH","-.040,.457,-.066")),F("PR","-.2,-.3,-1")); p.hand("_r",D((.10,-.93,-.34)),D((1,.05,-.1))); CU=F("CURL","76,90,60"); p.curl("_r",dict(index=(20,44,26),middle=CU,ring=CU,pinky=CU),F("THUMB","40,30,20"))
b=arm("_l",G(F("LH",".048,.130,-.066")),F("PL",".4,-.3,-1")); p.hand("_l",D((-.50,-.85,.12)),D((-.10,-.05,1))); p.curl("_l",(38,52,34),(-12,-8,-5)); print("arms miss",round(a,3),round(b,3))
[setattr(o,"hide_render",True) for o in jm if any(n in o.name for n in("Head","Eye","Glow","Mouth","Trousers","Boots"))]
# ---------------------------------------------------------------- sky and light
w=bpy.data.worlds.new("Sky"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; N=t.nodes.new; L=t.links.new; tc=N("ShaderNodeTexCoord"); sx=N("ShaderNodeSeparateXYZ"); L(tc.outputs["Generated"],sx.inputs[0]); r=N("ShaderNodeValToRGB"); el=r.color_ramp.elements; el[0].position=.0; el[0].color=(.36,.68,1,1); el[1].position=1; el[1].color=(.010,.085,.46,1); q=el.new(.45); q.color=(.075,.33,.90,1); hz=N('ShaderNodeMapRange'); hz.inputs[1].default_value=-.32; hz.inputs[2].default_value=.80; L(sx.outputs[2],hz.inputs[0]); L(hz.outputs[0],r.inputs[0]); L(sx.outputs[2],hz.inputs[0]); L(hz.outputs[0],r.inputs[0])
mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1,1,1.7); mp.inputs["Location"].default_value=F("SKY","1.3,.4,.2"); L(tc.outputs["Generated"],mp.inputs[0]); n=N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=2.9; n.inputs["Detail"].default_value=9; n.inputs["Roughness"].default_value=.52; n.inputs["Distortion"].default_value=.15; L(mp.outputs[0],n.inputs[0]); c1=N("ShaderNodeMapRange"); c1.interpolation_type="SMOOTHSTEP"; c1.inputs[1].default_value=.51; c1.inputs[2].default_value=.61; c1.inputs[4].default_value=.96; L(n.outputs[0],c1.inputs[0]); mx=N("ShaderNodeMix"); mx.data_type="RGBA"; L(c1.outputs[0],mx.inputs[0]); L(r.outputs[0],mx.inputs[6]); r2=N('ShaderNodeValToRGB'); q=r2.color_ramp.elements; q[0].color=(1.5,1.48,1.5,1); q[1].position=1; q[1].color=(1.3,1.36,1.5,1); L(hz.outputs[0],r2.inputs[0]); L(r2.outputs[0],mx.inputs[7]); L(mx.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=float(E_('SKYB','.85'))
sl=bpy.data.lights.new("Sun","SUN"); sl.energy=4.4; sl.angle=.03; sl.color=(1,.94,.86); so=bpy.data.objects.new("Sun",sl); link(so); so.rotation_euler=V(F("SUN","-.35,-.75,.75")).to_track_quat("Z","Y").to_euler()
def area(name,at,to,e_,size,col): d=bpy.data.lights.new(name,"AREA"); d.energy=e_; d.size=size; d.color=col; o=bpy.data.objects.new(name,d); link(o); o.location=at; o.rotation_euler=(to-o.location).to_track_quat("-Z","Y").to_euler()
M_=(P1+P2)/2; area("fill",-right*.9-upv*.5+back*.4,M_,7,1.4,(.85,.90,1)); area("edge",M_+LOOK*.7+right*.7+upv*.9,M_,26,.8,(1,.92,.82))
# ---------------------------------------------------------------- picture
cam=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); link(cam); sc.camera=cam; cam.rotation_euler=view.to_euler(); cam.data.clip_start=.03; cam.data.angle=2*math.atan(T); cam.data.dof.use_dof=True; cam.data.dof.focus_distance=float(E_("FOCUS",".50")); cam.data.dof.aperture_fstop=float(E_("FSTOP","14"))
rr=sc.render; rr.resolution_x=rr.resolution_y=width; rr.resolution_percentage=100; rr.engine="CYCLES"; c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=6; c.transparent_max_bounces=8; c.sample_clamp_indirect=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.02
vl=sc.view_layers[0]; vl.use_pass_mist=vl.use_pass_ambient_occlusion=True; w.mist_settings.start=22; w.mist_settings.depth=600; w.mist_settings.falloff="LINEAR"; w.light_settings.distance=.10
rr.image_settings.file_format="OPEN_EXR_MULTILAYER"; rr.image_settings.color_depth="16"; rr.filepath=OUT; bpy.ops.render.render(write_still=True)
