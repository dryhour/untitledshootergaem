"""Operator picture: mid on Nuked Town at dusk. Graverobber stands with the skull on her palm, her Coffin wall breaking out of the street behind her.
blender -b ../towers/towers.blend --python op_graverobber.py -- out.exr width samples      (op_graverobber.sh does it all)
Places are metres as the eye sees them: right, ahead (, up). Bodies are posed in metres, facing -Y, up Z, their left +X."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from opkit import *
import op_graverobber_coffin as cof, water, flames
from mathutils.bvhtree import BVHTree
OUT,width,samples=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]); rad=math.radians; town(); w=dusk(float(E_("SKYK",".62")))
for e in next(n for n in w.node_tree.nodes if n.type=="VALTORGB").color_ramp.elements: e.position=min(1,e.position*float(E_("SKYG","2.1")))      # the glow of the sunset stands higher
ex,ey,eh,yaw,pit,roll,fov=num("EYE","12,235,1.30,100,-1.2,0,58"); eye=Eye(ex,ey,eh,yaw,pit,roll,fov); at,toE,Z0=eye.at,eye.to,eye.Z0; GP=at(*num("GRA","-.10,2.40")); print("FLOOR",round(ground(GP,Z0+3)-Z0,2))
# ---------------------------------------------------------------- Graverobber, as the game has her hold it: right palm up in front of her, the skull on it
ge,ga,gm=person("graverobber/out/Graverobber_Game.fbx","Graverobber",GP,turned(eye.P-GP,float(E_("FACE","-18")))); skin.paint(gm,"graverobber","Graverobber",1.04,float(E_("VAL","1.0")))
im=bpy.data.images["Graverobber_Normal.png"]; a=np.empty(len(im.pixels),np.float32); im.pixels.foreach_get(a); a=a.reshape(-1,4); bad=a[:,2]<.5; a[bad,:3]=(.5,.5,1); im.pixels.foreach_set(a.ravel()); im.update(); im.pack(); print("normal map: turned the right way out through",int(bad.sum()),"dots")      # patches baked inside out (inner thigh, armpit) come out black
p=pose.Pose(ga); tw=float(E_("TWIST","6"))
p.move("pelvis",(.012,0,.905)); p.turn("pelvis","Y",-2); [p.turn(b,"Z",tw/3) for b in("spine_01","spine_02","spine_03")]; p.turn("spine_02","Y",2.5); hz_,hx_,hy_=num("HEAD","6,3,3"); p.turn("neck_01","Z",hz_*.4); p.turn("neck_01","X",hx_*.4); p.turn("head","Z",hz_*.6); p.turn("head","X",hx_*.6); p.turn("head","Y",hy_)
p.reach("thigh_l","calf_l","foot_l",(.15,.05,.095),(.28,-1,0),(0,-1,0)); p.turn("foot_l","Z",14); p.reach("thigh_r","calf_r","foot_r",(-.13,-.10,.095),(-.15,-1,0),(0,-1,0)); p.turn("foot_r","Z",-8)
curls=dict(index=(20,17,8),middle=(29,26,17),ring=(31,33,21),pinky=(31,33,20))      # AbilityPose.Holds.Coffin
print("left arm misses",round(p.reach("upperarm_l","lowerarm_l","hand_l",p.at("upperarm_l")+V(num("REST",".165,-.06,-.495")),(.5,1,0),(0,1,0)),3)); p.hand("_l",num("TF","-.02,-.16,-1"),num("TN","-1,.25,0")); p.curl("_l",dict(index=(14,24,14),middle=(20,30,18),ring=(26,34,20),pinky=(30,38,22)),(4,8,8)); up()
RW=lambda b:ga.matrix_world@p.at(b); hd=RW("head"); ch=RW("spine_03"); people=list(gm); MT=cof.mats(float(E_("LIGHTER","1.2")))
# the skull on her right palm, looking at us; HOLD: the hand closed round its real shape by grip.py (GRIP=1 searches again and prints it)
sk=cof.skull(MT); KS=float(E_("SKULL",".8")); sr=bpy.data.objects.new("Skull at",None); link(sr); sr.parent=ge; sr.location=p.at("upperarm_r")+V(num("PALM","-.10,-.41,-.10")); fa=num("SFACE","8,-10,3"); sr.rotation_euler=(rad(fa[1]),rad(fa[2]),rad(fa[0]))
for o in(sk,): o.parent=sr; o.matrix_parent_inverse=Matrix(); o.location=(0,0,0); o.scale=(KS/S,)*3
up(); HK=E_("HOLDK",H+"op_graverobber.json"); HR=E_("GRIP") or not os.path.exists(HK)
FD=grip.Field(sr,(-.11,-.14,-.14),(.11,.14,.10),.003) if HR or E_("CHECK") else None
if HR: K_["skull"]=grip.fit(grip.Hand(p,gm,"_r"),FD,num("HAT","-.082,.045,-.090"),num("HF",".87,-.48,-.03"),num("HN",".05,.05,1"),(20,18,10),(-20,0,0,10,12),own={g:(0,*q) for g,q in curls.items()},free=(.030,22),gap=.0012); json.dump(K_["skull"],open(HK,"w"))
K_["skull"]=json.load(open(HK)); I=ge.matrix_world.inverted()@sr.matrix_world; print("right arm misses",round(grip.put(p,"_r",lambda c:I@V(c),lambda c:I.to_3x3()@V(c),K_["skull"],num("RELB","-.7,.4,-.8")),3)); up()
if FD: print("through the skull (mm, below 0 is inside)",grip.through(gm,FD,sr.matrix_world.inverted(),"_r"))
SK=sk.matrix_world.translation.copy(); palm=(RW("middle_01_r")+RW("hand_r"))/2
# ---------------------------------------------------------------- the Coffin wall
wx,wy,wa=num("WALL_",".24,4.55,-9"); WP=at(wx,wy); W=Matrix.Translation(WP)@Matrix.Rotation(math.atan2(eye.f.y,eye.f.x)-math.pi/2+rad(wa),4,"Z"); fr=(W.to_3x3()@V((0,-1,0))); al=(W.to_3x3()@V((1,0,0)))
def seen(q): from bpy_extras.object_utils import world_to_camera_view as wcv; u=wcv(sc,eye.cam,q); return u.x,u.y
def clear(q): x,y=seen(q); return free(q,.5) and not .29<x<.69      # pieces of the wall: none beside her, where they would read as hers
def free(q,k):      # nothing thrown may touch her or hide her
    from bpy_extras.object_utils import world_to_camera_view as wcv
    d=(q.xy-GP.xy).length
    if d<.62*S or (q-eye.P).length<1.7*S: return False
    if (q-eye.P).dot(eye.f)<(GP-eye.P).dot(eye.f)+.2*S: u=wcv(sc,eye.cam,q); return not .24<u.x<.76 or q.z<Z0+.35*S
    if .75<seen(q)[0]<.95 and k<.4 and random.random()<.6: return False      # the open coffin stays easy to read
    return True
if not E_("NOFX"):
    def well(k,q):      # skulls and bones in the air left and right of her, clear of the skull in her hand and the one in the coffin
        x,y=seen(q); sx,sy=seen(SK)
        if k not in("Skull","Bone") or not(0<x<1 and .05<y<1): return 0
        if math.hypot(x-sx,(y-sy)*.56)<.11 or math.hypot(x-.84,(y-.62)*.56)<.09: return -4
        return (2.5 if k=="Skull" else 1)*(1 if .035<x<.965 and .12<y<.95 else .1)*(1.4 if y>.45 else 1)
    cof.wall(W,MT,float(E_("TIME",".74")),num("BONES",".5,.55,.6,.65,.7"),clear,lambda q:.26<seen(q)[0]<.68,well); cof.broken(W,MT,Z0); up(); cof.lumps(W,MT,int(E_("LUMPS","1700"))); cof.dirt(W,MT,Z0,free,int(E_("CLODS","1700")),L=float(E_("CLODL","2.6")))
    if not E_("NODUST"):
        A,B=WP-al*10.5,WP+al*10.5; DC=(.82,.56,.34); water.mist(A,B,Z0,float(E_("DUSTH","1.7")),1.25,float(E_("DUST",".5")),DC); water.mist(A-fr*2.6,B-fr*2.6,Z0,float(E_("DUSTB","3.1")),1.0,float(E_("DUSTK",".8")),DC,4)
if E_("HOLE"):
    a_=math.tan(rad(fov/2)); m=eye.cam.matrix_world.to_3x3(); up(); dg=bpy.context.evaluated_depsgraph_get()
    for hx,hy in zip(num("HOLE","")[::2],num("HOLE","")[1::2]):
     d_=m@V(((hx*2-1)*a_,(hy*2-1)*a_*9/16,-1)).normalized()
     for o in gm:
        e=o.evaluated_get(dg); me=e.to_mesh(); P_=[o.matrix_world@v.co for v in me.vertices]; t=BVHTree.FromPolygons(P_,[tuple(f.vertices) for f in me.polygons]); h=t.ray_cast(eye.P,d_)
        if h[0] is None: continue
        f=me.polygons[h[2]]; uv=[tuple(round(c,4) for c in me.uv_layers.active.data[l].uv) for l in f.loop_indices]; im=bpy.data.images.load(H+"../graverobber/tex/Graverobber_Color.png",check_existing=True); W_,H_=im.size; px=im.pixels; c=[sum(u[k] for u in uv)/len(uv) for k in(0,1)]; i=(int(c[1]*H_)*W_+int(c[0]*W_))*4; print("hole through",o.name,"face",h[2],"far",round(h[3]/S,3),"facing",round(h[1].dot(d_),2),"material",me.materials[f.material_index].name,"normals",[round(me.corner_normals[l].vector.dot(f.normal),2) for l in f.loop_indices],"verts",[tuple(round(c,4) for c in me.vertices[i].co) for i in f.vertices],"uv",uv,"colour",[round(v,3) for v in px[i:i+3]],W_)
    if not E_("NODUST"):      # simulated dust: rolling along its foot, and standing up behind its broken top
        row=lambda y,z:(lambda s_:V((*(W@V(((s_-.5)*27,y,0))).xy,Z0+z*S))); puffy=lambda a,b,q:(lambda s_:a+b*(.5+.5*math.sin(s_*q)))
        for nm_,y,z,a,b,q,sh,g,h in(("dust2",3.4,1.35,2.0,1.5,9,.7,2.0,.55),("dust1",2.6,1.25,1.7,1.3,13,.2,2.4,.60),("dust2",-1.5,-.02,.75,.75,17,.55,1.6,.55),("dust1",-3.0,-.02,.40,.45,23,.8,1.4,.42)): flames.wall(row(y,z),puffy(a,b,q),S,nm_,sh,1.0,y<-2,floor=.08,gain=g*float(E_("DUSTG","1")),heat=h,smoke=.10)
skin.real(gm,S)
nm=bpy.data.collections.new("Coffin"); [nm.objects.link(o) for o in sc.objects if o.type=="MESH" and o not in MAP and o not in people and o is not sk]; pc=bpy.data.collections.new("Her"); [pc.objects.link(o) for o in people+[sk]]
# ---------------------------------------------------------------- light: the last sun low behind the wall, a lamp's warm light on her
s_=num("SUN","-.45,1,.42"); lamp("SUN",(0,0,60),float(E_("SUNK","2.2")),(1,.60,.32),look=V((0,0,60))-(eye.r*s_[0]+eye.f*s_[1]+V((0,0,s_[2]))))
def on(c,q_,p_,e,col,size): o=lamp("AREA",p_,e,col,size,q_); o.light_linking.receiver_collection=c; return o
mid=WP+V((0,0,1.2*S))
on(nm,mid+al*4.8,mid+fr*2.0*S+al*1.75*S+V((0,0,1.0*S)),float(E_("WRIGHT","1000")),(1,.86,.68),.7); on(nm,mid-al*4.8,mid+fr*1.7*S-al*3.3*S+V((0,0,1.0*S)),float(E_("WLEFT","800")),(.70,.84,1),.8); on(nm,mid,mid+fr*3.2*S+V((0,0,1.5*S)),float(E_("WFRONT","25")),(1,.92,.84),2.2)
for k in(-1,1): on(nm,WP+al*k*3+fr*2.2,WP+al*k*(2.5 if k>0 else 3.4)*S+fr*.75*S+V((0,0,.45*S)),float(E_("LOWL","1100"))*(.45 if k>0 else 1),(1,.58,.26),.5)      # low along its foot, from both ends: dust, slabs and clods edged with light
for k in(-1,0,1): on(nm,mid+al*k*4,mid+al*k*6.5-fr*2.6*S+V((0,0,.9*S)),float(E_("WBACK","5200")),(1,.62,.30),1.2)      # sunset behind it: its broken top, the dust and what flies stand against that
on(pc,ch,ch+toE(ch)*1.15*S+eye.r*1.0*S+V((0,0,.65*S)),float(E_("KEY","400")),(1,.87,.72),.9); on(pc,ch,ch-toE(ch)*1.0*S-eye.r*.9*S+V((0,0,.9*S)),float(E_("RIM","1700")),(1,.66,.36),.7); on(pc,ch,ch-toE(ch)*.9*S+eye.r*.95*S+V((0,0,.8*S)),float(E_("RIM2","2300")),(.62,.80,1),.7); on(pc,hd,hd+toE(hd)*1.5*S-V((0,0,.1*S)),float(E_("FACEK","120")),(1,.94,.88),.5)
for o in sc.objects:
    if o.type=="LIGHT" and o.data.type!="SUN": o.visible_glossy=False
for b in(-1,1): o=on(pc,hd,hd+toE(hd)*.9*S+eye.r*b*1.0*S+V((0,0,.35*S)),float(E_("MASK","95")),(1,.95,.88) if b>0 else (.75,.88,1),.7); o.visible_glossy=True      # what the iron mask shines with
sc.cycles.volume_bounces=1; sc.cycles.volume_step_rate=2
see=[("head",hd),("palm",palm),("skull",SK),("right hand",RW("hand_r")),("left hand",RW("hand_l")),("knee",RW("calf_l")),("wall foot",WP),("wall top",WP+V((0,0,7.7)))]; fo=(hd-eye.P).length*1.02
if not E_("ONLY"): picture(eye,OUT,width,samples,fo,float(E_("FSTOP","5.6")),w,see)
os.environ["VIEW"]="1"      # close looks in the same run: VIEWS="name:what:right,toward us,up,degrees;..." in metres
for v in filter(None,E_("VIEWS","").split(";")):
    n_,o_,x=v.split(":"); x=[float(a) for a in x.split(",")]; q_=dict(s=hd,r=RW("hand_r"),l=RW("hand_l"),p=palm,k=SK,c=ch,w=WP+V((0,0,3.8)))[o_]; m=eye.cam.matrix_world.copy(); an=eye.cam.data.angle; eye.look(q_+(eye.r*x[0]-eye.f*x[1]+V((0,0,x[2])))*S,q_,x[3]); picture(eye,OUT[:-4]+"_"+n_+".exr",640,samples,3,5.6,w); eye.cam.matrix_world=m; eye.cam.data.angle=an
