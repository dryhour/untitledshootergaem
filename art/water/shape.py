"""Sailor's uniform, boat-crew vest, beard and sunglasses, in studs, over the uniformed man (../jumper/base.py).
The tools are Jumper's (../jumper/shape.py) and Ace's (../ace/kit.py). +X = his left, -Y = his front."""
import sys,os,math,importlib.util; AR=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_s=importlib.util.spec_from_file_location("jshape",AR+"/jumper/shape.py"); J=importlib.util.module_from_spec(_s); _s.loader.exec_module(J)
globals().update({k:v for k,v in vars(J).items() if not k.startswith("__")})
from mathutils.bvhtree import BVHTree
R_=lambda p:np.degrees(np.arctan2(abs(p[:,0]),-(p[:,1]+.12)))      # degrees round the head from the nose
# =================================================================================================================== beard and hair
def beard_mask(p,soft=.016,inn=0.):
    """0..1: where the beard is (moustache, jaw, chin, up to the ears). soft: how gently it ends, inn: how far inside its edge"""
    x,y,z=p.T; fx=abs(x); r=R_(p)
    top=np.interp(r,[0,8,18,24,34,46,58,68,75,80,90],[5.664,5.664,5.652,5.640,5.632,5.642,5.675,5.735,5.84,6.02,6.2])-inn; low=np.interp(-y,[.13,.20,.26,.32,.38,.44],[5.575,5.528,5.492,5.440,5.370,5.300])+inn      # the jaw line: none on the neck
    m=nss(top-z,-soft,soft)*nss(z-low,-soft,soft); m*=nss(-y,.128+inn*.5,.150+inn*.5)
    e=np.sqrt((x/(.088+inn))**2+((z-5.584)/(np.where(z<5.584,.030,.024)+inn*.6))**2); return m*np.where(y<-.3,nss(e,1-soft*7,1+soft*12),1)
def hair_mask(p,soft=.014):
    x,y,z=p.T; fx=abs(x); r=R_(p); ear=(fx>.262)&(y>-.18)&(y<.02)&(z<5.905)&(z>5.66)
    front=nss(y,-.262-soft,-.262+soft)*nss(z,5.93-soft,5.93+soft); side=nss(r,74,79)*nss(z,5.90-soft,5.90+soft); back=nss(r,96,104)*nss(z-np.interp(r,[95,115,140,180],[5.74,5.665,5.60,5.575]),-soft,soft)
    return np.where(ear,0,np.maximum(np.maximum(front,side),back))
def beard(head):
    """grows the beard and the short hair out of the head's own skin: real shape, and nowhere a seam. Leaves how hairy each point is in "beard"/"hair"."""
    bm=bmesh.new(); bm.from_mesh(head.data); P=lambda vs:np.array([v.co[:] for v in vs]); vs=list(bm.verts); m=beard_mask(P(vs),.03); near={v for v,k in zip(vs,m) if k>.02}
    es=[e for e in bm.edges if (e.verts[0] in near and e.verts[1] in near) and e.calc_length()>.028]; bmesh.ops.subdivide_edges(bm,edges=es,cuts=1,use_grid_fill=True); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bm.normal_update()
    L1,L2=bm.verts.layers.float.new("beard"),bm.verts.layers.float.new("hair"); vs=list(bm.verts); p=P(vs); r=R_(p); g=beard_mask(p,.024,.026); x,y,z=p.T; n=np.array([v.normal[:] for v in vs])
    chin=np.exp(-(x/.165)**2)*nss(-z,-5.545,-5.47)*nss(-y,.32,.40); lip=np.exp(-(x/.12)**2)*nss(z,5.60,5.62); t=.022+.028*chin+.010*lip-.010*nss(z,5.68,5.80)
    lump=.0045*np.sin(x*70+2.2*np.sin(z*31))*np.sin(z*23+x*9+1)+.0035*np.sin(x*131+z*17)      # locks
    d=n*(g*(t+lump*(.6+chin*.5)))[:,None]; d[:,2]-=g*chin*(.018+.008*np.sin(x*64+1)); d[:,1]-=g*chin*.010; h=hair_mask(p,.02); d+=n*(h*.010)[:,None]
    for v,q in zip(vs,p+d): v.co=q
    L1,L2=bm.verts.layers.float["beard"],bm.verts.layers.float["hair"]; a,b=beard_mask(p,.022,-.004),hair_mask(p,.022)
    for v,i,j in zip(vs,a,b): v[L1],v[L2]=i,j
    print("WAT beard faces",sum(1 for f in bm.faces if all(v[L1]>.02 for v in f.verts)),"head",len(bm.faces)); bm.to_mesh(head.data); bm.free(); head.data.update()
# =================================================================================================================== clothes: the man's own, let out
def clothes(OB,B):
    arm=lambda p:ss(abs(p[0])-(.60+(5.0-p[2])*.10),0,.09) if p[2]<5.05 else ss(abs(p[0]),.62,.80)
    def off(p): cuff=ss(p[2],3.22,3.40) if abs(p[0])>.8 else 1; return lerp(.004+.010*ss(p[2],4.9,5.2)+.022*ss(p[2],3.70,3.80)*(1-ss(p[2],3.92,4.05)),.026*(.35+.65*cuff),arm(p))
    def amp(p):
        a=arm(p); x,y,z=p; cx=lerp(1.,.76,ss(z,4.04,5.0)); th=math.atan2(y,(abs(x)-cx)); s=1 if x>0 else 2.2; near=math.exp(-((z-4.04)/.26)**2)*.017+math.exp(-((z-3.40)/.16)**2)*.011+.005; r=math.atan2(x,-(y+.045))
        return a*near*crease(z,th,.19 if z>3.7 else .14,s)*ss(z,3.24,3.36)*(1-ss(z,4.75,5.0))+(1-a)*ss(z,3.68,3.78)*(1-ss(z,3.94,4.06))*.011*math.sin(8*r+1.7*math.sin(2*r)+9*(z-3.8))
    let_out(OB["Shirt"],off,2,amp)
    puff=lambda z:math.exp(-((z-1.17)/.11)**2)      # bloused out over the boots, and in under their tops
    toff=lambda p:.014*ss(p[2],3.45,3.1)+.034*puff(p[2])-.034*ss(p[2],1.08,1.00)
    def tamp(p): x,y,z=p; th=math.atan2(y,abs(x)-.345); return (.014*math.exp(-((z-2.0)/.26)**2)+.014*math.exp(-((z-1.19)/.10)**2)+.009*math.exp(-((z-3.05)/.18)**2)+.004)*crease(z,th,.21,1 if x>0 else 2.6)*(1-ss(z,3.2,3.45))
    let_out(OB["Trousers"],toff,2,tamp); let_out(OB["Hands"],lambda p:.011 if p[2]<3.12 else .005,1)      # gloves
# =================================================================================================================== sunglasses
def glasses(head):
    bm=bmesh.new(); bm.from_mesh(head.data); T=BVHTree.FromBMesh(bm); bm.free(); Q="head"; zc=5.874
    fy=lambda x,z:-.524+1.35*x*x+.7*max(abs(x)-.17,0)+.10*(5.93-z)*0      # the curve both lenses lie on
    out=[(.030,.034),(.075,.050),(.135,.053),(.190,.046),(.212,.030),(.208,.000),(.186,-.034),(.145,-.052),(.100,-.052),(.064,-.036),(.040,-.006)]; n=len(out); c=(sum(p[0] for p in out)/n,sum(p[1] for p in out)/n)
    def P(q,k,o): x,z=c[0]+(q[0]-c[0])*k,c[1]+(q[1]-c[1])*k; return V((x,fy(x,zc+z)+o,zc+z))
    loft([[P(q,k,o) for q in out] for k,o in((.90,.004),(.90,-.010),(1.0,-.012),(1.055,-.004),(1.04,.010),(.92,.012),(.90,.004))],Q,"Frame",X,caps=(0,0))
    loft([[P(q,k,o) for q in out] for k,o in((.93,.006),(.93,-.001),(.60,-.006),(.25,-.008))],Q,"Lens",X,caps=(1,1))
    S=[]      # over the nose
    for x in(-.040,-.018,0,.018,.040): y=fy(x,0); z=zc+.032+.006*(1-(x/.04)**2); S.append([V((x,y-.012,z+.010)),V((x,y+.006,z+.012)),V((x,y+.008,z-.012)),V((x,y-.010,z-.014))])
    loft(S,Q,"Frame")
    # the arms: from the hinge along the temple, over the ear and down behind it
    S=[]; W=[]; z0=zc+.030
    for i,(y,z,h) in enumerate(((-.440,z0-.002,.019),(-.400,z0+.001,.017),(-.33,z0+.004,.013),(-.24,z0+.007,.012),(-.17,z0+.009,.011),(-.10,z0+.009,.011),(-.045,z0+.001,.011),(-.012,z0-.030,.010),(.004,z0-.066,.007))):
        hit=[T.ray_cast(V((1,y,z+k)),V((-1,0,0)))[0] for k in(-.008,0,.012)] if i<6 else [T.ray_cast(V((1,y,5.93)),V((-1,0,0)))[0]]; x=max((q.x for q in hit if q),default=0)+.005 if i>1 else (.219,.233)[i]; W.append(x); x=max(x,[.219,.233,.246][i]) if i<3 else x
        S.append([V((x,y,z-h)),V((x+.010,y,z-h)),V((x+.010,y,z+h)),V((x,y,z+h))])
    print("WAT arms x",np.round(W,3)); loft(S,Q,"Frame",X); box((.216,-.446,z0-.002),(.022,.020,.034),Q,"Frame",X,ch=.004); box((.2445,-.395,z0),(.004,.040,.010),Q,"Steel",X,ch=0,rot=(0,0,14))
# =================================================================================================================== gear
def coil(c,u,w,r,bone,mat,n=3,seed=0,th=.017):
    """loops of rope, hanging: u across, w up"""
    k=u.cross(w).normalized()
    for j in range(n):
        N=16; pts=[c+(u*math.sin(2*math.pi*i/N)*r[0]*(1+.07*math.sin(j*2.1+seed))+w*(math.cos(2*math.pi*i/N)*r[1]*(1+.06*math.cos(j*1.7)))+k*(.020*j-.02+.012*math.sin(4*math.pi*i/N+j*2))) for i in range(N)]
        S=[]; uu=None
        for i in range(N): d=(pts[(i+1)%N]-pts[i-1]).normalized(); uu=frame(d)[0] if uu is None else (uu-d*uu.dot(d)).normalized(); vv=d.cross(uu); S.append([pts[i]+(uu*math.cos(2*math.pi*q/5)+vv*math.sin(2*math.pi*q/5))*th for q in range(5)])
        S.append(S[0]); loft(S,bone,mat,caps=(0,0))
def gear(OB,B,head,HM):
    def sel(o,names,lo=.5):
        gi={OB[o].vertex_groups[n].index for n in names if n in OB[o].vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in OB[o].data.vertices]); c=np.array([v.co[:] for v in OB[o].data.vertices]); e=np.array([e.vertices[:] for e in OB[o].data.edges]); m=w>lo; e=e[m[e[:,0]]&m[e[:,1]]]
        return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b]))
    T=MForm(pts_of(OB["Shirt"],lambda p:abs(p[0])<.57 and 3.85<p[2]<5.2),lambda z:(0,-.045),3.95,5.12,12,3)
    HIP=np.concatenate([pts_of(OB["Trousers"],lambda p:p[2]>2.9),pts_of(OB["Shirt"],lambda p:p[2]<4.0 and abs(p[0])<.66)]); BT=MForm(HIP,lambda z:(0,-.045),3.20,3.86,10,3)
    FA=MForm(sel("Shirt",["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l","upperarm_l"],.6),line("lowerarm_l"),3.24,3.95,10,2); UA=MForm(sel("Shirt",["upperarm_l"],.7),line("upperarm_l"),4.15,4.80,9,2)
    leg=lambda z:(.348,.02); TH=MForm(sel("Trousers",["thigh_l"],.8),leg,2.12,3.10,12,2); KN=MForm(sel("Trousers",["thigh_l","calf_l"],.6),leg,1.70,2.30,8,2)
    SHN=MForm(sel("Boots",["calf_l","foot_l"],.6),lambda z:(.36,.035),.36,1.03,9,1)
    # ------------------------------------------------------------------------------------------------------- the ball cap
    # (the first row is its lining, up inside against the head: without it the sky shows in at the temples)
    n=32; c0=V((0,-.122,0)); tilt=lambda a:6.040-.075*(1-math.cos(math.radians(a)))/2      # lower at the back
    def cap(a,k,z): s,c=math.sin(math.radians(a)),math.cos(math.radians(a)); q=(abs(s)**2.2+abs(c)**2.2)**(-1/2.2); return c0+V((.300*k*s*q,-.392*k*c*q,z))
    rows=[(.74,.020),(.955,-.006),(.995,-.012),(1.006,0),(1.004,.045),(.994,.095),(.968,.140),(.915,.183),(.82,.224),(.66,.258),(.44,.283),(.20,.297),(.06,.300)]
    S=[[cap(360*i/n,k*(1+.004*math.sin(3*2*math.pi*i/n+1)),tilt(360*i/n)*(1-max(j-1,0)/11)+6.040*(max(j-1,0)/11)+dz+.012*max(math.cos(2*math.pi*i/n),0)*(4<j<10)) for i in range(n)] for j,(k,dz) in enumerate(rows)]
    bm=loft(S,"head","Cap",caps=(0,1)); outward(bm); smooth(bm,1.1); cyl(c0+V((0,0,6.332)),c0+V((0,0,6.350)),.022,"head","Cap",n=8,prof=[(0,.022),(1,.014)])
    S=[]
    for i in range(19):
        a=-58+116*i/18; k=a/58; e=math.cos(math.radians(k*90))**.62*.250+.004; p=cap(a,1.0,tilt(a)+.006); d=V((math.sin(math.radians(a))*.55,-math.cos(math.radians(a)),0)).normalized(); w=e/.25; dr=-.030*w-.095*k*k*w
        S.append([p-d*.03+V((0,0,.010)),p+d*e*.5+V((0,0,dr*.38+.012)),p+d*e+V((0,0,dr+.005)),p+d*e+V((0,0,dr-.010)),p+d*e*.5+V((0,0,dr*.38-.006)),p-d*.03+V((0,0,-.010))])
    loft(S,"head","Brim")
    q=cap(0,1.0,6.040+.082); box(q+V((0,.004,0)),(.165,.016,.098),"head","Patch",ch=0,rot=(-5,0,0)); q=cap(180,1.0,tilt(180)+.022); box(q+V((0,.004,0)),(.15,.014,.030),"head","Web",ch=.003)
    glasses(HM)
    # ------------------------------------------------------------------------------------------------------- the collar: turned down, open at the throat over a dark crew neck
    C="spine_03"; S=[]; K=26
    for i in range(K+1):
        a=20+320*i/K; r=math.radians(a); c=math.cos(r); b=((1-c)/2)**.55; z=5.195+.185*b; f=max(c,0)**3; o=V((0,-.020,0)); d=V((math.sin(r),-c,0)); rad=1/math.sqrt((math.sin(r)/.300)**2+(c/(.238 if c>0 else .225))**2); w=.006*math.sin(7*r)
        at=lambda q,h:o+d*(rad+q)+V((0,0,z+h)); S.append([at(.004,-.05),at(-.016,.055),at(-.010,.092),at(.014,.100),at(.050+w,.060-.02*f),at(.082+w+.02*f,.006-.080*f),at(.070+w+.02*f,.000-.082*f),at(.030,.050)])
    bm=loft(S,C,"Uniform"); smooth(bm,1.3)
    bm=loft([[V((q*.258*math.sin(2*math.pi*i/20),-.022-q*(.216 if math.cos(2*math.pi*i/20)>0 else .200)*math.cos(2*math.pi*i/20),z+.19*((1-math.cos(2*math.pi*i/20))/2)**.55)) for i in range(20)] for z,q in((5.14,1.10),(5.215,1.04),(5.235,1.0),(5.225,.95),(5.17,.93))],C,"Tee",caps=(0,0)); outward(bm); smooth(bm)
    # ------------------------------------------------------------------------------------------------------- the boat-crew vest: blocks of foam in a shell
    drape(T,[(-58,3.98),(58,3.98),(57,4.54),(42,4.80),(37,5.05),(-37,5.05),(-42,4.80),(-57,4.54)],C,"Shell",.002,.028,cu=14,cv=[4.3,4.5,4.7,4.9],ch=.012)
    drape(T,[(56,4.04),(124,4.04),(124,4.46),(56,4.46)],C,"Shell",.002,.028,mir=X,cu=17,cv=[4.34],ch=.010)
    drape(T,[(119,3.98),(241,3.98),(239,4.56),(222,4.84),(217,5.05),(143,5.05),(138,4.84),(121,4.56)],C,"Shell",.002,.028,cu=18,cv=[4.3,4.5,4.7,4.9],ch=.012)
    f=dict(off=.024,ch=.022,down=.0); fo=lambda poly,cv,**k:drape(T,poly,C,"Foam",t=.052,cu=12,cv=cv,**f,**k)
    fo([(3.5,4.00),(57,4.00),(57,4.255),(3.5,4.255)],[4.13],mir=X); fo([(3.5,4.285),(57,4.285),(56,4.53),(3.5,4.53)],[4.41],mir=X); fo([(3.5,4.56),(54,4.56),(45,4.80),(38,5.05),(18,5.05),(8,4.86),(3.5,4.76)],[4.70,4.84,4.94],mir=X)
    fb=lambda poly,cv:drape(T,poly,C,"Foam",t=.056,cu=15,cv=cv,**f)
    fb([(121,4.00),(239,4.00),(239,4.24),(121,4.24)],[4.12]); fb([(121,4.27),(239,4.27),(239,4.51),(121,4.51)],[4.39]); fb([(122,4.54),(238,4.54),(225,4.79),(135,4.79)],[4.66]); fb([(136,4.82),(224,4.82),(217,5.03),(143,5.03)],[4.93])
    ff=lambda a,z,o=0:T.P(a,z,.076+o)
    y=T.P(0,4.4,.036).y; box((0,y,4.37),(.030,.020,.74),C,"Web",ch=0,rot=(-4,0,0))
    for z in(4.135,4.41):      # webbing round him, and its buckles
        drape(T,[(-59,z-.022),(59,z-.022),(59,z+.022),(-59,z+.022)],C,"Web",.072,.012,ch=0,cu=12,cv=[],down=.006); q=T.P(0,z,.092); box(q,(.115,.030,.062),C,"Dark",ch=.007); box(q+V((0,-.016,0)),(.034,.010,.074),C,"Dark",ch=0)
        drape(T,[(56,z-.018),(124,z-.018),(124,z+.018),(56,z+.018)],C,"Web",.028,.010,mir=X,ch=0,cu=18,cv=[],down=.002)
    drape(T,[(9,4.885),(38,4.885),(37,4.925),(12,4.925)],C,"Reflect",.074,.006,mir=X,ch=0,cu=10,cv=[],down=.004); drape(T,[(141,4.885),(219,4.885),(217,4.925),(143,4.925)],C,"Reflect",.081,.007,ch=0,cu=13,cv=[],down=.004)
    drape(T,[(-32,4.662),(-7,4.662),(-7,4.742),(-32,4.742)],C,"Patch",.074,.010,ch=0,cu=6,cv=[],down=.006)      # his name, on the right breast
    drape(T,[(156,4.60),(204,4.60),(204,4.735),(156,4.735)],C,"Patch",.078,.010,ch=0,cu=8,cv=[],down=.006); tube([(-.075,T.P(180,4.99,.07).y,4.985),(-.055,T.P(180,4.99,.115).y,5.045),(.055,T.P(180,4.99,.115).y,5.045),(.075,T.P(180,4.99,.07).y,4.985)],.013,C,"Web",n=5,sub=2)
    # two pockets low on the front, and the red pull
    for s,a in((1,33),(-1,-33)): pouch(T,a,4.150,(.215,.046,.215),C,"Foam",off=.076,flap=.34,clip=False); q=T.P(a,4.150,.076); nn=V((math.sin(math.radians(a)),-math.cos(math.radians(a)),0)); box(q+nn*.056+V((0,0,.024)),(.040,.008,.050),C,"Orange" if s>0 else "Web",ch=0,rot=(0,0,a))
    # radio on his left breast, with its aerial and a curly lead to the hand piece on the strap
    a=43; r=math.radians(a); nn=V((math.sin(r),-math.cos(r),0)); q=T.P(a,4.55,.076)+nn*.036; box(q+V((0,0,.01)),(.112,.066,.250),C,"Dark",ch=.010,rot=(0,0,a)); box(q+V((0,0,-.050)),(.128,.078,.120),C,"Shell",ch=.012,rot=(0,0,a)); box(q+nn*.034+V((0,0,.080)),(.070,.006,.050),C,"Lens",ch=0,rot=(0,0,a))
    e=V((math.cos(r),math.sin(r),0)); cyl(q+e*.030+V((0,0,.13)),q+e*.030+V((0,0,.175)),.017,C,"Dark",n=8); cyl(q+e*.030+V((0,0,.17)),q+e*.044+V((0,.02,.45)),.009,C,"Rubber",n=6); cyl(q-e*.026+V((0,0,.13)),q-e*.026+V((0,0,.158)),.013,C,"Steel",n=8)
    # the dive knife, handle down, on his right breast
    a=-45; r=math.radians(a); nn=V((math.sin(r),-math.cos(r),0)); e=V((math.cos(r),math.sin(r),0)); q=T.P(a,4.56,.076)+nn*.018; box(q+V((0,0,.055)),(.062,.030,.240),C,"Poly",ch=.008,rot=(0,0,a),taper=(.62,.8)); box(q+V((0,0,-.075)),(.088,.036,.026),C,"Steel",ch=.004,rot=(0,0,a)); cyl(q+V((0,0,-.085)),q+V((0,0,-.215)),.021,C,"Orange",n=8,prof=[(0,.020),(.25,.023),(.5,.019),(.8,.023),(1,.021)]); [box(q+nn*.006+V((0,0,z)),(.090,.036,.022),C,"Rubber",ch=.004,rot=(0,0,a)) for z in(.115,-.012)]
    # ------------------------------------------------------------------------------------------------------- over the shoulders
    bs=bmesh.new(); bs.from_mesh(OB["Shirt"].data); BV=BVHTree.FromBMesh(bs); top=[]
    def strap(pts,x0,x1,mat,lift=0,t=.028):
        S=[]
        for i,(y,z) in enumerate(pts):
            a,b=pts[max(i-1,0)],pts[min(i+1,len(pts)-1)]; d=V((b[0]-a[0],b[1]-a[1])).normalized(); n=V((-d.y,d.x)); k=lambda x,o:V((x,y+n.x*o,z+n.y*o-(x-x0)*.16)); S.append([k(x0,lift-.04),k(x0,lift+t*.4),k(x0+.022,lift+t),k(x1-.022,lift+t),k(x1,lift+t*.4),k(x1,lift-.04)])
        loft(S,C,mat,X)
    for a in np.linspace(-62,62,9): r=math.radians(a); d=V((0,math.sin(r),math.cos(r))); h=BV.ray_cast(V((.35,.02,4.80))+d*1.5,-d); top.append((h[0].y+d.y*.012,h[0].z+d.z*.012))
    top=[(top[0][0]-.030,top[0][1]-.13),(top[0][0]-.016,top[0][1])]+top[1:-1]+[(top[-1][0]+.016,top[-1][1]),(top[-1][0]+.030,top[-1][1]-.13)]
    strap(top,.275,.425,"Foam",0,.050); strap(top[1:-1],.328,.372,"Web",.049,.014)
    y0,z0=top[4]; q=V((.350,y0,z0+.074-.012)); box(q+V((0,0,-.004)),(.064,.105,.030),C,"Orange",ch=.006,rot=(12,9,0)); cyl(q+V((0,0,.008)),q+V((.006,-.006,.050)),.024,C,"Strobe",n=8,prof=[(0,.024),(.6,.022),(1,.012)])      # the strobe light
    y0,z0=top[2]; hx=.352; p=V((hx,y0-.040,z0+.035)); box(p,(.072,.044,.105),C,"Dark",ch=.009,rot=(-42,0,0)); box(p+V((0,-.017,.015)),(.046,.012,.050),C,"Rubber",ch=0,rot=(-42,0,0))
    a=43; r=math.radians(a); e=V((math.cos(r),math.sin(r),0)); q=T.P(a,4.55,.112)-e*.004+V((0,0,.13)); tube([q,q+V((-.03,-.045,.07)),q+V((-.05,-.030,.17)),p+V((0,-.01,-.05))],.012,C,"Rubber",n=5)
    # ------------------------------------------------------------------------------------------------------- belt: smoke, pouches, a coil of line, a dry bag
    L="pelvis"; N=20; loft([[BT.P(360*i/N,z,-.012) for i in range(N)] for z in(3.62,3.765)],L,"Trousers")      # shuts the trousers at the waist
    ring(BT,3.640,3.770,L,"Web",.004,.026,n=N); y=BT.P(0,3.705,.040).y; box((0,y,3.705),(.120,.026,.092),L,"Dark",ch=.009); box((0,y-.016,3.705),(.050,.012,.050),L,"Steel",ch=.004)
    for a in(-27,-44):      # smokes
        r=math.radians(a); nn=V((math.sin(r),-math.cos(r),0)); p=BT.P(a,3.66,.032)+nn*.046; cyl(p+V((0,0,-.125)),p+V((0,0,.110)),.045,L,"Canister",n=12,prof=[(0,.040),(.04,.045),(.95,.045),(1,.036)]); cyl(p+V((0,0,.11)),p+V((0,0,.155)),.019,L,"Steel",n=8); box(p+nn*.024+V((0,0,.105)),(.018,.012,.120),L,"Steel",ch=0,rot=(-10,0,a)); box(p-nn*.006+V((0,0,-.045)),(.112,.086,.110),L,"Pouch",ch=.010,rot=(0,0,a))
    pouch(BT,35,3.655,(.190,.075,.200),L,"Pouch",off=.032); pouch(BT,62,3.665,(.090,.060,.180),L,"Pouch",off=.032,flap=.4,clip=False); pouch(BT,180,3.60,(.33,.105,.215),L,"Pouch",off=.032,flap=.32)
    a=132; r=math.radians(a); nn=V((math.sin(r),-math.cos(r),0)); e=V((math.cos(r),math.sin(r),0)); p=BT.P(a,3.57,.075); coil(p,e,V((0,0,1)),(.092,.155),L,"Rope",4); box(p+V((0,0,.135)),(.050,.100,.075),L,"Web",ch=.006,rot=(0,0,a)); cyl(p+V((0,0,-.03))-e*.108,p+V((0,0,-.03))+e*.108,.032,L,"Rope",n=8)
    a=-128; pouch(BT,a,3.62,(.180,.080,.220),L,"Pouch",off=.032)
    # ------------------------------------------------------------------------------------------------------- sleeves and gloves
    U="upperarm_l"; W="lowerarm_l"
    drape(UA,[(58,4.36),(122,4.36),(122,4.61),(58,4.61)],U,"Uniform",.0,.016,mir=X,cu=22,cv=[4.48],ch=.010); drape(UA,[(66,4.375),(114,4.375),(114,4.585),(66,4.585)],U,"Patch",.016,.006,mir=X,ch=0,down=.004,cu=16,cv=[4.48])
    ring(FA,3.265,3.345,W,"Uniform",.0,.010,mir=X,n=12); box(FA.P(80,3.305,.014),(.060,.012,.044),W,"Web",X,ch=0,rot=(0,0,80))
    HF=MForm(np.concatenate([sel("Hands",["hand_l","lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l"],.7),sel("Shirt",["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l"],.7)]),line("lowerarm_l"),3.08,3.32,6,1,dz=.06); GN=14
    bm=loft([[HF.P(360*i/GN,z,o) for i in range(GN)] for z,o in((3.075,.004),(3.09,.014),(3.17,.010),(3.245,.014),(3.258,.010),(3.250,-.004))],W,"Glove",X,caps=(0,0)); outward(bm); smooth(bm,1.2); ring(HF,3.130,3.180,W,"Web",.008,.012,mir=X,n=GN); box(HF.P(78,3.155,.024),(.060,.012,.056),W,"Rubber",X,ch=0,rot=(0,0,78))
    ring(FA,3.455,3.510,W,"Rubber",.002,.012,n=12); a=70; p,nn=FA.P(a,3.482,.010),V((math.sin(math.radians(a)),-math.cos(math.radians(a)),0)); cyl(p,p+nn*.032,.054,W,"Steel",n=12,prof=[(0,.050),(.5,.056),(1,.050)]); cyl(p+nn*.030,p+nn*.036,.040,W,"Lens",n=12)      # dive watch, over the left sleeve
    HP=sel("Hands",["hand_l"],.6); bx=lambda z:max(q[0] for q in HP if abs(q[2]-z)<.03)
    loft([[V((bx(z)-.028,y0,z)),V((bx(z)+.012,y0+.012,z)),V((bx(z)+.012,y1-.012,z)),V((bx(z)-.028,y1,z))] for z,y0,y1 in((2.985,-.070,.055),(2.86,-.095,.085))],"hand_l","Rubber",X)
    # ------------------------------------------------------------------------------------------------------- legs: pockets, knees, holster, laces
    drape(TH,[(56,2.30),(126,2.30),(126,2.70),(56,2.70)],"thigh_l","Trousers",.0,.030,mir=X,cu=18,cv=[2.45,2.6],ch=.014); drape(TH,[(53,2.60),(129,2.60),(129,2.735),(53,2.735)],"thigh_l","Trousers",.018,.022,mir=X,cu=19,cv=[],ch=.010)
    drape(KN,[(-50,1.80),(50,1.80),(53,2.18),(-53,2.18)],"calf_l","Knee",-.004,.016,mir=X,cu=17,cv=[1.87,1.94,2.01,2.08],ch=.010,down=.04)
    GR="thigh_r"
    for z in(2.50,2.80): ring(TH,z,z+.045,GR,"Web",.006,.012,n=14,slope=.02); m=PARTS.pop(); [setattr(v.co,"x",-v.co.x) for v in m[0].verts]; bmesh.ops.reverse_faces(m[0],faces=m[0].faces[:]); PARTS.append(m)
    c=V((-TH.P(90,2.72).x-.030,-.03,2.72)); box(c+V((.012,0,.02)),(.03,.21,.42),GR,"Poly",ch=.008); prism([(-.110,2.98),(.090,2.98),(.080,2.78),(.043,2.50),(-.071,2.48),(-.100,2.68)],c.x-.078,c.x-.004,GR,"Poly",ch=.011); prism([(-.100,2.96),(.071,2.96),(.071,3.022),(-.100,3.032)],c.x-.064,c.x-.018,GR,"Dark",ch=.006); prism([(.024,3.01),(.080,3.01),(.147,3.135),(.080,3.172)],c.x-.066,c.x-.016,GR,"Rubber",ch=.008)
    K="calf_l"; ring(SHN,.985,1.050,K,"Boot",.0,.020,mir=X,n=18)
    for i,z in enumerate((.44,.52,.60,.68,.76,.84)): box(SHN.P(0,z,.010),(.120,.016,.020),K,"Web",X,ch=0,rot=(0,(9 if i%2 else -9),0))
