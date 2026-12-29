"""portrait.py's picture (same camera, same lights) from a finished .fbx and its baked pictures, for an agent whose .blend this Blender can't open:
  blender -b --factory-startup --python portrait_fbx.py -- ../reaper/out/Reaper_Game.fbx reaper Reaper size samples threads out.png [key=value ...]"""
import bpy,sys,os,math; from mathutils import Vector,Matrix
A=os.path.dirname(os.path.abspath(__file__))+"/../"; a=sys.argv[sys.argv.index("--")+1:]; fbx,folder,name,size,smp,thr,dst=a[:7]; sys.path.insert(0,A+"thumbnail"); import skin
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=fbx); sc=bpy.context.scene; S=3.483333; ms=[o for o in bpy.data.objects if o.type=="MESH"]; skin.paint(ms,folder,name,1,1)
sc.render.engine="CYCLES"; sc.cycles.samples=int(smp); sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); r=bpy.data.materials.get(name+" painted")
o=dict(az=13,el=-1,z=5.72,x=0,dist=1.05,gaze=0,exp=.15,key=40,fill=9,rim=1,matte=0); o.update((k,float(v)) for k,v in(i.split("=") for i in a[7:]))
src=open(A+"icons/portrait.py").read(); src=src[src.index('if o["matte"]'):].replace('bpy.data.materials["Skin"]',"r"); exec(compile(src,"portrait","exec"))
