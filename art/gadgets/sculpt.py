# Shapes made of rounded lumps (numpy): distance fields on a grid -> a mesh. Used by build_grave.py and build_hand.py
import numpy as np, bpy, bmesh
from mathutils import Vector as V, noise as NZ
def grid(lo,hi,h):
    ax=[np.arange(lo[i],hi[i]+h,h,dtype=np.float32) for i in range(3)]; return np.meshgrid(*ax,indexing='ij'),np.array(lo,np.float32),h
def ell(P,c,r):   # (nearly) the distance to an ellipsoid
    q=[(P[i]-c[i])/r[i] for i in range(3)]; k=np.sqrt(sum(a*a for a in q)); g=np.sqrt(sum((q[i]/r[i])**2 for i in range(3)))+1e-6; return k*(k-1)/g
def cap(P,a,b,r,r2=None):
    a=np.array(a,float); b=np.array(b,float); d=b-a; t=np.clip(sum((P[i]-a[i])*d[i] for i in range(3))/max(d@d,1e-9),0,1); return np.sqrt(sum((P[i]-a[i]-t*d[i])**2 for i in range(3)))-(r if r2 is None else r+(r2-r)*t)
def su(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b+(a-b)*h-k*h*(1-h)
def ss(a,b,k): return -su(-a,b,k)       # a without b
def nets(F,lo,h):                      # surface nets: vertices, quads
    S=F<0; n=np.array(F.shape); E=[(0,0,0),(1,0,0),(0,1,0),(0,0,1),(1,1,0),(1,0,1),(0,1,1),(1,1,1)]
    sl=lambda A,o:A[tuple(slice(o[i],n[i]-1+o[i]) for i in range(3))]
    cnt=sum(sl(S,o).astype(np.int8) for o in E); act=(cnt>0)&(cnt<8); idx=-np.ones(act.shape,np.int64); I=np.argwhere(act); idx[act]=np.arange(len(I)); acc=np.zeros((len(I),3)); num=np.zeros(len(I))
    val=[sl(F,o)[act] for o in E]
    for a in range(8):
        for b in range(a+1,8):
            if sum(abs(E[a][i]-E[b][i]) for i in range(3))!=1: continue
            va,vb=val[a],val[b]; m=(va<0)!=(vb<0); t=np.where(m,va/np.where(m,va-vb,1),0); p=np.array(E[a])+t[:,None]*(np.array(E[b])-np.array(E[a])); acc+=p*m[:,None]; num+=m
    vs=(I+acc/num[:,None])*h+lo; fs=[]
    for ax in range(3):
        u,w=[(1,2),(2,0),(0,1)][ax]; s0=[slice(1,n[i]-1) for i in range(3)]; s0[ax]=slice(0,n[ax]-1); s1=list(s0); s1[ax]=slice(1,n[ax]); a=S[tuple(s0)]; b=S[tuple(s1)]
        for m,fl in((a&~b,False),(~a&b,True)):
            J=np.argwhere(m); J[:,u]+=1; J[:,w]+=1; q=[]
            for du,dw in((-1,-1),(0,-1),(0,0),(-1,0)): K=J.copy(); K[:,u]+=du; K[:,w]+=dw; q.append(idx[K[:,0],K[:,1],K[:,2]])
            q=np.stack(q[::-1] if fl else q,1); fs.append(q)
    return vs,np.concatenate(fs)
def mesh(name,vs,fs,mats,matidx=0,keep=True):     # one object; keep: only the biggest piece
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(map(float,v)) for v in vs],[],[tuple(map(int,f)) for f in fs]); [me.materials.append(m) for m in mats]; me.polygons.foreach_set('material_index',[matidx]*len(me.polygons)); me.shade_smooth()
    if keep:
        bm=bmesh.new(); bm.from_mesh(me); seen=set(); best=[]
        for v in bm.verts:
            if v in seen: continue
            st=[v]; seen.add(v); g=[]
            while st:
                x=st.pop(); g.append(x)
                for e in x.link_edges:
                    o=e.other_vert(x)
                    if o not in seen: seen.add(o); st.append(o)
            if len(g)>len(best): best=g
        b=set(best); bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in b],context='VERTS'); bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); return o
def push(o,fn):                                    # every point along its normal by fn(point)
    me=o.data; N=[v.normal.copy() for v in me.vertices]
    for v,n in zip(me.vertices,N): v.co+=n*fn(v.co)
    me.update()
def fewer(o,name,tris,sym=False):
    me=o.data.copy(); q=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(q); n=sum(len(p.vertices)-2 for p in me.polygons)
    for _ in range(14):
        n=sum(len(p.vertices)-2 for p in q.data.polygons)
        if n<=tris: break
        m=q.modifiers.new('d','DECIMATE'); m.ratio=max(.45,tris/n*.995); m.use_symmetry=sym; m.symmetry_axis='X'; m.use_collapse_triangulate=True
        dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(q.evaluated_get(dg)); q.modifiers.clear(); q.data=me
    me.shade_smooth(); return q
def copy(o,X,name='c'): me=o.data.copy(); me.transform(X); q=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(q); return q
def join(ps,name):
    bpy.ops.object.select_all(action='DESELECT'); [p.select_set(True) for p in ps]; bpy.context.view_layer.objects.active=ps[0]; bpy.ops.object.join() if len(ps)>1 else 0; ps[0].name=name; ps[0].data.name=name; return ps[0]
def shave(o,test):      # drops the faces no one can see
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if all(test(v.co) for v in f.verts)],context='FACES'); bm.to_mesh(o.data); bm.free(); return o
tris=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons)
# ---- a skull, face to -Y, about 1.1 tall, 0.8 wide in its own units (jaw shut on worn teeth)
def skull(h=.0125,plain=False):      # plain: a solid one without teeth, for a light twin
    P,lo,h=grid((-.5,-.56,-.68),(.5,.62,.68),h); X=np.abs(P[0]); Q=[X,P[1],P[2]]
    F=ell(P,(0,.10,.26),(.365,.45,.355)); F=su(F,ell(P,(0,-.17,.22),(.275,.20,.25)),.10)                 # brain case, forehead
    F=su(F,ell(P,(0,-.18,-.10),(.20,.20,.27)),.10); F=su(F,cap(Q,(.02,-.365,.075),(.215,-.315,.105),.052),.05)  # face, brow
    F=su(F,cap(Q,(.225,-.30,.08),(.245,-.25,-.085),.043),.04); F=su(F,cap(Q,(.10,-.335,-.155),(.235,-.27,-.115),.055),.05); F=su(F,cap(Q,(.24,-.25,-.105),(.335,.03,-.055),.034),.03); F=su(F,cap(Q,(.335,.03,-.055),(.300,.13,.05),.036,.05),.03)     # outer socket, cheek, its arch
    F=su(F,ell(P,(0,-.29,-.245),(.135,.125,.115)),.06); F=su(F,cap(P,(0,-.375,.05),(0,-.415,-.045),.032),.03)   # upper jaw, nose bone
    F=ss(F,ell(Q,(.355,-.13,.09),(.075,.13,.16)),.05)                                                          # temples
    F=ss(F,ell(Q,(.128,-.40,-.005),(.088,.165,.080)),.022); F=ss(F,ell(Q,(.036,-.42,-.150),(.036,.11,.062)),.018); F=ss(F,ell(P,(0,-.42,-.110),(.030,.10,.05)),.018)
    J=cap(Q,(.262,.00,-.10),(.250,-.045,-.36),.046,.050); J=su(J,cap(Q,(.250,-.045,-.36),(.085,-.335,-.475),.056,.062),.04); J=su(J,cap(P,(-.07,-.355,-.485),(.07,-.355,-.485),.066),.04); J=su(J,cap(Q,(.235,-.10,-.335),(.085,-.325,-.395),.045),.04)
    F=su(F,J,.012); F=ss(F,ell(P,(0,-.02,-.44),(.19,.25,.16)),.03)
    if plain: F=su(F,ell(P,(0,-.10,-.24),(.235,.27,.255)),.05); F=ss(F,ell(Q,(.128,-.40,-.005),(.085,.15,.075)),.03); F=su(F,ell(P,(0,-.33,-.35),(.13,.09,.10)),.03)
    for i in range(0 if plain else 6):                                                                                          # teeth
        a=.13+i*.262; x,y=.142*np.sin(a),-.405+.150*(1-np.cos(a)); w=.0235 if i else .026
        F=su(F,ell(Q,(x,y,-.312),(w,.034,.050)),.010); F=su(F,ell(Q,(x*.94,y+.012,-.392),(w*.92,.030,.044)),.010)
    vs,fs=nets(F,lo,h); return vs,fs
def bone(h=.016,L=1.4,r=.055):                       # along z
    P,lo,h=grid((-.24,-.20,-L/2-.02),(.24,.20,L/2+.02),h); z=P[2]/(L/2); F=cap(P,(0,0,-L/2+.14),(0,0,L/2-.14),r); F=F-.030*np.clip(np.abs(z)-.35,0,1)
    for s in(-1,1):
        e=s*(L/2-.115)
        for x in(-1,1): F=su(F,ell(P,(x*.075,.012*x*s,e+s*.025),(.078,.088,.082)),.05)
        F=ss(F,ell(P,(0,-.10,e+s*.03),(.035,.06,.08)),.03)
    return nets(F,lo,h)
