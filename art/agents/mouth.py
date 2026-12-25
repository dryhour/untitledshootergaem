"""Gives a head made from art/character's man or woman a mouth that opens.

    import mouth; mouth.add(head_object, armature_object)

Adds the bones `jaw` (child of head, at the hinge, axes like the head bone's: a turn of +15 degrees about its X opens the
mouth), `lip_l` and `lip_r` (mouth corners); slits the skin between the lips; weights lower lip, chin and jaw; and makes a
mesh PlayerBase_Mouth: a dark mouth with teeth, for the texture Mouth.png of this folder. Do it BEFORE lite.py (which keeps
the two sides of the slit together). See README.md. Everything here is measured in studs; the .blend is in S studs a unit."""
import bpy,bmesh,heapq,math,os,numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
S=3.483333
SKIN=("Skin","M_Skin")
def ss(x,a,b): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
def corner(u): return .5*np.minimum(np.asarray(u,float),1)**2.6      # how much of the way the lips' edges go with each other toward the corners
def coords(o,s=S): a=np.empty(len(o.data.vertices)*3,np.float32); o.data.vertices.foreach_get("co",a); return a.reshape(-1,3).astype(float)*s
def eye_at(ao,s=S): return np.array(ao.data.bones["eye_l"].head_local)*s
def hinge(ao,s=S): e=eye_at(ao,s); return np.array((0,e[1]+.265,e[2]-.085))
def skin_faces(o,names=SKIN):
    m=[x.name.split(".")[0] if x else "" for x in o.data.materials]; return [p for p in o.data.polygons if not m or m[p.material_index] in names]
# ------------------------------------------------------------------ where the lips meet
def lip_line(o,ao,names=SKIN,s=S):
    """-> array of (x,y,z): the crease between the lips from her right corner to her left"""
    P=coords(o,s); fs=skin_faces(o,names); T=BVHTree.FromPolygons([V(p) for p in P],[list(p.vertices) for p in fs]); ez=eye_at(ao,s)[2]
    def y(x,z):
        h=T.ray_cast(V((x,-3,z)),V((0,1,0)))[0]; return h.y if h else 9.
    zs=np.arange(ez-.330,ez-.170,.0010)
    def valleys(x):
        Y=np.array([y(x,z) for z in zs]); out=[]
        for i in range(8,len(zs)-8):
            if Y[i]>=Y[i-3:i+4].max()-1e-9:
                k=30; p=Y[i]-max(Y[max(0,i-k):i].min(),Y[i+1:i+1+k].min())      # how far both lips stand out in front of it
                if p>.0006: out.append((p,zs[i],Y[i]))
        return out
    m=[v for v in valleys(0) if v[1]<ez-.21]; assert m,"no crease between the lips found"; m=max(m); L={0:(0,m[2],m[1])}
    for k in(-1,1):
        z=m[1]
        for i in range(1,26):
            x=k*i*.004; c=[v for v in valleys(x) if abs(v[1]-z)<.0065]
            if not c: break
            c=max(c); z=c[1]; L[k*i]=(x,c[2],z)
    n=min(max(L),-min(L)); assert n>12,("lips too short",n); n=min(n,21)
    return np.array([L[i] for i in range(-n,n+1)])
def slit(o,line,names=SKIN,s=S):
    """splits the skin along the edges nearest the crease; marks both sides in the vertex attribute `slit` (+k above, -k below)"""
    me=o.data; bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); lay=bm.verts.layers.int.get("slit") or bm.verts.layers.int.new("slit"); m=[x.name.split(".")[0] if x else "" for x in me.materials]
    ok={v for f in bm.faces if not m or m[f.material_index] in names for v in f.verts}; LX,LY,LZ=line.T
    def off(p):
        x=p.x*s; k=np.clip(x,LX[0],LX[-1]); return math.sqrt((x-k)**2+(p.y*s-np.interp(k,LX,LY))**2*.5+(p.z*s-np.interp(k,LX,LZ))**2)
    near={v:off(v.co) for v in ok if abs(v.co.x*s)<.13 and abs(v.co.z*s-LZ.mean())<.06 and v.co.y*s<LY.max()+.04}
    A=min(near,key=lambda v:(v.co*s-V(line[0])).length); B=min(near,key=lambda v:(v.co*s-V(line[-1])).length); D={A:0}; H=[(0,A.index,A)]; fr={}
    while H:
        d,_,v=heapq.heappop(H)
        if v is B: break
        if d>D[v]: continue
        for e in v.link_edges:
            w=e.other_vert(v)
            if w not in near or e.is_boundary: continue
            c=d+e.calc_length()*s*(1+((near[v]+near[w])/2/.0025)**2)
            if c<D.get(w,1e9): D[w]=c; fr[w]=(v,e); heapq.heappush(H,(c,w.index,w))
    path=[B]; E=[]
    while path[-1] is not A: v,e=fr[path[-1]]; path.append(v); E.append(e)
    path.reverse(); worst=max(near[v] for v in path); at=[v.co.copy() for v in path]
    bmesh.ops.split_edges(bm,edges=E); KD={}
    for v in bm.verts:
        if abs(v.co.x*s)<.13:
            for k,p in enumerate(at):
                if (v.co-p).length<1e-7: KD.setdefault(k,[]).append(v)
    # the slit's edge is now two chains from corner to corner: the one whose skin lies higher is the upper lip
    of={v:k for k,q in KD.items() for v in q}; pair={k for k,q in KD.items() if len(q)==2}; seen=set(); CH=[]
    for k in sorted(pair):
        for v in KD[k]:
            if v in seen: continue
            st=[v]; seen.add(v); c=[]
            while st:
                w=st.pop(); c.append(w)
                for e in w.link_edges:
                    x=e.other_vert(w)
                    if e.is_boundary and x in of and of[x] in pair and x not in seen: seen.add(x); st.append(x)
            r=set(c); 
            for _ in range(4): r|={e.other_vert(w) for w in r if w not in of or w in c for e in w.link_edges}
            r-=set(of); CH.append((sum(w.co.z for w in r)/len(r),c))
    assert len(CH)==2,("the slit is not one cut",[len(c) for _,c in CH]); CH.sort(key=lambda q:q[0])
    for (_,c),g in zip(CH,(-1,1)):
        for v in c: v[lay]=g*of[v]
    n=sum(len(q)==2 for q in KD.values()); bm.to_mesh(me); bm.free(); me.update(); return n,worst
# ------------------------------------------------------------------ the jaw's weights
def solve(P,E,fix,rounds=1500):
    """smooth values over a mesh between those fixed: fix[i] is a number or nan"""
    w=np.where(np.isnan(fix),.5,fix); free=np.isnan(fix); L=1/np.maximum(np.linalg.norm(P[E[:,0]]-P[E[:,1]],axis=1),1e-4); t=np.zeros(len(P)); np.add.at(t,E[:,0],L); np.add.at(t,E[:,1],L); t=np.maximum(t,1e-9)
    for _ in range(rounds):
        a=np.zeros(len(P)); np.add.at(a,E[:,0],L*w[E[:,1]]); np.add.at(a,E[:,1],L*w[E[:,0]]); w=np.where(free,a/t,w)
    return w
def jaw_field(o,ao,line,names=SKIN,s=S,gap=(.018,.016)):
    """-> how much each vertex of the skin goes with the jaw (nan: no skin), how much with lip_l, lip_r"""
    P=coords(o,s); ey=eye_at(ao,s); H=hinge(ao,s); xc=line[-1][0]; C=line[-1]; sk={i for p in skin_faces(o,names) for i in p.vertices}; sl=np.zeros(len(P),int)
    if "slit" in o.data.attributes: o.data.attributes["slit"].data.foreach_get("value",sl)
    ax=abs(P[:,0]); d=H[1:]-C[1:]; ln=np.linalg.norm(d); d/=ln; q=P[:,1:]-C[1:]; t=np.clip(q@d/ln,0,1); below=np.maximum(q[:,0],0)*d[1]-q[:,1]*d[0]; b=.016+.085*t      # studs under the line from the corner to the hinge
    fix=np.full(len(P),np.nan); lz=np.interp(P[:,0],line[:,0],line[:,2]); front=ax<xc*1.0
    fix[(below>b*1.35)|front&(P[:,2]<lz-gap[0])&(P[:,1]<C[1]+.03)]=1; fix[(below<-b*.75)|front&(P[:,2]>lz+gap[1])]=0
    g=o.vertex_groups.get("neck_01"); nk=np.zeros(len(P))
    if g:
        for v in o.data.vertices:
            for x in v.groups:
                if x.group==g.index: nk[v.index]=x.weight
    fix[(P[:,2]<ey[2]-.485)|(P[:,1]>ey[1]+.215)&(P[:,2]<ey[2]-.24)|(P[:,1]>H[1]-.01)|(nk>.75)]=0
    soft=((P[:,1]>ey[1]-.0)&(P[:,2]<ey[2]-.36)|(P[:,1]>ey[1]+.075))&(fix==1); fix[soft]=np.nan      # under the chin it fades toward the neck
    u=ax/xc; fix[sl>0]=corner(u[sl>0]); fix[sl<0]=1-corner(u[sl<0])
    for i in np.where(sl!=0)[0]:
        if u[i]>.97: fix[i]=.5
    E=np.array([e.vertices[:] for e in o.data.edges]); w=solve(P,E,fix); lip=[]
    for k in(1,-1): r=np.linalg.norm((P-C*np.array((k,1,1)))*np.array((1,.6,1)),axis=1); lip.append(.9*(1-ss(r,.004,.065)))
    no=np.array([i not in sk for i in range(len(P))]); w[no]=np.nan; return w,lip[0],lip[1]
def groups(o): return {g.name:g for g in o.vertex_groups}
def rows(o): n=[g.name for g in o.vertex_groups]; return [{n[g.group]:g.weight for g in v.groups if g.weight>0} for v in o.data.vertices]
def write(o,R):
    """vertex weights from a list of {bone: weight}: four at most, summing to one"""
    names=sorted({k for r in R for k in r}); [o.vertex_groups.remove(g) for g in list(o.vertex_groups)]; G={n:o.vertex_groups.new(name=n) for n in names}
    for i,r in enumerate(R):
        q=sorted(((w,k) for k,w in r.items()),reverse=True)[:4]; t=sum(w for w,_ in q); q=[(w/t,k) for w,k in q if w/t>.01]; t=sum(w for w,_ in q)
        for w,k in q: G[k].add([i],w/t,"REPLACE")
def bones(ao,line,s=S):
    bpy.context.view_layer.objects.active=ao; ao.hide_set(False); bpy.ops.object.mode_set(mode="EDIT"); eb=ao.data.edit_bones
    for n,p in(("jaw",hinge(ao,s)),("lip_l",line[-1]),("lip_r",line[0])):
        b=eb.get(n) or eb.new(n); b.use_connect=False; b.parent=eb["head"]; b.head=V(p)/s; b.tail=V(p)/s+V((0,0,.12/s)); b.align_roll(eb["head"].z_axis); b.use_deform=True
    bpy.ops.object.mode_set(mode="OBJECT")
# ------------------------------------------------------------------ the mouth's inside
def inside(ao,line,s=S,segs=8,name="PlayerBase_Mouth"):
    """a bag behind the lips, two rows of teeth, a tongue"""
    LX,LY,LZ=line.T; xc=LX[-1]; at=lambda x:V((x,np.interp(x,LX,LY),np.interp(x,LX,LZ))); VS,FS,UV,JW=[],[],[],[]
    def v(p,uv,j): VS.append(V(p)); UV.append(uv); JW.append(j); return len(VS)-1
    def grid(R,want):
        """rows of vertices -> quads whose front looks the way want(centre) says"""
        for a,b in zip(R,R[1:]):
            for i in range(len(a)-1):
                f=[a[i],a[i+1],b[i+1],b[i]]; q=[VS[k] for k in f]; c=sum(q,V())/4; n=(q[2]-q[0]).cross(q[3]-q[1])
                if n.length<1e-9: continue
                FS.append(f if n.dot(want(c))>0 else f[::-1])
    us=np.sin(np.linspace(-1,1,segs+1)*math.pi/2*.92)/math.sin(math.pi/2*.92); mid=at(0)+V((0,.075,0))
    # the bag: rows go from just behind the lip, back and up (or down), to a wall at the back. u of the picture: 0 lip .. 1 deep
    def bag(k):
        R=[]
        for dy,dz,sx,g in((-.002,.005,1.06,.02),(.014,.018,1.12,.12),(.040,.040,1.05,.35),(.125,.058,.88,.95)):
            r=[]
            for u in us: p=at(u*xc); e=1-abs(u)**7; j=float(corner(abs(u))); r.append(v(p+V((u*xc*(sx-1),dy*(.35+.65*e)+(.007 if dy<.01 else .018)*(1-e),k*dz*(.45+.55*e))),(.02+.44*(u+1)/2,.98-.94*g),j if k>0 else 1-j))
            R.append(r)
        return R
    U,D=bag(1),bag(-1); grid(U,lambda c:mid-c); grid(D,lambda c:mid-c); grid([U[-1],D[-1]],lambda c:V((0,-1,0))); [grid([[r[i] for r in U],[r[i] for r in D]],lambda c:mid-c) for i in(0,-1)]
    # teeth: a front and the edge you see from below or above
    def teeth(k,dy,top,edge,w,j,seg=6):
        R=[[],[],[]]
        for i in range(seg+1):
            u=-1+2*i/seg; x=u*xc*w; p=V((x,at(0).y+dy+.62*x*x/.09,at(0).z)); t=(.52+.46*i/seg)
            for r,(yy,zz,tv) in enumerate(((.003*k*0,top,.98),(0,edge,.60),(.016,edge,.52))): R[r].append(v(p+V((0,yy,zz)),(t,tv),j))
        grid(R[:2],lambda c:V((0,-1,0))); grid(R[1:],lambda c:V((0,0,-k)))
    teeth(1,.020,.030,-.0125,.80,0); teeth(-1,.031,-.034,-.0085,.72,1)
    # the tongue
    R=[]
    for yy,zz,wd in((.050,-.030,.55),(.085,-.018,.60),(.130,-.026,.50)): R.append([v(at(0)+V((q*xc*wd,yy,zz-.010*q*q*2)),(.55+.4*(q+1)/2,.05+.35*(yy-.05)/.08),1) for q in(-1,-.4,.4,1)])
    grid(R,lambda c:V((0,-.2,1)))
    old=bpy.data.objects.get(name)
    if old: bpy.data.objects.remove(old)
    me=bpy.data.meshes.new(name); me.from_pydata([p/s for p in VS],[],FS); u=me.uv_layers.new(name="UVMap")
    for l in me.loops: u.data[l.index].uv=UV[l.vertex_index]
    m=bpy.data.materials.get("Mouth") or bpy.data.materials.new("Mouth"); m.diffuse_color=(.12,.03,.03,1); me.materials.append(m); [setattr(p,"use_smooth",True) for p in me.polygons]
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    write(o,[{k:w for k,w in(("jaw",j),("head",1-j)) if w>0} for j in JW]); o.parent=ao; o.modifiers.new("Armature","ARMATURE").object=ao; return o
def follow(o,mats,ref,W,ao,reach=.09,s=S):
    """soft things over the skin (a mask, a scarf, a chin strap) take the jaw weights of the skin under them. `mats`: their materials' names; ref: the head's points, faces and field W as add() made them"""
    P0,F0=ref; T=BVHTree.FromPolygons([V(p) for p in P0],F0); P=coords(o,s); m=[x.name.split(".")[0] for x in o.data.materials]; vs={i for p in o.data.polygons if m[p.material_index] in mats for i in p.vertices}; R=rows(o); n=0; w=np.full(len(P),np.nan)
    for i in vs:
        h,_,f,d=T.find_nearest(V(P[i]))
        if h is None or d>reach: continue
        q=F0[f]; k=np.array([1/max((V(P0[j])-h).length,1e-5) for j in q]); w[i]=min(max(float((k*W[q]).sum()/k.sum()),0),1); n+=1
    for i in np.where(~np.isnan(w))[0]:
        if w[i]>.01: R[i]={**{k:x*(1-w[i]) for k,x in R[i].items()},"jaw":R[i].get("jaw",0)*(1-w[i])+w[i]}
    write(o,R); return n
def add(o,ao,skin=SKIN,cloth=(),s=S,line=None,make_inside=True):
    """the whole thing. `cloth`: materials of the same mesh that lie on the jaw and move with it. Returns what follow() needs for other meshes: (points, faces), field"""
    line=lip_line(o,ao,skin,s) if line is None else line; n,worst=slit(o,line,skin,s); bones(ao,line,s); w,ll,lr=jaw_field(o,ao,line,skin,s); R=rows(o); P=coords(o,s); F0=[list(p.vertices) for p in skin_faces(o,skin)]
    for i,x in enumerate(w):
        if x!=x: continue
        r={k:q*(1-x) for k,q in R[i].items()}; r["jaw"]=x; a,b=min(ll[i],1),min(lr[i],1); r={k:q if k=="jaw" else q*(1-a-b) for k,q in r.items()}; r["lip_l"],r["lip_r"]=a*(1-x),b*(1-x)      # the lip bones hang from the head and take only from its share: the jaw alone opens the mouth, corners half way
        R[i]={k:q for k,q in r.items() if q>.004}
    write(o,R); W=np.nan_to_num(w)
    if cloth: print("MOUTH cloth over the jaw",follow(o,cloth,(P,F0),W,ao,s=s))
    m=inside(ao,line,s) if make_inside else None
    print(f"MOUTH line z {line[len(line)//2][2]:.3f} corners x {line[0][0]:.3f} {line[-1][0]:.3f} z {line[-1][2]:.3f}; {n} pairs slit, at most {worst:.4f} off the crease; hinge {np.round(hinge(ao,s),3)}; inside {len(m.data.polygons) if m else 0} tris")
    return (P,F0),W
def masked(o,ao,mats,female=False,s=S,reach=.16):
    """for a face behind a mask: no mouth, but the bones, and `mats` (of mesh o) go with the jaw as softly as cloth, by the base character's own face"""
    p=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","character","PlayerBaseFemale_Game.blend" if female else "PlayerBase_Game.blend")
    with bpy.data.libraries.load(p) as (a,b): b.objects=["PlayerBase_Head","Armature"]
    h,ar=b.objects; d=eye_at(ao,s)-eye_at(ar,s); me=h.data
    for v in me.vertices: v.co+=V(d)/s
    h.modifiers.clear(); h.parent=None; line=lip_line(h,ao,SKIN,s); bones(ao,line,s); w,_,_=jaw_field(h,ao,line,SKIN,s,gap=(.055,.060)); P=coords(h,s); F0=[list(q.vertices) for q in skin_faces(h)]
    n=follow(o,mats,(P,F0),np.nan_to_num(w),ao,reach,s); bpy.data.objects.remove(h); bpy.data.objects.remove(ar)
    for i in [i for i in bpy.data.images if i.name.startswith("PlayerBase_Skin")]: bpy.data.images.remove(i)      # (nothing of the base body may stay in the file)
    bpy.data.orphans_purge(do_recursive=True); print("MOUTH behind a mask:",n,"points go with the jaw; hinge",np.round(hinge(ao,s),3)); return (P,F0),np.nan_to_num(w)
def open_mouth(ao,deg):
    """for pictures: turns the jaw"""
    p=ao.pose.bones["jaw"]; p.rotation_mode="XYZ"; p.rotation_euler=(math.radians(deg),0,0); bpy.context.view_layer.update()
def picture(path,size=256):
    """Mouth.png: left half the bag (red at the lip, black at the back), right half teeth above, tongue below"""
    rng=np.random.default_rng(3); y,x=np.mgrid[0:size,0:size]/(size-1.); g=1-y      # y up in uv; row 0 is the bottom for Blender
    v=y; a=np.zeros((size,size,3)); L=x<.5
    deep=np.clip((.98-v)/.94,0,1)[...,None]; bag=np.array((.30,.085,.075))*(1-deep)**1.8+np.array((.030,.008,.008)); a[:]=bag
    u=(x-.52)/.46; th=np.abs(((u*10)%1)-.5)*2; tooth=np.array((.78,.73,.62))*(1-.55*ss(th,.80,1.0))[...,None]; up=ss(v,.82,.98)[...,None]; tooth=tooth*(1-up)+np.array((.42,.16,.15))*up; tooth=tooth*(1-.25*np.abs(2*u-1)[...,None]**2); T=(~L)&(v>.46); a[T]=tooth[T]
    G=(~L)&(v<=.46); tongue=np.array((.42,.15,.14))*(1-.55*(v/.46))[...,None]; a[G]=tongue[G]; a=np.clip(a+rng.normal(0,.008,(size,size,1)),0,1)
    im=bpy.data.images.new("Mouth",size,size); q=np.ones((size,size,4),np.float32); q[...,:3]=a; im.pixels.foreach_set(q.ravel()); im.filepath_raw=path; im.file_format="PNG"; im.save()
