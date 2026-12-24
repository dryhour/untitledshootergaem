"""Closer than ../jumper/near.py, at the cap's rim, the glasses and the collar: magenta between him and his clothes is a gap"""
import bpy,sys,math; from mathutils import Vector as V
out=sys.argv[-1]; sc=bpy.context.scene; S=3.483333; sc.render.engine="BLENDER_WORKBENCH"; sh=sc.display.shading; sh.light="FLAT"; sh.color_type="MATERIAL"; sh.show_backface_culling=True; sc.world=bpy.data.worlds.new("W"); sc.world.color=(1,0,1); sc.view_settings.view_transform="Standard"; sc.render.resolution_x=sc.render.resolution_y=600
c=bpy.data.objects.new("C",bpy.data.cameras.new("C")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=50; c.data.clip_start=.01
for i,(az,el,z) in enumerate(((0,0,5.95),(25,-28,5.95),(-25,-28,5.95),(180,-20,5.9),(90,-25,5.95),(0,20,5.35),(60,30,5.4),(150,35,5.4))):
    a,e=math.radians(az),math.radians(el); d=V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); c.location=V((0,-.12/S,z/S))+d*1.3/S; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); sc.render.filepath=f"{out}/m_{i}.png"; bpy.ops.render.render(write_still=True)
