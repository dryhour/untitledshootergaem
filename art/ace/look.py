import sys,os,math,json; H=os.path.dirname(os.path.abspath(__file__)); CH=os.path.dirname(H)+"/character"
import importlib.util as iu; sp=iu.spec_from_file_location("clook",CH+"/look.py"); L=iu.module_from_spec(sp); sp.loader.exec_module(L)
import bpy
out=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=H+"/ace.blend"); L.scene((560,820)); bpy.data.objects["Armature"].hide_render=True; P=[]
def s(n,az,el,z,o,res): f=f"{out}/a_{n}.png"; L.shot(f,(0,0,z/3.48333),az,el,o/3.48333,res); P.append(f)
for n,a in(("f",0),("q",35),("s",90),("bq",145),("b",180)): s(n,a,4,3.13,6.6,(520,820))
L.sheet(P,out+"/ace_full.png",5); P.clear()
s("h1",0,0,5.65,1.75,(640,640)); s("h2",38,6,5.65,1.75,(640,640)); s("h3",140,10,5.65,1.75,(640,640)); L.sheet(P,out+"/ace_head.png",3); P.clear()
s("t1",0,0,4.5,2.6,(640,640)); s("t2",40,6,4.5,2.6,(640,640)); s("t3",180,6,4.5,2.6,(640,640)); L.sheet(P,out+"/ace_torso.png",3); P.clear()
s("l1",0,0,1.7,3.6,(640,760)); s("l2",45,6,1.7,3.6,(640,760)); s("l3",150,6,1.7,3.6,(640,760)); L.sheet(P,out+"/ace_legs.png",3)
