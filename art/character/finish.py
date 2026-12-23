"""Stage 3: test actions, final .blend and .fbx"""
import sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, numpy as np, poses, cfg
from poses import rx,aim,m
bpy.ops.wm.open_mainfile(filepath=H+f"/work/dressed{cfg.T}.blend"); ao=poses.ao(); OBS=[o for o in bpy.data.objects if o.type=="MESH"]; ob=bpy.data.objects["PlayerBase_Boots"]; sc=bpy.context.scene
ao.animation_data_create(); FEET=[v.index for v in ob.data.vertices if v.co.z<.12]
from mathutils import Vector
def up(z): b=ao.pose.bones["pelvis"]; b.location+=b.bone.matrix_local.to_3x3().inverted()@Vector((0,0,z)); bpy.context.view_layer.update()
def ground():
    bpy.context.view_layer.update(); e=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); z=min(e.data.vertices[i].co.z for i in FEET); up(-z)
def key(f):
    for b in ao.pose.bones:
        if b.name.startswith("lowerarm_twist"): continue
        b.keyframe_insert("rotation_quaternion",frame=f)
    ao.pose.bones["pelvis"].keyframe_insert("location",frame=f)
def action(n):
    a=bpy.data.actions.new(n); a.use_fake_user=True; ao.animation_data.action=a; return a
bump=lambda p,c,w: math.exp(-(((p-c+.5)%1-.5)/w)**2)
def stride(t,run):
    poses.clear(); C=math.cos; tau=2*math.pi
    for s,p in(("_l",t%1),("_r",(t+.5)%1)):
        if run: th=16+40*C(tau*p-.25); kn=18+22*bump(p,.14,.10)+82*bump(p,.66,.15); an=6*C(tau*p)-22*bump(p,.40,.09); to=28*bump(p,.36,.07)
        else:   th=4+22*C(tau*p-.1);   kn=5+11*bump(p,.13,.08)+54*bump(p,.72,.11); an=3+5*bump(p,.42,.12)-16*bump(p,.62,.07); to=26*bump(p,.55,.07)
        rx("thigh"+s,th); rx("calf"+s,kn); rx("foot"+s,an); rx("ball"+s,to)
        w=-C(tau*p-.15); aim("upperarm"+s,m((.16,0,-1),s)); rx("upperarm"+s,(4+38*w) if run else (2+20*w)); rx("lowerarm"+s,(78+16*w) if run else (12+10*max(w,0)))
        poses.fist(s,.55 if run else .22)
    y=C(tau*t); k=1.6 if run else 1
    rx("pelvis",0,-4*y*k,0); rx("spine_01",5 if run else 1,2*y*k); rx("spine_02",4 if run else 1,3*y*k); rx("spine_03",3 if run else 0,4*y*k); rx("neck_01",-5 if run else 0,-3*y*k); rx("head",-5 if run else 0,-2*y*k)
    ground()
    if run: up(.035*max(0,-math.cos(2*tau*t+.4)))
for n,run,L in(("QA_Walk",False,32),("QA_Run",True,20)):
    a=action(n)
    for i in range(0,L+1): stride(i/L,run); key(i+1)
    a.frame_range  # evaluated range
    for f in a.fcurves:
        f.modifiers.new("CYCLES")
a=action("QA_PoseRange")
for i,n in enumerate(["clear","tpose","overhead","elbows","rifle","crouch","knees","twist","bend","side","allfist","point","wrist","wristback","pronate","toes","clear"]):
    poses.clear(); getattr(poses,n)(); ground(); key(1+i*15)
ao.animation_data.action=None; poses.clear()
for o in OBS+[ao]: o.location=(0,0,0); o.rotation_euler=(0,0,0); o.scale=(1,1,1)
sc.frame_start,sc.frame_end=1,32; sc.frame_set(1)
bpy.context.view_layer.objects.active=ao; ao.select_set(True); [o.select_set(True) for o in OBS]
assert not any('Body' in o.name for o in bpy.data.objects); bpy.data.orphans_purge(do_recursive=True) if False else None
w=bpy.data.worlds.new("World"); sc.world=w
bpy.ops.wm.save_as_mainfile(filepath=H+f"/{cfg.OUT}.blend",compress=True)
bpy.ops.export_scene.fbx(filepath=H+f"/{cfg.OUT}.fbx",use_selection=True,object_types={"ARMATURE","MESH"},apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",
  axis_forward="-Z",axis_up="Y",mesh_smooth_type="OFF",use_mesh_modifiers=False,add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",use_armature_deform_only=False,bake_anim=False,path_mode="STRIP")
print("saved",os.path.getsize(H+f"/{cfg.OUT}.blend"),os.path.getsize(H+f"/{cfg.OUT}.fbx"))
