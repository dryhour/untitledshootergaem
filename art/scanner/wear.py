"""Zemlya's uniform, gear and hair, in studs, over the uniformed woman (base.py). The tools are Jumper's (../jumper/shape.py) and Ace's (../ace/kit.py)."""
import sys,os,math,random; sys.path.insert(0,os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"jumper"))
from shape import *; from shape import V,PARTS; from mathutils.bvhtree import BVHTree
DEC=[]      # pictures laid on by bake.py: (which, side it faces, middle across, middle up, width, height)
def tree(*L):
    b=bmesh.new()
    for o in L: b.from_mesh(o.data if hasattr(o,"data") else o)
    return BVHTree.FromBMesh(b)
def clothes(OB,B):
    arm=lambda p:ss(abs(p[0])-(.60+(5.0-p[2])*.10),0,.09) if p[2]<5.05 else ss(abs(p[0]),.62,.80)
    def off(p):
        a=arm(p); z=p[2]; cuff=ss(z,3.24,3.42) if abs(p[0])>.8 else 1
        return lerp(.012+.034*ss(z,3.70,3.80)*(1-ss(z,3.98,4.16)),.036*(.3+.7*cuff)*(1-.62*ss(z,4.35,4.85)),a)
    def amp(p):
        a=arm(p); x,y,z=p; cx=lerp(1.,.76,ss(z,4.04,5.0)); th=math.atan2(y,(abs(x)-cx)); s=1.4 if x>0 else 2.9; r=math.atan2(x,-(y+.03)); belly=(1-a)*ss(z,3.66,3.78)*(1-ss(z,3.98,4.14))*.012*math.sin(8*r+1.5*math.sin(2*r)+9*(z-3.8))
        near=math.exp(-((z-4.04)/.28)**2)*.020+math.exp(-((z-3.45)/.16)**2)*.010+.006
        return a*near*crease(z,th,.20 if z>3.7 else .14,s)*ss(z,3.26,3.38)*(1-ss(z,4.6,4.85))+belly
    let_out(OB["Shirt"],off,3,amp)
    def tamp(p):
        x,y,z=p; th=math.atan2(y,abs(x)-.345); return (.015*math.exp(-((z-2.0)/.26)**2)+.016*math.exp(-((z-1.22)/.16)**2)+.009*math.exp(-((z-3.05)/.18)**2)+.004)*crease(z,th,.21,1.6 if x>0 else 3.1)*(1-ss(z,3.2,3.45))*ss(z,.98,1.1)
    let_out(OB["Trousers"],lambda p:.016+.078*math.exp(-((p[2]-1.10)/.13)**2)*ss(p[2],.93,1.00),2,tamp); let_out(OB["Hands"],lambda p:.008 if p[2]<3.12 else .004,1)
    me=OB["Boots"].data; c=np.array([v.co[:] for v in me.vertices]); k=.17*nss(c[:,2],.86,1.0); m=np.sign(c[:,0])*.375; c[:,0]=m+(c[:,0]-m)*(1-k); c[:,1]=.05+(c[:,1]-.05)*(1-k); me.vertices.foreach_set("co",c.ravel()); me.update()      # the tops of her boots go up inside the trousers
def face(o):
    """her own face on the shared one: a finer jaw and nose, lips that meet, cheekbones"""
    me=o.data; c=np.array([v.co[:] for v in me.vertices]); sx=np.sign(c[:,0]); ax=np.abs(c[:,0]); d=np.zeros_like(c)
    A=lambda q,s:np.exp(-(((np.stack([ax,c[:,1],c[:,2]],1)-np.array(q))/np.array(s))**2).sum(1))
    front=nss(c[:,1],-.10,-.26)*nss(c[:,2],5.44,5.50)
    jaw=front*np.exp(-((c[:,2]-5.565)/.085)**2)*nss(ax,.05,.17); d[:,0]-=sx*.031*jaw
    nose=A((.030,-.53,5.725),(.034,.05,.040)); d[:,0]-=sx*.0085*nose*np.minimum(ax/.02,1); tip=A((0,-.555,5.745),(.030,.03,.028)); d[:,1]+=.010*tip; d[:,2]+=.005*tip
    br=A((0,-.52,5.82),(.028,.04,.06)); d[:,1]+=.004*br
    ck=A((.165,-.41,5.775),(.06,.09,.045)); d[:,0]+=sx*.007*ck; d[:,1]-=.006*ck
    chin=A((0,-.47,5.52),(.075,.06,.045)); d[:,0]-=sx*.014*chin*np.minimum(ax/.03,1); d[:,1]-=.004*chin
    rd=A((.115,-.50,5.955),(.075,.05,.030)); d[:,1]+=.010*rd
    ey=A((.108,-.44,5.879),(.062,.12,.040)); d[:,2]+=np.where(c[:,2]>5.879,-.10,.07)*(c[:,2]-5.879)*ey; d[:,0]+=sx*.07*(ax-.108)*ey
    lip=np.exp(-((ax/.085)**2+((c[:,1]+.50)/.05)**2)); mz=5.641; up=lip*np.exp(-((c[:,2]-5.655)/.022)**2)*(c[:,2]>=mz); lo=lip*np.exp(-((c[:,2]-5.622)/.026)**2)*(c[:,2]<mz); d[:,2]-=.004*up; d[:,2]+=.004*lo; d[:,1]+=.003*(up+lo)
    c+=d; me.vertices.foreach_set("co",c.ravel()); me.update()
# =================================================================================================================== hair
def sheet(G,U,Vv,bone,mat,closed=True,mir=False,lim=2.4):
    """a grid of points (across the strands, then along them), with where each is along the hair kept in a uv map for bake.py"""
    bm=bmesh.new(); R=[[bm.verts.new(p) for p in r] for r in G]; n=len(G[0]); uv=bm.loops.layers.uv.new("old"); F=[]
    for j in range(len(G)-1):
        for i in range(n if closed else n-1):
            k=(i+1)%n; f=bm.faces.new((R[j][i],R[j][k],R[j+1][k],R[j+1][i])); f.smooth=True
            for l,(a,b) in zip(f.loops,((i,j),(i+1,j),(i+1,j+1),(i,j+1))): l[uv].uv=(U(a,b),Vv(a,b))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update(); add(bm,bone,mat,mir); return bm
def strand(path,r,bone,mat="Hair",mir=False,n=6,ends=(.3,.12),seed=0.,flat=1.,lobes=0,squash=0):
    """a lock of hair along a path"""
    P=[V(p) for p in path]; G=[]; u=None; m=len(P); L=[0]
    for a,b in zip(P,P[1:]): L.append(L[-1]+(b-a).length)
    for i,p in enumerate(P):
        d=(P[min(i+1,m-1)]-P[max(i-1,0)]).normalized(); u=frame(d)[0] if u is None else (u-d*u.dot(d)).normalized(); w=d.cross(u); t=i/(m-1); k=r*lerp(1,ends[0],max(1-t/.22,0)**1.6)*lerp(1,ends[1],max((t-.45)/.55,0)**1.5)
        G.append([p+(u*math.cos(2*math.pi*j/n)+w*math.sin(2*math.pi*j/n)*flat)*k*(1+.10*math.sin(lobes*2*math.pi*j/n+7*L[i]/max(r,.01)*.35)) for j in range(n)])
    c=2*math.pi*r; bm=sheet(G,lambda i,j:seed+i/n*c,lambda i,j:L[j],bone,mat,mir=mir); outward(bm); return smooth(bm,2.6)
CEN=V((0,-.135,5.965)); BUN=V((0,.205,6.135)); BD=(BUN-CEN).normalized()
LINE=[(0,-.42,6.150),(.075,-.415,6.150),(.145,-.395,6.125),(.200,-.355,6.080),(.235,-.305,6.020),(.255,-.255,5.955),(.272,-.215,5.905),(.280,-.165,5.905),(.286,-.105,5.910),(.284,-.045,5.880),(.262,.000,5.790),(.215,.035,5.700),(.140,.060,5.640),(.060,.070,5.615),(0,.072,5.610)]
def hairline(n):
    """n points round the edge of her hair, evenly spaced"""
    P=[V(p) for p in LINE]+[V((-p[0],p[1],p[2])) for p in LINE[-2:0:-1]]; Q=[]
    for i in range(len(P)):
        a,b,c,d=P[i-1],P[i],P[(i+1)%len(P)],P[(i+2)%len(P)]
        for k in range(8): t=k/8; Q.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    L=[0]
    for a,b in zip(Q,Q[1:]+Q[:1]): L.append(L[-1]+(b-a).length)
    out=[]; 
    for i in range(n):
        s=L[-1]*i/n; k=max(j for j in range(len(Q)) if L[j]<=s); t=(s-L[k])/(L[k+1]-L[k]); out.append(Q[k].lerp(Q[(k+1)%len(Q)],t))
    return out,L[-1]
def slerp(a,b,t): w=a.angle(b); return a.copy() if w<1e-4 else (a*math.sin((1-t)*w)+b*math.sin(t*w))/math.sin(w)
def scalp(HB):
    """distance out from CEN to her head, the ears left out"""
    def f(d):
        q=V(d); h=HB.ray_cast(CEN,q); r=h[3] if h[0] else .3
        s=abs(q.x)/q.length; return min(r,.268/s) if s>.6 and r*s>.262 else r
    return f
def hair(HB):
    N=64; line,per=hairline(N); f=scalp(HB); T=[0,.035,.09,.17,.28,.42,.57,.72,.86,.95]; W=random.Random(7); lock=[W.uniform(-.5,.5) for _ in range(N)]; G=[]; R=[]
    for t in T:
        r=[]
        for i,p in enumerate(line):
            a=(p-CEN).normalized(); d=slerp(a,BD,t); r.append(f(d))
        R.append(r)
    R=np.array(R)
    for _ in range(3): R[2:-1]=.5*R[2:-1]+.25*(R[1:-2]+R[3:]); R[1:]=.6*R[1:]+.2*(np.roll(R[1:],1,1)+np.roll(R[1:],-1,1))
    for j,t in enumerate(T):
        g=[]
        for i,p in enumerate(line):
            a=(p-CEN).normalized(); d=slerp(a,BD,t); top=max(d.z,0); th=(-.006,.012,.024,.032,.036,.038,.036,.033,.034,.040)[j]; th*=1+.35*top*(1-abs(2*t-.8))
            groove=(.0045*lock[i]+.0032*math.sin(i*2*math.pi/N*19+2.2*math.sin(3.1*t+i*.35)))*min(j/2,1)*(1-.3*t); g.append(CEN+d*(max(R[j,i],f(d)-.004 if j else 0)+th+groove))
        G.append(g)
    sheet(G,lambda i,j:i/N*per,lambda i,j:T[j]*.55,"head","Hair")
    # the bun: a rope of hair wound twice round, tucked under itself, over a round core
    ax=(BD+V((0,.55,-.05))).normalized(); u=V((1,0,0)); w=ax.cross(u).normalized(); c=BUN+ax*.012
    ball(c+ax*.045,.098,"head","Hair",n=12,m=5); bm=PARTS[-1][0]; uv=bm.loops.layers.uv.new("old")
    for fc in bm.faces:
        for l in fc.loops: q=l.vert.co-c; l[uv].uv=(.9+math.hypot(q.dot(u),q.dot(w))*1.6,math.atan2(q.dot(u),q.dot(w))*.09)
    path=[]
    for i in range(44): t=i/43; a=2*math.pi*2.15*t+2.2; r=.108*(1-t)**.70+.012; path.append(c+ax*(.020+.098*t**.75)+(u*math.cos(a)+w*math.sin(a))*r)
    strand(path,.050,"head",n=9,ends=(.7,.35),seed=.3,lobes=3)
    path=[c+ax*(.004+.012*math.sin(3*a))+(u*math.cos(a+.4)+w*math.sin(a+.4))*(.120+.006*math.sin(2*a)) for a in np.linspace(0,2*math.pi*.98,22)]; strand(path,.026,"head",n=6,ends=(.4,.3),seed=.7)
    ring_=[c-ax*.012+(u*math.cos(a)+w*math.sin(a))*.104 for a in np.linspace(0,2*math.pi,15)]; tube(ring_,.016,"head","Tie",n=6,sub=1)
    # what works loose: by the temples, at the nape, off the bun
    on_=lambda p,o:(lambda h:h[0]+h[1]*o)(HB.find_nearest(V(p)))
    for sd in(1,-1):
        P_=[((.215,-.330,6.085),.010),((.246,-.318,6.020),.020),((.266,-.296,5.950),.020),((.277,-.276,5.880),.018),((.279,-.270,5.810),.018),((.270,-.280,5.740),.018),((.250,-.300,5.665+.02*(sd<0)),.020)]
        strand([on_((sd*x,y,z),o) for (x,y,z),o in P_],.018,"head",n=6,ends=(.8,.07),seed=.1+.2*(sd<0),flat=.50); strand([on_((sd*x,y+.030,z),o*.8) for (x,y,z),o in P_[:5]],.012,"head",n=5,ends=(.8,.07),seed=.15+.2*(sd<0),flat=.5)
    return line
# =================================================================================================================== gear
def dense(pts,step):
    out=[V(pts[0])]
    for a,b in zip(pts,pts[1:]):
        a,b=V(a),V(b); k=max(1,round((b-a).length/step)); out+=[a.lerp(b,(i+1)/k) for i in range(k)]
    for _ in range(3): out=[out[0]]+[(out[i-1]+out[i]*2+out[i+1])/4 for i in range(1,len(out)-1)]+[out[-1]]
    return out
def onto(BV,pts,w,t,bone,mat,mir=False,off=.004,sink=.01):
    """a flat strap laid along points of a surface"""
    P=[BV.find_nearest(V(p))[:2] for p in pts]; S=[]
    for i,(p,n) in enumerate(P):
        a,b=P[max(i-1,0)][0],P[min(i+1,len(P)-1)][0]; d=(b-a).normalized(); s=n.cross(d).normalized()*w/2; q=p+n*off; S.append([q-s-n*sink,q-s+n*t,q+s+n*t,q+s-n*sink])
    outward(loft(S,bone,mat,mir))
def gear(OB,B,HB):
    def sel(o,names,lo=.5):
        gi={OB[o].vertex_groups[n].index for n in names if n in OB[o].vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in OB[o].data.vertices]); c=np.array([v.co[:] for v in OB[o].data.vertices]); e=np.array([e.vertices[:] for e in OB[o].data.edges]); m=w>lo; e=e[m[e[:,0]]&m[e[:,1]]]
        return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b]))
    T=MForm(pts_of(OB["Shirt"],lambda p:abs(p[0])<.57 and 3.80<p[2]<5.2),lambda z:(0,-.045),3.86,5.12,13,3)
    BT=MForm(np.concatenate([pts_of(OB["Trousers"],lambda p:p[2]>2.9),pts_of(OB["Shirt"],lambda p:p[2]<4.0 and abs(p[0])<.66)]),lambda z:(0,-.01),3.20,3.86,10,3)
    LA=["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l"]; FA=MForm(sel("Shirt",LA+["upperarm_l"],.6),line("lowerarm_l"),3.26,3.95,10,2); UA=MForm(pts_of(OB["Shirt"],lambda p:p[0]>.60 and 4.1<p[2]<5.2),line("upperarm_l"),4.20,5.12,12,2)
    leg=lambda z:(.348,.02); TH=MForm(sel("Trousers",["thigh_l"],.8),leg,2.12,3.10,12,2); KN=MForm(sel("Trousers",["thigh_l","calf_l"],.6),leg,1.62,2.30,9,2); C="spine_03"; X=True; BV=tree(OB["Shirt"])
    # ------------------------------------------------------------------------------------------------------- a listening headset over the hair, its microphone at her mouth
    HH=tree(OB["Head"]) ; b=bmesh.new(); b.from_mesh(OB["Head"].data)
    for q,bo,m,mi in PARTS:
        if m=="Hair" and len(q.verts)>600: me=bpy.data.meshes.new("t"); q.to_mesh(me); b.from_mesh(me)
    HH=BVHTree.FromBMesh(b); e=V((.262,-.128,5.815))
    cyl(e,e+V((.112,0,0)),.100,"head","Shell",X,n=14,prof=[(0,.082),(.14,.098),(.40,.103),(.70,.096),(.90,.080),(1,.058)]); cyl(e+V((.104,0,0)),e+V((.120,0,0)),.044,"head","Dark",X,n=10,ch=.005); cyl(e+V((.010,0,0)),e+V((-.040,0,0)),.092,"head","Rubber",X,n=14)
    O=V((0,-.118,5.95)); S=[]; m=22
    for i in range(m+1):
        a=math.radians(lerp(-97,97,i/m)); d=V((math.sin(a),0,math.cos(a))); h=HH.ray_cast(O+d*1.,-d); r=(h[0]-O).length; S.append([d,r])
    r=np.array([q[1] for q in S]); 
    for _ in range(2): r[1:-1]=np.maximum(.5*r[1:-1]+.25*(r[:-2]+r[2:]),r[1:-1]-.002)
    r[:3]=r[-3:]=np.maximum(r[:3],.318)
    loft([[O+q[0]*(k-.012)+V((0,-w_,0)),O+q[0]*(k+.014)+V((0,-w_,0)),O+q[0]*(k+.024)+V((0,-w_*.6,0)),O+q[0]*(k+.024)+V((0,w_*.6,0)),O+q[0]*(k+.014)+V((0,w_,0)),O+q[0]*(k-.012)+V((0,w_,0))] for q,k,w_ in((q,k,.030) for q,k in zip(S,r))],"head","Web")
    box((.325,-.118,5.925),(.024,.052,.12),"head","Dark",X,ch=.006)
    tube([e+V((.070,-.070,-.060)),(.318,-.27,5.670),(.245,-.44,5.605),(.140,-.548,5.600)],.0085,"head","Rubber",n=5,sub=4); cyl((.165,-.535,5.600),(.092,-.580,5.600),.020,"head","Rubber",n=8,prof=[(0,.011),(.2,.020),(.8,.020),(1,.011)])
    tube([e+V((.060,.030,-.090)),(.330,-.05,5.60),(.350,-.02,5.45),(.345,-.05,5.30)],.009,C,"Rubber",n=5,sub=3)
    # ------------------------------------------------------------------------------------------------------- the neck: undershirt, then the jacket's collar standing open
    HD=pts_of(OB["Head"],lambda p:5.24<p[2]<5.56 and math.hypot(p[0],p[1])<.36 and p[1]>-.30); NK=MForm(HD,lambda z:(0,lerp(.02,-.06,ss(z,5.28,5.48))),5.34,5.46,5,1,dz=.03); N=24; ro=lambda a:-.030*math.cos(math.radians(a))
    bm=loft([[V((rx*math.sin(2*math.pi*i/N),cy-ry*math.cos(2*math.pi*i/N),z)) for i in range(N)] for z,rx,ry,cy in((5.12,.42,.32,.0),(5.24,.34,.275,-.005))]+[[NK.P(360*i/N,z+ro(360*i/N),o) for i in range(N)] for z,o in((5.355,.022),(5.425,.018),(5.438,.012),(5.425,-.004))],C,"Under",caps=(0,0)); outward(bm); smooth(bm)
    S=[]
    for i in range(25):
        a=16+(344-16)*i/24; r=math.radians(a); bk=ss(-math.cos(r),-.95,.4); d=V((math.sin(r)*1.05,-math.cos(r)*.95,0)); o=V((0,.012,0)); z1=5.385+.115*bk; R=.262+.020*(1-bk)*abs(math.sin(r)); z0=5.16; f_=.050; dn=.100+.055*(1-bk)
        S.append([o+d*(R+.060)+V((0,0,z0)),o+d*(R+.016)+V((0,0,lerp(z0,z1,.6))),o+d*(R)+V((0,0,z1-.012)),o+d*(R+.006)+V((0,0,z1+.006)),o+d*(R+.024)+V((0,0,z1+.002)),o+d*(R+f_+.018)+V((0,0,z1-dn+.012)),o+d*(R+f_+.004)+V((0,0,z1-dn)),o+d*(R+.040)+V((0,0,z1-dn-.03))])
    bm=loft(S,C,"Uniform",caps=(1,1)); outward(bm); smooth(bm,1.1)
    onto(BV,[(0,-.6,z) for z in np.linspace(5.13,4.55,7)],.105,.024,C,"Uniform",off=.010)      # the fly of the jacket, buttons hidden
    # ------------------------------------------------------------------------------------------------------- chest rig: a low panel, three magazines, straps over the shoulders and across the back
    drape(T,[(-60,3.93),(60,3.93),(60,4.36),(46,4.46),(-46,4.46),(-60,4.36)],C,"Molle",.004,.034,cu=15,cv=[4.10,4.28],ch=.012)
    drape(T,[(58,3.95),(122,3.98),(122,4.24),(58,4.32)],C,"Molle",.002,.030,mir=X,cu=16,cv=[4.12],ch=.010); drape(T,[(120,3.98),(240,3.98),(240,4.24),(120,4.24)],C,"Molle",.004,.030,cu=20,cv=[4.12],ch=.010)
    for z in(4.04,4.17): drape(T,[(62,z),(118,z),(118,z+.032),(62,z+.032)],C,"Web",.030,.009,mir=X,ch=0,cu=18,cv=[],down=.002)
    fy=lambda x,z:T.P(math.degrees(math.atan2(x,.47)),z,.036).y
    for x in(-.185,0,.185):
        y=fy(x,4.17)-.036; box((x,y,4.150),(.164,.078,.30),C,"Cloth",ch=.013,rot=(-2,0,0)); box((x,y-.004,4.262),(.172,.086,.115),C,"Cloth",ch=.013,rot=(-2,0,0)); box((x,y-.046,4.205),(.040,.012,.115),C,"Web",ch=0,rot=(-2,0,0)); box((x,y-.053,4.185),(.052,.010,.022),C,"Dark",ch=0,rot=(-2,0,0))
    top=[]
    for a in np.linspace(-58,58,9): r=math.radians(a); d=V((0,math.sin(r),math.cos(r))); h=next(h for h in(BV.ray_cast(V((x,.02,4.80))+d*1.5,-d) for x in(.36,.40,.44,.48)) if h[0]); top.append((h[0].y+d.y*.012,h[0].z+d.z*.012))
    def low(a,z): p=T.P(a,z,.012); return(p.y,p.z)
    top=[low(38,4.40),low(35,4.60),low(33,4.78)]+top+[low(148,4.70),low(152,4.45),low(155,4.18)]
    def strap(P,x0,x1,mat,lift=0):
        S=[]
        for i,(y,z) in enumerate(P): a,b=P[max(i-1,0)],P[min(i+1,len(P)-1)]; d=V((b[0]-a[0],b[1]-a[1])).normalized(); n=V((-d.y,d.x)); q=ss(z,4.7,5.1); k=lambda x,o:V((x+.045*q,y+n.x*o,z+n.y*o-(x-x0)*.22*q)); S.append([k(x0,lift-.03),k(x0,lift+.012),k(x0+.016,lift+.024),k(x1-.016,lift+.024),k(x1,lift+.012),k(x1,lift-.03)])
        loft(S,C,mat,X)
    strap(top,.262,.372,"Molle"); strap(top[1:-1],.300,.336,"Web",.012)
    p=T.P(35,4.55,.050); box(p,(.085,.022,.050),C,"Dark",X,ch=.005,rot=(0,0,35))
    # name over the heart, the earth waves on the other strap
    p=T.P(-19,4.72,.0); box(p+V((-.0,-.008,0)),(.235,.016,.075),C,"Patch",ch=0,rot=(-14,0,-15)); DEC.append(("name","-Y",p.x,p.z,.226,.068))
    # radio high on her left, its cable up to the headset
    p=T.P(39,4.60,.085); r=math.radians(39); n_=V((math.sin(r),-math.cos(r),0)); box(p,(.112,.070,.17),C,"Cloth",ch=.012,rot=(-4,0,39)); box(p+V((0,0,.055)),(.094,.054,.215),C,"Dark",ch=.009,rot=(-4,0,39)); q=p+V((0,0,.150)); cyl(q+V((.028,.020,0)),q+V((.028,.020,.045)),.016,C,"Dark",n=8,ch=.004); cyl(q+V((.028,.020,.04)),q+V((.045,.050,.36)),.0085,C,"Rubber",n=6); cyl(q+V((-.022,-.016,0)),q+V((-.022,-.016,.028)),.012,C,"Steel",n=8); box(p+n_*.036+V((0,0,.085)),(.060,.008,.040),C,"Glass",ch=0,rot=(-4,0,39))
    tube([q+V((0,0,-.01)),q+V((.015,.03,.12)),(.345,-.20,5.13),(.345,-.05,5.30)],.009,C,"Rubber",n=5,sub=3)
    # ------------------------------------------------------------------------------------------------------- her back: the scanner's set, two aerials, a coil of cable
    by=T.P(180,4.5,.02).y; box((0,by+.075,4.60),(.46,.150,.52),C,"Pack",ch=.026,taper=(.95,.92)); box((0,by+.085,4.885),(.43,.135,.075),C,"Pack",ch=.022,taper=(.94,.86)); box((0,by+.158,4.50),(.36,.050,.26),C,"Cloth",ch=.016,taper=(.95,.8)); box((0,by+.164,4.60),(.37,.052,.07),C,"Cloth",ch=.012); box((0,by+.194,4.575),(.05,.012,.10),C,"Web",ch=0)
    for x in(.170,-.170): box((x,by+.095,4.62),(.030,.130,.565),C,"Web",ch=.005)
    box((0,by+.158,4.775),(.225,.020,.105),C,"Patch",ch=0); DEC.append(("back","+Y",0,4.775,.215,.095))
    ax_=V((-.165,by+.080,4.90)); cyl(ax_,ax_+V((0,0,.055)),.024,C,"Dark",n=8,ch=.005); cyl(ax_+V((0,0,.05)),ax_+V((-.030,.050,.72)),.010,C,"Rubber",n=6,prof=[(0,.012),(.3,.009),(1,.006)]); cyl(ax_+V((-.029,.049,.70)),ax_+V((-.031,.051,.735)),.012,C,"Rubber",n=6)
    ax_=V((.165,by+.080,4.90)); cyl(ax_,ax_+V((0,0,.19)),.024,C,"Rubber",n=8,prof=[(0,.024),(.15,.026),(.2,.019),(.95,.017),(1,.010)])
    for k in range(3): tube([(-.268-.012*k,by+.075+.062*math.cos(t),4.50+.090*math.sin(t)) for t in np.linspace(0,2*math.pi,11)],.012,C,"Rubber",n=5,sub=1)
    box((-.275,by+.075,4.595),(.060,.036,.045),C,"Web",ch=0)
    # ------------------------------------------------------------------------------------------------------- belt, pouches, the skirt of the jacket under it, and the ground probe
    L="pelvis"; N=20; loft([[BT.P(360*i/N,z,-.012) for i in range(N)] for z in(3.62,3.765)],L,"Uniform"); ring(BT,3.640,3.775,L,"Molle",.006,.030,n=N); ring(BT,3.682,3.732,L,"Web",.032,.012,n=N); y=BT.P(0,3.71,.05).y; box((0,y,3.708),(.125,.026,.082),L,"Dark",ch=.009); box((0,y-.016,3.708),(.056,.012,.048),L,"Steel",ch=.004)
    pouch(BT,35,3.655,(.14,.070,.17),L,off=.036); pouch(BT,-34,3.655,(.100,.058,.18),L,off=.036,flap=.4,clip=False); pouch(BT,-140,3.62,(.20,.090,.21),L,off=.036); pouch(BT,142,3.62,(.17,.080,.20),L,off=.036)
    p=BT.P(92,3.62,.085)      # a geophone: it is pushed in the ground to hear footsteps
    cyl(p+V((0,0,-.10)),p+V((0,0,.10)),.052,L,"Shell",n=12,prof=[(0,.040),(.10,.052),(.82,.052),(.92,.044),(1,.030)]); cyl(p+V((0,0,-.10)),p+V((0,0,-.27)),.015,L,"Steel",n=8,prof=[(0,.017),(.35,.013),(1,.002)]); cyl(p+V((0,0,-.012)),p+V((0,0,.022)),.054,L,"Amber",n=12); cyl(p+V((0,0,.10)),p+V((0,0,.125)),.016,L,"Dark",n=6); box(p+V((-.030,0,.045)),(.050,.115,.040),L,"Web",ch=.004); box(p+V((-.040,0,0)),(.030,.080,.17),L,"Cloth",ch=.006)
    SK=40; S=[]
    for z,o,f in((3.70,.004,0),(3.60,.026,.35),(3.48,.040,.8),(3.38,.048,1),(3.31,.052,1.05),(3.296,.048,1.05),(3.306,.032,1.05),(3.40,.018,.8)):
        R=[]
        for i in range(SK): a=360*i/SK; r=math.radians(a); w=f*(.012*math.sin(8*r+1.3*math.sin(2*r))+.008*math.sin(5*r+2)); p=BT.P(a,z,o+w); p.z+=.012*math.sin(r*2+1)*f*.5-.03*max(-math.cos(r),0)*(3.7-z)/.45; R.append(p)
        S.append(R)
    bm=loft(S,"skirt","Uniform",caps=(0,0)); outward(bm); smooth(bm); drape(BT,[(-6,3.33),(6,3.33),(6,3.63),(-6,3.63)],"skirt","Uniform",.040,.024,cu=6,cv=[3.42,3.52],ch=.007,down=.05)
    # ------------------------------------------------------------------------------------------------------- sleeves: a pocket and the patch, elbows, cuffs, the tablet on her left forearm
    U="upperarm_l"; W="lowerarm_l"; Q="hand_l"
    drape(UA,[(54,4.44),(126,4.44),(126,4.72),(54,4.72)],U,"Uniform",.0,.022,mir=X,cu=18,cv=[4.58],ch=.010); drape(UA,[(52,4.68),(128,4.68),(128,4.752),(52,4.752)],U,"Uniform",.014,.018,mir=X,cu=19,cv=[],ch=.008); drape(UA,[(66,4.475),(114,4.475),(114,4.655),(66,4.655)],U,"Patch",.020,.008,mir=X,ch=0,down=.004,cu=16,cv=[])
    c_=UA.P(90,4.565); [DEC.append(("arm",s,c_.y if s=="+X" else c_.y,4.565,.200,.172)) for s in("+X","-X")]
    EL=MForm(pts_of(OB["Shirt"],lambda p:p[0]>.70 and 3.6<p[2]<4.5),lambda z:(.99,.0),3.78,4.32,8,2); drape(EL,[(136,3.90),(154,3.82),(206,3.82),(224,3.90),(224,4.18),(206,4.26),(154,4.26),(136,4.18)],"wrapShirt","Uniform",.0,.022,mir=X,cu=18,cv=[4.04],ch=.010,down=.04)
    HF=MForm(np.concatenate([sel("Hands",["hand_l"]+LA,.7),sel("Shirt",LA,.7)]),line("lowerarm_l"),3.10,3.42,6,1,dz=.06); GN=14
    bm=loft([[HF.P(360*i/GN,z,o) for i in range(GN)] for z,o in((3.09,.004),(3.10,.014),(3.18,.010),(3.27,.014),(3.285,.010),(3.28,.0))],W,"Glove",X,caps=(0,0)); outward(bm); smooth(bm,1.2); ring(HF,3.17,3.21,W,"Web",.012,.010,mir=X,n=GN); ring(FA,3.33,3.40,W,"Uniform",.004,.014,mir=X,n=GN)
    p=FA.P(8,3.63,.010); n_=V((math.sin(math.radians(8)),-math.cos(math.radians(8)),0)); [ring(FA,z,z+.045,W,"Web",.004,.010,n=12) for z in(3.53,3.69)]
    box(p+n_*.016,(.172,.034,.270),W,"Shell",ch=.012,rot=(0,0,8)); box(p+n_*.034,(.136,.008,.205),W,"Screen",ch=0,rot=(0,0,8)); DEC.append(("map","-Y",p.x+n_.x*.034,3.63,.132,.202)); [box(p+n_*.036+V((x,0,-.119)),(.020,.008,.010),W,"Rubber",ch=0,rot=(0,0,8)) for x in(-.035,0,.035)]
    p=FA.P(82,3.50,.006); HP=sel("Hands",["hand_l"],.6); bx=lambda z:max(q[0] for q in HP if abs(q[2]-z)<.03); loft([[V((bx(z)-.028,y0,z)),V((bx(z)+.016,y0+.012,z)),V((bx(z)+.016,y1-.012,z)),V((bx(z)-.028,y1,z))] for z,y0,y1 in((2.985,-.062,.050),(2.86,-.085,.078))],Q,"Pad",X)
    # ------------------------------------------------------------------------------------------------------- legs: holster, knees, blousing
    GR="thigh_r"; K="calf_l"
    for z in(2.52,2.86): ring(TH,z,z+.05,GR,"Web",.010,.012,n=14,slope=.02); m=PARTS.pop(); [setattr(v.co,"x",-v.co.x) for v in m[0].verts]; bmesh.ops.reverse_faces(m[0],faces=m[0].faces[:]); PARTS.append(m)
    c=V((-TH.P(90,2.72).x-.030,-.03,2.72)); box(c+V((.012,0,.02)),(.03,.21,.42),GR,"Poly",ch=.008); prism([(-.110,2.98),(.090,2.98),(.080,2.78),(.043,2.50),(-.071,2.48),(-.100,2.68)],c.x-.078,c.x-.004,GR,"Poly",ch=.011); prism([(-.100,2.96),(.071,2.96),(.071,3.022),(-.100,3.032)],c.x-.064,c.x-.018,GR,"Dark",ch=.006); prism([(.024,3.01),(.080,3.01),(.147,3.135),(.080,3.172)],c.x-.066,c.x-.016,GR,"Rubber",ch=.008); box((c.x+.02,-.03,3.27),(.028,.075,.62),L,"Web",ch=0,rot=(0,-5,0))
    drape(KN,[(-50,1.88),(-46,2.11),(-26,2.20),(26,2.20),(46,2.11),(50,1.88),(28,1.77),(-28,1.77)],"wrapTrousers","Shell",.0,.030,mir=X,cu=18,cv=[1.98],ch=.014,down=.05); drape(KN,[(-32,1.91),(-28,2.07),(-15,2.13),(15,2.13),(28,2.07),(32,1.91),(15,1.84),(-15,1.84)],"wrapTrousers","Rubber",.026,.014,mir=X,cu=18,cv=[1.98],ch=.010); ring(KN,1.80,1.840,"wrapTrousers","Web",.0,.010,mir=X,n=12)
def around(d): u=V((1,0,0)); w=BD.cross(u).normalized(); return math.atan2(d.dot(w),d.dot(u)),d.angle(BD)
def outside(P):
    """how far (studs) outside the edge of her hair points of the head are"""
    L=sorted(around((p-CEN).normalized()) for p in hairline(120)[0]); a=np.array([q[0] for q in L]); r=np.array([q[1] for q in L]); a=np.concatenate([a[-3:]-2*math.pi,a,a[:3]+2*math.pi]); r=np.concatenate([r[-3:],r,r[:3]]); out=[]
    for p in P: d=V(p)-CEN; t,g=around(d.normalized()); out.append((g-np.interp(t,a,r))*d.length)
    return np.array(out)
def under(c): return outside([c])[0]<-.055 or abs(c.x)>.262 and math.hypot(c.y+.128,c.z-5.815)<.080
