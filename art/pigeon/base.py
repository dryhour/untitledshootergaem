"""The uniformed woman of art/character, standing the way the game's body does at rest, in studs. Used by build.py."""
import sys,os,json; H=os.path.dirname(os.path.abspath(__file__)); AR=os.path.dirname(H); CH=AR+"/character"
import bpy,numpy as np
from mathutils import Matrix,Vector
F=json.load(open(CH+"/game_fit.json")); S=F["studs_per_metre"]; C=Matrix(((-1,0,0),(0,0,1),(0,1,0))); Ci=C.transposed()
LIMB={**F["limb_of"],"root":"LowerTorso"}
def bl(v): M=(Ci@Matrix((v[3:6],v[6:9],v[9:12]))@C).to_4x4(); M.translation=Ci@Vector(v[:3])/S; return M
def load():
    """-> skeleton, {name: mesh object in studs, at rest}, bone names"""
    bpy.ops.wm.open_mainfile(filepath=CH+"/PlayerBaseFemale_Game.blend"); ao=bpy.data.objects["Armature"]; OB={}
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    for o in list(bpy.data.objects):
        if o==ao: continue
        if o.type=="MESH" and o.name.startswith("PlayerBase_"): OB[o.name[11:]]=o
        else: bpy.data.objects.remove(o)
    PL={k:np.array(bl(v)) for k,v in F["place"].items()}
    for o in OB.values():
        P=np.array([v.co[:] for v in o.data.vertices]); out=np.zeros_like(P); t=np.zeros(len(P)); nm=[g.name for g in o.vertex_groups]
        W=np.zeros((len(P),len(nm)))
        for v in o.data.vertices:
            for g in v.groups: W[v.index,g.group]=g.weight
        for j,n in enumerate(nm):
            if W[:,j].max()<=0: continue
            M=PL[LIMB[n]] if n!="root" else np.eye(4); out+=W[:,j:j+1]*(P@M[:3,:3].T+M[:3,3]); t+=W[:,j]
        o.modifiers.clear(); o.parent=None; o.matrix_world=Matrix(); o.data.vertices.foreach_set("co",(out/t[:,None]*S).ravel()); o.data.update()
    new={}
    for b in ao.data.bones: M=Matrix(PL[LIMB[b.name]]) if b.name!="root" else Matrix(); new[b.name]=(M@b.head_local,M@b.tail_local,(M.to_3x3()@b.matrix_local.to_3x3().col[2]))
    bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT")
    for e in ao.data.edit_bones: e.use_connect=False
    for e in ao.data.edit_bones: h,t,z=new[e.name]; e.head,e.tail=h,t; e.align_roll(z)
    bpy.ops.object.mode_set(mode="OBJECT")
    return ao,OB,{n:(h*S,t*S) for n,(h,t,z) in new.items()}
if __name__=="__main__":
    ao,OB,B=load()
    for n,o in OB.items():
        c=np.array([v.co[:] for v in o.data.vertices]); print("B",n,"tris",sum(len(p.vertices)-2 for p in o.data.polygons),"verts",len(c),np.round(c.min(0),2),np.round(c.max(0),2),[m.name for m in o.data.materials],[u.name for u in o.data.uv_layers])
    h=np.array([v.co[:] for v in OB["Head"].data.vertices])
    for z in np.arange(5.1,6.3,.08):
        q=h[abs(h[:,2]-z)<.06]
        if len(q): print("H z%.2f x%.2f front%.2f back%.2f"%(z,abs(q[:,0]).max(),q[:,1].min(),q[:,1].max()))
    for n,lim in(("Shirt",.6),("Trousers",9),("Boots",9)):
        c=np.array([v.co[:] for v in OB[n].data.vertices])
        for z in np.arange(.1,5.5,.2):
            q=c[(abs(c[:,2]-z)<.06)&(abs(c[:,0])<lim)]
            if len(q): print(n,"z%.2f x%.2f..%.2f y %.2f..%.2f"%(z,abs(q[:,0]).min(),abs(q[:,0]).max(),q[:,1].min(),q[:,1].max()))
    print({n:(np.round(B[n][0],2).tolist(),np.round(B[n][1],2).tolist()) for n in("pelvis","spine_01","spine_02","spine_03","neck_01","head","upperarm_l","lowerarm_l","hand_l","thigh_l","calf_l","foot_l","ball_l","eye_l")})
