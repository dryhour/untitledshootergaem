"""The square icon: hands, angle and gun as in the La Vida picture (cover.py), the AK in the game's Case Hardened skin and glow, sky behind.
   nice -n 19 blender -b --factory-startup -t 4 --python icon.py -- raw.exr width samples      then grade.py -- raw.exr out.png day clear      (icon.sh does both)
Metres; the camera sits at 0 and looks along +Y."""
import bpy,bmesh,sys,os,math
import numpy as np
from mathutils import Vector as V,Matrix
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); import ak,skin,pose
OUT,width,samples=sys.argv[sys.argv.index("--")+1:][:3]; width,samples=int(width),int(samples); bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; link=sc.collection.objects.link; up=lambda:bpy.context.view_layer.update(); E_=os.environ.get; F=lambda k,d:[float(v) for v in E_(k,d).split(",")]
T=.7536; PITCH=math.radians(5); LOOK=V((0,math.cos(PITCH),math.sin(PITCH))); view=LOOK.to_track_quat("-Z","Y").to_matrix(); right,upv,back=[view@V(a) for a in((1,0,0),(0,1,0),(0,0,1))]; sp=lambda x,y,d:(LOOK+right*x*T+upv*y*T*9/16)*d      # a place in the wide picture
# ---------------------------------------------------------------- the AK, corner to corner: muzzle at P1, butt at P2 (across, up, metres off)
P1=sp(-.24,.27,.82); P2=sp(.52,-1.0,.31); ax=(P1-P2).normalized(); u=(upv-ax*upv.dot(ax)).normalized(); x=u.cross(ax).normalized()      # muzzle, back of the receiver
def hardened():
    """the game's own pattern and glow map (MaterialService: Hardened), a tile every 2.19 studs, as Roblox lays it on"""
    m=bpy.data.materials.new("Case Hardened"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new; c=N("ShaderNodeTexCoord"); mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1/(2.19*.16),)*3; mp.inputs["Location"].default_value=F("SPOT",".50,.05,.85"); L(c.outputs["Object"],mp.inputs[0])
    def img(f,cs): n=N("ShaderNodeTexImage"); n.image=bpy.data.images.load(H+"hardened/"+f); n.image.colorspace_settings.name=cs; n.projection="BOX"; n.projection_blend=.15; n.interpolation="Cubic"; L(mp.outputs[0],n.inputs[0]); return n.outputs[0]
    k=img("color.png","sRGB"); hs=N("ShaderNodeHueSaturation"); hs.inputs["Saturation"].default_value=float(E_("SAT","1.15")); hs.inputs["Value"].default_value=float(E_("VAL","1.5")); L(k,hs.inputs["Color"]); L(hs.outputs[0],b.inputs["Base Color"]); L(k,b.inputs["Emission Color"]); y=N("ShaderNodeMath"); y.operation="MULTIPLY"; y.inputs[1].default_value=float(E_("GLOW","60")); L(img("glow.png","sRGB"),y.inputs[0]); L(y.outputs[0],b.inputs["Emission Strength"])
    bw=N("ShaderNodeRGBToBW"); L(k,bw.inputs[0]); bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.35; bu.inputs["Distance"].default_value=.0006; L(bw.outputs[0],bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"]); b.inputs["Metallic"].default_value=.75; b.inputs["Roughness"].default_value=.44; return m
g=ak.build(); W_=hardened(); MORE=E_("PARTS","c")
for i,o in enumerate(g.children):      # what the skin covers in the game (handguard, magazine, grip, stock), and with c the cover on top, with r the sides
    n=o.data.materials[0].name; zs=[v.co.z for v in o.data.vertices]
    if n=="AK wood" or n=="AK dark" and max(zs)-min(zs)>.10 or "c" in MORE and i==3 or "r" in MORE and i<3: o.data.materials[0]=W_
[setattr(n,'default_value',(.085,.082,.084,1)) for m in bpy.data.materials if m.name=='AK steel' for q in m.node_tree.nodes if q.type=='MIX' and q.blend_type=='MULTIPLY' for n in q.inputs if n.type=='RGBA' and not n.is_linked]
g.matrix_world=Matrix.Translation(P2)@Matrix((x,-ax,u)).transposed().to_4x4()@Matrix.Translation((0,-.262,0)); up(); GW=g.matrix_world
# ---------------------------------------------------------------- Ghost's arms
with bpy.data.libraries.load(H+"../ghost/ghost.blend") as(s,d): d.objects=[n for n in s.objects if n=="Armature" or n.startswith("PlayerBase_")]
e=bpy.data.objects.new("Ghost",None); link(e); [link(o) for o in d.objects]; ga=next(o for o in d.objects if o.type=="ARMATURE"); gm=[o for o in d.objects if o.type=="MESH"]
for o in d.objects:
    if o.parent is None: o.parent=e
up(); skin.paint(gm,"ghost","Ghost",1.05,1.15); t=bpy.data.materials["Ghost painted"].node_tree; b=t.nodes["Principled BSDF"]; z=t.nodes.new("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=420; z.inputs["Detail"].default_value=4; tc=t.nodes.new("ShaderNodeTexCoord"); t.links.new(tc.outputs["Object"],z.inputs[0]); bu=t.nodes.new("ShaderNodeBump"); bu.inputs["Strength"].default_value=.28; bu.inputs["Distance"].default_value=.0005; t.links.new(z.outputs[0],bu.inputs["Height"]); t.links.new(b.inputs["Normal"].links[0].from_socket,bu.inputs["Normal"]); t.links.new(bu.outputs[0],b.inputs["Normal"]); b.inputs["Subsurface Weight"].default_value=.06; b.inputs["Subsurface Radius"].default_value=(.012,.004,.002)
p=pose.Pose(ga); eye=p.at("head")+V((0,-.09,.07)); e.matrix_world=Matrix.Translation((0,.20,.02))@Matrix.Rotation(math.pi,4,"Z")@Matrix.Translation(-eye); up(); I=e.matrix_world.inverted()@GW; G=lambda c:I@V(c); D=lambda c:I.to_3x3()@V(c)
for b,s in(("_l",-1),("_r",1)): p.turn("clavicle"+b,"Z",s*12)
# hands closed round the gun by grip.py; GRIP=fit searches again, else the grips kept in grips.json
import grip,json; KEPT=H+"grips.json"
DO=E_("GRIP","")      # fit: both; left or right: one, the other stays
if DO or E_("CHECK"): FL=grip.Field(g,(-.075,-.25,-.10),(.075,.02,.075)); FR=grip.Field(g,(-.075,.08,-.19),(.075,.33,.05))
if DO:
    K_=json.load(open(KEPT)) if os.path.exists(KEPT) else {}
    if DO in("fit","left"): K_["left"]=grip.fit(grip.Hand(p,gm,"_l"),FL,(.050,-.055,-.058),(-.72,-.66,.10),(-.30,.05,1),(35,55,35),(0,0,0,15,15))
    if DO in("fit","right"): K_["right"]=grip.fit(grip.Hand(p,gm,"_r"),FR,F("RAT","-.060,.294,-.081"),F("RF",".159,-.960,-.22"),F("RN",".985,.132,.113"),(55,65,40),(-60,0,0,25,25),free=F("RM",".006,8"),own=dict(index=(0,8,14,10),middle=(0,50,50,42)),aim=dict(**({} if E_("OUTSIDE","1")=="1" else dict(index=np.array((-.004,.122,-.066)))),thumb=np.array(F("RT",".024,.200,-.070"))))
    json.dump(K_,open(E_("KEEP",KEPT),"w"),indent=1)
K_=json.load(open(E_("KEEP",KEPT))); a=grip.put(p,"_r",G,D,K_["right"],(-1,.25,-.8)); b=grip.put(p,"_l",G,D,K_["left"],(1,.2,-.8)); print("arms miss",round(a,3),round(b,3))
if DO or E_("CHECK"): print("through (mm, below 0 is inside): left",grip.through(gm,FL,GW.inverted(),"_l"),"right",grip.through(gm,FR,GW.inverted(),"_r"))
[setattr(o,"hide_render",True) for o in gm if any(n in o.name for n in("Head","Eye","Mouth","Trousers","Boots"))]
# ---------------------------------------------------------------- sky and light
w=bpy.data.worlds.new("Sky"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; N=t.nodes.new; L=t.links.new; tc=N("ShaderNodeTexCoord"); sx=N("ShaderNodeSeparateXYZ"); L(tc.outputs["Generated"],sx.inputs[0]); r=N("ShaderNodeValToRGB"); el=r.color_ramp.elements; el[0].position=.0; el[0].color=(.36,.68,1,1); el[1].position=1; el[1].color=(.010,.085,.46,1); q=el.new(.45); q.color=(.075,.33,.90,1); hz=N('ShaderNodeMapRange'); hz.inputs[1].default_value=-.32; hz.inputs[2].default_value=.80; L(sx.outputs[2],hz.inputs[0]); L(hz.outputs[0],r.inputs[0]); L(sx.outputs[2],hz.inputs[0]); L(hz.outputs[0],r.inputs[0])
mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1,1,1.7); mp.inputs["Location"].default_value=F("SKY","4.1,.9,.55"); L(tc.outputs["Generated"],mp.inputs[0]); n=N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=2.9; n.inputs["Detail"].default_value=9; n.inputs["Roughness"].default_value=.52; n.inputs["Distortion"].default_value=.15; L(mp.outputs[0],n.inputs[0]); c1=N("ShaderNodeMapRange"); c1.interpolation_type="SMOOTHSTEP"; c1.inputs[1].default_value=.51; c1.inputs[2].default_value=.61; c1.inputs[4].default_value=.96; L(n.outputs[0],c1.inputs[0]); mx=N("ShaderNodeMix"); mx.data_type="RGBA"; L(c1.outputs[0],mx.inputs[0]); L(r.outputs[0],mx.inputs[6]); r2=N('ShaderNodeValToRGB'); q=r2.color_ramp.elements; q[0].color=(1.5,1.48,1.5,1); q[1].position=1; q[1].color=(1.3,1.36,1.5,1); L(hz.outputs[0],r2.inputs[0]); L(r2.outputs[0],mx.inputs[7]); L(mx.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=float(E_('SKYB','.85'))
sl=bpy.data.lights.new("Sun","SUN"); sl.energy=4.2; sl.angle=.03; sl.color=(1,.94,.86); so=bpy.data.objects.new("Sun",sl); link(so); so.rotation_euler=V(F("SUN","-.16,-.72,.66")).to_track_quat("Z","Y").to_euler()
def area(name,at,to,e_,size,col): d=bpy.data.lights.new(name,"AREA"); d.energy=e_; d.size=size; d.color=col; o=bpy.data.objects.new(name,d); link(o); o.location=at; o.rotation_euler=(to-o.location).to_track_quat("-Z","Y").to_euler()
M_=P2*.45+P1*.55; area("fill",-right*1.3+upv*.7+LOOK*.1,M_,1.0,1.6,(1,.96,.92)); area("edge",LOOK*1.25+right*.75+upv*.65,M_,2.0,.7,(1,.88,.74))
# ---------------------------------------------------------------- picture
cam=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); link(cam); sc.camera=cam; cam.rotation_euler=view.to_euler(); cam.data.clip_start=.03; cx,cy,hf=F("FRAME",".045,-.045,.375"); cam.data.angle=2*math.atan(hf); cam.data.shift_x=cx/2/hf; cam.data.shift_y=cy/2/hf;      # a square cut from the wide picture: middle and half its size
cam.data.dof.use_dof=True; cam.data.dof.focus_distance=float(E_("FOCUS",".48")); cam.data.dof.aperture_fstop=float(E_("FSTOP","22"))
if E_("VIEW"): q=F("VIEW",""); cam.matrix_world=Matrix.Translation(GW@V(q[:3]))@((GW@V(q[3:6])-GW@V(q[:3])).to_track_quat("-Z","Y").to_matrix().to_4x4()); cam.data.angle=math.radians(q[6]); cam.data.shift_x=cam.data.shift_y=0; cam.data.dof.use_dof=False      # a look from elsewhere, in the gun's space
if E_("BLEND"): bpy.ops.wm.save_as_mainfile(filepath=E_("BLEND"),copy=True)
rr=sc.render; rr.resolution_x=rr.resolution_y=width; rr.resolution_percentage=100; rr.engine="CYCLES"; c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=6; c.transparent_max_bounces=8; c.sample_clamp_indirect=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.02
vl=sc.view_layers[0]; vl.use_pass_mist=vl.use_pass_ambient_occlusion=True; w.mist_settings.start=22; w.mist_settings.depth=600; w.mist_settings.falloff="LINEAR"; w.light_settings.distance=.10
rr.image_settings.file_format="OPEN_EXR_MULTILAYER"; rr.image_settings.color_depth="16"; rr.filepath=OUT; bpy.ops.render.render(write_still=True)
