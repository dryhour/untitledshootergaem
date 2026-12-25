"""Bones that swing: for her ponytail and what is left of the chains on her irons (moved in the game by Controllers/SwingController). Run once on graverobber.blend,
after build.py and the baking, before export.py:  blender -b graverobber.blend --factory-startup --python swing.py -- [file to save instead]
Chains of three, swing_<kind>_<where>_a, _b and _c: the tail's hangs from the head; the irons' from a forearm and a shin, a bone to each link.
A chain takes over only what its parent moved, so at rest she looks as she did without them. (After ../reaper/swing.py.)"""
import bpy,sys,collections,numpy as np; from mathutils import Vector as V
ao=bpy.data.objects["Armature"]; ob=lambda n:bpy.data.objects["PlayerBase_"+n]; assert not any(b.name.startswith("swing_") for b in ao.data.bones),"has them already"
ss=lambda x,a,b:(lambda t:t*t*(3-2*t))(min(max((x-a)/(b-a),0),1))
BONES=[]      # name, parent, from, to
def islands(o,mat):
    """the loose parts of `o` made of `mat`: their vertices"""
    me=o.data; par=list(range(len(me.vertices)))
    def f(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for e in me.edges: par[f(e.vertices[0])]=f(e.vertices[1])
    C=collections.defaultdict(list); [C[f(i)].append(i) for i in range(len(par))]; on={f(p.vertices[0]) for p in me.polygons if me.materials[p.material_index].name.split(".")[0]==mat}; return [I for r,I in C.items() if r in on]
def give(o,i,w):
    for g in o.vertex_groups: g.remove([i])
    for k,q in w.items():
        if q>.002: (o.vertex_groups.get(k) or o.vertex_groups.new(name=k)).add([i],q,"REPLACE")
# ---------------------------------------------------------------- the ponytail: along the curve wear.py lofted it on
o=ob("Head"); co=lambda o,I:np.array([o.data.vertices[i].co[:] for i in I]); T=[I for I in islands(o,"Hair") if co(o,I)[:,2].min()<1.5]; assert len(T)==1; T=T[0]
P=np.array([(0,.10,5.660),(0,.205,5.640),(0,.300,5.590),(0,.372,5.480),(0,.410,5.330),(.006,.425,5.200),(.012,.432,5.110)])/3.483333
C=np.concatenate([np.linspace(a,b,40,endpoint=False) for a,b in zip(P,P[1:])]+[P[-1:]]); D=np.append(0,np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1))); tip=D[-1]
tie=D[np.linalg.norm(C-np.array((0,.0635,1.6175)),axis=1).argmin()]; A=tie+.004; third=(tip-A)/3; at=lambda d:V([float(np.interp(d,D,C[:,k])) for k in range(3)])
for k,q in enumerate("abc"): BONES.append((f"swing_tail_back_{q}","swing_tail_back_"+"abc"[k-1] if k else "head",at(A+third*k),at(A+third*(k+1))))
for i in T:
    d=D[np.linalg.norm(C-np.array(o.data.vertices[i].co[:]),axis=1).argmin()]; on,b,c=ss(d,A-.008,A+.022),ss(d,A+third-.02,A+third+.02),ss(d,A+third*2-.02,A+third*2+.02)
    give(o,i,{"head":1-on,"swing_tail_back_a":on*(1-b),"swing_tail_back_b":on*b*(1-c),"swing_tail_back_c":on*b*c})
print("REC tail",len(T),"verts, tie at",round(tie,3),"of",round(tip,3))
# ---------------------------------------------------------------- the irons' links: rings of 24, the first through the lug on its cuff
for m,bone,where in(("Shirt","lowerarm_l","wrist"),("Trousers","calf_r","ankle")):
    o=ob(m); L=sorted((I for I in islands(o,"Iron") if len(I)==24),key=lambda I:-co(o,I)[:,2].mean()); assert len(L)==3,len(L); X=[co(o,I) for I in L]; M=[x.mean(0) for x in X]
    end=lambda x,k:V(x[np.argsort(x[:,2]*k)[-6:]].mean(0))      # the middle of its bow, top (1) or bottom (-1)
    J=[end(X[0],1)]+[(end(a,-1)+end(b,1))/2 for a,b in zip(X,X[1:])]+[end(X[2],-1)]
    for k,(q,I) in enumerate(zip("abc",L)):
        n=f"swing_chain_{where}_{q}"; BONES.append((n,f"swing_chain_{where}_"+"abc"[k-1] if k else bone,J[k],J[k+1])); [give(o,i,{n:1}) for i in I]
    print("REC chain",where,[[round(v,4) for v in j] for j in J])
# ----------------------------------------------------------------
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT"); E=ao.data.edit_bones
for n,p,a,b in BONES: q=E.new(n); q.head,q.tail=a,b; q.parent=E[p]; q.use_connect=False; q.use_deform=True
bpy.ops.object.mode_set(mode="OBJECT"); print("REC swing",len(BONES),"bones")
args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
bpy.ops.wm.save_as_mainfile(filepath=args[0] if args else bpy.data.filepath,compress=True)
