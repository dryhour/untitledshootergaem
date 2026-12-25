"""Quick grey pictures (material colours):  blender -b work.blend --python look.py -- outdir hi|lo [names]"""
import bpy,sys,math; from mathutils import Vector
S=3.483333
def run(out,want=(),scale=1/S):
    sc=bpy.context.scene; sc.render.engine="BLENDER_WORKBENCH"; sh=sc.display.shading; sh.light="STUDIO"; sh.color_type="MATERIAL"; sh.show_cavity=True; sh.cavity_type="BOTH"; sc.display.render_aa="8"; sc.view_settings.view_transform="Standard"
    c=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=70; c.data.clip_start=.01
    for n,az,el,z,dist,res in(("front",0,3,3.13,14.6,(600,900)),("q",32,5,3.13,14.6,(600,900)),("side",90,3,3.13,14.6,(600,900)),("back",150,6,3.13,14.6,(600,900)),("bust",28,4,5.0,5.6,(900,900)),("bustb",160,12,5.0,5.6,(900,900)),("face",12,0,5.8,2.9,(900,900)),("faces",75,4,5.8,2.9,(900,900)),("arm",70,5,3.6,5.0,(900,900)),("legs",25,6,1.6,7.0,(900,900)),("wrist",60,5,3.35,2.6,(900,900)),("head",150,12,5.7,3.4,(900,900))):
        if want and n not in want: continue
        a,e=math.radians(az),math.radians(el); d=Vector((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); c.location=(Vector((0,0,z))+d*dist)*scale; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
        sc.render.resolution_x,sc.render.resolution_y=res; sc.render.filepath=f"{out}/j_{n}.png"; bpy.ops.render.render(write_still=True)
if __name__=="__main__": 
    a=sys.argv[sys.argv.index("--")+1:]
    for o in bpy.data.objects:
        if o.name[:2] in("hi","lo"): o.hide_render=o.name[:2]!=a[1]
    bpy.data.materials["Eye"].diffuse_color=(.25,.16,.10,1); run(a[0],a[2:])
