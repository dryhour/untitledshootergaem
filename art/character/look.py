"""Shared preview renders (Workbench: quick and light on the Mac)."""
import bpy, math, mathutils
def scene(res=(700,900), bg=(.32,.33,.35)):
    s=bpy.context.scene; s.render.engine="BLENDER_WORKBENCH"; s.render.resolution_x,s.render.resolution_y=res
    s.render.image_settings.file_format="PNG"; d=s.display.shading; d.light="STUDIO"; d.color_type="MATERIAL"
    d.show_cavity=True; d.cavity_type="BOTH"; d.curvature_ridge_factor=.6; d.curvature_valley_factor=1; d.show_shadows=False
    s.display.render_aa="8"; s.view_settings.view_transform="Standard"
    s.world=s.world or bpy.data.worlds.new("W"); s.world.color=bg; d.background_type="WORLD"
    return s
def shot(path,at,az,el=0,ortho=2.0,res=None):
    s=bpy.context.scene
    if res: s.render.resolution_x,s.render.resolution_y=res
    c=bpy.data.objects.get("Cam")
    if not c: c=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); s.collection.objects.link(c)
    c.data.type="ORTHO"; c.data.ortho_scale=ortho; c.data.clip_start=.01; c.data.clip_end=50; s.camera=c
    a,e=math.radians(az),math.radians(el); d=mathutils.Vector((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e)))
    c.location=mathutils.Vector(at)+d*5; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
    s.render.filepath=path; bpy.ops.render.render(write_still=True)
def sheet(paths,out,cols):
    import numpy as np
    A=[]
    for p in paths:
        i=bpy.data.images.load(p); w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); A.append(a.reshape(h,w,4)); bpy.data.images.remove(i)
    h=max(a.shape[0] for a in A); w=max(a.shape[1] for a in A); rows=-(-len(A)//cols); S=np.ones((h*rows,w*cols,4),np.float32)
    for k,a in enumerate(A):
        r,c=divmod(k,cols); y=(rows-1-r)*h; S[y:y+a.shape[0],c*w:c*w+a.shape[1]]=a
    i=bpy.data.images.new("sheet",w*cols,h*rows); i.pixels.foreach_set(S.ravel()); i.filepath_raw=out; i.file_format="PNG"; i.save()
