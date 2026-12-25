"""Her head from close by, mouth shut and open, painted:  blender -b graverobber.blend --python near.py -- outdir"""
import bpy,sys,os,math; H=os.path.dirname(os.path.abspath(__file__))+"/"; out=sys.argv[-1]; exec(open(H+"shots.py").read().split("def shot")[0].replace("want=a[1:]","want=[]")); from mathutils import Vector as V
sys.path.insert(0,H+"../agents"); import mouth; ao=bpy.data.objects["Armature"]; sc.render.resolution_x=sc.render.resolution_y=700
for i,(az,el,z,dist,deg) in enumerate(((0,0,5.80,1.9,0),(-30,8,5.80,1.9,0),(0,-3,5.62,1.3,18),(28,4,5.62,1.3,18),(60,0,5.75,2.4,18),(0,14,5.62,1.3,10))):
    mouth.open_mouth(ao,deg)
    for s,b in((1,"eye_l"),(1,"eye_r")): p=ao.pose.bones[b]; p.rotation_mode="XYZ"; p.rotation_euler=(0,0,math.radians(20 if i==1 else 0))
    a,e=math.radians(az),math.radians(el); d=V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); c.data.clip_start=.01; c.location=V((0,-.2/S,z/S))+d*dist/S; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); sc.render.filepath=f"{out}/n_{i}.png"; bpy.ops.render.render(write_still=True)
