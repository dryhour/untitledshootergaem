"""Ghost under 10,000 triangles, with a mouth that opens:  blender -b ghost.blend --python light.py -- [budget]      -> ghost_lite.blend
../agents/make.py's steps, without drawing the neck in (there is no collar), and his bare arms and the seams between the meshes looked after."""
import bpy,sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H+"/../agents"); import mouth,lite,agents
agents.A["Ghost"]=("ghost","ghost","Ghost",(),("Patch","Eye","Tag","Glass","Steel")); w0=agents.weight
def weight(m,o,c,b):
    x,y,z=abs(c[0]),c[1],c[2]
    if "Eye_" in o or "Mouth" in o: return w0(m,o,c,b)
    if m in("Skin","Arm") and x<.50 and 5.08<z<5.40 and abs(z-(5.24+.36*(y+.055)))<.045: return 6000      # where the neck's mesh meets the arms'
    if m in("Skin","Arm") and "Head" not in o and abs(z-3.30)<.045: return 300      # and the wrists'
    if m=="Skin" and "Head" in o and z>5.93 and y>-.35: return 20      # the shape of his hair
    if m=="Arm": return 5 if z<4.98 or x>.6 else 3.5
    if m=="Tank": return 2.6 if z<4.0 else 4.
    if m=="Steel" and z>4.5: return 3
    return w0(m,o,c,b)*(2.5 if m in("Patch","Tag") else 1)
agents.weight=weight
if __name__=="__main__":
    a=sys.argv[sys.argv.index("--")+1:]; budget=int(a[0]) if a else 9700; ao=bpy.data.objects["Armature"]
    for o in list(bpy.data.objects):
        if o.type=="MESH" and not o.name.startswith("PlayerBase_"): bpy.data.objects.remove(o)
    mouth.add(bpy.data.objects["PlayerBase_Head"],ao); OB=[o for o in bpy.data.objects if o.type=="MESH"]; [lite.eyes(o,ao) for o in OB if "_Eye_" in o.name]
    lite.run(OB,budget,weight=weight,floors={"PlayerBase_Hands":1560,"PlayerBase_Eye_L":84,"PlayerBase_Eye_R":84,"PlayerBase_Mouth":9999},protect=agents.A["Ghost"][4],slit_pairs=11,image=H+"/tex/Ghost_Color.png")
    bpy.ops.wm.save_as_mainfile(filepath=H+"/ghost_lite.blend",compress=True); print("LITE made",sum(lite.tris(o) for o in OB))
