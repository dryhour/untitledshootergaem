"""Her picture for the menus: ../icons/portrait.py's camera and lamps on the fine model of work.blend.  blender -b work.blend --python portrait.py -- size samples threads out.png [key=value ...]"""
import bpy,os
P=os.path.join(os.path.dirname(os.path.dirname(bpy.data.filepath)),"icons/portrait.py")
for o in bpy.data.objects:
    if o.name.startswith("lo|") or "Mouth" in o.name: o.hide_render=True      # (her mouth is shut)
exec(compile(open(P).read(),P,"exec"),globals())
