"""Operator picture: B site on Oilrig in the storm. Sailor stands with his drone afloat over his palm, his Water Wall coming down behind him.
blender -b ../oilrig/look/rig.blend --python op_sailor.py -- out.exr width samples      (op_sailor.sh does it all)
Places are metres as the eye sees them: right, ahead (, up). Bodies are posed in metres, facing -Y, up Z, their left +X."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
from storm import *
import water
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); rad=math.radians
rig(); w=sky(float(E_("SKYK",".62")))
ex,ey,eh,yaw,pit,roll,fov=num("EYE","895,300,.98,167,9,0,52"); eye=Eye(X(ex),Y(ey),eh,yaw,pit,roll,fov); at,toE,Z0=eye.at,eye.to,eye.Z0; SP=at(*num("SAI",".22,2.12")); print("FLOOR",round(ground(SP,Z0+3)-Z0,2))
# ---------------------------------------------------------------- Sailor: as the game has him hold it, right palm up in front of him with the drone afloat over it
se,sa,sm=person("water/sailor.blend","Sailor",SP,turned(eye.P-SP,float(E_("FACE","-26")))); skin.paint(sm,"water","Sailor",1.08,1.2); p=pose.Pose(sa); tw=float(E_("TWIST","8"))
p.move("pelvis",(.015,0,.905)); p.turn("pelvis","Y",-2); [p.turn(b,"Z",tw/3) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","Y",2.5); hz_,hx_,hy_=num("HEAD","12,4,3"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_*.4); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_*.6); p.turn("head","Y",hy_)
p.reach("thigh_l","calf_l","foot_l",(.15,.06,.095),(.30,-1,0),(0,-1,0)); p.turn("foot_l","Z",16); p.reach("thigh_r","calf_r","foot_r",(-.13,-.12,.095),(-.15,-1,0),(0,-1,0)); p.turn("foot_r","Z",-8)
print("right arm misses",round(p.reach("upperarm_r","lowerarm_r","hand_r",p.at("upperarm_r")+V(num("PALM","-.12,-.36,-.25")),num("RELB","-.45,.5,-.9"),(0,1,0)),3)); p.hand("_r",num("RF","-.35,-.92,-.06"),num("RN",".04,-.10,1")); p.curl("_r",dict(index=(4,10,8),middle=(8,14,9),ring=(12,18,10),pinky=(16,22,12)),(-12,0,4))
print("left arm misses",round(p.reach("upperarm_l","lowerarm_l","hand_l",p.at("upperarm_l")+V(num("REST",".125,-.05,-.505")),(.5,1,0),(0,1,0)),3)); p.hand("_l",num("TF","-.02,-.16,-1"),num("TN","-1,.25,0")); p.curl("_l",dict(index=(14,24,14),middle=(20,30,18),ring=(26,34,20),pinky=(30,38,22)),(4,8,8))
RW=lambda b:sa.matrix_world@p.at(b); hd=RW("head"); ch=RW("spine_03"); palm=(RW("middle_01_r")+RW("hand_r"))/2
people=[o for o in sc.objects if o.type=="MESH" and o not in MAP]
if E_("VIEW"): v=num("VIEW",""); q_=dict(s=hd,r=RW("hand_r"),p=palm)[E_("OF","s")]; eye.look(q_+V(v[:3])*S,q_,v[3])
# ---------------------------------------------------------------- the Water Wall: its line, from one side of the picture to the other; and the drone
a=num("WALLA","-4.2,4.1"); b=num("WALLB","4.4,4.0,2.45"); A,B=at(*a),at(*b[:2]); TOP=Z0+b[2]*S; run=(B-A).normalized(); side=V((run.y,-run.x,0)); side=side if side.dot(eye.f)<0 else -side      # side: toward us
with bpy.data.libraries.load(H+"../gadgets/air.blend") as(s0,d0): d0.objects=["WaterDrone","Propeller"]
dr,pr=d0.objects; T_=H+"../gadgets/tex/WaterDrone_"; dm=bpy.data.materials.new("Drone"); dm.use_nodes=True; t=dm.node_tree; b_=t.nodes["Principled BSDF"]
def img(k,cs): n=t.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(T_+k+".png",check_existing=True); n.image.colorspace_settings.name=cs; return n.outputs[0]
t.links.new(img("Color","sRGB"),b_.inputs["Base Color"]); t.links.new(img("Rough","Non-Color"),b_.inputs["Roughness"]); t.links.new(img("Metal","Non-Color"),b_.inputs["Metallic"]); n=t.nodes.new("ShaderNodeNormalMap"); t.links.new(img("Normal","Non-Color"),n.inputs["Color"]); t.links.new(n.outputs[0],b_.inputs["Normal"]); t.links.new(img("Glow","sRGB"),b_.inputs["Emission Color"]); b_.inputs["Emission Strength"].default_value=float(E_("DGLOW","16"))
link(dr); dr.data.materials.clear(); dr.data.materials.append(dm); dr.data.polygons.foreach_set("material_index",np.zeros(len(dr.data.polygons),np.int32)); DS=float(E_("DRONE",".52")); ti=num("TILT","-8,6,0"); DP=palm+V((0,0,float(E_("OVER",".215"))*S))
RD=Matrix.Rotation(math.atan2(run.y,run.x),3,"Z")@Matrix.Rotation(rad(ti[0]),3,"Y")@Matrix.Rotation(rad(ti[1]),3,"X"); dr.matrix_world=Matrix.Translation(DP)@RD.to_4x4()@Matrix.Scale(DS,4); pm=bpy.data.materials.new("Blades"); pm.use_nodes=True; pm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.02,.022,.026,1)
bl=bpy.data.materials.new("Blade blur"); bl.use_nodes=True; t=bl.node_tree; o_=next(n for n in t.nodes if n.type=="OUTPUT_MATERIAL"); tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); mx.inputs[0].default_value=.17; t.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.25,.30,.34,1); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(t.nodes["Principled BSDF"].outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],o_.inputs[0])
pr.data.materials.clear(); pr.data.materials.append(bl); pr.data.polygons.foreach_set("material_index",np.zeros(len(pr.data.polygons),np.int32)); drone=[dr]
for k in range(6):
    for j in range(5):      # each blade five times over the arc it sweeps while the picture is taken
        o=bpy.data.objects.new("Propeller",pr.data); link(o); o.matrix_world=dr.matrix_world@Matrix.Translation((1.43*math.cos(k*math.pi/3),1.43*math.sin(k*math.pi/3),.205+j*.001))@Matrix.Rotation(k*1.1+j*.11,4,"Z"); drone.append(o)
if not E_("NOFX"):
    F1,F2=water.falling("Water front",1.0,0,-.02),water.falling("Water back",.85,5.3,-.05); LAG=float(E_("LAG",".75"))
    water.curtain(A,B,TOP,Z0,F1,side,.05,LAG,.085,None,1,.12); water.curtain(A,B-run*.05*S,TOP,Z0,F2,side,-.10,LAG*1.15,.10,None,2,-.08); water.curtain(A,B-run*.08*S,TOP,Z0,F2,side,-.26,LAG*1.3,.12,None,3,-.12)
    # spray: off the foot of it, torn from its face
    random.seed(11); D=[]; L_=(B-A).length; gs=random.gauss
    def add(P,v,t,r):
        P,v=water.thrown(P,v,t)
        if P.z>Z0+r*S*1.5 and (P-eye.P).length>1.0*S: D.append((P,v,r))
    size=lambda a=.0022,b=.0085:a+(b-a)*rnd(0,1)**2.6
    for _ in range(int(4200*float(E_("SPRAY","1")))): s=rnd(.1,1)*L_-LAG*S; add(A+run*s+side*rnd(-.10,.18)*S,run*gs(0,.55)+side*gs(.55,1.0)+V((0,0,rnd(.4,4.9))),rnd(.02,.80),size(.002,.0085))
    for _ in range(3200): v=rnd(0,1)**.8; s=rnd(0,1)*L_-LAG*math.sqrt(v)*S; P=A+run*s+side*(gs(.12,.10)+.1*v)*S; P.z=TOP-(TOP-Z0)*v; D.append((P,V((0,0,-1.5-5.5*math.sqrt(v)))+side*rnd(0,.6),size(.002,.0065)))
    for b in("head","upperarm_l","upperarm_r","lowerarm_l","lowerarm_r","hand_l"):      # and running off Sailor
        for _ in range(16): add(RW(b)+V((gs(0,.05),gs(0,.05),rnd(.0,.12)))*S,V((gs(0,.5),gs(0,.5),rnd(.2,1.4))),rnd(.02,.2),size(.0015,.0045))
    dm_=water.drop_mat(); water.spray(D,dm_); print("drops",len(D))
    if not E_("NOMIST"): water.mist(A,B-run*LAG*.6*S,Z0,float(E_("MISTH","1.7")),1.0,float(E_("MISTK","1.1")))
    fa_=math.tan(rad(fov/2)); vf=(eye.cam.matrix_world.to_3x3()@V((0,0,-1))).normalized(); vu=(eye.cam.matrix_world.to_3x3()@V((0,1,0))).normalized()
    if not E_("NORAIN"): rain(eye.P,eye.r,vu,vf,fa_,2.0*S,float(E_("RAIN",".13"))); drops([at(rnd(-3,3),rnd(2,11),.02) for _ in range(260)],eye.P)
skin.real([o for o in people if o not in drone],S)
nm=bpy.data.collections.new("Not the map"); [nm.objects.link(o) for o in sc.objects if o.type in("MESH","CURVE") and o not in MAP]
wa=bpy.data.collections.new("The water"); [wa.objects.link(o) for o in sc.objects if o.name.startswith(("curtain","spray","mist","bolt"))]
pc=bpy.data.collections.new("Sailor alone"); [pc.objects.link(o) for o in people if o not in drone]; dc=bpy.data.collections.new("The drone"); [dc.objects.link(o) for o in drone]
# ---------------------------------------------------------------- light: a cold break in the clouds behind the water, a warm deck lamp on Sailor
lamps(SP,230); lamp("SUN",(0,0,60),float(E_("SUNK","2.6")),(.80,.90,1),look=V((0,0,60))+V(num("SUN",".75,.45,-.65")))
def on(c,q_,p_,e,col,size): o=lamp("AREA",p_,e,col,size,q_); o.light_linking.receiver_collection=c; return o
mid=(A+B)/2+V((0,0,1.3*S))
on(wa,mid,mid-side*2.6*S+V((0,0,1.6*S)),float(E_("WBACK","2700")),(.70,.90,1),3.5); on(wa,mid,mid+side*2.2*S-run*2.2*S+V((0,0,1.9*S)),float(E_("WFRONT","1000")),(.88,.95,1),1.6); on(wa,mid,mid+side*1.7*S+run*2.4*S+V((0,0,.6*S)),float(E_("WEDGE","360")),(.90,.96,1),1.2); on(wa,mid+run*1.8*S,mid+run*2.2*S-side*1.6*S+V((0,0,.5*S)),float(E_("WEDGEB","260")),(.80,.94,1),1.0)
on(pc,ch,ch+toE(ch)*1.4*S+eye.r*.65*S+V((0,0,.75*S)),float(E_("KEY","760")),(1,.90,.80),1.0); on(pc,ch,ch-toE(ch)*1.0*S-eye.r*.8*S+V((0,0,1.0*S)),float(E_("RIM","1500")),(.60,.82,1),.8); on(pc,ch,ch-toE(ch)*.9*S+eye.r*.9*S+V((0,0,.9*S)),float(E_("RIM2","900")),(.70,.88,1),.8)
on(dc,DP,DP+toE(DP)*1.4*S-V((0,0,.7*S)),float(E_("DKEY","1000")),(.90,.95,1),1.0)
for o in sc.objects:
    if o.type=="LIGHT" and o.data.type!="SUN": o.visible_glossy=o.light_linking.receiver_collection==wa
sc.cycles.volume_bounces=1; sc.cycles.transmission_bounces=4
picture(eye,OUT,width,samples,(hd-eye.P).length*1.03,float(E_("FSTOP","6")),w,[("head",hd),("palm",palm),("right hand",RW("hand_r")),("drone",DP),("knee",RW("calf_l")),("wall foot",B)])
