"""One light agent:  blender -b <its .blend> --python make.py -- Name [budget]      -> <folder>/<blend>_lite.blend
The mouth first (mouth.py), then fewer triangles (lite.py)."""
import bpy,sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import mouth,lite,agents,importlib
a=sys.argv[sys.argv.index("--")+1:]; n=a[0]; budget=int(a[1]) if len(a)>1 else 9700; d,f,pre,cloth,prot=agents.A[n]; ao=bpy.data.objects["Armature"]
for o in list(bpy.data.objects):
    if o.type=="MESH" and not o.name.startswith("PlayerBase_"): bpy.data.objects.remove(o)      # (empty leavings)
fix=importlib.import_module("fix_"+n.lower()) if os.path.exists(f"{H}/fix_{n.lower()}.py") else None
if fix and hasattr(fix,"before"): fix.before(ao,agents)
if n=="Jumper": mouth.masked(bpy.data.objects["PlayerBase_Head"],ao,("Skin","Mask"))
elif n!="Robot": mouth.add(bpy.data.objects["PlayerBase_Head"],ao,cloth=cloth)
if fix and hasattr(fix,"mouthed"): fix.mouthed(ao,agents)
if n!="Robot": print("LITE neck tucked in",lite.tuck(bpy.data.objects["PlayerBase_Head"],[bpy.data.objects["PlayerBase_Shirt"]],ao))
OB=[o for o in bpy.data.objects if o.type=="MESH"]; [lite.eyes(o,ao) for o in OB if "_Eye_" in o.name]
fl={"PlayerBase_Hands":1560,"PlayerBase_Eye_L":84,"PlayerBase_Eye_R":84,"PlayerBase_Mouth":9999}; w0=getattr(fix,"weight",agents.weight); w=lambda m,o,c,b:w0(m,o,c,b)*(5 if m in prot and "Eye" not in o and "Head" not in o else 1); lite.run(OB,budget,weight=w,floors=fl,protect=prot,slit_pairs=11,image=f"{agents.ART}/{d}/tex/{pre}_Color.png")
if fix and hasattr(fix,"after"): fix.after(ao,agents)
bpy.ops.wm.save_as_mainfile(filepath=f"{agents.ART}/{d}/{f}_lite.blend",compress=True); print("MADE",n,sum(lite.tris(o) for o in OB))
