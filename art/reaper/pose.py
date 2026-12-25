"""Bends the Reaper every way the game does, painted:  blender -b reaper.blend --python pose.py -- outdir"""
import bpy,sys,os,math; from mathutils import Matrix,Vector as V
H=os.path.dirname(os.path.abspath(__file__))+"/"; out=sys.argv[-1]; src=open(H+"shots.py").read().split("def shot")[0]; exec(src.replace("want=a[1:]","want=[]"))
ao=bpy.data.objects["Armature"]; PB=ao.pose.bones
def turn(b,ax,deg): p=PB[b]; bpy.context.view_layer.update(); h=p.matrix.translation.copy(); p.matrix=Matrix.Translation(h)@Matrix.Rotation(math.radians(deg),4,ax)@Matrix.Translation(-h)@p.matrix; bpy.context.view_layer.update()
def hold(): [turn("upperarm"+s,"X",-62) or turn("upperarm"+s,"Z",18*k) or turn("lowerarm"+s,"X",-45) for s,k in(("_l",-1),("_r",1))]
POSE={"run":[("thigh_l","X",-55),("calf_l","X",60),("thigh_r","X",35),("calf_r","X",50),("upperarm_l","X",35),("lowerarm_l","X",-80),("upperarm_r","X",-40),("lowerarm_r","X",-80)],"crouch":[("thigh_l","X",-95),("calf_l","X",100),("thigh_r","X",-40),("calf_r","X",110)],"look":[("head","X",28),("head","Z",35)],"up":[("head","X",-30)],"down":[("head","X",30)],"open":[("jaw","X",15)],"run2":[("thigh_l","X",35),("calf_l","X",50),("thigh_r","X",-55),("calf_r","X",60),("upperarm_l","X",-40),("lowerarm_l","X",-80),("upperarm_r","X",35),("lowerarm_r","X",-80)],"aim":[("spine_03","X",6)]}
sc.render.resolution_x,sc.render.resolution_y=700,900
for n,az in(("run",60),("run2",150),("crouch",35),("crouch",150),("aim",25),("aim",140),("look",20),("up",60),("down",100),("open",8)):
    for b in PB: b.matrix_basis=Matrix()
    [turn(*q) for q in POSE[n]]; hold() if n in("crouch","look","up","down","aim") else None
    a=math.radians(az); close=n in("look","up","down","open"); d=V((math.sin(a),-math.cos(a),.12)).normalized(); c.location=V((0,0,(5.2 if close else 3.2)/S))+d*(6.5 if close else 14)/S; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); sc.render.filepath=f"{out}/p_{n}{az}.png"; bpy.ops.render.render(write_still=True)

import numpy as np; N=[f for f in("run60","run2150","crouch35","crouch150","aim25","aim140","look20","up60","down100","open8")]; im=np.ones((1800,3500,4),np.float32)
for k,f in enumerate(N): i=bpy.data.images.load(f"{out}/p_{f}.png"); i.colorspace_settings.name="Non-Color"; q=np.empty(700*900*4,np.float32); i.pixels.foreach_get(q); y,x=1-k//5,k%5; im[y*900:y*900+900,x*700:x*700+700]=q.reshape(900,700,4)
o_=bpy.data.images.new("s",3500,1800); o_.colorspace_settings.name="Non-Color"; o_.pixels.foreach_set(im.ravel()); o_.scale(2100,1080); o_.filepath_raw=out+"/J5.png"; o_.file_format="PNG"; o_.save()
