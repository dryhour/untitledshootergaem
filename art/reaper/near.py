"""The face from close by, the way Studio draws it (nothing seen from behind), against magenta: any magenta inside is a gap"""
import bpy,sys,os,math; from mathutils import Vector as V
out=sys.argv[-1]; sc=bpy.context.scene; S=3.483333; sc.render.engine="BLENDER_WORKBENCH"; sh=sc.display.shading; sh.light="FLAT"; sh.color_type="MATERIAL"; sh.show_backface_culling=True; sh.background_type="WORLD"; sc.world=sc.world or bpy.data.worlds.new("w"); sc.world.color=(1,0,1); sc.render.film_transparent=False; sc.view_settings.view_transform="Standard"; bpy.data.materials["Mouth"].diffuse_color=(.3,.1,.1,1); sc.render.resolution_x=sc.render.resolution_y=700
c=bpy.data.objects.new("C",bpy.data.cameras.new("C")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=50
for i,(az,el) in enumerate(((0,3),(35,3),(0,25),(150,20),(-60,-5),(180,30))): a,e=math.radians(az),math.radians(el); d=V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); c.location=V((0,-.12/S,5.75/S))+d*2.2/S; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); sc.render.filepath=f"{out}/n_{i}.png"; bpy.ops.render.render(write_still=True)

import numpy as np; im=np.ones((1400,2100,4),np.float32)
for k in range(6): i=bpy.data.images.load(f"{out}/n_{k}.png"); i.colorspace_settings.name="Non-Color"; q=np.empty(700*700*4,np.float32); i.pixels.foreach_get(q); y,x=1-k//3,k%3; im[y*700:y*700+700,x*700:x*700+700]=q.reshape(700,700,4)
o_=bpy.data.images.new("s",2100,1400); o_.colorspace_settings.name="Non-Color"; o_.pixels.foreach_set(im.ravel()); o_.filepath_raw=out+"/J6.png"; o_.file_format="PNG"; o_.save()
