"""Sailor without his glasses, afraid: eyes wide, brows up and drawn together, mouth open. Works on the dense head of water/sailor.blend."""
import bpy,bmesh,os,sys,math
import numpy as np
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H+"../agents"); import mouth
S=mouth.S
def make(head,ao,amount=1.0,jaw=11):
    me=head.data; bm=bmesh.new(); bm.from_mesh(me); off={i for i,m in enumerate(me.materials) if m and m.name.split(".")[0] in("Frame","Lens","Steel")}; bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index in off],context="FACES"); bm.to_mesh(me); bm.free()
    mouth.add(head,ao); P=mouth.coords(head); sk=np.zeros(len(P),bool); sk[[i for f in mouth.skin_faces(head) for i in f.vertices]]=True
    e=mouth.eye_at(ao); x,y,z=P.T; ax=abs(x); sg=np.sign(x); front=np.clip((-.18-y)/.10,0,1)*sk; g=lambda cx,cz,sx,sz:np.exp(-((ax-cx)/sx)**2-((z-cz)/sz)**2)*front; D=np.zeros_like(P); k=amount; ez,ex=e[2],e[0]
    lid=ez+.012                                                             # lids: the upper one back over the eye, the lower one a little down
    D[:,2]+=k*.017*g(ex,ez+.026,.050,.017); D[:,1]+=k*.004*g(ex,ez+.030,.050,.017); D[:,2]-=k*.006*g(ex,ez-.026,.045,.016)
    D[:,2]+=k*(.030*g(ex*.55,ez+.100,.050,.045)+.012*g(ex*1.5,ez+.095,.055,.045)); D[:,0]-=sg*k*.008*g(ex*.6,ez+.095,.04,.04)      # brows
    D[:,1]-=k*.006*g(.02,ez+.170,.12,.016); D[:,1]-=k*.005*g(.02,ez+.205,.11,.014)      # furrows over them
    P+=D; me.vertices.foreach_set("co",(P/S).astype(np.float32).ravel()); me.update()
    b=ao.pose.bones; [setattr(b[n],"rotation_mode","XYZ") for n in("jaw","lip_l","lip_r")]; b["jaw"].rotation_euler[0]=math.radians(jaw)
    for n,s_ in(("lip_l",1),("lip_r",-1)): m=b[n].bone.matrix_local.to_3x3().inverted(); from_=m@__import__("mathutils").Vector((s_*.012/S*k,.004/S,-.020/S*k)); b[n].location=from_
    bpy.context.view_layer.update()
