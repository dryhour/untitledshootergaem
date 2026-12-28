"""An agent out of their operator picture, alone on nothing, for the lobby mock-ups. The scene, pose and light are op_<name>.py's.
blender -b map.blend --python cut.py -- name Agent out.png height samples      (HEIGHT_M, MID, SWING, UPV from the environment)"""
import bpy,sys,os,math
from mathutils import Vector as V
T=os.path.abspath(os.path.dirname(__file__)+"/../thumbnail")+"/"; sys.path.insert(0,T); os.chdir(T)
name,agent,out,high,samples=sys.argv[-5:]; high,samples=int(high),int(samples); E=os.environ.get
extra=E("KEEPS","").split(",") if E("KEEPS") else []
def shoot():
    sc=bpy.context.scene; bpy.context.view_layer.update(); S=3.483333; root=bpy.data.objects[agent]
    def under(o):
        while o:
            if o==root: return True
            o=o.parent
    keep=[o for o in sc.objects if o.type in("MESH","CURVE") and (under(o) or any(o.name.startswith(x) for x in extra))]
    for o in sc.objects:
        if o.type not in("LIGHT","CAMERA") and o not in keep: o.hide_render=True
    print("KEPT",len(keep),[o.name for o in keep][:14])
    for o in sc.objects:      # the lamps that were for other things than them
        if o.type=="LIGHT" and o.data.type!="SUN":
            c=o.light_linking.receiver_collection
            if c and not any(k.name in c.objects for k in keep): o.hide_render=True
            elif (o.matrix_world.translation-root.matrix_world.translation).length>6*S: o.hide_render=True
            o.visible_camera=False
    cam=sc.camera; cam.constraints.clear(); foot=root.matrix_world.translation; mid=foot+V((0,0,float(E("MID",".93"))*S)); d=cam.matrix_world.translation-mid; d.z=0; d.normalize()
    a=math.radians(float(E("SWING","0"))); d=V((d.x*math.cos(a)-d.y*math.sin(a),d.x*math.sin(a)+d.y*math.cos(a),0)); far=4.6*S
    cam.parent=None; p=mid+d*far+V((0,0,float(E("UPV",".05"))*S)); q=(mid-p).to_track_quat("-Z","Y"); cam.matrix_world=__import__("mathutils").Matrix.Translation(p)@q.to_matrix().to_4x4()
    m=float(E("HEIGHT_M","2.0")); cam.data.sensor_fit="VERTICAL"; cam.data.angle=2*math.atan(m*S/2/far); cam.data.dof.use_dof=False; cam.data.shift_x=cam.data.shift_y=0; cam.data.clip_start=.05
    def lamp(where,e,col,size):
        l=bpy.data.lights.new("cut","AREA"); l.energy=e; l.color=col; l.size=size*S; o=bpy.data.objects.new("cut",l); sc.collection.objects.link(o); o.location=where; o.rotation_euler=(mid+V((0,0,.3*S))-where).to_track_quat("-Z","Y").to_euler()
    r=V((-d.y,d.x,0)); k=float(E("LAMP","1")); col=[float(x) for x in E("RIM","1,1,1").split(",")]
    lamp(mid+d*1.9*S+r*1.3*S+V((0,0,1.2*S)),900*k,(1,.95,.9),1.2); lamp(mid-d*1.5*S-r*1.3*S+V((0,0,1.0*S)),2200*k,col,.7); lamp(mid-d*1.5*S+r*1.3*S+V((0,0,.8*S)),1500*k,col,.7)
    rr=sc.render; rr.engine="CYCLES"; rr.use_border=False; rr.resolution_percentage=100; rr.resolution_y=high; rr.resolution_x=int(high*float(E("WIDE",".95"))); rr.film_transparent=True
    c=sc.cycles; c.samples=samples; c.use_denoising=True; c.max_bounces=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.03; c.transparent_max_bounces=16
    if sc.world and sc.world.node_tree:
        b=next((n for n in sc.world.node_tree.nodes if n.type=="BACKGROUND"),None)
        if b: b.inputs[1].default_value*=float(E("SKY",".7"))
    sc.use_nodes=False; sc.view_settings.view_transform="AgX"; sc.view_settings.look="AgX - Medium High Contrast"; sc.view_settings.exposure=float(E("EV","0"))
    rr.image_settings.file_format="PNG"; rr.image_settings.color_mode="RGBA"; rr.image_settings.color_depth="8"; rr.filepath=out; bpy.ops.render.render(write_still=True)
import opkit
class Done(Exception): pass
def stop(*a,**k): raise Done      # what comes after the picture isn't wanted (Zemlya's hides her)
opkit.picture=stop
src=open(T+f"op_{name}.py").read()
if name=="jumper": src=src[:src.index("rr=sc.render; rr.resolution_x")]
sys.argv=["blender","--","/tmp/none.exr","1920","1"]
try: exec(compile(src,T+f"op_{name}.py","exec"),{"__name__":"__main__","__file__":T+f"op_{name}.py"})
except Done: pass
shoot()
