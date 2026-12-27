"""Puts an agent's skeleton in a pose: two-bone reach for arms and legs, hands set by where fingers and palm point, curled fingers.
Everything in the armature's own space: metres, facing -Y, up Z."""
import bpy,math
from mathutils import Matrix,Vector as V
def frame(d,p):
    d=V(d).normalized(); p=V(p); p=(p-d*p.dot(d)).normalized(); q=d.cross(p); return Matrix((d,p,q)).transposed()
class Pose:
    def __init__(s,ao):
        s.ao=ao; s.P=ao.pose.bones; s.R={b.name:b.matrix_local.copy() for b in ao.data.bones}; [setattr(b,"rotation_mode","QUATERNION") for b in s.P]
    def up(s): bpy.context.view_layer.update()
    def at(s,b): return s.P[b].matrix.translation.copy()
    def rest(s,b): return s.R[b].translation.copy()
    def turn(s,b,ax,deg): p=s.P[b]; h=s.at(b); p.matrix=Matrix.Translation(h)@Matrix.Rotation(math.radians(deg),4,ax if isinstance(ax,str) else V(ax))@Matrix.Translation(-h)@p.matrix; s.up()
    def move(s,b,to): p=s.P[b]; m=p.matrix.copy(); m.translation=V(to); p.matrix=m; s.up()
    def orient(s,b,R0,R1):
        """turns bone b so that what lay along the axes R0 at rest lies along R1"""
        p=s.P[b]; h=s.at(b); m=(R1@R0.transposed()@s.R[b].to_3x3()).to_4x4(); m.translation=h; p.matrix=m; s.up()
    def reach(s,a,b,c,to,pole,pole0):
        """chain a-b-c: c goes to `to`, the joint b toward `pole`; pole0: where b points at rest"""
        A=s.at(a); to=V(to); l1=(s.rest(b)-s.rest(a)).length; l2=(s.rest(c)-s.rest(b)).length; d=to-A; D=min(d.length,(l1+l2)*.998); d.normalize(); x=(l1*l1-l2*l2+D*D)/(2*D); h=math.sqrt(max(l1*l1-x*x,0)); pp=V(pole); pp=(pp-d*pp.dot(d)).normalized(); E=A+d*x+pp*h; T=A+d*D
        n=d.cross(pp); f=lambda v:n.cross(v)*-1
        s.orient(a,frame(s.rest(b)-s.rest(a),pole0),frame(E-A,pp)); s.orient(b,frame(s.rest(c)-s.rest(b),pole0),frame(T-E,pp)); return (to-T).length
    def handrest(s,k):
        f=s.rest("middle_01"+k)-s.rest("hand"+k); t=s.rest("index_01"+k)-s.rest("pinky_01"+k); n=f.cross(t)*(1 if k=="_l" else -1); return f,n
    def hand(s,k,finger,palm):
        f,n=s.handrest(k); s.orient("hand"+k,frame(f,n),frame(finger,palm))
    def curl(s,k,by,thumb=(0,0,0),spread=0):
        """by: degrees for the joints 1-3, or a dict per finger"""
        f0,n0=s.handrest(k); M=s.P["hand"+k].matrix.to_3x3()@s.R["hand"+k].to_3x3().inverted(); f=(M@f0).normalized(); n=(M@n0); n=(n-f*n.dot(f)).normalized(); ax=f.cross(n)
        for g in("index","middle","ring","pinky"):
            for j,d in enumerate(by[g] if isinstance(by,dict) else by): s.turn(f"{g}_0{j+1}{k}",ax,d)
        for j,d in enumerate(thumb): s.turn(f"thumb_0{j+1}{k}",f,d)
