"""Jumper's clothes and gear, in studs, over the uniformed man (base.py). Left side only where mirrored. kit.py is Ace's."""
import sys,os,math; sys.path.insert(0,os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"ace"))
from kit import *; import numpy as np
X=True
ss=lambda x,a,b:(lambda t:t*t*(3-2*t))(min(max((x-a)/(b-a),0),1))
def nss(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
class MForm(Form):
    """a Form measured off a mesh: how far its (rounded out) skin is from an axis, all round and all the way up"""
    def __init__(s,pts,axis,z0,z1,nz,smooth=2,n=60,dz=None):
        s.N=n; s.z=np.linspace(z0,z1,nz); s.ax=[axis(z) for z in s.z]; dz=dz or (z1-z0)/nz*.75; R=[]
        for z,(cx,cy) in zip(s.z,s.ax):
            k=dz
            while (abs(pts[:,2]-z)<k).sum()<24: k*=1.4
            q=pts[abs(pts[:,2]-z)<k][:,:2]-(cx,cy); th=np.arange(n)*2*math.pi/n; d=np.stack([np.sin(th),-np.cos(th)],1); h=(d@q.T).max(1)      # support, then the hull it makes
            c=np.cos(th[:,None]-th[None]); r=np.where(c>.05,h[None]/np.maximum(c,.05),9).min(1); R.append(r)
        R=np.array(R)
        for _ in range(smooth):
            R=.5*R+.25*(np.roll(R,1,1)+np.roll(R,-1,1)); E=np.vstack([R[:1],R,R[-1:]]); R=.5*R+.25*(E[:-2]+E[2:])
        s.R=R; s.r=[(z,) for z in s.z]
    def base(s,a,z):
        f=min(max((z-s.z[0])/(s.z[-1]-s.z[0])*(len(s.z)-1),0),len(s.z)-1.0001); i=int(f); t=f-i; u=(a%360)/360*s.N; j=int(u)%s.N; k=(j+1)%s.N; w=u-int(u)
        r=lerp(lerp(s.R[i,j],s.R[i,k],w),lerp(s.R[i+1,j],s.R[i+1,k],w),t); cx=lerp(s.ax[i][0],s.ax[i+1][0],t); cy=lerp(s.ax[i][1],s.ax[i+1][1],t); a=math.radians(a); return V((cx+r*math.sin(a),cy-r*math.cos(a),z))
    def normal(s,a,z):
        e=5.; dz=.05; u=s.base(a+e,z)-s.base(a-e,z); w=s.base(a,min(z+dz,s.z[-1]))-s.base(a,max(z-dz,s.z[0])); w.z=max(w.z,.02); return u.cross(w).normalized()
    def radius(s,z): i=int(np.argmin(abs(s.z-z))); return s.R[i].mean()
def outward(bm):
    bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.normal_update(); c=sum((v.co for v in bm.verts),V())/len(bm.verts)
    if sum(f.normal.dot(f.calc_center_median()-c)*f.calc_area() for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    finish(bm); return bm
def smooth(bm,lim=1.5):
    for e in bm.edges: e.smooth=not(len(e.link_faces)==2 and e.calc_face_angle(0)>lim)
    return bm
def ring(form,z0,z1,bone,mat,off=.0,t=.02,mir=False,n=14,slope=0):
    lift=off if callable(off) else lambda a:off; P=lambda i,z,o:form.P(360*i/n,z+slope*math.sin(2*math.pi*i/n),o+lift(360*i/n))
    return loft([[P(i,z,o) for i in range(n)] for z,o in((z0,-.02),(z0,t),(z1,t),(z1,-.02))],bone,mat,mir,caps=(0,0))
def pouch(form,a,z,size,bone,mat="Cloth",mir=False,off=.0,tilt=0,flap=.36,clip=True):
    w,d,h=size; n=V((math.sin(math.radians(a)),-math.cos(math.radians(a)),0)); p=form.P(a,z,off)+n*d/2; r=(tilt,0,a)
    box(p,size,bone,mat,mir,r,ch=.016,taper=(.96,.94))
    if flap: box(p+n*.008+V((0,0,h*(.5-flap/2)+.010)),(w*1.05,d*1.04,h*flap),bone,mat,mir,r,ch=.012)
    if clip: q=p+n*(d/2+.012); box(q+V((0,0,h*.02)),(w*.20,.010,h*.72),bone,"Web",mir,r,ch=0); box(q+n*.006+V((0,0,-h*.02)),(w*.32,.016,h*.15),bone,"Dark",mir,r,ch=.004)
def pts_of(o,keep=lambda c:True):
    """points all along the edges of a mesh"""
    c=np.array([v.co[:] for v in o.data.vertices]); e=np.array([e.vertices[:] for e in o.data.edges]); m=np.array([keep(p) for p in c]); e=e[m[e[:,0]]&m[e[:,1]]]
    return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
def fur(path,r,bone,seed=1,n=7,closed=False):
    """a lumpy roll of fur along a path"""
    import random; R=random.Random(seed); S=[]; u=None; m=len(path)
    for i,p in enumerate(path):
        a,b=path[(i-1)%m if closed else max(i-1,0)],path[(i+1)%m if closed else min(i+1,m-1)]; d=(V(b)-V(a)).normalized(); u=frame(d)[0] if u is None else (u-d*u.dot(d)).normalized(); w=d.cross(u); k=1 if closed or 0<i<m-1 else .5
        S.append([V(p)+(u*math.cos(2*math.pi*(j+.5*(i%2))/n)+w*math.sin(2*math.pi*(j+.5*(i%2))/n))*r*k*R.uniform(.80,1.22) for j in range(n)])
    if closed: S.append(S[0])
    bm=loft(S,bone,"Fur",caps=(0,0) if closed else (1,1)); return smooth(bm)
# =================================================================================================================== clothes: the man's own, let out
def let_out(o,off,its=2,amp=lambda p:0):
    """moves a garment away from the body by off(point), then eases it"""
    me=o.data; c=np.array([v.co[:] for v in me.vertices]); nb=[[] for _ in c]; bnd=set(); cnt={}
    for e in me.edges: a,b=e.vertices; nb[a].append(b); nb[b].append(a)
    for p in me.polygons:
        for k in p.edge_keys: cnt[k]=cnt.get(k,0)+1
    bnd={v for k,q in cnt.items() if q==1 for v in k}; n=np.array([v.normal[:] for v in me.vertices]); c=c+n*np.array([off(p) for p in c])[:,None]
    for _ in range(its): c=np.array([p if i in bnd else p*.5+c[nb[i]].mean(0)*.5 for i,p in enumerate(c)])
    me.vertices.foreach_set("co",c.ravel()); me.update(); n=np.array([v.normal[:] for v in me.vertices]); c+=n*np.array([amp(p) for p in c])[:,None]; me.vertices.foreach_set("co",c.ravel()); me.update()
def crease(t,th,lam,k=0): s=math.sin(2*math.pi*t/lam+1.9*math.sin(th+k)+.9*math.sin(2*th+2*k)); return (abs(s)**.7)*math.copysign(1,s)
def clothes(OB,B):
    sh=OB["Shirt"]; ua=(B["upperarm_l"][0],B["upperarm_l"][1])
    arm=lambda p:ss(abs(p[0])-(.60+(5.0-p[2])*.10),0,.09) if p[2]<5.05 else ss(abs(p[0]),.62,.80)
    def off(p):
        a=arm(p); cuff=ss(p[2],3.22,3.42) if abs(p[0])>.8 else 1; z=p[2]
        return lerp(.004+.012*ss(z,4.9,5.2)+.042*ss(z,3.70,3.80)*(1-ss(z,3.95,4.12)),.050*(.3+.7*cuff),a)
    def amp(p):
        a=arm(p); x,y,z=p; c=1 if z>4.04 else 0; cx=lerp(1.,.76,ss(z,4.04,5.0)); th=math.atan2(y,(abs(x)-cx)); s=1 if x>0 else 2.2
        near=math.exp(-((z-4.04)/.30)**2)*.020+math.exp(-((z-3.42)/.20)**2)*.014+.006
        r=math.atan2(x,-(y+.045)); belly=(1-a)*ss(z,3.68,3.78)*(1-ss(z,3.96,4.12))*.015*math.sin(8*r+1.7*math.sin(2*r)+9*(z-3.8))
        return a*near*crease(z,th,.21 if z>3.7 else .15,s)*ss(z,3.24,3.36)*(1-ss(z,4.75,5.0))+belly
    let_out(sh,off,3,amp)
    def toff(p): x,y,z=p; return .022*ss(z,3.45,3.1)+.018*ss(z,1.5,1.1)*0
    def tamp(p):
        x,y,z=p; th=math.atan2(y,abs(x)-.345); return (.016*math.exp(-((z-2.0)/.28)**2)+.014*math.exp(-((z-1.25)/.20)**2)+.010*math.exp(-((z-3.05)/.18)**2)+.004)*crease(z,th,.23,1 if x>0 else 2.6)*(1-ss(z,3.2,3.45))
    let_out(OB["Trousers"],toff,2,tamp)
    let_out(OB["Hands"],lambda p:.012 if p[2]<3.12 else .006,1)      # gloves
# =================================================================================================================== the mask: the lower face again, as cloth
def mask_line(x,y): r=math.degrees(math.atan2(abs(x),-(y+.12))); return 5.772+.040*np.exp(-(x/.045)**2)+.030*ss(r,45,85)
def mask(head):
    bm=bmesh.new(); bm.from_mesh(head.data); 
    for v in bm.verts: v.co.z-=mask_line(v.co.x,v.co.y)
    bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],dist=.004,plane_co=(0,0,0),plane_no=(0,0,1),use_snap_center=True)
    for v in bm.verts: v.co.z+=mask_line(v.co.x,v.co.y)
    low=[f for f in bm.faces if (lambda c:c.z<mask_line(c.x,c.y))(f.calc_center_median())]; bm.normal_update()
    b2=bm.copy(); b2.faces.ensure_lookup_table(); idx={f.index for f in low} if bm.faces.index_update() is None else 0; b2.faces.index_update()
    bmesh.ops.delete(b2,geom=[f for f in b2.faces if f.index not in idx],context="FACES")
    # the skin keeps a little under the hem
    bmesh.ops.delete(bm,geom=[f for f in low if (lambda c:c.z<mask_line(c.x,c.y)-.07)(f.calc_center_median())],context="FACES"); bm.to_mesh(head.data); bm.free(); head.data.update()
    from mathutils.bvhtree import BVHTree
    T=BVHTree.FromBMesh(b2); b2.normal_update(); vs=list(b2.verts); bnd={v for v in vs if any(e.is_boundary for e in v.link_edges)}; want=lambda p:.022+.010*math.exp(-((p.x/.10)**2+((p.z-5.60)/.09)**2)*1.) if p.y<-.2 else .022
    for v in vs: v.co=v.co+v.normal*want(v.co)
    for r in range(16):
        new={v:v.co.lerp(sum((e.other_vert(v).co for e in v.link_edges if v not in bnd or e.is_boundary),V())/max(sum(1 for e in v.link_edges if v not in bnd or e.is_boundary),1),.5) for v in vs}
        for v,c in new.items(): v.co=c
        for v in vs:
            loc,n,_,_=T.find_nearest(v.co); h=(v.co-loc).dot(n)
            if h<.016: v.co+=n*(.016-h)
    for ax,wd,amt in((0,.022,1.),(2,.020,.55)):      # like a tent: straight from the nose to the chin, and out to the cheeks
        fv=[v for v in vs if v.co.y<-.18 and abs(v.co.x)<.24 and 5.40<v.co.z]; A=np.array([v.co[:] for v in fv]); o=2-ax; Y=A[:,1].copy()
        for i,p in enumerate(A):
            q=A[np.abs(A[:,o if ax else 0]-p[o if ax else 0])<wd]; k=2 if ax==0 else 0; l=q[q[:,k]<=p[k]+1e-6]; r=q[q[:,k]>=p[k]-1e-6]; d=r[:,k][None]-l[:,k][:,None]; t=np.where(d>1e-5,(p[k]-l[:,k][:,None])/np.maximum(d,1e-5),0); y=(l[:,1][:,None]*(1-t)+r[:,1][None]*t).min(); Y[i]=p[1]+(min(y,p[1])-p[1])*amt*ss(p[2],5.42,5.50)
        for v,y in zip(fv,Y): v.co.y=y
    b2.normal_update()
    for r in range(14):
        new={v:v.co.lerp(sum((e.other_vert(v).co for e in v.link_edges),V())/len(v.link_edges),.5) for v in vs if v not in bnd}
        for v,c in new.items(): v.co=c
        for v in vs:
            h=T.ray_cast(V((v.co.x,-2,v.co.z)),V((0,1,0)))[0] if v.co.y<-.30 else None
            if h and v.co.y>h.y-.014: v.co.y=h.y-.014
    b2.normal_update()
    for v in vs:      # pulled tight from the nose to the ears
        x,y,z=v.co
        if v not in bnd and y<.1: v.co+=v.normal*.0075*math.sin((z-5.70+abs(x)*.55)*50+1.5*math.sin(x*9))*ss(abs(x),.07,.17)*(1-ss(z,5.72,5.78))
    es=[e for e in b2.edges if e.is_boundary and all(abs(v.co.z-mask_line(v.co.x,v.co.y))<.05 and v.co.z>5.6 for v in e.verts)]; g=bmesh.ops.extrude_edge_only(b2,edges=es)["geom"]
    for v in g:
        if isinstance(v,bmesh.types.BMVert): loc,n,_,_=T.find_nearest(v.co); v.co=loc+n*.0015+V((0,0,-.008))
    for f in b2.faces: f.smooth=True
    return b2
# =================================================================================================================== gear
def gear(OB,B,head):
    G={n:{g.name:g.index for g in o.vertex_groups} for n,o in OB.items()}
    def sel(o,names,lo=.5):
        gi={OB[o].vertex_groups[n].index for n in names if n in OB[o].vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in OB[o].data.vertices]); c=np.array([v.co[:] for v in OB[o].data.vertices]); e=np.array([e.vertices[:] for e in OB[o].data.edges]); m=w>lo; e=e[m[e[:,0]]&m[e[:,1]]]
        return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b]))
    H=MForm(head,lambda z:(0,-.12),5.50,6.24,14,2)
    T=MForm(pts_of(OB["Shirt"],lambda p:abs(p[0])<.57 and 3.85<p[2]<5.2),lambda z:(0,-.045),3.95,5.12,12,3)
    HIP=np.concatenate([pts_of(OB["Trousers"],lambda p:p[2]>2.9),pts_of(OB["Shirt"],lambda p:p[2]<4.0 and abs(p[0])<.66)]); BT=MForm(HIP,lambda z:(0,-.045),3.20,3.86,10,3)
    FA=MForm(sel("Shirt",["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l","upperarm_l"],.6),line("lowerarm_l"),3.24,3.95,10,2); UA=MForm(sel("Shirt",["upperarm_l"],.7),line("upperarm_l"),4.15,4.80,9,2)
    leg=lambda z:(.348,.02); TH=MForm(sel("Trousers",["thigh_l"],.8),leg,2.12,3.10,12,2); SHN=MForm(np.concatenate([sel("Trousers",["calf_l"],.6),sel("Boots",["calf_l","foot_l"],.8)]),lambda z:(.36,.035),.42,1.86,16,2)
    KN=MForm(sel("Trousers",["thigh_l","calf_l"],.6),leg,1.70,2.30,8,2)
    # ------------------------------------------------------------------------------------------------------- the cap: peak, crown, ear flaps lined with fleece
    n=32; c0=V((0,-.122,0)); tilt=lambda a:6.045-.085*(1-math.cos(math.radians(a)))/2      # lower at the back
    def cap(a,k,z): s,c=math.sin(math.radians(a)),math.cos(math.radians(a)); q=(abs(s)**2.25+abs(c)**2.25)**(-1/2.25); return c0+V((.300*k*s*q,-(.392 if c>0 else .392)*k*c*q,z))
    rows=[(.955,-.010),(1.0,-.012),(1.014,0),(1.010,.060),(.996,.064),(1.004,.078),(.992,.130),(.955,.185),(.86,.232),(.64,.266),(.33,.283)]
    S=[[cap(360*i/n,k*(1+(.016*math.sin(3*2*math.pi*i/n+1)+.013*math.sin(5*2*math.pi*i/n+j*.5)) *(j>4)),tilt(360*i/n)*(1-j/12)+6.045*(j/12)+dz-.022*max(-math.cos(2*math.pi*i/n),0)*(j>5)+(.009*math.sin(4*2*math.pi*i/n+2) if 5<j<10 else 0)) for i in range(n)] for j,(k,dz) in enumerate(rows)]
    bm=loft(S,"head","Cap",caps=(0,1)); outward(bm); smooth(bm,1.1)
    cyl(c0+V((0,0,6.316)),c0+V((0,0,6.336)),.028,"head","Cap",n=8,prof=[(0,.028),(1,.018)])
    S=[]
    for i in range(17):
        a=-64+8*i; e=math.cos(math.radians(a/64*90))**.62*.205+.004; p=cap(a,1.0,tilt(a)+.008); d=V((math.sin(math.radians(a))*.72,-math.cos(math.radians(a)),0)).normalized(); dr=-.050*(e/.2)-.055*(abs(a)/64)**2*(e/.2)
        S.append([p-d*.03+V((0,0,.010)),p+d*e*.55+V((0,0,dr*.45+.012)),p+d*e+V((0,0,dr+.004)),p+d*e+V((0,0,dr-.012)),p+d*e*.55+V((0,0,dr*.45-.008)),p-d*.03+V((0,0,-.012))])
    loft(S,"head","Cap")
    drape(H,[(60,6.035),(66,5.90),(74,5.74),(84,5.61),(100,5.565),(116,5.59),(130,5.655),(150,5.69),(180,5.70),(180,5.955),(120,5.995)],"head","Cap",.022,.032,mir=X,cu=15,cv=[5.62,5.70,5.80,5.90,5.98],ch=.012)
    path=[on(H,a,z,.040) for a,z in((61,6.02),(63,5.96),(66,5.89),(70,5.81),(75,5.73),(80,5.66),(87,5.60),(96,5.567),(105,5.567),(114,5.592),(122,5.618),(130,5.650),(140,5.675),(152,5.688),(166,5.697),(181,5.70))]
    bm=fur(path,.034,"head",3,6); PARTS[-1]=(bm,"head","Fur",True)
    drape(H,[(88,5.66),(97,5.66),(97,5.96),(88,5.96)],"head","Web",.052,.008,mir=X,ch=0,cu=30,cv=[5.75,5.85],down=.004); box(H.P(92.5,5.80,.066),(.052,.012,.034),"head","Dark",X,ch=.003,rot=(0,0,92))
    q=cap(0,1.012,6.045+.034); box(q+V((0,-.006,0)),(.13,.012,.055),"head","Patch",ch=0)
    # ------------------------------------------------------------------------------------------------------- hood, thrown back, with its fur
    SN=34; S=[]; crest=[]; C="spine_03"; hc=V((0,-.02,0))
    for j,(t,r,o) in enumerate(((0,.235,0),(0,.300,.5),(.10,.352,.9),(.24,.372,1),(.40,.366,1),(.56,.348,1),(.72,.320,1),(.86,.292,.8),(1,.262,.5),(.95,.222,.2),(.70,.198,0))):
        R=[]
        for i in range(SN):
            a=2*math.pi*i/SN; bk=max(-math.cos(a),0)**1.3; fr=max(math.cos(a),0)**2; z0=5.175-.125*fr-.27*bk; z1=5.475-.10*fr+.0*bk; z=lerp(z0,z1,t); w=o*(.012*math.sin(3*a+7*t)+.014*math.sin(13*t+2*math.cos(a))*(.4+bk)+.007*math.sin(7*a-11*t))
            q=r+w+.165*bk*(1-abs(2*min(t,1)-.62)**1.8)*o+.01*fr*o; R.append(hc+V((q*1.04*math.sin(a),.01-q*1.0*math.cos(a)+.035*bk*o,z)))
        S.append(R)
        if j==7: crest=R
    bm=loft(S,C,"Hood",caps=(0,0)); outward(bm); smooth(bm)
    fur([p+(p-hc-V((0,0,p.z))).normalized()*.010+V((0,0,-.004)) for p in crest],.060,C,5,7,True)
    for s in(1,-1): tube([(.055*s,-.335,5.085),(.060*s,-.385,5.00),(.050*s,-.43,4.93)],.009,C,"Web",n=4,sub=2); cyl((.050*s,-.43,4.935),(.049*s,-.437,4.895),.014,C,"Dark",n=6)
    # ------------------------------------------------------------------------------------------------------- the vest
    drape(T,[(-58,4.00),(58,4.00),(57,4.54),(42,4.80),(37,5.05),(-37,5.05),(-42,4.80),(-57,4.54)],C,"Molle",.004,.034,cu=14,cv=[4.3,4.5,4.7,4.9],ch=.012)
    drape(T,[(56,4.06),(124,4.06),(124,4.46),(56,4.46)],C,"Molle",.002,.032,mir=X,cu=17,cv=[4.34],ch=.010)
    drape(T,[(119,4.00),(241,4.00),(239,4.56),(222,4.84),(217,5.05),(143,5.05),(138,4.84),(121,4.56)],C,"Molle",.004,.034,cu=18,cv=[4.3,4.5,4.7,4.9],ch=.012)
    for z in(4.16,4.34): drape(T,[(63,z),(116,z),(116,z+.032),(63,z+.032)],C,"Web",.032,.010,mir=X,ch=0,cu=18,cv=[],down=.002)
    fy=lambda x,z,o=0:T.P(math.degrees(math.atan2(x,.47)),z,.036).y-o
    for x in(-.178,0,.178):
        y=fy(x,4.26)-.034; box((x,y,4.265),(.160,.076,.31),C,"Cloth",ch=.013,rot=(-3,0,0)); box((x,y-.039,4.335),(.164,.010,.045),C,"Web",ch=0,rot=(-3,0,0)); box((x,y-.041,4.215),(.042,.010,.19),C,"Web",ch=0,rot=(-3,0,0))
        box((x,y+.002,4.47),(.116,.046,.19),C,"Poly",ch=.009,rot=(-3,0,0)); box((x,y+.006,4.568),(.128,.054,.020),C,"Poly",ch=.005,rot=(-3,0,0)); tube([(x-.028,y,4.565),(x-.030,y-.008,4.625),(x+.030,y-.008,4.625),(x+.028,y,4.565)],.008,C,"Web",n=4,sub=2)
    y=fy(0,4.76)-.014; box((-.03,y-.004,4.765),(.31,.036,.185),C,"Cloth",ch=.011,rot=(-9,0,0)); box((-.03,y-.013,4.835),(.318,.012,.045),C,"Web",ch=0,rot=(-9,0,0)); box((-.03,y-.028,4.748),(.225,.010,.088),C,"Patch",ch=0,rot=(-9,0,0))
    box((.200,y-.008,4.765),(.058,.034,.12),C,"Dark",ch=.008,rot=(-9,0,0)); cyl((.200,y-.030,4.80),(.200,y-.038,4.80),.017,C,"Glass",n=8)
    # radio on its left with an aerial, a flare and an ice-white smoke on its right
    pouch(T,54,4.58,(.130,.085,.21),C,off=.034,flap=0); r=math.radians(54); n_=V((math.sin(r),-math.cos(r),0)); q=T.P(54,4.70,.034)+n_*.043; box(q+V((0,0,.02)),(.106,.064,.23),C,"Dark",ch=.010,rot=(0,0,54)); cyl(q+V((.026,.022,.13)),q+V((.026,.022,.18)),.018,C,"Dark",n=8,ch=.004); cyl(q+V((.026,.022,.17)),q+V((.050,.070,.56)),.009,C,"Rubber",n=6); cyl(q+V((-.022,-.018,.13)),q+V((-.022,-.018,.160)),.013,C,"Steel",n=8,ch=.003)
    tube([q+V((-.01,-.02,.14)),q+V((-.06,.0,.25)),q+V((-.13,.07,.30)),(.22,-.30,5.10)],.010,C,"Rubber",n=5)
    p=T.P(-55,4.60,.078); cyl(p+V((0,0,-.13)),p+V((0,0,.09)),.044,C,"Canister",n=12,prof=[(0,.040),(.03,.044),(.95,.044),(1,.036)]); cyl(p+V((0,0,.09)),p+V((0,0,.14)),.020,C,"Steel",n=8,ch=.004); box(p+V((-.016,-.024,.09)),(.017,.013,.12),C,"Steel",ch=.003,rot=(-10,0,-55)); box(p+V((.010,.007,-.04)),(.115,.090,.10),C,"Cloth",ch=.010,rot=(0,0,-55))
    def strap(pts,x0,x1,mat,lift=0):
        S=[]
        for i,(y,z) in enumerate(pts):
            a,b=pts[max(i-1,0)],pts[min(i+1,len(pts)-1)]; d=V((b[0]-a[0],b[1]-a[1])).normalized(); n=V((-d.y,d.x)); k=lambda x,o:V((x,y+n.x*o,z+n.y*o-(x-x0)*.16)); S.append([k(x0,lift-.04),k(x0,lift+.014),k(x0+.018,lift+.028),k(x1-.018,lift+.028),k(x1,lift+.014),k(x1,lift-.04)])
        loft(S,C,mat,X)
    top=[]
    from mathutils.bvhtree import BVHTree
    bs=bmesh.new(); bs.from_mesh(OB["Shirt"].data); BV=BVHTree.FromBMesh(bs)
    for a in np.linspace(-62,62,9): r=math.radians(a); d=V((0,math.sin(r),math.cos(r))); h=BV.ray_cast(V((.33,.02,4.80))+d*1.5,-d); top.append((h[0].y+d.y*.012,h[0].z+d.z*.012))
    top=[(top[0][0]-.022,top[0][1]-.11),(top[0][0]-.012,top[0][1])]+top[1:-1]+[(top[-1][0]+.012,top[-1][1]),(top[-1][0]+.022,top[-1][1]-.11)]
    strap(top,.245,.385,"Molle"); strap(top[1:-1],.290,.340,"Web",.013)
    # slim pack, a rolled mat, an ice axe lashed to it
    by=T.P(180,4.6,.034).y; box((0,by+.052,4.60),(.48,.125,.58),C,"Pack",ch=.030,taper=(.90,.88)); box((0,by+.118,4.50),(.34,.050,.30),C,"Cloth",ch=.018,taper=(.94,.8)); box((0,by+.126,4.63),(.35,.052,.05),C,"Web",ch=.005)
    for x in(.185,-.185): box((x,by+.098,4.60),(.032,.060,.585),C,"Web",ch=.005)
    cyl((-.29,by+.062,4.235),(.29,by+.062,4.235),.078,C,"Mat",n=12,prof=[(0,.044),(.01,.074),(.35,.080),(.5,.075),(.65,.080),(.99,.074),(1,.044)]); [cyl((x-.016,by+.062,4.235),(x+.016,by+.062,4.235),.086,C,"Web",n=12) for x in(-.165,.165)]
    ax=.262; ay=by+.105; cyl((ax,ay,4.16),(ax,ay,4.96),.016,C,"Steel",n=8,prof=[(0,.004),(.06,.015),(.62,.016),(1,.016)]); cyl((ax,ay,4.48),(ax,ay,4.90),.021,C,"Rubber",n=8)
    loft([[V((ax+x,ay-h,z+w)),V((ax+x,ay+h,z+w)),V((ax+x,ay+h,z-w)),V((ax+x,ay-h,z-w))] for x,z,w,h in((-.185,4.865,.004,.004),(-.145,4.915,.010,.007),(-.075,4.950,.015,.009),(0,4.965,.019,.014),(.040,4.965,.015,.012),(.075,4.955,.020,.007),(.105,4.945,.026,.004))],C,"Steel")
    for z in(4.36,4.80): box((ax-.01,ay-.004,z),(.062,.060,.030),C,"Web",ch=.004)
    # ------------------------------------------------------------------------------------------------------- belt and the skirt of the parka under it
    L="pelvis"; N=20; loft([[BT.P(360*i/N,z,-.012) for i in range(N)] for z in(3.64,3.765)],L,"Parka")      # shuts the trousers at the waist
    ring(BT,3.640,3.775,L,"Molle",.004,.030,n=N); ring(BT,3.682,3.734,L,"Web",.030,.014,n=N); y=BT.P(0,3.71,.05).y; box((0,y,3.708),(.125,.026,.080),L,"Dark",ch=.009); box((0,y-.016,3.708),(.05,.012,.046),L,"Steel",ch=.004)
    for a in(28,45): pouch(BT,a,3.665,(.082,.056,.18),L,off=.036,flap=.4,clip=False)
    pouch(BT,-38,3.66,(.155,.075,.19),L,off=.036); pouch(BT,128,3.62,(.20,.085,.23),L,off=.034,flap=.3); pouch(BT,-128,3.62,(.21,.085,.21),L,off=.034)
    SK=44; S=[]
    for z,o,f in((3.70,.004,0),(3.60,.030,.35),(3.48,.048,.8),(3.36,.060,1),(3.27,.066,1.1),(3.252,.062,1.1),(3.262,.045,1.1),(3.36,.030,.8)):
        R=[]
        for i in range(SK):
            a=360*i/SK; r=math.radians(a); w=f*(.014*math.sin(9*r+1.3*math.sin(2*r))+.009*math.sin(5*r+2)); p=BT.P(a,z,o+w); p.z+=.018*math.sin(r*2+1)*f*.5-.05*max(-math.cos(r),0)*(3.7-z)/.45
            R.append(p)
        S.append(R)
    bm=loft(S,"skirt","Parka",caps=(0,0)); outward(bm); smooth(bm)
    drape(BT,[(-7,3.29),(7,3.29),(7,3.63),(-7,3.63)],"skirt","Parka",.052,.030,cu=7,cv=[3.38,3.48],ch=.008,down=.05); drape(T,[(-6,3.955),(6,3.955),(6,4.02),(-6,4.02)],C,"Parka",.0,.02,cu=6,cv=[],ch=.006)
    # ------------------------------------------------------------------------------------------------------- arms: patch, pocket, gauntlets of the gloves
    U="upperarm_l"; W="lowerarm_l"
    drape(UA,[(58,4.36),(122,4.36),(122,4.60),(58,4.60)],U,"Parka",.0,.022,mir=X,cu=22,cv=[4.48],ch=.010); drape(UA,[(56,4.56),(124,4.56),(124,4.625),(56,4.625)],U,"Parka",.014,.018,mir=X,cu=22,cv=[],ch=.008); drape(UA,[(68,4.385),(112,4.385),(112,4.535),(68,4.535)],U,"Patch",.020,.008,mir=X,ch=0,down=.004,cu=22,cv=[])
    ring(FA,3.46,3.50,W,"Web",.004,.012,mir=X,n=12)
    HF=MForm(np.concatenate([sel("Hands",["hand_l","lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l"],.7),sel("Shirt",["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l"],.7)]),line("lowerarm_l"),3.12,3.42,6,1,dz=.06); GN=14
    bm=loft([[HF.P(360*i/GN,z,o) for i in range(GN)] for z,o in((3.085,.006),(3.10,.020),(3.20,.014),(3.30,.018),(3.385,.026),(3.40,.022),(3.395,.004))],W,"Glove",X,caps=(0,0)); outward(bm); smooth(bm,1.2); ring(HF,3.20,3.245,W,"Web",.016,.012,mir=X,n=GN); box(HF.P(78,3.222,.034),(.060,.014,.052),W,"Dark",X,ch=.004,rot=(0,0,78))
    p=FA.P(20,3.62,.010); n_=V((math.sin(math.radians(20)),-math.cos(math.radians(20)),0)); ring(FA,3.585,3.635,W,"Web",.004,.012,n=12); box(p+n_*.014,(.125,.034,.125),W,"Dark",ch=.012,rot=(0,0,20)); box(p+n_*.033,(.090,.006,.090),W,"Glass",ch=0,rot=(0,0,20))      # a compass-watch over the left sleeve
    Q="hand_l"; bx=lambda z:max(q[0] for q in HP if abs(q[2]-z)<.03); HP=sel("Hands",["hand_l"],.6)
    loft([[V((bx(z)-.028,y0,z)),V((bx(z)+.016,y0+.012,z)),V((bx(z)+.016,y1-.012,z)),V((bx(z)-.028,y1,z))] for z,y0,y1 in((2.985,-.070,.055),(2.86,-.095,.085))],Q,"Pad",X)
    # ------------------------------------------------------------------------------------------------------- legs: knee pads, gaiters, holster
    GR="thigh_r"; K="calf_l"
    for z in(2.52,2.86): ring(TH,z,z+.05,GR,"Web",.010,.012,n=14,slope=.02); m=PARTS.pop(); [setattr(v.co,"x",-v.co.x) for v in m[0].verts]; bmesh.ops.reverse_faces(m[0],faces=m[0].faces[:]); PARTS.append(m)
    c=V((-TH.P(90,2.72).x-.030,-.03,2.72)); box(c+V((.012,0,.02)),(.03,.21,.42),GR,"Poly",ch=.008); prism([(-.110,2.98),(.090,2.98),(.080,2.78),(.043,2.50),(-.071,2.48),(-.100,2.68)],c.x-.078,c.x-.004,GR,"Poly",ch=.011); prism([(-.100,2.96),(.071,2.96),(.071,3.022),(-.100,3.032)],c.x-.064,c.x-.018,GR,"Dark",ch=.006); prism([(.024,3.01),(.080,3.01),(.147,3.135),(.080,3.172)],c.x-.066,c.x-.016,GR,"Rubber",ch=.008)
    drape(KN,[(-52,1.90),(-48,2.10),(-26,2.20),(26,2.20),(48,2.10),(52,1.90),(28,1.79),(-28,1.79)],K,"Rubber",-.004,.032,mir=X,cu=18,cv=[1.98],ch=.012,down=.05); drape(KN,[(-37,1.915),(-33,2.075),(-17,2.145),(17,2.145),(33,2.075),(37,1.915),(17,1.845),(-17,1.845)],K,"Shell",.026,.026,mir=X,cu=18,cv=[1.98],ch=.012)
    for z in(1.935,1.995,2.055): drape(KN,[(-20,z-.010),(20,z-.010),(20,z+.010),(-20,z+.010)],K,"Dark",.050,.010,mir=X,ch=0,cu=20,cv=[],down=.003)
    ring(SHN,1.80,1.845,K,"Web",.0,.012,mir=X,n=12)
    GN=18; rows=[(1.40,-.004),(1.405,.022),(1.36,.026),(1.31,.020),(1.10,.022),(.88,.018),(.68,.020),(.54,.030),(.47,.046),(.455,.040),(.47,.020)]
    bm=loft([[SHN.P(360*i/GN,z,o+(.007*math.sin(5*2*math.pi*i/GN+z*9) if .5<z<1.3 else 0)) for i in range(GN)] for z,o in rows],K,"Gaiter",X,caps=(0,0)); outward(bm); smooth(bm,1.2)
    ring(SHN,1.315,1.350,K,"Web",.022,.010,mir=X,n=GN); box(SHN.P(70,1.332,.036),(.055,.014,.045),K,"Dark",X,ch=.004,rot=(0,0,70)); drape(SHN,[(-7,.50),(7,.50),(7,1.30),(-7,1.30)],K,"Web",.018,.012,mir=X,ch=0,cu=7,cv=[.7,.9,1.1],down=.004)
    for z in(.62,.82,1.02,1.22): box(SHN.P(0,z,.036),(.060,.012,.022),K,"Dark",X,ch=0)
def on(form,a,z,off=0): return tuple(form.P(a,z,off))
