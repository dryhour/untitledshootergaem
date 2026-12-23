"""Pose helpers and the QA poses. +X on any bone flexes it, on both sides."""
import bpy, math
from mathutils import Matrix, Vector, Quaternion
FING=("index","middle","ring","pinky")
def ao(): return bpy.data.objects["Armature"]
def clear():
    for b in ao().pose.bones: b.matrix_basis=Matrix()
    bpy.context.view_layer.update()
def rx(b,x=0,y=0,z=0):
    """extra local rotation in degrees: x = flex, y = twist, z = sideways"""
    p=ao().pose.bones[b]; q=Quaternion((1,0,0),math.radians(x))@Quaternion((0,0,1),math.radians(z))@Quaternion((0,1,0),math.radians(y)); p.rotation_quaternion=p.rotation_quaternion@q
def aim(b,d,twist=0):
    """swing a bone so it points along a world direction"""
    bpy.context.view_layer.update(); p=ao().pose.bones[b]; cur=(p.tail-p.head).normalized(); q=cur.rotation_difference(Vector(d).normalized())
    m=p.matrix.copy(); h=p.head.copy(); R=Matrix.Translation(h)@q.to_matrix().to_4x4()@Matrix.Translation(-h)@m; p.matrix=R
    if twist: rx(b,y=twist)
    bpy.context.view_layer.update()
def fist(s,a=1,skip=()):
    for f in FING:
        if f in skip: continue
        rx(f+"_01"+s,72*a); rx(f+"_02"+s,95*a); rx(f+"_03"+s,55*a)
    if "thumb" not in skip: rx("thumb_01"+s,18*a); rx("thumb_02"+s,32*a); rx("thumb_03"+s,42*a)
def m(d,s): return (d[0]*(1 if s=="_l" else -1),d[1],d[2])
def tpose():
    for s in("_l","_r"): rx("clavicle"+s,6); aim("upperarm"+s,m((1,0,0),s)); aim("lowerarm"+s,m((1,0,0),s))
def overhead():
    for s in("_l","_r"): rx("clavicle"+s,28); aim("upperarm"+s,m((.35,-.1,1),s)); aim("lowerarm"+s,m((.15,-.1,1),s))
def elbows():
    for s in("_l","_r"): rx("lowerarm"+s,130); fist(s)
def rifle():
    rx("spine_02",4,8);rx("spine_03",6,10); rx("neck_01",4,-10); rx("head",6,-8)
    rx("clavicle_l",4); aim("upperarm_l",(.15,-1,-.45)); aim("lowerarm_l",(-.45,-1,.28)); rx("hand_l",10,60); fist("_l",.55)
    aim("upperarm_r",(-.55,-.45,-.8)); aim("lowerarm_r",(.55,-1,.45)); fist("_r",.8,("index",)); rx("index_01_r",20);rx("index_02_r",30)
    rx("thigh_l",28); rx("calf_l",30); rx("foot_l",4); rx("thigh_r",-6,0,0); rx("calf_r",18); rx("foot_r",10)
def crouch():
    ao().pose.bones["pelvis"].location=(0,-.44,0)
    for s in("_l","_r"): rx("thigh"+s,100,0,0); rx("calf"+s,125); rx("foot"+s,26)
    rx("spine_01",12); rx("spine_02",10); rx("neck_01",-10)
def twist():
    for b in("spine_01","spine_02","spine_03"): rx(b,0,18)
    rx("neck_01",0,25); rx("head",0,25)
def bend():
    for b in("spine_01","spine_02","spine_03"): rx(b,22)
def side():
    for b in("spine_01","spine_02","spine_03"): rx(b,-6,0,14)
    rx("neck_01",0,0,-18)
def knees():
    rx("thigh_l",85); rx("calf_l",130); rx("foot_l",-30); rx("calf_r",60); rx("foot_r",15); rx("ball_r",40); rx("thigh_r",-10)
def allfist():
    for s in("_l","_r"): fist(s)
def point():
    for s in("_l","_r"): fist(s,1,("index","thumb"))
def wrist(): 
    for s in("_l","_r"): rx("hand"+s,65)
def wristback():
    for s in("_l","_r"): rx("hand"+s,-60)
def pronate():
    for s in("_l","_r"): rx("hand"+s,0,80 if s=="_l" else -80)
def toes():
    for s in("_l","_r"): rx("foot"+s,-35); rx("ball"+s,45)
