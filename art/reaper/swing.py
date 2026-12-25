"""Bones that swing: for his locs and for the cloak below the waist (moved in the game by Controllers/SwingController). Run once on reaper.blend,
after build.py, before export.py:  one.sh reaper.blend swing.py [file to save instead]
Chains of two, swing_<what>_<n>_a and _b. The locs' hang from the head, a few locs together; the cloak's from the thighs, which the cloth
already goes with. A chain takes over only what its parent moved, so with the chains at rest everything bends as it did without them."""
import bpy,math,sys,collections,numpy as np; from mathutils import Vector as V
GROUPS=4      # of locs, on each side
SECT={"front":-90,"side":0,"back":90}      # of the cloak round each leg: degrees from straight out to the side, + behind him
ss=lambda x,a,b:(lambda t:t*t*(3-2*t))(min(max((x-a)/(b-a),0),1))
ao=bpy.data.objects["Armature"]; HD,CL=(bpy.data.objects["PlayerBase_"+n] for n in("Head","Cloak")); assert not any(b.name.startswith("swing_") for b in ao.data.bones),"has them already"
def islands(o):
    me=o.data; par=list(range(len(me.vertices)))
    def f(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for e in me.edges: par[f(e.vertices[0])]=f(e.vertices[1])
    C=collections.defaultdict(list); [C[f(i)].append(i) for i in range(len(par))]; return sorted(C.values(),key=len,reverse=True)
def weights(o): n={g.index:g.name for g in o.vertex_groups}; return [{n[g.group]:g.weight for g in v.groups if g.weight>0} for v in o.data.vertices]
def write(o,W,I):
    """at most four bones each, as Roblox has it"""
    for i in I:
        w=dict(sorted(W[i].items(),key=lambda t:-t[1])[:4]); t=sum(w.values())
        for g in o.vertex_groups: g.remove([i])
        for k,q in w.items():
            if q/t>.002: (o.vertex_groups.get(k) or o.vertex_groups.new(name=k)).add([i],q/t,"REPLACE")
BONES=[]      # name, parent, from, to
# ---------------------------------------------------------------- the locs: tubes of six rings of five, the first at the scalp
me=HD.data; near=collections.defaultdict(set); faces=collections.Counter()
for p in me.polygons:
    for a in p.edge_keys: faces[a]+=1; near[a[0]].add(a[1]); near[a[1]].add(a[0])
L=[]
for I in islands(HD):
    if len(I)!=30: continue
    ring={i for i in I if any(faces[tuple(sorted((i,j)))]==1 for j in near[i])}; assert len(ring)==5,len(ring); R=[]; seen=set()
    while ring: R.append(sorted(ring)); seen|=ring; ring={j for i in ring for j in near[i]}-seen
    assert [len(r) for r in R]==[5]*6,[len(r) for r in R]; L.append((R,np.array([np.mean([me.vertices[i].co[:] for i in r],0) for r in R])))
assert len(L)==30,len(L); W=weights(HD)
for s,k in(("l",1),("r",-1)):
    side=sorted((q for q in L if q[1][3:,0].mean()*k>0),key=lambda q:q[1][3:,1].mean()); 
    for n,part in enumerate(np.array_split(np.arange(len(side)),GROUPS)):
        G=[side[i] for i in part]; at=lambda j:V(np.mean([c[j] for _,c in G],0)); a,b,e=at(2),(at(3)+at(4))/2,at(5); N=f"swing_loc_{s}{n+1}"; BONES+=[(N+"_a","head",a,b),(N+"_b",N+"_a",b,e)]
        for R,c in G:
            for j,r in enumerate(R):
                on=(0,.12,.7,1,1,1)[j]; low=(0,0,0,.25,.75,1)[j]
                for i in r: h=W[i].pop("head",0); W[i].update({x:q for x,q in(("head",h*(1-on)),(N+"_a",h*on*(1-low)),(N+"_b",h*on*low)) if q>0})
                write(HD,W,r)
# ---------------------------------------------------------------- the cloak: its big piece, from the hips down
P=islands(CL)[0]; W=weights(CL); co=np.array([v.co[:] for v in CL.data.vertices]); TOP,MID,HEM=.96,.80,co[P,2].min()
for s,k in(("l",1),("r",-1)):
    B="thigh_"+s; mine=[i for i in P if W[i].get(B,0)>0 and co[i,2]<1.03]; c=np.array((.09*k,-.005)); ang={i:math.degrees(math.atan2(co[i,1]-c[1],(co[i,0]-c[0])*k)) for i in mine}; near_={}
    for n,a in SECT.items():
        for i in mine: d=abs((ang[i]-a+180)%360-180); near_.setdefault(i,{})[n]=max(0,1-d/90)
    for i in mine:
        # over between his legs, where neither side is near: to the front or the back
        q=near_[i]; t=sum(q.values()); 
        if t<=.3 or (co[i,0]-c[0])*k<0: q={"front" if co[i,1]<c[1] else "back":1}; t=1
        near_[i]={n:v/t for n,v in q.items() if v>.05}
    for n in SECT:
        I=[i for i in mine if near_[i].get(n,0)>.5]; pt=lambda z:V(np.average(co[I],0,[math.exp(-((co[i,2]-z)/.05)**2)+1e-9 for i in I])); a,b,e=pt(TOP),pt(MID),pt(HEM+.02); print("REC cloak",s,n,len(I),[round(x,3) for x in (*a,*b,*e)]); N=f"swing_cloak_{s}_{n}"; BONES+=[(N+"_a",B,a,b),(N+"_b",N+"_a",b,e)]
    for i in mine:
        z=co[i,2]; on=ss(TOP+.05-z,0,.14); low=ss(MID+.06-z,0,.14); h=W[i].pop(B)
        for x,q in [(B,h*(1-on))]+[(f"swing_cloak_{s}_{n}_{y}",h*on*v*m) for n,v in near_[i].items() for y,m in(("a",1-low),("b",low))]:
            if q>0: W[i][x]=q
write(CL,W,P)
# ----------------------------------------------------------------
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT"); E=ao.data.edit_bones
for n,p,a,b in BONES: q=E.new(n); q.head,q.tail=a,b; q.parent=E[p]; q.use_connect=False; q.use_deform=True
bpy.ops.object.mode_set(mode="OBJECT"); print("REC swing",len(BONES),"bones")
args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
bpy.ops.wm.save_as_mainfile(filepath=args[0] if args else bpy.data.filepath,compress=True)
