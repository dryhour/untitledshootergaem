"""Graverobber's prison jumpsuit, mask, hair, irons and belt, in studs, over the uniformed woman (base.py). Everything is made twice: q=0 the few faces the game gets, q=1 the fine one they are painted from.
The tools are Jumper's (../jumper/shape.py) and Ace's (../ace/kit.py)."""
import sys,os,math; sys.path.insert(0,os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"jumper"))
import bpy; from shape import *; from shape import V,PARTS; from mathutils import noise,geometry; from mathutils.bvhtree import BVHTree
GROUP=[]; _at=[0]
def grp(n): GROUP.extend([n]*(len(PARTS)-len(GROUP)))      # what was made since the last call belongs to this group (painted together)
def tree(o): b=bmesh.new(); b.from_mesh(o.data); return BVHTree.FromBMesh(b)
# =================================================================================================================== the suit
armx=lambda z:lerp(1.,.76,ss(z,4.04,5.0))
isarm=lambda p:ss(abs(p[0])-(.60+(5.0-p[2])*.10),0,.09) if p[2]<5.05 else ss(abs(p[0]),.62,.80)
def ridge(x,y,z,k=1.6,s=0): n=noise.noise(V((x+s,y+3.1*s,z))); return (1-min(abs(n)*k*2,1))**2      # thin crests, wide valleys
def shirt_off(p):
    a=isarm(p); x,y,z=p; tor=.004+.018*ss(z,3.74,3.86)+.044*ss(z,3.745,3.86)*(1-ss(z,3.95,4.25))+.018*(1-ss(z,4.2,4.9)); arm=.040+.022*ss(z,3.60,3.75)*(1-ss(z,3.8,4.0)); return lerp(tor*(1-ss(z,5.12,5.30)*.8),arm*(1-.75*ss(z,4.72,5.05)),a)
def shirt_amp(p,fine=1):
    x,y,z=p; a=isarm(p); s=5. if x<0 else 0.; th=math.atan2(y,abs(x)-armx(z)); c,q=math.cos(th),math.sin(th)
    e=.010+.030*math.exp(-((z-4.02)/.20)**2)+.022*math.exp(-((z-3.72)/.10)**2)+.012*math.exp(-((z-4.75)/.18)**2)
    ar=e*(ridge(c*.75,q*.75,(z+.10*c)*4.6,s=s)*1.1-.35)
    if fine: ar+=.35*e*(ridge(c*1.6,q*1.6,(z-.12*q)*9.5,s=s+9)-.4)
    r=math.atan2(x,-(y+.03)); u,w=math.sin(r),math.cos(r); wa=math.exp(-((z-3.93)/.17)**2); pit=math.exp(-((abs(x)-.52)/.16)**2-((z-4.62)/.30)**2)
    e=(.007+.020*wa+.016*pit)*ss(z,3.74,3.82); to=e*(ridge(u*1.9,w*1.9,(z+.22*abs(x))*(1.5+.8*wa),s=17)*1.1-.35)
    if fine: to+=.22*e*(ridge(u*3.6,w*3.6,(z-.3*x)*3.6,s=31)-.4)
    return lerp(to,ar,a)*(1-ss(z,5.10,5.24))
def legs_off(p):
    x,y,z=p; hem=math.exp(-((z-1.02)/.14)**2); return .040+.030*hem+.012*ss(z,2.2,1.6)-.034*ss(z,3.45,3.66)+.045*ss(z,.96,.82)
def legs_amp(p,fine=1):
    x,y,z=p; s=7. if x<0 else 0.; th=math.atan2(y-.01,abs(x)-.345); c,q=math.cos(th),math.sin(th); kn=math.exp(-((z-2.0)/.24)**2); hem=math.exp(-((z-1.04)/.17)**2); cr=math.exp(-((z-3.08)/.22)**2); e=.009+.022*kn+.028*hem+.016*cr
    v=e*(ridge(c*.8,q*.8,(z+(.16*q if z>1.5 else .05*c))*(3.4+1.6*hem),s=s+40)*1.1-.35)
    if fine: v+=.32*e*(ridge(c*1.8,q*1.8,(z-.14*c)*8,s=s+51)-.4)
    return v*(1-ss(z,3.45,3.62))
def trim(o,gone):
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if gone(f.calc_center_median())],context="FACES"); bm.to_mesh(o.data); bm.free()
def fine_of(o,levels,amp=None):
    """a copy with four (sixteen) times the faces, with the small folds in it"""
    h=o.copy(); h.data=o.data.copy(); h.name="hi_"+o.name; bpy.context.scene.collection.objects.link(h); m=h.modifiers.new("s","SUBSURF"); m.levels=levels; bpy.context.view_layer.objects.active=h; bpy.ops.object.modifier_apply(modifier="s"); me=h.data
    if amp: c=np.array([v.co[:] for v in me.vertices]); n=np.array([v.normal[:] for v in me.vertices]); c+=n*np.array([amp(p) for p in c])[:,None]; me.vertices.foreach_set("co",c.ravel()); me.update()
    return h
def push(o,amp): me=o.data; c=np.array([v.co[:] for v in me.vertices]); n=np.array([v.normal[:] for v in me.vertices]); c+=n*np.array([amp(p) for p in c])[:,None]; me.vertices.foreach_set("co",c.ravel()); me.update()
def bits(o,least):
    """drops the little loose parts (laces and the like)"""
    bm=bmesh.new(); bm.from_mesh(o.data); left=set(bm.verts); no=[]
    while left:
        st=[left.pop()]; c=st[:]
        while st:
            for e in st.pop().link_edges:
                for w in e.verts:
                    if w in left: left.discard(w); st.append(w); c.append(w)
        no+=c if len(c)<least else []
    bmesh.ops.delete(bm,geom=no,context="VERTS"); bm.to_mesh(o.data); bm.free()
ROLL=3.60      # the sleeves are rolled up to here
def drape_out(o,z0,z1,k,w):
    """loose cloth hangs from what sticks out: pulls a garment towards the rounded-out shape round it"""
    c=np.array([v.co[:] for v in o.data.vertices]); F=MForm(pts_of(o,lambda p:abs(p[0])<.62 and z0-.1<p[2]<z1+.1),lambda z:(0,-.03),z0,z1,14,3)
    for i,p in enumerate(c):
        e=k*w(p)*ss(p[2],z0-.12,z0+.12)*(1-ss(p[2],z1-.18,z1+.02) if z1>4 else 1)
        if e>0: q=F.base(math.degrees(math.atan2(p[0],-(p[1]+.03))),min(max(p[2],z0),z1)); c[i,:2]=p[:2]*(1-e)+np.array(q[:2])*e
    o.data.vertices.foreach_set("co",c.ravel()); o.data.update()
def clothes(OB):
    """-> {name: the fine mesh}"""
    HI={}; drape_out(OB["Shirt"],3.80,5.05,.85,lambda p:1-isarm(p)); drape_out(OB["Trousers"],3.24,3.74,.75,lambda p:1); let_out(OB["Shirt"],shirt_off,6); trim(OB["Shirt"],lambda c:abs(c.x)<.66 and c.z<3.62 or abs(c.x)>.7 and c.z<ROLL+.02); HI["Shirt"]=fine_of(OB["Shirt"],2,shirt_amp); push(OB["Shirt"],lambda p:shirt_amp(p,0))
    let_out(OB["Trousers"],legs_off,4); trim(OB["Trousers"],lambda c:c.z>3.74); HI["Trousers"]=fine_of(OB["Trousers"],2,legs_amp); push(OB["Trousers"],lambda p:legs_amp(p,0))
    trim(OB["Boots"],lambda c:c.z>.98); bits(OB["Boots"],60); HI["Boots"]=fine_of(OB["Boots"],1); return HI
# =================================================================================================================== the steel mask
class Shell:
    """the mask's own surface: how far out it stands from an axis in the head, a little clear of the face and smoother than it"""
    A0=(0,-.12)
    def __init__(s,BV,clear=.030):
        s.az=np.arange(-180,181,3.); s.z=np.arange(5.38,6.36,.02); R=np.zeros((len(s.z),len(s.az)))
        for i,z in enumerate(s.z):
            for j,a in enumerate(s.az): r=math.radians(a); d=V((math.sin(r),-math.cos(r),0)); h=BV.ray_cast(V((*s.A0,z))+d*1.2,-d); R[i,j]=1.2-h[3] if h[0] else 0
        k=int(np.argmin(abs(s.z-5.52)))
        for i in range(k-1,-1,-1): R[i]=np.maximum(R[i],R[k]*(1-.05*(k-i)*.35)) if abs(1)==1 else R[i]
        for i in range(1,len(s.z)): R[i]=np.where(R[i]<.05,R[i-1]*.9,R[i])
        F=R+clear; M=F.copy()
        for _ in range(70):
            E=np.pad(M,1,mode="edge"); E[:,0]=E[:,-3]; E[:,-1]=E[:,2]; M=.4*M+.15*(E[:-2,1:-1]+E[2:,1:-1]+E[1:-1,:-2]+E[1:-1,2:]); M=np.maximum(M,F)
        def hull(X,Y):      # how far out the tightest band round these points stands
            k=[]
            for x,y in zip(X,Y):
                while len(k)>1 and (k[-1][1]-k[-2][1])*(x-k[-2][0])<=(y-k[-2][1])*(k[-1][0]-k[-2][0]): k.pop()
                k.append((x,y))
            return np.interp(X,[q[0] for q in k],[q[1] for q in k])
        mid=np.where(abs(s.az)<=33)[0]; t=np.radians(s.az[mid]); N=M.copy()
        for _ in range(2):      # bent steel: flat from the ridge of the nose to the cheeks, and from the brow to its tip
            for i,z in enumerate(s.z):
                if 5.66<z<6.16: x=N[i,mid]*np.sin(t); y=N[i,mid]*np.cos(t); h=hull(x,y); k=ss(z,5.665,5.70)*(1-ss(z,6.08,6.16)); N[i,mid]*=1+k*(h/np.maximum(y,.01)-1)
            c=np.where((s.z>5.675)&(s.z<6.13))[0]
            for j in mid: N[c,j]=lerp(N[c,j],hull(s.z[c],N[c,j]),1-ss(abs(s.az[j]),12,33))
        s.R=N
    def P(s,a,z,o=0.):
        i=min(max((z-s.z[0])/.02,0),len(s.z)-1.001); a=(a+180)%360; j=min(a/3.,len(s.az)-1.001); i0,j0=int(i),int(j); u,w=i-i0,j-j0; r=(s.R[i0,j0]*(1-u)+s.R[i0+1,j0]*u)*(1-w)+(s.R[i0,j0+1]*(1-u)+s.R[i0+1,j0+1]*u)*w; t=math.radians(a-180); return V((s.A0[0]+math.sin(t)*(r+o),s.A0[1]-math.cos(t)*(r+o),z))
    def n(s,a,z): u=s.P(a+3,z)-s.P(a-3,z); w=s.P(a,z+.03)-s.P(a,z-.03); return u.cross(w).normalized()
def inside(p,poly):
    c=False; n=len(poly)
    for i in range(n):
        (x1,y1),(x2,y2)=poly[i],poly[i-1]
        if (y1>p[1])!=(y2>p[1]) and p[0]<(x2-x1)*(p[1]-y1)/(y2-y1)+x1: c=not c
    return c
KU=.0068      # studs per degree, to lay the outline out flat
def plate(SH,outer,holes,bone,mat,off,t,q,step=(.075,.022),dent=0.,seed=0,more=()):
    """a steel plate with holes, from its outline in (degrees, height)"""
    def dense_(L):
        if not q: return L
        out=[]
        for i in range(len(L)): a,b=L[i],L[(i+1)%len(L)]; k=max(1,round(math.hypot((b[0]-a[0])*KU,b[1]-a[1])/.022)); out+=[(lerp(a[0],b[0],j/k),lerp(a[1],b[1],j/k)) for j in range(k)]
        return out
    outer=dense_(outer); holes=[dense_(h) for h in holes]; pts=[V((a*KU,z)) for L in [outer]+holes for a,z in L]; ed=[]; k=0
    for L in [outer]+holes: ed+=[(k+i,k+(i+1)%len(L)) for i in range(len(L))]; k+=len(L)
    fo=[(p.x,p.y) for p in pts[:len(outer)]]; fh=[[(a*KU,z) for a,z in h] for h in holes]; st=step[q]; xs=[p.x for p in pts]; ys=[p.y for p in pts]; B=[(pts[a],pts[b]) for a,b in ed]
    far=lambda p:min((p-geometry.intersect_point_line(p,a,b)[0].to_2d() if 0<=geometry.intersect_point_line(p,a,b)[1]<=1 else min(p-a,p-b,key=lambda v:v.length)).length for a,b in B)
    y=min(ys)+st/2; r=0
    while y<max(ys):
        x=-math.ceil(abs(min(xs))/st)*st+(st/2 if r%2 else 0)
        while x<max(xs):
            p=V((x,y))
            if inside(p,fo) and not any(inside(p,h) for h in fh) and far(p)>st*.45: pts.append(p)
            x+=st
        y+=st*.87; r+=1
    if not q: pts+=[V((a*KU,z)) for a,z in more]
    vs,es,fs,*_=geometry.delaunay_2d_cdt(pts,ed,[],0,1e-6); bm=bmesh.new(); off_=off if callable(off) else lambda a,z:off; f3=lambda p:SH.P(p.x/KU,p.y,off_(p.x/KU,p.y)+t+(dent*(noise.noise(V((p.x*9+seed,p.y*9,seed)))+.5*noise.noise(V((p.x*22,p.y*22,seed+4)))) if q else 0)); W=[bm.verts.new(f3(p)) for p in vs]
    for f in fs:
        c=sum((vs[i] for i in f),V((0,0)))/len(f)
        if inside(c,fo) and not any(inside(c,h) for h in fh): bm.faces.new([W[i] for i in f])
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.normal_update(); f=max(bm.faces,key=lambda f:f.calc_area())
    if f.normal.dot(f.calc_center_median()-V((0,-.12,5.8)))<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    low={}; ax=V((*SH.A0,0)); rim=[e for e in bm.edges if e.is_boundary]
    for v in {v for e in rim for v in e.verts}: d=V((v.co.x-ax.x,v.co.y-ax.y,0)); low[v]=bm.verts.new(v.co-d.normalized()*(t+.010))
    for e in rim: lp=e.link_loops[0]; a,b=lp.vert,lp.link_loop_next.vert; bm.faces.new((b,a,low[a],low[b]))
    return add(finish(bm),bone,mat)
mir=lambda L:[(-a,z) for a,z in reversed(L)]
EYE=[(6.5,5.880),(9,5.840),(20,5.826),(32,5.838),(39,5.868),(37,5.914),(27,5.944),(11,5.936)]
BROW_=[(0,5.700),(6.2,5.705),(6.0,5.79),(5.2,5.86),(6.5,5.915),(12,5.938),(27,5.946),(40,5.905),(50,5.872),(77,5.872),(84,5.955),(78,6.055),(58,6.110),(30,6.140),(0,6.150)]
BROW=BROW_+mir(BROW_[1:-1])
LOW_=[(0,5.730),(4.0,5.735),(6.5,5.835),(20,5.824),(33,5.838),(42,5.878),(56,5.892),(80,5.890),(87,5.80),(83,5.70),(68,5.590),(46,5.510),(24,5.478),(0,5.470)]
LOW=LOW_+mir(LOW_[1:-1])
MOUTH_=[(0,5.662),(12,5.658),(19,5.630),(19.5,5.585),(14,5.548),(0,5.540)]; MOUTH=MOUTH_+mir(MOUTH_[1:-1])
def rivets(SH,pts,off,r,q,bone="head"):
    for a,z in pts:
        for s in((1,-1) if a else (1,)): p=SH.P(a*s,z,off); n=SH.n(a*s,z); cyl(p-n*.004,p+n*.011,r,bone,"Rivet",n=10 if q else 5,prof=[(0,r),(.45,r*.94),(1,r*.5)] if q else [(0,r),(1,r*.55)])
# =================================================================================================================== hair, straps
class Hair:
    """combed back over the skull and the ears to a low knot"""
    C=V((0,-.13,5.86))
    def __init__(s,BV): s.BV=BV
    def low(s,a): return float(np.interp(abs((a+180)%360-180),[0,30,52,66,76,86,100,116,140,160,180],[6.115,6.10,6.05,5.95,5.80,5.68,5.625,5.60,5.555,5.525,5.515]))
    def pt(s,a,k,o=0.):
        """a: degrees round, k: 0 the hairline .. 1 the crown"""
        r=math.radians(a); z0=s.low(a); h=V((math.sin(r),-math.cos(r),0)); e0=math.asin(max(min((z0-s.C.z)/.40,.99),-.99)); e=lerp(e0,math.pi/2,k); d=h*math.cos(e)+V((0,0,math.sin(e))); q=s.BV.ray_cast(s.C+d*1.2,-d); R=1.2-q[3] if q[0] else .33
        ear=.050*math.exp(-((abs((a+180)%360-180)-98)/22)**2-((d.z*R+s.C.z-5.80)/.16)**2); full=.026*ss(k,0,.10)+.012*ss(k,.2,.7)-.008*math.exp(-(d.x/.05)**2)*(d.y<.2)*ss(k,.3,.6); back=.020*max(d.y,0)
        return s.C+d*(R+.012+full+ear+back+o)
def onto(BV,pts,w,t,bone,mat,off=.004,up=None):
    """a flat strap laid along points of a surface"""
    P=[]
    for p in pts: c=Hair.C; d=(V(p)-c).normalized(); h=BV.ray_cast(c+d*1.5,-d); P.append((h[0],h[1]) if h[0] else (V(p),d))
    P=[(p,(n*.4+(p-Hair.C).normalized()*.6).normalized()) for p,n in P]; S=[]
    for i,(p,n) in enumerate(P):
        a,b=P[max(i-1,0)][0],P[min(i+1,len(P)-1)][0]; d=(b-a).normalized(); s=n.cross(d).normalized()*w/2; z=p+n*off; S.append([z-s-n*.012,z-s*.96+n*t,z+s*.96+n*t,z+s-n*.012])
    return outward(loft(S,bone,mat))
def lock(path,r,bone,q,flat=.45,mat="Hair",tip=.12):
    """a strand: thick at the root, thin at the tip, flattened"""
    P=[V(p) for p in path]; S=[]; n=6 if q else 4; m=len(P)
    for i,p in enumerate(P):
        d=(P[min(i+1,m-1)]-P[max(i-1,0)]).normalized(); o=(p-V((0,-.1,p.z))).normalized(); w=d.cross(o).normalized(); o=w.cross(d); f=i/(m-1); k=r*(lerp(1,tip,f**1.6))*(.55 if i==0 else 1); S.append([p+(w*math.cos(2*math.pi*j/n)+o*math.sin(2*math.pi*j/n)*flat)*k for j in range(n)])
    bm=loft(S,bone,mat); outward(bm); return smooth(bm,2.2)
def curve(pts,k):
    """k points evenly along a smooth line through pts"""
    P=[V(p) for p in pts]; Q=[]
    for i in range(len(P)-1):
        a,b,c,d=P[max(i-1,0)],P[i],P[i+1],P[min(i+2,len(P)-1)]
        for j in range(12): t=j/12; Q.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    Q.append(P[-1]); L=[0]
    for a,b in zip(Q,Q[1:]): L.append(L[-1]+(b-a).length)
    out=[]
    for j in range(k):
        s=L[-1]*j/(k-1); i=min(int(np.searchsorted(L,s,side="right"))-1,len(Q)-2); f=(s-L[i])/max(L[i+1]-L[i],1e-9); out.append(Q[i].lerp(Q[i+1],f))
    return out
# =================================================================================================================== all of it
def gear(OB,B,HB,q):
    """HB: the head's tree (before anything is cut away)"""
    pick=lambda a,b:b if q else a; C="spine_03"; L="pelvis"
    def sel(o,names,lo=.5):
        gi={OB[o].vertex_groups[n].index for n in names if n in OB[o].vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in OB[o].data.vertices]); c=np.array([v.co[:] for v in OB[o].data.vertices]); e=np.array([e.vertices[:] for e in OB[o].data.edges]); m=w>lo; e=e[m[e[:,0]]&m[e[:,1]]]; return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b]))
    # ------------------------------------------------------------------------------------------------------- mask: a brow plate with a nose guard over a lower plate with a barred mouth
    SH=Shell(HB); plate(SH,LOW,[MOUTH],"head","Mask",.0,.016,q,step=(.085,.020),dent=.0035,seed=2); plate(SH,BROW,[],"head","Mask",lambda a,z:.012+.010*ss(z,5.92,5.84)*(1-ss(abs(a),8,30)),.017,q,step=(.080,.020),dent=.003,seed=8,more=((0,5.78),(0,5.87),(0,5.96),(0,6.06),(20,6.0),(-20,6.0),(42,5.99),(-42,5.99)))
    for a in(-12.2,-4.1,4.1,12.2):
        z0=5.530; z1=5.672; pts=[SH.P(a,z,.012) for z in((z0,5.60,z1) if not q else np.linspace(z0,z1,7))]; tube(pts,.0088,"head","Bar",n=pick(4,8),sub=1)
    rivets(SH,[(50,5.925),(71,5.930),(0,5.955),(15,5.965)],.030,.0125,q); rivets(SH,[(27,5.515),(9,5.503),(77,5.66)],.017,.0115,q)
    if q: rivets(SH,[(30,5.975),(73,6.035),(50,6.090),(17,6.118)],.030,.0085,q); rivets(SH,[(47,5.560),(24,5.575),(23,5.640),(30,5.80),(62,5.64)],.017,.0085,q)
    grp("mask")
    # ------------------------------------------------------------------------------------------------------- hair
    HR=Hair(HB); n=pick(20,72); rows=pick((0,.09,.26,.44,.62,.80,.95),[0,.03,.07]+list(np.linspace(.12,.98,18))); S=[]
    ang=[360*i/n for i in range(n)]
    S.append([HR.pt(a,0,-.030) for a in ang])
    for k in rows:
        S.append([HR.pt(a,k,(.0045*math.sin(a*.5+7*math.sin(math.radians(a)))+.004*noise.noise(V((a*.35,k*1.5,2)))) *ss(k,0,.1) if q else 0) for a in ang])
    bm=loft(S,"head","Hair",caps=(0,1)); outward(bm); smooth(bm,2.2); b_=bm.copy(); BH=BVHTree.FromBMesh(b_); MH=BVHTree.FromPolygons(*(lambda b:([v.co.copy() for v in b.verts],[[v.index for v in f.verts] for f in b.faces]))(b_))
    grp("hair")
    tail=curve([(0,.10,5.660),(0,.205,5.640),(0,.300,5.590),(0,.372,5.480),(0,.410,5.330),(.006,.425,5.200),(.012,.432,5.110)],pick(8,26)); rad=lambda f:float(np.interp(f,[0,.14,.22,.40,.62,.82,1],[.085,.052,.050,.074,.070,.046,.006])); S=[]; m=pick(7,40)
    for i,p in enumerate(tail):
        f=i/(len(tail)-1); d=(tail[min(i+1,len(tail)-1)]-tail[max(i-1,0)]).normalized(); w=V((1,0,0)); o=w.cross(d).normalized(); S.append([p+(w*math.cos(2*math.pi*j/m)*1.12+o*math.sin(2*math.pi*j/m)*.86)*rad(f)*(1+(.075*noise.noise(V((j*.55,f*1.6,5)))+.05*math.sin(j*2.4+f*3) if q else 0)) for j in range(m)])
    bm=loft(S,"head","Hair"); outward(bm); smooth(bm,2.2); tp=curve(tail,60)[10]; td=(curve(tail,60)[12]-tp).normalized(); cyl(tp-td*.020,tp+td*.020,.060,"head","Tie",n=pick(7,16),prof=[(0,.054),(.3,.062),(.7,.062),(1,.054)] if q else [(0,.060),(1,.060)]); grp("tail")
    sp=lambda L,o:[SH.P(a,z,o_) for (a,z),o_ in zip(L,o)]
    for path,r in((sp([(24,6.20),(30,6.13),(37,6.03),(42,5.92),(44,5.80),(43,5.70)],(-.03,.032,.040,.036,.034,.030)),.027),(sp([(-33,6.19),(-41,6.10),(-47,5.99),(-50,5.88)],(-.03,.034,.040,.034)),.022)): lock(curve(path,pick(5,14)),r,"head",q,flat=.34)
    grp("locks")
    # ------------------------------------------------------------------------------------------------------- the leather straps that hold the mask on, over the hair
    def round_(a0,z0,a1,z1,k,sag=0): return [HR.C+V((math.sin(math.radians(lerp(a0,a1,t))),-math.cos(math.radians(lerp(a0,a1,t))),(lerp(z0,z1,t)-sag*math.sin(math.pi*t)-HR.C.z)/.36)) for t in np.linspace(0,1,k)]
    for s in(1,-1):
        a=SH.P(80*s,6.01,.004); onto(BH,round_(79*s,6.005,180*s,5.985,pick(8,24)),.062,.012,"head","Leather"); onto(BH,round_(84*s,5.785,180*s,5.755,pick(8,24)),.056,.012,"head","Leather",off=.008)
    top=[V((0,-math.cos(t),math.sin(t)))+HR.C for t in np.linspace(math.radians(50),math.radians(164),pick(10,26))]; onto(BH,top,.062,.012,"head","Leather"); grp("straps")
    p,nr,*_=BH.ray_cast(HR.C+V((.10,1.5,.12)),V((0,-1,0))); 
    for x,z in((.105,5.985),(-.105,5.755)): p,nr,*_=BH.ray_cast(V((x,1.2,z)),V((0,-1,0))); box(p+V((0,.016,0)),(.060,.018,.082),"head","Buckle",ch=pick(0,.004),rot=(0,0,-math.degrees(math.atan2(nr.x,nr.y))))
    q0=SH.P(0,6.150,.022); box(q0+V((0,.012,.012)),(.078,.020,.050),"head","Buckle",ch=pick(0,.004),rot=(-32,0,0)); grp("buckles")
    # ------------------------------------------------------------------------------------------------------- grey tee at her neck, the suit's turned-down collar, its zip
    n=pick(14,56); BS=tree(OB["Shirt"])
    bm=loft([[V((rx*math.sin(2*math.pi*i/n),cy-ry*math.cos(2*math.pi*i/n),z+dz*math.cos(2*math.pi*i/n))) for i in range(n)] for z,rx,ry,cy,dz in((5.06,.40,.275,.01,-.03),(5.21,.350,.262,.0,-.045),(5.305,.285,.252,-.014,-.050),(5.345,.238,.232,-.030,-.050),(5.352,.226,.220,-.034,-.050),(5.335,.218,.212,-.034,-.050))],C,"Tee",caps=(0,0)); outward(bm); smooth(bm); grp("tee")
    S=[]; k=pick(15,58)
    for i in range(k):
        a=lerp(11,349,i/(k-1)); r=math.radians(a); d=V((math.sin(r),-math.cos(r)*.93,0)); fr=ss(math.cos(r),-.1,.95); en=ss(min(a,360-a),11,40); o=V((0,-.005,0)); z0=lerp(5.375,5.150,fr); st=lerp(.075,.045,fr); rr=lerp(.292,.330,fr); wide=lerp(.150,.185,math.exp(-((min(a,360-a)-20)/14)**2))
        tip=o+d*(rr+wide); h=BS.ray_cast(V((tip.x,tip.y,6)),V((0,0,-1))); zt=min(h[0].z if h[0] else 4.9,z0+.01); 
        if fr>.35:      # in front the collar lies on the chest
            tip=o+d*(rr+.02)+V((math.copysign(.055,d.x)*fr,0,z0-wide*.95)); h=BS.ray_cast(V((tip.x,-2,tip.z)),V((0,1,0))); f_=ss(fr,.35,.8); tb=o+d*(rr+wide)+V((0,0,0)); tb.z=zt+.02; tc=V((tip.x,(h[0].y if h[0] else tip.y)-.020,tip.z)); tip=tb.lerp(tc,f_)
        elif h[0] and h[0].z>z0-.17: tip.z=zt+.020
        else: hr=BS.ray_cast(o+d*1.2+V((0,0,z0-.12)),-d); tip=(hr[0] if hr[0] else o+d*(rr+.03)+V((0,0,z0-.12)))+d*.022
        ed=.010*(noise.noise(V((a*.05,1,1))) if q else 0); base_=o+d*(rr-.010)+V((0,0,z0-.09)); up=o+d*(rr-.012)+V((0,0,z0+st)); ov=o+d*(rr+.026)+V((0,0,z0+st-.006)); mid=ov.lerp(tip,.55)+d*.020+V((0,0,.018)); un=tip-d*.012+V((0,0,-.012))
        S.append([base_,up,ov,mid+d*ed,tip+V((0,0,ed)),un])
    bm=loft(S,C,"Suit"); outward(bm); smooth(bm,1.6); grp("collar")
    T=MForm(pts_of(OB["Shirt"],lambda p:abs(p[0])<.57 and 3.70<p[2]<5.15),lambda z:(0,-.045),3.74,5.10,16,1)
    if q:      # what is only painted on: the flap over the zip, the zip, the chest pockets
        ray=lambda x,z:(lambda h:h[0].y if h[0] else -.45)(BVf.ray_cast(V((x,-2,z)),V((0,1,0)))); BVf=tree(OB["HiShirt"])
        def strip(x0,x1,z0,z1,o,mat,nz=60,nx=6):
            bm=bmesh.new(); G=[[bm.verts.new((lerp(x0,x1,i/nx),ray(lerp(x0,x1,i/nx),lerp(z0,z1,j/nz))-(o if 0<i<nx and 0<j<nz else -.006),lerp(z0,z1,j/nz))) for i in range(nx+1)] for j in range(nz+1)]
            for a,b in zip(G,G[1:]):
                for i in range(nx): bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
            for f in bm.faces: f.smooth=True
            add(bm,C,mat)
        strip(-.052,.052,3.76,5.10,.010,"Suit"); strip(-.017,.017,3.76,5.10,.016,"Zip",nz=80,nx=5); y=ray(0,5.0); box((0,y-.026,4.985),(.020,.010,.060),C,"Buckle",ch=.003); box((0,y-.020,5.022),(.034,.014,.024),C,"Buckle",ch=.003)
        for s in(1,-1): x0,x1=sorted((.150*s,.385*s)); strip(x0,x1,4.44,4.72,.011,"Suit",22,20); strip(x0-.006,x1+.006,4.665,4.755,.020,"Suit",10,20); xm=(x0+x1)/2; cyl((xm,ray(xm,4.69)-.018,4.692),(xm,ray(xm,4.69)-.028,4.692),.013,C,"Buckle",n=10)
        grp("shirt")
    # ------------------------------------------------------------------------------------------------------- rolled sleeves, bare forearms, the gloves' cuffs
    W="lowerarm_l"; X=True; LA=["lowerarm_l","lowerarm_twist_01_l"]; FA=MForm(pts_of(OB["Shirt"],lambda p:p[0]>.72 and p[2]<4.0),line(W),ROLL,3.95,7,2); n=pick(11,48); jag=lambda i,z:(.010*noise.noise(V((i*7./n*2,z*9,3)))+.006*math.sin(5*2*math.pi*i/n+z*30)) if q else 0
    for mm in(0,1):      # (left, right)
        for z0,z1,o in((ROLL-.055,ROLL+.105,.018),):
            prof=[(z1+.010,-.012),(z1+.004,.022),(lerp(z0,z1,.62),.040),(lerp(z0,z1,.5),.028),(z0+.020,.036),(z0,.016),(z0+.012,-.030)] if q else [(z1+.008,-.008),(z1,.026),(z0+.022,.036),(z0,.014),(z0+.012,-.030)]
            bm=loft([[FA.P(360*i/n,z,o+jag(i+mm*9,z)) for i in range(n)] for z,o in prof],W,"Suit",caps=(0,0)); outward(bm); smooth(bm,1.8)
            if mm: m=PARTS.pop(); [setattr(v.co,"x",-v.co.x) for v in m[0].verts]; bmesh.ops.reverse_faces(m[0],faces=m[0].faces[:]); PARTS.append((m[0],"lowerarm_r",m[2],False))
    grp("rolls")
    HF=MForm(sel("Hands",LA+["hand_l"],.7),line(W),3.10,3.30,5,1,dz=.05); n=pick(10,40); wr=lambda a,z:HF.P(a,min(z,3.28)); S=[]
    c0=line(W)(3.28)[0]
    for z in pick((3.26,3.40,3.52,3.62),np.linspace(3.26,3.62,12)): k_=1.02+.30*ss((z-3.26)/.36,0,.9); S.append([V((c0+(p.x-c0)*k_,p.y*k_,z)) for p in(HF.P(360*i/n,3.28) for i in range(n))])
    bm=loft(S,W,"Arm",X,caps=(0,0)); outward(bm); smooth(bm,2.2); grp("arms")
    bm=loft([[HF.P(360*i/n,z,o+(jag(i,z)*.5)) for i in range(n)] for z,o in((3.115,.002),(3.125,.014),(3.215,.012),(3.300,.016),(3.312,.012),(3.300,-.012))[0 if q else 1:]],W,"Glove",X,caps=(0,0)); outward(bm); smooth(bm,1.6)
    ring(HF,3.175,3.232,W,"Strap",.010,.012,mir=X,n=n); p=HF.P(70,3.203,.024); box(p,(.055,.012,.066),W,"Strap",X,rot=(0,0,70),ch=pick(0,.004)); grp("cuffs")
    # ------------------------------------------------------------------------------------------------------- the broken irons: left wrist, right ankle
    def iron(at,z0,z1,t,n,gap,bone,g,links,down):
        """a cuff that no longer shuts, with a lug and what is left of its chain; at(a,z,off)"""
        S=[]; a0=g+gap/2; m=pick(n,n*4)
        for i in range(m+1):
            a=a0+(360-gap)*i/m; w=(.006*noise.noise(V((a*.03,z0,1))) if q else 0); P=((z0,0),(z0,t),(z1,t),(z1,0)) if not q else ((z0+.006,0),(z0,t*.3),(z0,t*.8),(z0+.007,t),(z1-.007,t),(z1,t*.8),(z1,t*.3),(z1-.006,0)); S.append([at(a,z,o+.004+w) for z,o in P])
        loft(S,bone,"Iron"); zm=(z0+z1)/2; h=z1-z0
        for a in(a0+3,): p=at(a,zm,t*.5+.010); d=(p-at(a,zm,-.1)).normalized(); box(p+d*.014,(.050,.040,h*.86),bone,"Iron",ch=pick(0,.005),rot=(0,0,math.degrees(math.atan2(d.x,-d.y))))      # the end that was broken off
        a=g+180; p=at(a,zm,t); d=(p-at(a,zm,-.1)).normalized(); s=V((d.y,-d.x,0)); cyl(p+d*.004-V((0,0,h*.42)),p+d*.004+V((0,0,h*.42)),.020,bone,"Iron",n=pick(5,12))      # its hinge
        a=g+(75 if links else 0); p=at(a,zm,t); d=(p-at(a,zm,-.1)).normalized(); s=V((d.y,-d.x,0)); box(p+d*.010,(.052,.036,.046),bone,"Iron",ch=pick(0,.004),rot=(0,0,math.degrees(math.atan2(d.x,-d.y)))); grp("irons")
        c=p+d*.050+V((0,0,-.012)); w=.034; ln=.060; r=.0105
        for i in range(links):
            e=(d if i%2==0 else s); k=pick(6,20); R=[]
            for j in range(k):
                t_=2*math.pi*j/k; u,v_=math.cos(t_),math.sin(t_); y=v_*(ln-.004)*1.; x=u*w*(1 if q else 1.08); o_=e*u*1.0+V((0,0,1))*v_; o_.normalize(); b=e.cross(V((0,0,1))); mm_=pick(4,8); R.append([c+e*x+V((0,0,y))+(o_*math.cos(2*math.pi*z/mm_)+b*math.sin(2*math.pi*z/mm_))*r*(1 if q else 1.2) for z in range(mm_)])
            bm=loft(R+[R[0]],bone,"Iron",caps=(0,0)); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-5); outward(bm); smooth(bm,2.2) if q else 0; c=c+down*(.092)+d*(.004*(i+1)); grp(f"link{i}")
    arm=lambda a,z,o:(lambda p,x0:V((x0+(p.x-x0)*1.10,p.y*1.10,z))+(V((p.x-x0,p.y,0)).normalized()*(o+.012)))(HF.P(a,3.28),line(W)(3.28)[0])
    iron(arm,3.355,3.455,.024,10,46,W,-35,3,V((.10,0,-1)).normalized())
    k_=len(PARTS); BO=MForm(pts_of(OB["Boots"],lambda p:p[0]>0 and .40<p[2]<.80),lambda z:(.375,.02),.44,.74,5,1); iron(lambda a,z,o:BO.P(a,z,o),.535,.655,.028,11,40,"calf_l",-25,3,V((.05,-.02,-1)).normalized())
    for i in range(k_,len(PARTS)): m=PARTS[i]; [setattr(v.co,"x",-v.co.x) for v in m[0].verts]; bmesh.ops.reverse_faces(m[0],faces=m[0].faces[:]); PARTS[i]=(m[0],"calf_r",m[2],False)
    # ------------------------------------------------------------------------------------------------------- webbing belt, a pouch, a loop with a crowbar in it
    F_=MForm(np.concatenate([pts_of(OB["Trousers"],lambda p:3.50<p[2]<3.75),pts_of(OB["Shirt"],lambda p:3.60<p[2]<3.75 and abs(p[0])<.66)]),lambda z:(0,0),3.56,3.74,4,3); BR=F_.R.max(0); n=pick(18,72)
    class BT:      # the belt goes straight up and down
        P=staticmethod(lambda a,z,o=0:V((math.sin(math.radians(a))*(lambda r:r+o)(float(np.interp((a%360)/360*F_.N,np.arange(F_.N+1),np.append(BR,BR[0])))),-math.cos(math.radians(a))*(float(np.interp((a%360)/360*F_.N,np.arange(F_.N+1),np.append(BR,BR[0])))+o),z)))
    ring(BT,3.600,3.735,L,"Web",.0,.030,n=n); y=BT.P(0,3.668,.044).y; box((0,y,3.668),(.150,.030,.112),L,"Buckle",ch=pick(0,.007)); box((0,y-.016,3.668),(.085,.012,.052),L,"Dark",ch=pick(0,.004)) if q else 0
    if q: box((.135,y+.004,3.668),(.050,.022,.146),L,"Web",ch=.006); [cyl(BT.P(a,3.668,.040),BT.P(a,3.668,.046),.012,L,"Buckle",n=10) for a in(-30,-40,-50,30,40,50)]
    grp("belt")
    a=-52; r=math.radians(a); nn=V((math.sin(r),-math.cos(r),0)); p=BT.P(a,3.585,.040)+nn*.050; box(p,(.190,.100,.235),L,"Pouch",ch=pick(0,.018),rot=(0,0,a),taper=(.95,.92)); box(p+nn*.008+V((0,0,.075)),(.200,.108,.115),L,"Pouch",ch=pick(0,.014),rot=(0,0,a)); box(p+nn*.060+V((0,0,.018)),(.036,.014,.090),L,"Leather",ch=pick(0,.003),rot=(0,0,a)); grp("pouch")
    a=88; p=BT.P(a,3.668,.044); cx=p.x+.052; cy=p.y-.01
    ring_=[V((cx+.052*math.cos(t),cy+.058*math.sin(t),0)) for t in np.linspace(0,2*math.pi,pick(6,20),endpoint=False)]; loft([[v+V((0,0,z)) for v in ring_] for z in(3.500,3.570)],L,"Leather",caps=(0,0)); outward(PARTS[-1][0]); box((p.x+.012,cy,3.610),(.018,.075,.21),L,"Leather",ch=pick(0,.003)); grp("loop")
    path=curve([(cx+.01,cy+.004,2.94),(cx+.006,cy,3.20),(cx,cy,3.56),(cx,cy,3.78),(cx,cy-.022,3.868),(cx,cy-.078,3.905),(cx,cy-.135,3.872),(cx,cy-.165,3.815)],pick(11,40)) if q else [V(v) for v in((cx+.01,cy+.004,2.94),(cx+.008,cy+.002,3.06),(cx,cy,3.76),(cx,cy-.022,3.868),(cx,cy-.078,3.905),(cx,cy-.135,3.872),(cx,cy-.165,3.815))]; S=[]; m=6
    for i,p in enumerate(path):
        d=(path[min(i+1,len(path)-1)]-path[max(i-1,0)]).normalized(); u=V((1,0,0)); w=u.cross(d).normalized(); lo=ss(p.z,3.08,2.95) if i<len(path)*.5 else 0; hi=ss(p.y,cy-.11,cy-.165); f=max(lo,hi); S.append([p+u*math.cos(2*math.pi*(j+.5)/m)*.026*lerp(1,1.25,f)+w*math.sin(2*math.pi*(j+.5)/m)*.026*lerp(1,.22,f) for j in range(m)])
    loft(S,L,"Crow"); grp("crowbar")
    # ------------------------------------------------------------------------------------------------------- laces, painted only
    if q:
        BB=tree(OB["Boots"])
        for s in(1,-1):
            f=lambda x,z:(lambda h:h[0]+h[1]*.010 if h[0] else V((x,-.2,z)))(BB.ray_cast(V((x*s,-1.5,z)),V((0,.93,-.05)).normalized())); zs=[.40,.47,.54,.61,.68,.75,.82]
            for i,z in enumerate(zs):
                for x in(.315,.435): p=f(x,z); cyl(p-V((0,.004,0)),p+V((0,-.010,0)),.014,"calf_l","Buckle",n=10,prof=[(0,.014),(.5,.013),(1,.007)])
                if i<len(zs)-1:
                    for x0,x1 in((.315,.435),(.435,.315)): tube([f(lerp(x0,x1,t),lerp(z,zs[i+1],t))+V((0,-.004,0)) for t in np.linspace(0,1,6)],.0085,"calf_l","Lace",n=6,sub=2)
        grp("boots")
