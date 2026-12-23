import sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, look, poses
from mathutils import Vector
part=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=H+"/PlayerBase.blend"); s=bpy.context.scene; ao=poses.ao(); out=H+"/work/"
s.render.engine="CYCLES"; s.cycles.device="CPU"; s.cycles.samples=40; s.cycles.use_denoising=True; s.render.threads_mode="FIXED"; s.render.threads=2; s.view_settings.view_transform="AgX"; s.view_settings.exposure=.35
s.render.image_settings.file_format="PNG"; w=s.world; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.32,.35,.40,1); w.node_tree.nodes["Background"].inputs[1].default_value=.75
def light(loc,e,size,c=(1,1,1)):
    l=bpy.data.lights.new("L","AREA"); l.energy=e; l.size=size; l.color=c; o=bpy.data.objects.new("L",l); s.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector((0,0,1))-Vector(loc)).to_track_quat("-Z","Y").to_euler(); o.parent=RIG
RIG=bpy.data.objects.new("LR",None); s.collection.objects.link(RIG)
light((-2.4,-3,3),190,1.6,(1,.96,.9)); light((3,-1.6,1.8),60,2.2,(.85,.92,1)); light((1.2,3,2.8),170,1.2)
bpy.ops.mesh.primitive_plane_add(size=400); g=bpy.context.object; m=bpy.data.materials.new("floor"); m.use_nodes=True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.16,.17,.18,1); m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value=.9; g.data.materials.append(m)
ao.hide_render=True; R=(480,720)
def pose(n):
    if isinstance(n,tuple): ao.animation_data.action=bpy.data.actions[n[0]]; s.frame_set(n[1]); g.location.z=0
    else:
        ao.animation_data.action=None; poses.clear()
        if n: getattr(poses,n)()
        bpy.context.view_layer.update(); b=bpy.data.objects['PlayerBase_Boots'].evaluated_get(bpy.context.evaluated_depsgraph_get()); g.location.z=min(v.co.z for v in b.data.vertices)
    bpy.context.view_layer.update()
V={"1":[("front",None,0,9,0.9,2.12),("three",None,38,9,0.9,2.12)],"2":[("back",None,180,9,0.9,2.12),("run",("QA_Run",3),62,9,.92,2.2)],"3":[("crouch","crouch",40,10,.80,1.9),("rifle","rifle",32,9,.92,2.12)]}
for n,p,az,el,z,o in V[part]:
    pose(p); RIG.rotation_euler=(0,0,math.radians(az)); look.shot(out+"r_"+n+".png",(0,0,z),az,el,ortho=o,res=R)
