"""Look at the refitted body on the game's joints: rest with the hit parts, bent poses, and the cut pieces."""
import sys,os,math,json; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, numpy as np, cfg, look, poses
from mathutils import Matrix, Vector
bpy.ops.wm.open_mainfile(filepath=H+f"/{cfg.OUT}_Game.blend"); sc=look.scene((520,760)); sc.display.shading.color_type="TEXTURE"; ao=bpy.data.objects["Armature"]; ao.hide_render=True
F=json.load(open(H+"/game_fit.json")); R=json.load(open(H+"/r15.json")); S=F["studs_per_metre"]; C=Matrix(((-1,0,0),(0,0,1),(0,1,0))); Ci=C.transposed()
def bl(v): M=(Ci@Matrix((v[3:6],v[6:9],v[9:12]))@C).to_4x4(); M.translation=Ci@Vector(v[:3])/S; return M
T={k:bl(v) for k,v in F["place"].items()}; rb=lambda p:Ci@Vector(p)/S
TREE=[("LowerTorso",None,"Root"),("UpperTorso","LowerTorso","Waist"),("Head","UpperTorso","Neck")]
for n in("Left","Right"): TREE+=[(n+"UpperArm","UpperTorso",n+"Shoulder"),(n+"LowerArm",n+"UpperArm",n+"Elbow"),(n+"Hand",n+"LowerArm",n+"Wrist"),(n+"UpperLeg","LowerTorso",n+"Hip"),(n+"LowerLeg",n+"UpperLeg",n+"Knee"),(n+"Foot",n+"LowerLeg",n+"Ankle")]
CURL={"Right":(38,50,35),"Left":(45,45,30)}
def pose(A,grip=None):
    """A = joint: degrees about the game's x, y, z axes (x+ swings a hanging limb forward)"""
    D={}
    for l,p,j in TREE:
        q=rb(R["joints"][j]); r=Matrix.Identity(3); a=A.get(j,(0,0,0))
        for ax,d in zip(((1,0,0),(0,1,0),(0,0,1)),a): r=r@Matrix.Rotation(math.radians(d),3,Ci@Vector(ax))
        D[l]=(D[p] if p else Matrix())@Matrix.Translation(q)@r.to_4x4()@Matrix.Translation(-q)
    poses.clear()
    def walk(b):
        n=b.name
        if n!="root" and not n.startswith(("thumb","index","middle","ring","pinky","eye")): l=F["limb_of"][n]; b.matrix=D[l]@T[l]@b.bone.matrix_local; bpy.context.view_layer.update()
        [walk(c) for c in b.children]
    walk(ao.pose.bones["root"])
    if grip:
        for s,n in(("_r","Right"),("_l","Left")):
            for f in poses.FING:
                for k in range(3): poses.rx(f"{f}_0{k+1}{s}",CURL[n][k]*(.5 if f=="index" and n=="Right" else 1))
            poses.rx("thumb_02"+s,20)
    bpy.context.view_layer.update(); return D
boxes=[]; m=bpy.data.materials.new("box"); m.diffuse_color=(1,.1,.1,1)
for n,v in R["parts"].items():
    bpy.ops.mesh.primitive_cube_add(size=1,location=rb(v[:3])); o=bpy.context.object; o.name="Box_"+n; o.scale=(v[3]/S,v[5]/S,v[4]/S); w=o.modifiers.new("w","WIREFRAME"); w.thickness=.03; w.use_even_offset=False; o.data.materials.append(m); boxes.append(o)
body=[o for o in bpy.data.objects if o.name.startswith("PlayerBase_")]; pcs=[o for o in bpy.data.collections["Pieces"].objects]
def vis(b=0,p=0,x=0):
    for o in body:o.hide_render=not b
    for o in pcs:o.hide_render=not p
    for o in boxes:o.hide_render=not x
W=H+"/work/g_"+cfg.T; P=[]
def shot(n,az,el=4,z=.9,o=2.0): f=W+n+".png"; look.shot(f,(0,0,z),az,el,ortho=o); P.append(f)
AIM={"RightShoulder":(62,0,8),"RightElbow":(50,0,0),"RightWrist":(-22,0,0),"LeftShoulder":(78,30,0),"LeftElbow":(28,0,0),"LeftWrist":(-15,0,0),"Neck":(-4,0,0)}
RUN={"RightHip":(55,0,0),"RightKnee":(-70,0,0),"LeftHip":(-20,0,0),"LeftKnee":(-35,0,0),"LeftAnkle":(-20,0,0),"RightShoulder":(-40,0,0),"RightElbow":(80,0,0),"LeftShoulder":(45,0,0),"LeftElbow":(85,0,0),"Waist":(-6,8,0)}
CR={**AIM,"RightHip":(60,0,0),"RightKnee":(-115,0,0),"RightAnkle":(35,0,0),"LeftHip":(95,0,0),"LeftKnee":(-100,0,0),"Waist":(-8,0,0)}
pose({}); vis(1,0,1); shot("rest_f",0); shot("rest_s",90); vis(1); shot("rest_q",35)
pose(AIM,1); shot("aim_q",35); shot("aim_s",-90)
pose(RUN,1); shot("run",65); pose(CR,1); shot("crouch",40,8,.75); pose({"LeftShoulder":(170,0,0),"RightShoulder":(0,0,85),"Neck":(20,30,0)}); shot("reach",20,4,1.0,2.3)
vis(0,1); shot("pieces",35)
for o in pcs: o.location=(Vector(sum((Vector(c) for c in o.bound_box),Vector())/8)-Vector((0,0,1)))*.35
shot("apart",25,4,.95,2.6)
look.sheet(P,H+f"/work/game_sheet{cfg.T}.png",5)
