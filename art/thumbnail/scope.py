"""The scope thumbnail: looking down the AWPer's scope on Oilrig in the rain; Graverobber runs at us, firing, her bullets fly past outside the scope.
   nice -n 19 blender -b ../oilrig/look/rig.blend -t 4 --python scope.py -- STAGE outdir width samples
   STAGE lens: what the scope shows (lens.exr, mask.exr, then lens_plain.exr and lens_red.exr) | main: the picture, with LENS=plain|red | scope.sh runs it all
Everything of a person or gun is in metres under an empty scaled by S; the map is in studs."""
import bpy,sys,os,math,random
import numpy as np
from mathutils import Vector as V,Matrix
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); import gun,rifle,skin,pose,oil
from oil import X,Y
STAGE,OUT,width,samples=sys.argv[sys.argv.index("--")+1:][:4]; width,samples=int(width),int(samples); OUT+="/"; S=3.483333; sc=bpy.context.scene; random.seed(5); rnd=random.uniform; link=sc.collection.objects.link; up=lambda:bpy.context.view_layer.update()
oil.build(); up()
FLOOR=4.0; EYE=V((X(257),Y(452),FLOOR+1.60*S)); EN=V((X(262.5),Y(404),FLOOR)); MID=EN+V((0,0,.98*S)); LOOK=(MID-EYE).normalized()
# ---------------------------------------------------------------- people
def person(blend,name,at,face,pre="PlayerBase_"):
    with bpy.data.libraries.load(H+"../"+blend) as(s,d): d.objects=[n for n in s.objects if n=="Armature" or n.startswith(pre) or n.startswith("PlayerBase_")]
    e=bpy.data.objects.new(name,None); link(e); [link(o) for o in d.objects]; ao=next(o for o in d.objects if o.type=="ARMATURE"); ms=[o for o in d.objects if o.type=="MESH"]
    for o in d.objects:
        if o.parent is None: o.parent=e
    e.location=at; e.scale=(S,)*3; e.rotation_euler=(0,0,math.atan2(face.x,-face.y)); up(); return e,ao,ms
flat=lambda v:V((v.x,v.y,0)).normalized()
ee,ea,em=person("graverobber/work.blend","Enemy",EN,Matrix.Rotation(math.radians(-14),3,"Z")@flat(EYE-EN),"lo|"); skin.paint(em,"graverobber","Graverobber",1.0,1.05); q=pose.Pose(ea)
# running at us: leaning in, left leg driving forward, right pushing off, rifle at her shoulder's height but low enough to show the mask
q.move("pelvis",(0,-.02,.92)); q.turn("pelvis","X",13); q.turn("pelvis","Z",-10); q.turn("spine_01","Z",6); q.turn("spine_02","X",5); q.turn("spine_02","Z",8); q.turn("spine_03","Z",8); q.turn("neck_01","X",-9); q.turn("head","X",-8); q.turn("head","Z",-8); q.turn("head","Y",5)
q.reach("thigh_l","calf_l","foot_l",(.13,-.40,.46),(.25,-1,.9),(0,-1,0)); q.turn("foot_l","X",-8); q.reach("thigh_r","calf_r","foot_r",(-.15,.50,.16),(-.2,-1,-.35),(0,-1,0)); q.turn("foot_r","X",46)
rr,rm=rifle.build(1.0); rr.parent=ee; rr.location=(-.075,-.40,1.155); rr.rotation_euler=(math.radians(3),math.radians(9),math.radians(-9)); up(); RG=ee.matrix_world.inverted()@rr.matrix_world; g=lambda x,y,z:RG@V((x,y,z)); gd=lambda x,y,z:RG.to_3x3()@V((x,y,z))
a1=q.reach("upperarm_r","lowerarm_r","hand_r",g(-.030,.120,-.045),(-1,.25,-.7),(0,1,0)); q.hand("_r",gd(.10,-.86,-.50),gd(1,0,-.1)); q.curl("_r",dict(index=(18,30,20),middle=(48,62,40),ring=(50,64,42),pinky=(52,66,42)),(10,20,20))
a2=q.reach("upperarm_l","lowerarm_l","hand_l",g(.050,-.215,-.010),(1,.1,-.9),(0,1,0)); q.hand("_l",gd(-.55,-.80,.10),gd(.1,0,1)); q.curl("_l",(30,45,30),(-12,-8,-5)); print("ENEMY arms miss",round(a1,3),round(a2,3)); mzE=rr.matrix_world@rm
enemy=[o for o in sc.objects if o.parent in(ea,rr)]
# ---------------------------------------------------------------- the player: Jumper's arms, the AWPer, a bigger eyepiece
CANT=math.radians(float(os.environ.get("CANT","-16"))); view=LOOK.to_track_quat("-Z","Y").to_matrix(); right,upv,back=[view@V(a) for a in((1,0,0),(0,1,0),(0,0,1))]
ROLL=math.radians(-3); D_,SX,SY=[float(v) for v in os.environ.get("SCOPE",".180,.004,.012").split(",")]        # the eyepiece: how far from the eye, where from the middle of the picture (metres)
def gunframe(): 
    """gun space (muzzle -Y, up Z, right -X) into the world: the eyepiece in front of the eye, the barrel a little to the left"""
    R=Matrix((-right,back,upv)).transposed()@Matrix.Rotation(CANT,3,"Y")@Matrix.Rotation(math.radians(-5),3,"Z")@Matrix.Rotation(math.radians(1.5),3,"X"); at=EYE+(right*SX+upv*SY-back*D_)*S; return Matrix.Translation(at)@R.to_4x4()@Matrix.Scale(S,4)@Matrix.Translation((0,-.058,-.125))
if STAGE=="main":
    root=gun.build(); [setattr(o,"hide_render",True) for o in root.children if o.name in("AWPer cheek","AWPer butt")]; [setattr(o.material_slots[0],"material",bpy.data.materials["Gun black"]) for o in root.children if o.name.startswith("AWPer bolt")]; root.matrix_world=gunframe(); up(); GW=root.matrix_world
    je,ja,jm=person("jumper/jumper.blend","Player",EYE,flat(LOOK)); skin.paint(jm,"jumper","Jumper"); p=pose.Pose(ja); eye=p.at("head")+V((0,-.09,.07))
    # his body hangs under the eye; only the arms are seen
    je.matrix_world=Matrix.Translation(EYE+flat(LOOK)*-.02*S)@Matrix.Rotation(math.atan2(LOOK.x,-LOOK.y),4,"Z")@Matrix.Scale(S,4)@Matrix.Translation(-eye); up(); IG=je.matrix_world.inverted()@GW; G=lambda x,y,z:IG@V((x,y,z)); D=lambda x,y,z:(IG.to_3x3()@V((x,y,z)))
    for b in("_l","_r"): p.turn("clavicle"+b,"Z",-14 if b=="_l" else 14)
    e1=p.reach("upperarm_r","lowerarm_r","hand_r",G(-.036,.088,-.062),(-1,.1,-.75),(0,1,0)); p.hand("_r",D(.02,-.93,-.36),D(1,0,-.12)); p.curl("_r",dict(index=(22,30,18),middle=(48,62,40),ring=(50,64,42),pinky=(52,66,42)),(10,20,20))
    e2=p.reach("upperarm_l","lowerarm_l","hand_l",G(.050,-.095,-.058),(1,.1,-.75),(0,1,0)); p.hand("_l",D(-.55,-.82,.10),D(.05,-.05,1)); p.curl("_l",(34,48,32),(-12,-8,-5)); print("PLAYER arms miss",round(e1,3),round(e2,3))
    [setattr(o,"hide_render",True) for o in jm if o.name.startswith(("PlayerBase_Head","PlayerBase_Glow","PlayerBase_Trousers","PlayerBase_Boots","p."))]
    # eyepiece: rubber ring, bevel inside, the lens with the magnified picture; a tall turret over it
    def ring(name,rows,m,n=96):
        vs=[(r*math.sin(2*math.pi*i/n),y,.125+r*math.cos(2*math.pi*i/n)) for y,r in rows for i in range(n)]; fs=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for k in range(len(rows)-1) for i in range(n)]
        me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); [setattr(f,"use_smooth",True) for f in me.polygons]; me.materials.append(m); o=bpy.data.objects.new(name,me); link(o); o.parent=root; o.location.y=.022; b=o.modifiers.new("b","BEVEL"); b.width=.0012; b.segments=3; b.limit_method="ANGLE"; b.angle_limit=math.radians(25); return o
    rub=gun.mat("Eyepiece",(.022,.024,.028),.36,.25,Coat_Weight=.6,Coat_Roughness=.15); inn=gun.mat("Eyepiece inside",(.004,.004,.005),.6)
    ring("eyepiece",[(-.060,.036),(-.050,.052),(-.040,.0575),(-.010,.0575),(-.008,.0555),(-.002,.0555),(0,.0585),(.030,.0585),(.034,.0570),(.036,.0560),(.036,.0545),(.033,.0530)],rub); ring("inside",[(.033,.0530),(.020,.0522),(.004,.0516)],inn)
    [ring("knurl",[(-.036+.0055*k,.0578),(-.0345+.0055*k,.0590),(-.0330+.0055*k,.0578)],rub) for k in range(5)]
    n=96; me=bpy.data.meshes.new("lens"); R_=.0528; me.from_pydata([(R_*math.sin(2*math.pi*i/n),.0315,.125+R_*math.cos(2*math.pi*i/n)) for i in range(n)],[],[tuple(range(n))]); uv=me.uv_layers.new()
    up(); toe=(GW.to_3x3().inverted()@(view@Matrix.Rotation(ROLL,3,"Z")@V((0,1,0)))); tl=math.atan2(-toe.x,toe.z); ct_,st_=math.cos(tl),math.sin(tl)      # the picture stays upright however the gun is turned
    for l,k in zip(uv.data,me.loops): v=me.vertices[k.vertex_index].co; x_,z_=-v.x/R_/2,(v.z-.125)/R_/2; l.uv=(.5+x_*ct_-z_*st_,.5+x_*st_+z_*ct_)
    lm=bpy.data.materials.new("Lens view"); lm.use_nodes=True; t=lm.node_tree; t.nodes.clear(); im=t.nodes.new("ShaderNodeTexImage"); im.image=bpy.data.images.load(OUT+"lens_"+os.environ.get("LENS","plain")+".exr"); im.image.colorspace_settings.name="Linear Rec.709"; im.interpolation="Cubic"; e=t.nodes.new("ShaderNodeEmission"); e.inputs[1].default_value=1.6; t.links.new(im.outputs[0],e.inputs[0]); gl=t.nodes.new("ShaderNodeBsdfGlossy"); gl.inputs["Roughness"].default_value=.04; mx=t.nodes.new("ShaderNodeMixShader"); mx.inputs[0].default_value=0; t.links.new(e.outputs[0],mx.inputs[1]); t.links.new(gl.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); me.materials.append(lm); o=bpy.data.objects.new("lens",me); link(o); o.parent=root; o.location.y=.022; lens_o=o; o.visible_diffuse=False
    def drum(r,z0,z1,y,m):
        import bmesh; bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=40,radius1=r,radius2=r,depth=z1-z0,matrix=Matrix.Translation((0,y,(z0+z1)/2))); me=bpy.data.meshes.new("drum"); bm.to_mesh(me); bm.free(); me.materials.append(m); o=bpy.data.objects.new("drum",me); link(o); o.parent=root; b=o.modifiers.new("b","BEVEL"); b.width=.0025; b.segments=3; b.limit_method="ANGLE"; return o
    drum(.024,.165,.197,-.085,rub); drum(.0275,.195,.214,-.085,rub); [drum(.0278,.198+.0045*k,.1995+.0045*k,-.085,inn) for k in range(3)]
    up()
# ---------------------------------------------------------------- the storm: sky, light, lightning
w=bpy.data.worlds.new("Storm"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; tc=t.nodes.new("ShaderNodeTexCoord"); mp=t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1.5,1.5,4.2); t.links.new(tc.outputs["Generated"],mp.inputs[0]); n=t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=2.1; n.inputs["Detail"].default_value=10; n.inputs["Roughness"].default_value=.6; n.inputs["Distortion"].default_value=.5; t.links.new(mp.outputs[0],n.inputs[0]); r=t.nodes.new("ShaderNodeValToRGB"); el=r.color_ramp.elements; el[0].position=.32; el[0].color=(.035,.055,.085,1); el[1].position=.70; el[1].color=(.42,.52,.62,1); e_=el.new(.5); e_.color=(.13,.18,.245,1); t.links.new(n.outputs[0],r.inputs[0])
sx=t.nodes.new("ShaderNodeSeparateXYZ"); t.links.new(tc.outputs["Generated"],sx.inputs[0]); hz=t.nodes.new("ShaderNodeMapRange"); hz.inputs[1].default_value=.0; hz.inputs[2].default_value=.30; hz.inputs[3].default_value=.75; hz.inputs[4].default_value=0; t.links.new(sx.outputs[2],hz.inputs[0]); mh=t.nodes.new("ShaderNodeMix"); mh.data_type="RGBA"; t.links.new(hz.outputs[0],mh.inputs[0]); t.links.new(r.outputs[0],mh.inputs[6]); mh.inputs[7].default_value=(.40,.50,.58,1); t.links.new(mh.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=.62
def lamp(kind,at,e,col,size=.3,look=None):
    d=bpy.data.lights.new("l",kind); d.energy=e; d.color=col; o=bpy.data.objects.new("l",d); link(o); o.location=at
    if kind=="AREA": d.size=size
    elif kind=="POINT": d.shadow_soft_size=size
    else: d.angle=size
    if look is not None: o.rotation_euler=(V(look)-V(at)).to_track_quat("-Z","Y").to_euler()
    return o
lamp("SUN",(-.75,-.45,.65),1.15,(.80,.90,1),.12,(0,0,0))      # the break in the clouds, over the sea on the left
import json
for x,y,z,nx,ny,nz,pw,reach,warm in json.load(open(H+"../oilrig/look/lamps.json")):
    at=V((x,-z,y))
    if (at-EN).length<110: lamp("POINT",at+V((nx,-nz,ny))*1.0,900*pw,(1,.62,.30) if warm else (1,.1,.05),.5)
side=LOOK.cross(V((0,0,1))).normalized()
lamp("AREA",EN+V((0,0,8.5))-LOOK*-7-side*6,900,(.55,.78,1),4,MID); lamp("AREA",EN+V((0,0,6))+LOOK*6+side*6,800,(1,.62,.32),3,MID); lamp("AREA",MID-LOOK*9-side*4+V((0,0,3)),700,(.95,.97,1),4,MID)      # rims and a soft face light on her
lamp("POINT",mzE-LOOK*.7,160,(1,.62,.28),.25).visible_glossy=False
if STAGE=="main": lamp("AREA",EYE-LOOK*.4+(upv*.55-right*.75)*S,95,(.72,.86,1),1.2,EYE+LOOK*1.0); lamp("AREA",EYE+(-right*1.1-upv*.15)*S+LOOK*.6,80,(.66,.82,1),.7,EYE+LOOK*1.5-upv*.9); lamp("AREA",EYE+LOOK*1.2+(right*.7+upv*.25)*S,34,(1,.60,.30),.8,EYE+LOOK*1.0)
[setattr(o,"visible_glossy",False) for o in sc.objects if o.type=="LIGHT" and o.data.type!="SUN" and (o.location-EYE).length>8]      # their shine on wet deck would be hard white spots
def glow(name,col,k): m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; t.links.new(e.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m
def soft(name,col,k):
    """light that fades by the mesh's own "keep" values"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); c_=t.nodes.new("ShaderNodeAttribute"); c_.attribute_name="keep"; e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); t.links.new(c_.outputs["Fac"],mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(e.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m
def strips(name,rows,m,c_=5):
    """soft streaks that face the eye; rows of (A, B, width at A, at B, strength at A, at B)"""
    vs=[];ks=[];fs=[]; N=8
    for A,B,wa,wb,ka,kb in rows:
        x_=(B-A).cross(EYE-(A+B)/2).normalized(); b0=len(vs)
        for i in range(N+1):
            k=i/N; P=A+(B-A)*k; w_=wa+(wb-wa)*k; a_=(ka+(kb-ka)*k)*min(1,k*6,(1-k)*9)
            for j in range(c_): u=j/(c_-1)*2-1; vs.append(tuple(P+x_*w_*u/2)); ks.append(a_*(1-u*u))
        fs+=[(b0+i*c_+j,b0+i*c_+j+1,b0+(i+1)*c_+j+1,b0+(i+1)*c_+j) for i in range(N) for j in range(c_-1)]
    me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.attributes.new("keep","FLOAT","POINT").data.foreach_set("value",ks); me.materials.append(m); o=bpy.data.objects.new(name,me); link(o); o.visible_shadow=False; o.visible_diffuse=False; o.visible_glossy=False; return o
# rain: slanting with the wind from the sea; thin near us, dense far off
WIND=(side*.20+V((0,0,-1))-LOOK*.05).normalized(); FAN=math.tan(math.radians(7.6 if STAGE=="lens" else 40)); 
def rain(n,d0,d1,ln,wd,k,col=(.72,.82,.92)):
    R=[]
    for _ in range(n):
        d=d0+(d1-d0)*rnd(0,1)**.7; P=EYE+LOOK*d+right*rnd(-1,1)*d*FAN*1.05+upv*rnd(-.8,.9)*d*FAN*(1 if STAGE=="lens" else .62); L=ln*rnd(.6,1.4); R.append((P,P+WIND*L,wd*rnd(.6,1.3),wd*rnd(.6,1.3),k*rnd(.4,1),k*rnd(.5,1)))
    strips("rain",R,soft("rain",col,.95))
if STAGE=="lens": rain(70,12,24,.9,.007,.30); rain(420,26,95,1.7,.018,.24)
else: rain(150,2.2,6,.85,.0075,.42); rain(700,6,24,1.5,.018,.42); rain(1500,24,95,2.6,.05,.30)
# splashes where it hits the deck
R=[]
for _ in range(300 if STAGE=="main" else 170):
    P=EYE+LOOK*rnd(9,60)+side*rnd(-12,12) if STAGE=="main" else EN+side*rnd(-5,5)+LOOK*rnd(-9,16); P.z=FLOOR+.03
    for _ in range(4): d=(V((rnd(-1,1),rnd(-1,1),rnd(.8,2.6)))).normalized(); R.append((P+d*.03,P+d*rnd(.05,.16),.014,.006,.42,.2))
strips("splash",R,soft("splash",(.80,.88,.95),.9),3)
# lightning far out over the sea
def jag(A,B,amp,n=6):
    P=[A,B]
    for _ in range(n):
        Q=[]
        for x,y in zip(P,P[1:]): Q+=[x,(x+y)/2+V((rnd(-1,1),rnd(-1,1),rnd(-1,1)))*amp]
        P=Q+[P[-1]]; amp*=.53
    return P
def line(pts,r,m):
    c=bpy.data.curves.new("bolt","CURVE"); c.dimensions="3D"; c.bevel_depth=1; c.bevel_resolution=1; s=c.splines.new("POLY"); s.points.add(len(pts)-1); n=len(pts)-1
    for i,(b,x) in enumerate(zip(s.points,pts)): b.co=(*x,1); b.radius=r*(1-(i/n)**1.5*.7)
    c.materials.append(m); o=bpy.data.objects.new("bolt",c); link(o); o.visible_shadow=False
if STAGE=="main":
    LM=glow("lightning",(.62,.78,1),16); F0=EYE+(LOOK-right*.20+upv*.05)*900; A=F0+V((-60,0,330)); B=F0+V((60,0,-40)); P=jag(A,B,70); line(P,3.0,LM); [line(jag(P[i],P[i]+V((rnd(-150,150),0,-rnd(90,220))),26,5),1.2,LM) for i in(14,24,36,44)]
# ---------------------------------------------------------------- her shots
import fxkit
if STAGE=="lens": fxkit.flash(sc,mzE-LOOK*.25,EYE,1.15,3.0)
else:
    # where they pass, in the picture: right and up from the middle (in tangents), how far from us, how near the round itself is
    copper=fxkit.copper(); trail=soft("trail",(1,.36,.07),2.4); hot=soft("trail hot",(1,.74,.40),3.2); air=soft("trail air",(.70,.80,.90),.75)
    for tx,ty,d,size in((-.545,.225,3.1,.105),(.565,.255,2.7,.105),(-.44,-.035,5.2,.10),(.50,-.045,4.4,.10),(-.285,.335,6.5,.10),(.31,.375,7.5,.10),(.60,-.30,3.4,.10)):
        P=EYE+(LOOK+right*tx+upv*ty)*d; go=(P-mzE).normalized(); fxkit.bullet(sc,copper,P,go,size*1.25)
        T=P-go*size*1.75; L=min((T-mzE).length*.8,17); strips("air",[(T-go*L,T,.05,.24,.0,.42)],air,7); strips("trail",[(T-go*L*.85,T,.012,.075,.0,.85)],trail,7); strips("hot",[(T-go*L*.30,T,.006,.026,.0,.95)],hot,5)
    for _ in range(9):      # and some farther off, only streaks
        a_=rnd(0,6.28); tx,ty=math.cos(a_)*rnd(.42,.66),math.sin(a_)*rnd(.37,.42); P=EYE+(LOOK+right*tx+upv*ty)*rnd(9,20); go=(P-mzE).normalized(); strips("trail",[(P-go*5,P,.02,.09,.0,.9)],trail,5)
    # water on the gun, the scope and the gloves
    fxkit.beads(sc,[o for o in sc.objects if (o.parent==root and o.name not in("lens","inside")) or o.name.startswith("PlayerBase_Hands")],EYE,LOOK,620,S)
# ---------------------------------------------------------------- picture
cam=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); link(cam); sc.camera=cam; cam.location=EYE; cam.data.clip_start=.05; cam.data.clip_end=6000; cam.rotation_euler=(view@Matrix.Rotation(ROLL,3,"Z") if STAGE=="main" else (EN+V((0,0,float(os.environ.get("AIM","1.27"))*S))-EYE).to_track_quat("-Z","Y").to_matrix()).to_euler();      # the scope aims at her chest
cam.data.angle=math.radians(74 if STAGE=="main" else 12.5)
sc.render.resolution_x=width; sc.render.resolution_y=width*9//16 if STAGE=="main" else width; sc.render.resolution_percentage=100
if STAGE=="main": cam.data.dof.use_dof=True; cam.data.dof.focus_distance=2.2; cam.data.dof.aperture_fstop=7
sc.render.engine="CYCLES"; c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=5; c.transparent_max_bounces=32; c.sample_clamp_indirect=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.02
vl=sc.view_layers[0]; vl.use_pass_mist=vl.use_pass_ambient_occlusion=True; w.mist_settings.start=8; w.mist_settings.depth=260; w.mist_settings.falloff="LINEAR"; w.light_settings.distance=2.2
r_=sc.render; r_.image_settings.file_format="OPEN_EXR_MULTILAYER"; r_.image_settings.color_depth="16"
if "CROP" in os.environ: r_.use_border=True; r_.use_crop_to_border=False; r_.border_min_x,r_.border_max_x,r_.border_min_y,r_.border_max_y=[float(v) for v in os.environ["CROP"].split(",")]
if STAGE=="main":
    from bpy_extras.object_utils import world_to_camera_view as wcv; up(); c_=wcv(sc,cam,lens_o.matrix_world@(sum((v.co for v in lens_o.data.vertices),V())/len(lens_o.data.vertices))); print('SIGHT at',round(c_.x,5),round(1-c_.y,5)); q_=[wcv(sc,cam,lens_o.matrix_world@v.co) for v in lens_o.data.vertices]; print("LENS box",*[round(v,4) for v in(min(a.x for a in q_),max(a.x for a in q_),min(a.y for a in q_),max(a.y for a in q_))])
if STAGE=="main" and len(sys.argv)>0 and "SAVE" in os.environ: bpy.ops.wm.save_as_mainfile(filepath=os.environ["SAVE"],copy=True)
r_.filepath=OUT+("lens_raw.exr" if STAGE=="lens" else "main_"+os.environ.get("LENS","plain")+".exr"); bpy.ops.render.render(write_still=True)
if STAGE=="lens":
    # her shape alone, for the outline
    [setattr(o,"hide_render",o not in enemy) for o in sc.objects if o.type in("MESH","CURVE")]; r_.film_transparent=True; c.samples=8; c.use_denoising=False; r_.image_settings.file_format="PNG"; r_.image_settings.color_mode="RGBA"; r_.filepath=OUT+"mask.png"; bpy.ops.render.render(write_still=True)
    import lensart; lensart.make(OUT)
