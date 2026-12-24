"""Pigeon's uniform and gear, in studs, over the uniformed woman (base.py). The tools are Jumper's (../jumper/shape.py) and Ace's (../ace/kit.py)."""
import sys,os,math; sys.path.insert(0,os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"jumper"))
from shape import *; from shape import V,PARTS; from mathutils.bvhtree import BVHTree
def tree(o): b=bmesh.new(); b.from_mesh(o.data); return BVHTree.FromBMesh(b)
def clothes(OB,B):
    arm=lambda p:ss(abs(p[0])-(.60+(5.0-p[2])*.10),0,.09) if p[2]<5.05 else ss(abs(p[0]),.62,.80)
    def off(p):
        a=arm(p); z=p[2]; cuff=ss(z,3.24,3.42) if abs(p[0])>.8 else 1
        return lerp(.006+.024*ss(z,3.70,3.80)*(1-ss(z,3.95,4.12)),.030*(.3+.7*cuff),a)
    def amp(p):
        a=arm(p); x,y,z=p; cx=lerp(1.,.76,ss(z,4.04,5.0)); th=math.atan2(y,(abs(x)-cx)); s=1 if x>0 else 2.2; r=math.atan2(x,-(y+.03)); belly=(1-a)*ss(z,3.68,3.78)*(1-ss(z,3.96,4.12))*.010*math.sin(9*r+1.7*math.sin(2*r)+9*(z-3.8))
        near=math.exp(-((z-4.04)/.28)**2)*.018+math.exp(-((z-3.45)/.16)**2)*.009+.005
        return a*near*crease(z,th,.20 if z>3.7 else .14,s)*ss(z,3.26,3.38)*(1-ss(z,4.6,4.85))+belly
    let_out(OB["Shirt"],off,3,amp)
    def tamp(p):
        x,y,z=p; th=math.atan2(y,abs(x)-.345); return (.014*math.exp(-((z-2.0)/.26)**2)+.014*math.exp(-((z-1.22)/.16)**2)+.009*math.exp(-((z-3.05)/.18)**2)+.004)*crease(z,th,.21,1 if x>0 else 2.6)*(1-ss(z,3.2,3.45))*ss(z,.98,1.1)
    let_out(OB["Trousers"],lambda p:.012+.030*math.exp(-((p[2]-1.18)/.12)**2)*ss(p[2],1.02,1.10),2,tamp); let_out(OB["Hands"],lambda p:.008 if p[2]<3.12 else .004,1)
def face(o):
    """her own face: fuller lips, a softer and wider nose, higher cheekbones, on the shared one"""
    me=o.data; c=np.array([v.co[:] for v in me.vertices]); g=lambda q,s:np.exp(-(((c-np.array(q))/np.array(s))**2).sum(1)); d=np.zeros_like(c); sx=np.sign(c[:,0]); ax=np.abs(c[:,0])
    A=lambda q,s:np.exp(-(((np.stack([ax,c[:,1],c[:,2]],1)-np.array(q))/np.array(s))**2).sum(1))
    nz=A((.042,-.51,5.69),(.034,.05,.034)); d[:,0]+=sx*.017*nz; d[:,1]+=.004*nz; tip=g((0,-.565,5.70),(.03,.035,.035)); d[:,1]+=.012*tip; d[:,2]-=.003*tip
    br=g((0,-.50,5.80),(.03,.05,.05)); d[:,0]+=sx*.004*br
    lip=np.exp(-((c[:,0]/.075)**2+((c[:,2]-5.600)/.030)**2+((c[:,1]+.50)/.06)**2)); d[:,1]-=.010*lip; d[:,2]+=lip*np.where(c[:,2]>5.603,.005,-.006)
    ch=A((.17,-.40,5.77),(.07,.09,.05)); d[:,0]+=sx*.010*ch; d[:,1]-=.007*ch
    c+=d; me.vertices.foreach_set("co",c.ravel()); me.update()
def onto(BV,pts,w,t,bone,mat,mir=False,off=.004,flat=None):
    """a flat strap laid along points of a surface"""
    P=[BV.find_nearest(V(p))[:2] for p in pts]; S=[]
    for i,(p,n) in enumerate(P):
        a,b=P[max(i-1,0)][0],P[min(i+1,len(P)-1)][0]; d=(b-a).normalized(); s=n.cross(d).normalized()*w/2; q=p+n*off; S.append([q-s-n*.01,q-s+n*t,q+s+n*t,q+s-n*.01])
    outward(loft(S,bone,mat,mir))
def braid(path,r,bone,mat="Hair",mir=False,n=6,taper=.5,beat=2):
    """one plait: a rope whose strands bulge from side to side"""
    S=[]; u=None; m=len(path)
    for i,p in enumerate(path):
        d=(V(path[min(i+1,m-1)])-V(path[max(i-1,0)])).normalized(); u=frame(d)[0] if u is None else (u-d*u.dot(d)).normalized(); w=d.cross(u); k=r*(1-(1-taper)*(i/(m-1))**2)*(1 if 0<i<m-1 else .5); s=(-1)**i
        S.append([V(p)+(u*(math.cos(2*math.pi*j/n)*1.12+.24*s)+w*math.sin(2*math.pi*j/n)*(.92+.12*s*math.cos(2*math.pi*j/n)))*k for j in range(n)])
    bm=loft(S,bone,mat,mir); outward(bm); return smooth(bm,2.2)
def dense(pts,step):
    out=[V(pts[0])]
    for a,b in zip(pts,pts[1:]):
        a,b=V(a),V(b); k=max(1,round((b-a).length/step)); out+=[a.lerp(b,(i+1)/k) for i in range(k)]
    for _ in range(3): out=[out[0]]+[(out[i-1]+out[i]*2+out[i+1])/4 for i in range(1,len(out)-1)]+[out[-1]]
    return out
def gear(OB,B,head,HB):
    def sel(o,names,lo=.5):
        gi={OB[o].vertex_groups[n].index for n in names if n in OB[o].vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in OB[o].data.vertices]); c=np.array([v.co[:] for v in OB[o].data.vertices]); e=np.array([e.vertices[:] for e in OB[o].data.edges]); m=w>lo; e=e[m[e[:,0]]&m[e[:,1]]]
        return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b]))
    H=MForm(head,lambda z:(0,-.14),5.50,6.24,14,2); T=MForm(pts_of(OB["Shirt"],lambda p:abs(p[0])<.57 and 3.80<p[2]<5.2),lambda z:(0,-.045),3.86,5.12,13,3)
    BT=MForm(np.concatenate([pts_of(OB["Trousers"],lambda p:p[2]>2.9),pts_of(OB["Shirt"],lambda p:p[2]<4.0 and abs(p[0])<.66)]),lambda z:(0,-.01),3.20,3.86,10,3)
    LA=["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l"]; FA=MForm(sel("Shirt",LA+["upperarm_l"],.6),line("lowerarm_l"),3.26,3.95,10,2); UA=MForm(pts_of(OB["Shirt"],lambda p:p[0]>.60 and 4.1<p[2]<5.2),line("upperarm_l"),4.20,5.12,12,2)
    leg=lambda z:(.348,.02); TH=MForm(sel("Trousers",["thigh_l"],.8),leg,2.12,3.10,12,2); KN=MForm(sel("Trousers",["thigh_l","calf_l"],.6),leg,1.62,2.30,9,2); C="spine_03"; X=True
    # ------------------------------------------------------------------------------------------------------- helmet, cut high over the ears
    n=36; hy=-.14; zt,zc=6.425,6.03; edge=lambda a:float(np.interp(a if a<=180 else 360-a,[0,30,58,72,104,120,142,180],[6.092,6.084,6.040,6.030,6.030,5.93,5.80,5.745]))
    def hel(a,s,k=1.,up=0.):
        e=edge(a); z=e+(zt-e)*math.sin(s*math.pi/2); r=math.radians(a); f=max(1-max((z-zc)/(zt-zc),0)**2.4,0)**(1/2.4) if z>zc else 1-.17*((zc-z)/.30)**1.6; c,q=math.cos(r),math.sin(r); m=(abs(q)**2.15+abs(c)**2.15)**(-1/2.15)
        return V((.352*k*f*q*m,hy-(.432 if c>0 else .438)*k*f*c*m,z+up))
    A_=[360*i/n for i in range(n)]; S=[[hel(a,.12,.93) for a in A_],[hel(a,0,.95) for a in A_],[hel(a,0,1.) for a in A_]]+[[hel(a,s) for a in A_] for s in(.10,.24,.40,.56,.72,.86,.955)]; bm=loft(S,"head","Helmet",caps=(0,1)); outward(bm); smooth(bm,1.0)
    he=np.array([[*(hel(a,s))] for a in np.arange(0,360,4) for s in np.linspace(0,.97,40)]); HM=MForm(he,lambda z:(0,hy),6.03,6.36,9,0,dz=.03)
    fur_=[hel(a,0,.985)+V((0,0,-.002)) for a in A_]; S=[]      # rubber round the edge
    for i,p in enumerate(fur_): a=math.radians(A_[i]); d=V((math.sin(a),-math.cos(a),0)); S.append([p-d*.016,p-d*.012+V((0,0,-.014)),p+d*.012+V((0,0,-.014)),p+d*.018,p+d*.012+V((0,0,.014))])
    outward(loft(S+[S[0]],"head","Rubber",caps=(0,0)))
    drape(HM,[(60,6.052),(122,6.052),(114,6.112),(68,6.112)],"head","Poly",.0,.030,mir=X,cu=16,cv=[],ch=.008); drape(HM,[(72,6.070),(108,6.070),(108,6.092),(72,6.092)],"head","Dark",.028,.008,mir=X,cu=18,cv=[],ch=0,down=.004)
    drape(HM,[(52,6.165),(180,6.125),(180,6.185),(52,6.235)],"head","Web",.0,.010,mir=X,cu=16,cv=[],ch=0,down=.004); drape(HM,[(166,6.10),(194,6.10),(194,6.21),(166,6.21)],"head","Dark",.006,.018,cu=14,cv=[],ch=.005)
    drape(HM,[(-46,6.135),(-20,6.125),(-8,6.142),(8,6.142),(20,6.125),(46,6.135),(53,6.18),(49,6.262),(34,6.285),(-34,6.285),(-49,6.262),(-53,6.18)],"head","Rubber",-.010,.060,cu=11,cv=[6.205],ch=.012); drape(HM,[(-42,6.152),(-19,6.144),(-7,6.160),(7,6.160),(19,6.144),(42,6.152),(47,6.185),(44,6.246),(31,6.266),(-31,6.266),(-44,6.246),(-47,6.185)],"head","Lens",.040,.018,cu=11,cv=[6.205],ch=.008)
    q=hel(180,.30); box(q+V((0,.022,0)),(.19,.055,.15),"head","Cloth",ch=.014,rot=(6,0,0)); box(q+V((0,.052,.030)),(.12,.010,.052),"head","Patch",ch=0,rot=(6,0,0))
    for a in(66,148): p=hel(a,.42); d=(p-V((0,hy,6.1))).normalized(); cyl(p-d*.006,p+d*.010,.016,"head","Dark",X,n=8)
    # headset under it, the arm to the rail, the microphone at her mouth
    e=V((.268,-.055,5.835)); cyl(e,e+V((.125,0,0)),.110,"head","Poly",X,n=14,prof=[(0,.088),(.12,.104),(.35,.112),(.62,.108),(.86,.092),(1,.066)]); cyl(e+V((.118,0,0)),e+V((.138,0,0)),.052,"head","Dark",X,n=12,ch=.006); cyl(e+V((.006,0,0)),e+V((-.030,0,0)),.100,"head","Rubber",X,n=14)
    tube([e+V((.100,-.010,.080)),e+V((.112,-.012,.150)),V((.352,-.075,6.070))],.015,"head","Steel",X,n=6,sub=2); box(e+V((.10,0,.105)),(.050,.060,.044),"head","Dark",X,ch=.008)
    tube([e+V((.080,-.085,-.045)),(.325,-.27,5.70),(.245,-.44,5.625),(.150,-.560,5.592)],.009,"head","Rubber",n=5,sub=4); cyl((.172,-.546,5.594),(.105,-.592,5.590),.021,"head","Rubber",n=8,prof=[(0,.012),(.2,.021),(.8,.021),(1,.012)])
    pts=[(.300,-.135,6.02),(.300,-.150,5.86),(.285,-.20,5.70),(.225,-.30,5.560),(.120,-.42,5.475),(0,-.470,5.462)]; onto(HB,dense(pts,.055),.034,.010,"head","Web",X); pts=[(.295,.06,5.98),(.262,.045,5.78),(.250,-.06,5.665),(.250,-.235,5.625)]; onto(HB,dense(pts,.06),.028,.008,"head","Web",X); box(HB.find_nearest(V((.262,-.235,5.620)))[0]+V((.014,-.006,0)),(.020,.052,.046),"head","Dark",X,ch=.005,rot=(0,0,-28))
    cup=HB.find_nearest(V((0,-.54,5.50)))[0]; onto(HB,[(-.075,-.50,5.495),(-.04,-.53,5.495),(0,-.54,5.495),(.04,-.53,5.495),(.075,-.50,5.495)],.052,.014,"head","Dark")
    # ------------------------------------------------------------------------------------------------------- her hair: plaits wound in a low bun, one loose either side
    bc=V((0,.128,5.635)); path=[]
    for i in range(46): t=i/45; a=2*math.pi*2.35*t+1.2; r=.092*(1-t)**.62+.008; path.append(bc+V((r*math.cos(a)*1.08,.055+.060*t**.8,r*math.sin(a)*.92)))
    braid(path,.034,"head",taper=.8); cyl(bc+V((0,-.07,0)),bc+V((0,.075,0)),.095,"head","Hair",n=10); cyl(bc+V((0,-.035,.006)),bc+V((0,.022,.006)),.114,"head","Web",n=12)
    lk=[HB.find_nearest(V(p))[0]+HB.find_nearest(V(p))[1]*o for p,o in(((.262,-.315,6.055),.012),((.285,-.310,5.96),.016),((.290,-.305,5.86),.018),((.282,-.310,5.76),.020),((.262,-.325,5.66),.024),((.245,-.335,5.585),.034),((.243,-.335,5.52),.040))]; lk=dense(lk,.026); braid(lk,.0195,"head",mir=X,n=5,taper=.75); p,q=lk[-4],lk[-6]; cyl(p,q,.025,"head","Gold",X,n=8)
    # ------------------------------------------------------------------------------------------------------- collar of the undershirt, and the vest's own, of armor
    N=20; bm=loft([[V((rx*math.sin(2*math.pi*i/N),cy-ry*math.cos(2*math.pi*i/N),z+dz*math.cos(2*math.pi*i/N))) for i in range(N)] for z,rx,ry,cy,dz in((5.03,.42,.385,.0,-.02),(5.16,.40,.352,.0,-.03),(5.30,.325,.268,-.01,-.03),(5.375,.232,.222,-.040,-.02),(5.455,.205,.212,-.058,-.02),(5.468,.198,.206,-.060,-.02),(5.452,.186,.196,-.060,-.02))],C,"Under",caps=(0,0)); outward(bm); smooth(bm)
    S=[]
    for i in range(19):
        a=46+(314-46)*i/18; r=math.radians(a); bk=ss(-math.cos(r),-.6,.6); d=V((math.sin(r)*1.06,-math.cos(r)*.94,0)); o=V((0,.005,0)); z1=5.235+.225*ss(-math.cos(r),-.72,.35); e_=.5 if i in(0,18) else 1; R=.350
        S.append([o+d*(R-.02)+V((0,0,5.08)),o+d*(R+.045)+V((0,0,5.06)),o+d*(R+.062)+V((0,0,lerp(5.10,z1-.03,e_))),o+d*(R+.045)+V((0,0,lerp(5.12,z1,e_))),o+d*(R+.012)+V((0,0,lerp(5.12,z1,e_))),o+d*(R-.004)+V((0,0,lerp(5.10,z1-.03,e_)))])
    bm=loft(S,C,"Vest"); outward(bm); smooth(bm,.9)
    # ------------------------------------------------------------------------------------------------------- the vest
    drape(T,[(-60,3.94),(60,3.94),(59,4.56),(44,4.82),(38,5.07),(-38,5.07),(-44,4.82),(-59,4.56)],C,"Molle",.006,.044,cu=14,cv=[4.15,4.35,4.55,4.75,4.92],ch=.014)
    drape(T,[(57,3.96),(123,3.96),(123,4.50),(57,4.50)],C,"Molle",.002,.040,mir=X,cu=17,cv=[4.2,4.35],ch=.012)
    drape(T,[(118,3.94),(242,3.94),(240,4.58),(223,4.86),(218,5.07),(142,5.07),(137,4.86),(120,4.58)],C,"Molle",.006,.044,cu=18,cv=[4.15,4.35,4.55,4.75,4.92],ch=.014)
    for z in(4.05,4.20,4.35): drape(T,[(63,z),(117,z),(117,z+.034),(63,z+.034)],C,"Web",.040,.010,mir=X,ch=0,cu=18,cv=[],down=.002)
    fy=lambda x,z:T.P(math.degrees(math.atan2(x,.47)),z,.048).y
    for x in(-.185,0,.185):
        y=fy(x,4.22)-.036; box((x,y,4.215),(.166,.080,.30),C,"Cloth",ch=.013,rot=(-3,0,0)); box((x,y-.041,4.285),(.170,.010,.045),C,"Web",ch=0,rot=(-3,0,0)); box((x,y-.043,4.165),(.042,.010,.18),C,"Web",ch=0,rot=(-3,0,0))
        box((x,y+.002,4.405),(.120,.048,.17),C,"Poly",ch=.009,rot=(-3,0,0)); box((x,y+.006,4.495),(.130,.056,.020),C,"Poly",ch=.005,rot=(-3,0,0))
    y=fy(0,4.78)-.004; box((-.05,y-.012,4.775),(.30,.036,.17),C,"Cloth",ch=.011,rot=(-12,0,0)); box((-.05,y-.031,4.765),(.245,.010,.092),C,"Patch",ch=0,rot=(-12,0,0)); box((.180,y-.014,4.775),(.070,.036,.12),C,"Dark",ch=.008,rot=(-12,0,0)); cyl((.180,y-.034,4.812),(.180,y-.044,4.810),.019,C,"Glass",n=8)
    for x in(-.12,.04): box((x,fy(0,4.62)-.006,4.622),(.13,.026,.050),C,"Web",ch=0,rot=(-4,0,0))      # chemlights and shears
    cyl((-.17,fy(0,4.62)-.028,4.625),(-.07,fy(0,4.62)-.028,4.625),.013,C,"Lume",n=6); cyl((-.01,fy(0,4.62)-.028,4.625),(.09,fy(0,4.62)-.028,4.625),.013,C,"Lume",n=6)
    pouch(T,46,4.36,(.125,.085,.20),C,off=.044,flap=0); r=math.radians(46); n_=V((math.sin(r),-math.cos(r),0)); q=T.P(46,4.47,.044)+n_*.043; box(q+V((0,0,.02)),(.102,.064,.22),C,"Dark",ch=.010,rot=(0,0,46)); cyl(q+V((.026,.022,.12)),q+V((.026,.022,.17)),.018,C,"Dark",n=8,ch=.004); cyl(q+V((.026,.022,.16)),q+V((.055,.085,.46)),.009,C,"Rubber",n=6); cyl(q+V((-.022,-.018,.12)),q+V((-.022,-.018,.150)),.013,C,"Steel",n=8,ch=.003)
    for a in(-41,-52):      # two flashbangs
        p=T.P(a,4.34,.094); cyl(p+V((0,0,-.12)),p+V((0,0,.085)),.041,C,"Canister",n=10,prof=[(0,.036),(.04,.041),(.95,.041),(1,.034)]); cyl(p+V((0,0,.085)),p+V((0,0,.135)),.019,C,"Steel",n=8); box(p+V((-.014,-.020,.085)),(.016,.012,.11),C,"Steel",ch=.003,rot=(-10,0,a)); box(p+V((.008,.006,-.04)),(.105,.086,.09),C,"Cloth",ch=.010,rot=(0,0,a))
    BV=tree(OB["Shirt"]); top=[]
    for a in np.linspace(-62,62,9): r=math.radians(a); d=V((0,math.sin(r),math.cos(r))); h=next(h for h in(BV.ray_cast(V((x,.02,4.80))+d*1.5,-d) for x in(.40,.44,.48,.52)) if h[0]); top.append((h[0].y+d.y*.014,h[0].z+d.z*.014))
    top=[(top[0][0]-.026,top[0][1]-.11),(top[0][0]-.014,top[0][1])]+top[1:-1]+[(top[-1][0]+.014,top[-1][1]),(top[-1][0]+.026,top[-1][1]-.11)]
    def strap(P,x0,x1,mat,lift=0):
        S=[]
        for i,(y,z) in enumerate(P): a,b=P[max(i-1,0)],P[min(i+1,len(P)-1)]; d=V((b[0]-a[0],b[1]-a[1])).normalized(); n=V((-d.y,d.x)); k=lambda x,o:V((x,y+n.x*o,z+n.y*o-(x-x0)*.20)); S.append([k(x0,lift-.04),k(x0,lift+.020),k(x0+.022,lift+.036),k(x1-.022,lift+.036),k(x1,lift+.020),k(x1,lift-.04)])
        loft(S,C,mat,X)
    strap(top,.255,.455,"Vest"); strap(top[1:-1],.325,.385,"Web",.018)
    # her back: SWAT across it, and under that the satchel with the charges
    drape(T,[(148,4.72),(212,4.72),(212,4.93),(148,4.93)],C,"Patch",.046,.012,cu=16,cv=[],ch=0,down=.004); by=T.P(180,4.3,.048).y
    box((0,by+.050,4.31),(.52,.115,.56),C,"Pack",ch=.026,taper=(.93,.90)); box((0,by+.112,4.525),(.49,.030,.12),C,"Pack",ch=.012)
    for x in(-.125,.125): box((x,by+.135,4.30),(.185,.074,.30),C,"Brick",ch=.010); box((x,by+.175,4.33),(.13,.008,.085),C,"Label",ch=0); box((x,by+.139,4.205),(.196,.084,.036),C,"Web",ch=0); box((x,by+.139,4.405),(.196,.084,.036),C,"Web",ch=0)
    box((0,by+.135,4.47),(.105,.050,.075),C,"Dark",ch=.008); cyl((.025,by+.160,4.48),(.025,by+.168,4.48),.010,C,"Red",n=6)
    for x,m in((-.03,"Red"),(-.01,"Cable")): tube([(x,by+.155,4.44),(x-.02,by+.185,4.40),(x-.055,by+.182,4.36),(x-.075,by+.176,4.31)],.006,C,m,n=4,sub=3); tube([(-x+.01,by+.155,4.44),(-x+.03,by+.187,4.39),(-x+.065,by+.182,4.35),(-x+.080,by+.176,4.30)],.006,C,m,n=4,sub=3)
    for k,o in((0,0),(1,.024)): tube([(.315+o*.3,by+.045+.075*math.cos(t),4.30+.105*math.sin(t)) for t in np.linspace(0,2*math.pi,15)],.013,C,"Cord",n=5,sub=1)
    box((.30,by+.045,4.405),(.040,.034,.05),C,"Web",ch=0)
    # ------------------------------------------------------------------------------------------------------- shoulders, elbows, gloves
    U="upperarm_l"; W="lowerarm_l"; Q="hand_l"
    drape(UA,[(28,4.60),(48,4.46),(132,4.46),(152,4.60),(152,4.90),(134,5.03),(46,5.03),(28,4.90)],U,"Vest",.004,.044,mir=X,cu=15,cv=[4.58,4.72,4.86,4.96],ch=.016); drape(UA,[(60,4.53),(120,4.53),(120,4.80),(60,4.80)],U,"Cloth",.040,.012,mir=X,cu=20,cv=[4.66],ch=.006); drape(UA,[(70,4.575),(110,4.575),(110,4.755),(70,4.755)],U,"Patch",.050,.008,mir=X,ch=0,down=.004,cu=20,cv=[])
    ring(UA,4.36,4.40,U,"Web",.004,.012,mir=X,n=12)
    EL=MForm(pts_of(OB["Shirt"],lambda p:p[0]>.70 and 3.6<p[2]<4.5),lambda z:(.99,.0),3.78,4.32,8,2); drape(EL,[(132,3.92),(150,3.84),(210,3.84),(228,3.92),(228,4.16),(208,4.25),(152,4.25),(132,4.16)],W,"Rubber",.0,.030,mir=X,cu=18,cv=[4.04],ch=.012,down=.04); drape(EL,[(146,3.94),(158,3.89),(202,3.89),(214,3.94),(214,4.14),(200,4.20),(160,4.20),(146,4.14)],W,"Shell",.024,.020,mir=X,cu=18,cv=[4.04],ch=.010)
    HF=MForm(np.concatenate([sel("Hands",["hand_l"]+LA,.7),sel("Shirt",LA,.7)]),line("lowerarm_l"),3.10,3.42,6,1,dz=.06); GN=14
    bm=loft([[HF.P(360*i/GN,z,o) for i in range(GN)] for z,o in((3.09,.004),(3.10,.014),(3.18,.010),(3.27,.014),(3.285,.010),(3.28,.0))],W,"Glove",X,caps=(0,0)); outward(bm); smooth(bm,1.2); ring(HF,3.17,3.21,W,"Web",.012,.010,mir=X,n=GN)
    p=FA.P(20,3.52,.006); n_=V((math.sin(math.radians(20)),-math.cos(math.radians(20)),0)); ring(FA,3.49,3.535,W,"Web",.004,.010,n=12); box(p+n_*.012,(.115,.030,.115),W,"Dark",ch=.012,rot=(0,0,20)); box(p+n_*.029,(.082,.006,.082),W,"Glass",ch=0,rot=(0,0,20))
    HP=sel("Hands",["hand_l"],.6); bx=lambda z:max(q[0] for q in HP if abs(q[2]-z)<.03); loft([[V((bx(z)-.028,y0,z)),V((bx(z)+.018,y0+.012,z)),V((bx(z)+.018,y1-.012,z)),V((bx(z)-.028,y1,z))] for z,y0,y1 in((2.985,-.062,.050),(2.86,-.085,.078))],Q,"Pad",X)
    # ------------------------------------------------------------------------------------------------------- belt, holster, legs
    L="pelvis"; N=20; loft([[BT.P(360*i/N,z,-.012) for i in range(N)] for z in(3.62,3.765)],L,"Uniform"); ring(BT,3.620,3.765,L,"Molle",.004,.032,n=N); ring(BT,3.665,3.720,L,"Web",.032,.014,n=N); y=BT.P(0,3.70,.05).y; box((0,y,3.693),(.125,.026,.080),L,"Dark",ch=.009); box((0,y-.016,3.693),(.05,.012,.046),L,"Steel",ch=.004)
    for a in(28,45): pouch(BT,a,3.645,(.082,.056,.18),L,off=.036,flap=.4,clip=False)
    pouch(BT,-36,3.64,(.150,.075,.19),L,off=.036); pouch(BT,118,3.58,(.22,.095,.27),L,off=.034,flap=.28); pouch(BT,-140,3.60,(.17,.080,.20),L,off=.034); pouch(BT,152,3.60,(.17,.080,.20),L,off=.034)
    GR="thigh_r"; K="calf_l"
    for z in(2.52,2.86): ring(TH,z,z+.05,GR,"Web",.010,.012,n=14,slope=.02); m=PARTS.pop(); [setattr(v.co,"x",-v.co.x) for v in m[0].verts]; bmesh.ops.reverse_faces(m[0],faces=m[0].faces[:]); PARTS.append(m)
    c=V((-TH.P(90,2.72).x-.030,-.03,2.72)); box(c+V((.012,0,.02)),(.03,.21,.42),GR,"Poly",ch=.008); prism([(-.110,2.98),(.090,2.98),(.080,2.78),(.043,2.50),(-.071,2.48),(-.100,2.68)],c.x-.078,c.x-.004,GR,"Poly",ch=.011); prism([(-.100,2.96),(.071,2.96),(.071,3.022),(-.100,3.032)],c.x-.064,c.x-.018,GR,"Dark",ch=.006); prism([(.024,3.01),(.080,3.01),(.147,3.135),(.080,3.172)],c.x-.066,c.x-.016,GR,"Rubber",ch=.008); box((c.x+.02,-.03,3.27),(.024,.075,.62),L,"Web",ch=0,rot=(0,7,0))
    drape(KN,[(-54,1.88),(-50,2.11),(-28,2.22),(28,2.22),(50,2.11),(54,1.88),(30,1.76),(-30,1.76)],K,"Rubber",-.004,.034,mir=X,cu=18,cv=[1.98],ch=.012,down=.05); drape(KN,[(-39,1.90),(-35,2.08),(-18,2.16),(18,2.16),(35,2.08),(39,1.90),(18,1.82),(-18,1.82)],K,"Shell",.028,.026,mir=X,cu=18,cv=[1.98],ch=.012)
    for z in(1.93,1.99,2.05): drape(KN,[(-20,z-.009),(20,z-.009),(20,z+.009),(-20,z+.009)],K,"Dark",.052,.008,mir=X,ch=0,cu=20,cv=[],down=.003)
    ring(KN,1.80,1.845,K,"Web",.0,.012,mir=X,n=12)
