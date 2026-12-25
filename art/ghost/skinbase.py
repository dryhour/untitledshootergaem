"""The man under the uniform, only as far as a tank top leaves him bare: neck, shoulders, arms. Everything else of him is thrown away
here and never saved. The shapes and places are ../character/refit.py's, so that he fits the head and hands of ../ghost/base.py exactly."""
import bpy,bmesh,json,os,numpy as np; from mathutils import Matrix,Vector as V
H=os.path.dirname(os.path.abspath(__file__)); CH=H+"/../character"; S=6.27/1.8; FT=json.load(open(CH+"/r15.json"))["joints"]; F=json.load(open(CH+"/game_fit.json")); rb=lambda p:V((-p[0],p[2],p[1]))/S
C=Matrix(((-1,0,0),(0,0,1),(0,1,0))); Ci=C.transposed(); LIMB={**F["limb_of"],"root":"LowerTorso"}
def bl(v): M=(Ci@Matrix((v[3:6],v[6:9],v[9:12]))@C).to_4x4(); M.translation=Ci@V(v[:3])/S; return np.array(M)
FING=("thumb","index","middle","ring","pinky"); SIDES=(("_l","Left"),("_r","Right"))
def body():
    """-> object in studs, at rest, with weights: from the belt up, without head and hands"""
    with bpy.data.libraries.load(CH+"/work/rigged.blend") as (a,b): b.objects=["PlayerBase_Body","Armature"]
    o,ao=b.objects; bpy.context.scene.collection.objects.link(o); B=ao.data.bones; hd={b.name:b.head_local.copy() for b in B}; tl={b.name:b.tail_local.copy() for b in B}
    o.modifiers.clear(); o.parent=None; o.matrix_world=Matrix(); G=[g.name for g in o.vertex_groups]; armg={i for i,n in enumerate(G) if n.startswith(("upperarm","lowerarm","hand")+FING)}
    bm=bmesh.new(); bm.from_mesh(o.data); L=bm.verts.layers.deform.active
    NC,NN=V((0,-.03,1.520)),V((0,-.36,1)).normalized()      # (outfit.py's cuts, the other side of each)
    aw=lambda f:sum(sum(v[L].get(i,0) for i in armg) for v in f.verts)
    def cut(fs,co,no):
        ok=set(bm.faces)-set(fs)
        g=set(fs); [g.update(f.verts) for f in fs]; [g.update(f.edges) for f in fs]; bmesh.ops.bisect_plane(bm,geom=list(g),dist=2.5e-3,plane_co=co,plane_no=no,use_snap_center=True)
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if f not in ok and (f.calc_center_median()-co).dot(no)>0],context="FACES")
    cut([f for f in bm.faces if all(v.co.z>1.40 and abs(v.co.x)<.125 for v in f.verts)],NC-NN*.016,NN)
    for s,_ in SIDES:
        a,b_=hd["lowerarm"+s],tl["lowerarm"+s]; cut([f for f in bm.faces if (f.calc_center_median().x>0)==(s=="_l") and aw(f)>3.2],a.lerp(b_,.80),(b_-a).normalized())
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z<1.0 and abs(f.calc_center_median().x)<.24],context="FACES")
    left=set(bm.verts); keep=set()      # the one big piece that is left
    while left:
        st=[left.pop()]; c={st[0]}
        while st:
            for e in st.pop().link_edges:
                for w in e.verts:
                    if w in left: left.discard(w); c.add(w); st.append(w)
        if len(c)>len(keep): keep=c
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in keep],context="VERTS"); bm.to_mesh(o.data); bm.free()
    # refit.py: lengths
    KZ=np.array([0,.15,.41,hd["calf_l"].z*S,hd["thigh_l"].z*S,3.93,4.4,7]); KT=np.array([0,.15,.41,FT["LeftKnee"][1],FT["LeftHip"][1],3.93,4.4,7])
    def pchip(x,y):
        h=np.diff(x); d=np.diff(y)/h; m=np.zeros(len(x)); m[0],m[-1]=d[0],d[-1]
        for i in range(1,len(x)-1): w1,w2=2*h[i]+h[i-1],h[i]+2*h[i-1]; m[i]=(w1+w2)/(w1/d[i-1]+w2/d[i])
        def f(q): i=np.clip(np.searchsorted(x,q)-1,0,len(h)-1); t=(q-x[i])/h[i]; return y[i]*(1+2*t)*(1-t)**2+h[i]*m[i]*t*(1-t)**2+y[i+1]*t*t*(3-2*t)+h[i]*m[i+1]*t*t*(t-1)
        return f
    zf=pchip(KZ,KT); ARM={}
    def zwarp(P): P=P.copy(); P[:,2]=zf(P[:,2]*S)/S; return P
    for s,n in SIDES:
        h,e,w=hd["upperarm"+s],hd["lowerarm"+s],hd["hand"+s]; a=(e-h); b_=(w-e); E=rb(FT[n+"Elbow"]); W=rb(FT[n+"Wrist"]); sh=V((h.x,0,h.z)); ARM[s]=(h,a.normalized(),a.length,(E-sh).length/a.length,e,b_.normalized(),b_.length,(W-E).length/b_.length)
    def armwarp(P,s,seg):
        h,a,la,s1,e,b_,lb,s2=ARM[s]; ha,a_,ea,b2=map(np.array,(h,a,e,b_)); de=a_*la*(s1-1); dw=de+b2*lb*(s2-1)
        if seg==0: return P+np.outer(np.maximum((P-ha)@a_,0)*(s1-1),a_)
        if seg==1: return P+de+np.outer(np.maximum((P-ea)@b2,0)*(s2-1),b2)
        return P+dw
    def seg(b_):
        for s,_ in SIDES:
            if b_.endswith(s):
                c=b_[:-2]
                if c=="upperarm": return s,0
                if c.startswith("lowerarm"): return s,1
                if c=="hand" or c.startswith(FING): return s,2
    P=np.array([v.co[:] for v in o.data.vertices]); W=np.zeros((len(P),len(G)))
    for v in o.data.vertices:
        for g in v.groups: W[v.index,g.group]=g.weight
    Z=zwarp(P); Q=np.zeros_like(P)
    for j,g in enumerate(G):
        if W[:,j].max()>0: q=seg(g); Q+=W[:,j:j+1]*(Z if q is None else armwarp(P,*q))
    Q/=W.sum(1,keepdims=True); PL={k:bl(v) for k,v in F["place"].items()}; R=np.zeros_like(P)
    for j,g in enumerate(G):
        if W[:,j].max()>0: M=PL[LIMB[g]] if g!="root" else np.eye(4); R+=W[:,j:j+1]*(Q@M[:3,:3].T+M[:3,3])
    R/=W.sum(1,keepdims=True); o.data.vertices.foreach_set("co",(R*S).ravel()); o.data.update(); o.name="Bare"; bpy.data.objects.remove(ao); return o
