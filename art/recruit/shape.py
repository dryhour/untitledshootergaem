"""The Recruit's face, uniform and gear, in studs, over the uniformed man (base.py). Left side only where mirrored. The tools are Jumper's and Ace's."""
import sys,os,math,importlib.util as iu; AR=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0,AR+"/ace")
s_=iu.spec_from_file_location("jshape",AR+"/jumper/shape.py"); J=iu.module_from_spec(s_); s_.loader.exec_module(J)
from kit import *; import numpy as np; from mathutils.bvhtree import BVHTree
MForm,outward,smooth,ring,pouch,pts_of,let_out,crease,ss,nss=J.MForm,J.outward,J.smooth,J.ring,J.pouch,J.pts_of,J.let_out,J.crease,J.ss,J.nss
X=True; EYE=(.1062,-.4197,5.8784); C="spine_03"
# =================================================================================================================== the face: a little of everything, nothing within a lid of the eyes
def face(o):
    me=o.data; c=np.array([v.co[:] for v in me.vertices]); ax=np.abs(c[:,0]); sg=np.sign(c[:,0]); d=np.zeros_like(c)
    keep=nss(np.sqrt((ax-EYE[0])**2+(c[:,1]-EYE[1])**2+(c[:,2]-EYE[2])**2),.060,.095)
    w=lambda p,s:np.exp(-(((ax-p[0])/s[0])**2+((c[:,1]-p[1])/s[1])**2+((c[:,2]-p[2])/s[2])**2))
    d[:,1]-=.022*w((0,-.49,5.880),(.030,.12,.060))+.010*w((0,-.55,5.81),(.028,.10,.05))      # a higher bridge to the nose
    k=w((.062,-.50,5.722),(.045,.08,.045)); d[:,0]-=sg*.009*k; d[:,2]+=.004*w((0,-.55,5.735),(.05,.06,.04))
    d[:,1]-=.008*w((.095,-.47,5.955),(.085,.09,.030)); d[:,0]-=sg*.013*w((.245,-.33,5.745),(.07,.13,.08)); d[:,0]-=sg*.010*w((.21,-.38,5.62),(.07,.12,.07))      # brow, cheekbones, cheeks
    k=w((0,-.50,5.617),(.10,.09,.046)); d[:,2]-=(c[:,2]-5.617)*.07*k; d[:,1]+=.004*k      # thinner lips
    d[:,1]-=.018*w((0,-.47,5.500),(.085,.10,.050)); d[:,2]-=.008*w((0,-.45,5.45),(.12,.12,.05)); d[:,0]+=sg*.012*w((.21,-.14,5.51),(.07,.12,.06))      # chin and jaw
    k=nss(ax,.285,.33)*(np.abs(c[:,2]-5.83)<.17); d[:,0]-=sg*np.maximum(ax-.29,0)*.22*k      # ears closer in
    c+=d*keep[:,None]; me.vertices.foreach_set("co",c.ravel()); me.update()
# =================================================================================================================== the uniform: the man's own clothes, let out
def clothes(OB,B):
    arm=lambda p:ss(abs(p[0])-(.60+(5.0-p[2])*.10),0,.09) if p[2]<5.05 else ss(abs(p[0]),.62,.80)
    def off(p):
        a=arm(p); z=p[2]; cuff=ss(z,3.22,3.40) if abs(p[0])>.8 else 1
        return lerp(.006+.014*ss(z,4.6,5.0)*(1-ss(z,5.12,5.22))+.026*ss(z,3.70,3.80)*(1-ss(z,3.95,4.15)),.026*(.5+.5*cuff),a)
    def amp(p):
        a=arm(p); x,y,z=p; cx=lerp(1.,.76,ss(z,4.04,5.0)); th=math.atan2(y,(abs(x)-cx)); s=1 if x>0 else 2.2
        near=math.exp(-((z-4.04)/.28)**2)*.017+math.exp(-((z-3.42)/.20)**2)*.011+.005; r=math.atan2(x,-(y+.045)); belly=(1-a)*ss(z,3.68,3.78)*(1-ss(z,3.96,4.15))*.012*math.sin(8*r+1.7*math.sin(2*r)+9*(z-3.8))
        return a*near*crease(z,th,.21 if z>3.7 else .15,s)*ss(z,3.24,3.36)*(1-ss(z,4.75,5.0))+belly
    let_out(OB["Shirt"],off,3,amp)
    def tamp(p):
        x,y,z=p; th=math.atan2(y,abs(x)-.345); return (.015*math.exp(-((z-2.0)/.28)**2)+.014*math.exp(-((z-1.30)/.20)**2)+.009*math.exp(-((z-3.05)/.18)**2)+.004)*crease(z,th,.23,1 if x>0 else 2.6)*(1-ss(z,3.2,3.45))
    let_out(OB["Trousers"],lambda p:.020*ss(p[2],3.45,3.1),2,tamp)
# =================================================================================================================== gear
def ribbon(P,N,w,t,bone,mat,mir=False,sink=.03):
    """a strap along points P with normals N; w: width, or one for each point"""
    S=[]; n=len(P); w=w if isinstance(w,(list,tuple)) else [w]*n
    for i in range(n):
        d=(P[min(i+1,n-1)]-P[max(i-1,0)]).normalized(); q=(N[i]-d*N[i].dot(d)).normalized(); s=d.cross(q)*w[i]/2; S.append([P[i]-s-q*sink,P[i]-s+q*t*.6,P[i]-s*.86+q*t,P[i]+s*.86+q*t,P[i]+s+q*t*.6,P[i]+s-q*sink])
    bm=loft(S,bone,mat,mir); return bm
def gear(OB,B,head):
    def sel(o,names,lo=.5):
        gi={OB[o].vertex_groups[n].index for n in names if n in OB[o].vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in OB[o].data.vertices]); c=np.array([v.co[:] for v in OB[o].data.vertices]); e=np.array([e.vertices[:] for e in OB[o].data.edges]); m=w>lo; e=e[m[e[:,0]]&m[e[:,1]]]
        return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b]))
    bs=bmesh.new(); bs.from_mesh(OB["Shirt"].data); BV=BVHTree.FromBMesh(bs)
    T=MForm(pts_of(OB["Shirt"],lambda p:abs(p[0])<.57 and 3.85<p[2]<5.2),lambda z:(0,-.045),3.95,5.12,12,2)
    HIP=np.concatenate([pts_of(OB["Trousers"],lambda p:p[2]>2.9),pts_of(OB["Shirt"],lambda p:p[2]<4.0 and abs(p[0])<.66)]); BT=MForm(HIP,lambda z:(0,-.045),3.20,3.86,10,3)
    FA=MForm(sel("Shirt",["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l","upperarm_l"],.6),line("lowerarm_l"),3.24,3.95,10,2); UA=MForm(sel("Shirt",["upperarm_l"],.7),line("upperarm_l"),4.15,4.80,9,2)
    SHN=MForm(np.concatenate([sel("Trousers",["calf_l"],.6),sel("Boots",["calf_l"],.8)]),lambda z:(.36,.035),.80,1.70,12,2)
    # ------------------------------------------------------------------------------------------------------- the field cap: band, straight sides, a flat crown, a short peak
    n=36; c0=V((0,-.128,0)); tilt=lambda a:6.040-.075*(1-math.cos(math.radians(a)))/2
    def cap(a,k,z): s,c=math.sin(math.radians(a)),math.cos(math.radians(a)); q=(abs(s)**2.2+abs(c)**2.2)**(-1/2.2); return c0+V((.302*k*s*q,-(.392 if c>0 else .392)*k*c*q,z))
    rows=[(.80,.030),(.955,-.004),(.990,-.008),(1.010,.004),(1.012,.062),(1.000,.068),(1.002,.080),(.996,.130),(.980,.180),(.950,.204),(.915,.209),(.60,.224),(.30,.230)]
    S=[]
    for j,(k,dz) in enumerate(rows):
        f=max(j-3,0)/9; R=[]
        for i in range(n):
            a=360*i/n; r=math.radians(a); soft=(j in(7,8,9))*(.008*math.sin(3*r+1)+.007*math.sin(5*r+j*.6)); sag=(.006*math.sin(2*r+.7)+.005*math.sin(5*r)) if j>7 else 0
            R.append(cap(a,k*(1+soft),tilt(a)*(1-f)+6.040*f+dz+sag-.014*max(-math.cos(r),0)*(j>7)))
        S.append(R)
    bm=loft(S,"head","Cap",caps=(0,1)); outward(bm); smooth(bm,.80)
    S=[]
    for i in range(17):
        a=-60+7.5*i; e=max(math.cos(math.radians(a/60*90)),0)**.55*.232+.004; p=cap(a,1.0,tilt(a)+.006); d=V((math.sin(math.radians(a))*.62,-math.cos(math.radians(a)),0)).normalized(); dr=-.050*(e/.2)-.050*(abs(a)/60)**2*(e/.2)
        S.append([p-d*.03+V((0,0,.008)),p+d*e*.55+V((0,0,dr*.45+.010)),p+d*e+V((0,0,dr+.004)),p+d*e+V((0,0,dr-.010)),p+d*e*.55+V((0,0,dr*.45-.008)),p-d*.03+V((0,0,-.012))])
    loft(S,"head","Cap")
    # ------------------------------------------------------------------------------------------------------- collar, open at the throat over a brown undershirt
    S=[]; M=30; nk=V((0,-.030,0)); A0=17
    for i in range(M+1):
        a=lerp(A0,360-A0,i/M); r=math.radians(a); f=max(math.cos(r),0); bk=max(-math.cos(r),0); u=V((math.sin(r),-math.cos(r),0)); rad=.262+.016*f; q=nk+V((u.x*rad,u.y*rad*1.02,0)); zf=5.405+.045*bk-.120*f**1.4; e=1-min(abs(i/M-0),abs(i/M-1))*M/2.5; e=max(e,0)
        od=V((u.x*(1+.4*f),u.y,0)).normalized(); near=lambda p,o:(lambda h:h[0]+h[1]*o)(BV.find_nearest(p)); o=near(q+od*(.095+.05*f+.03*e)+V((0,0,zf-.150-.055*f-.045*e)),.020); m=near(q+od*(.075+.03*f)+V((0,0,zf-.075-.02*f)),.034)
        S.append([q-u*.030+V((0,0,zf-.085)),q-u*.006+V((0,0,zf-.008)),q+u*.010+V((0,0,zf+.006)),V((q.x+od.x*.026,q.y+od.y*.026,zf-.006)),m,o,near(o,-.004)])
    bm=loft(S,"shirt","Collar",caps=(1,1)); smooth(bm,1.2)
    # ------------------------------------------------------------------------------------------------------- front, pockets, name and patch
    an=lambda x,y=.445:math.degrees(math.atan2(x,y))
    Q=[BV.ray_cast(V((0,-2,z)),V((0,1,0))) for z in np.linspace(3.74,4.99,9)]; ribbon([h[0]+h[1]*.002 for h in Q],[h[1] for h in Q],.104,.016,"shirt","Jacket",sink=.05)
    for s in(1,-1):
        m=lambda x0,x1:sorted((an(x0*s),an(x1*s)))
        a,b=m(.100,.325); drape(T,[(a,4.47),(b,4.47),(b,4.76),(a,4.76)],"shirt","Jacket",.004,.026,cu=11,cv=[4.56,4.66],ch=.012); a,b=m(.092,.333); c=(a+b)/2; drape(T,[(a,4.70),(c,4.665),(b,4.70),(b,4.785),(a,4.785)],"shirt","Jacket",.026,.014,cu=11,cv=[],ch=.006); p,n_=at(T,c,4.697,.040); bolt(p,n_,.013,"shirt","Poly",h=.006,sides=8)
        a,b=m(.092,.340); drape(T,[(a,4.812),(b,4.812),(b,4.878),(a,4.878)],"shirt","Patch",.004,.012,cu=11,cv=[],ch=0,down=.02)
    # ------------------------------------------------------------------------------------------------------- the web harness, pistol belt, what hangs on them
    def cast(p,d): h=BV.ray_cast(V(p),V(d)); return h[0],h[1]
    P,N=[],[]; W=[]
    for z,x in((3.80,.295),(4.0,.335),(4.2,.365),(4.4,.385),(4.6,.392),(4.78,.388),(4.93,.375)): p,q=cast((x,-2,z),(0,1,0)); P.append(p); N.append(q); W.append(.080)
    for a,x in((-48,.355),(-30,.338),(-12,.325),(6,.315),(24,.305),(42,.290)): r=math.radians(a); d=V((0,math.sin(r),math.cos(r))); p,q=cast(V((x,.02,4.80))+d*1.5,-d); P.append(p); N.append(q); W.append(.100)
    for z,x in((4.90,.262),(4.72,.232),(4.52,.205),(4.30,.195),(4.05,.205),(3.80,.225)): p,q=cast((x,2,z),(0,-1,0)); P.append(p); N.append(q); W.append(.080)
    P=[V(p) for p in P]
    for _ in range(2): P=[P[0]]+[V((P[i].x,*(P[i].yz*.6+(P[i-1].yz+P[i+1].yz)*.2))) for i in range(1,len(P)-1)]+[P[-1]]; N=[N[0]]+[(N[i]*2+N[i-1]+N[i+1]).normalized() for i in range(1,len(N)-1)]+[N[-1]]
    for i in range(1,len(P)-1): h=BV.find_nearest(P[i]); P[i],N[i]=h[0],h[1]
    P=[p+q*.012 for p,q in zip(P,N)]; ribbon(P,N,W,.016,"shirt","Web",X); ribbon([p+q*.014 for p,q in zip(P[6:14],N[6:14])],N[6:14],.056,.012,"shirt","Web",X,.004)
    Q,R=[],[]
    for x in(-.24,-.12,0,.12,.24): p,q=cast((x,2,4.62),(0,-1,0)); Q.append(p+q*.018); R.append(q)
    ribbon(Q,R,.055,.012,"shirt","Web")
    for i,z in((1,4.0),(17,4.0)): p,q=P[i],N[i]; box(p+q*.022,(.098,.012,.044),"shirt","Dark",X,rot=(0,0,math.degrees(math.atan2(q.x,-q.y))),ch=.004)
    p=P[4]+N[4]*.058; cyl(p+V((0,0,-.140)),p+V((0,0,.070)),.034,C,"Poly",n=12,prof=[(0,.031),(.04,.036),(.18,.036),(.2,.032),(1,.032)]); cyl(p+V((0,.020,.100)),p+V((0,-.054,.100)),.048,C,"Poly",n=12,prof=[(0,.034),(.25,.044),(.8,.049),(1,.045)]); cyl(p+V((0,-.048,.100)),p+V((0,-.056,.100)),.037,C,"Glass",n=10); box(p+V((0,.028,-.02)),(.026,.034,.13),C,"Dark",ch=0)      # an angle torch
    L="pelvis"; N_=20; loft([[BT.P(360*i/N_,z,-.012) for i in range(N_)] for z in(3.62,3.765)],L,"Jacket")      # shuts the trousers at the waist
    ring(BT,3.640,3.765,L,"Web",.006,.026,n=24); y=BT.P(0,3.70,.034).y; box((0,y,3.702),(.150,.018,.112),L,"Dark",ch=.006); box((.012,y-.012,3.702),(.060,.012,.082),L,"Steel",ch=.004)
    for a in range(48,330,24):
        if abs(a-180)>100 or a in(120,144,216,240): continue
        p,q=at(BT,a,3.702,.032); bolt(p,q,.010,L,"Dark",h=.004,sides=6)
    pouch(BT,37,3.640,(.190,.085,.235),L,off=.030,flap=.42); pouch(BT,-37,3.640,(.190,.085,.235),L,off=.030,flap=.42); pouch(BT,128,3.660,(.150,.065,.150),L,off=.030,flap=.45,clip=False)
    a=-126; r=math.radians(a); n_=V((math.sin(r),-math.cos(r),0)); s=V((math.cos(r),math.sin(r),0)); c=BT.P(a,3.60,.030)+n_*.058; S=[]      # the canteen, in its cover
    for z,w,d in((-.200,.050,.030),(-.190,.076,.044),(-.150,.094,.054),(-.02,.099,.058),(.055,.094,.056),(.095,.070,.044),(.108,.030,.026)): S.append([c+s*w*math.copysign(abs(math.cos(t))**.75,math.cos(t))+n_*d*math.copysign(abs(math.sin(t))**.75,math.sin(t))+V((0,0,z)) for t in(2*math.pi*k/14 for k in range(14))])
    bm=loft(S[:5],L,"Cloth"); bm=loft([[c+(p-c)*.93+V((0,0,.0)) for p in q] for q in S[4:]],L,"Poly"); cyl(c+V((0,0,.100)),c+V((0,0,.150)),.032,L,"Poly",n=10,ch=.010)
    for k in(-1,1): q=c+s*.046*k; tube([q+n_*.056+V((0,0,-.03)),q+n_*.060+V((0,0,.05)),q+n_*.028+V((0,0,.108)),q-n_*.020+V((0,0,.110))],.009,L,"Web",n=4,sub=2); bolt(q+n_*.060+V((0,0,.012)),n_,.012,L,"Dark",h=.006,sides=8)
    # ------------------------------------------------------------------------------------------------------- the jacket's tail, under the belt
    SK=44; S=[]
    for z,o,f in((3.70,.004,0),(3.60,.022,.35),(3.48,.036,.8),(3.36,.044,1),(3.235,.050,1.1),(3.215,.046,1.1),(3.225,.032,1.1),(3.34,.018,.8)):
        R=[]
        for i in range(SK): a=360*i/SK; r=math.radians(a); w=f*(.011*math.sin(9*r+1.3*math.sin(2*r))+.007*math.sin(5*r+2)); p=BT.P(a,z,o+w); p.z+=.012*math.sin(r*2+1)*f*.5-.035*max(-math.cos(r),0)*(3.7-z)/.45; R.append(p)
        S.append(R)
    bm=loft(S,"skirt","Jacket",caps=(0,0)); outward(bm); smooth(bm)
    drape(BT,[(-6,3.24),(6,3.24),(6,3.63),(-6,3.63)],"skirt","Jacket",.040,.024,cu=6,cv=[3.34,3.46],ch=.008,down=.05)
    drape(BT,[(18,3.275),(51,3.275),(51,3.52),(18,3.52)],"skirt","Jacket",.048,.026,mir=X,cu=11,cv=[3.36,3.44],ch=.012,down=.04)
    # ------------------------------------------------------------------------------------------------------- sleeves and bloused trousers
    U="upperarm_l"; W_="lowerarm_l"; drape(UA,[(70,4.44),(110,4.44),(110,4.60),(90,4.635),(70,4.60)],U,"Patch",.006,.008,ch=0,down=.012,cu=14,cv=[4.52])
    HF=MForm(sel("Shirt",["lowerarm_l","lowerarm_twist_01_l","lowerarm_twist_02_l"],.7),line("lowerarm_l"),3.235,3.42,5,1,dz=.05); ring(HF,3.232,3.335,W_,"Jacket",.004,.014,mir=X,n=16); p,q=at(HF,62,3.285,.020); bolt(p,q,.012,W_,"Poly",X,h=.005,sides=8)
    GN=20; rows=[(1.42,-.016),(1.35,.013),(1.26,.036),(1.17,.052),(1.08,.056),(1.015,.040),(.985,.018),(1.00,-.004)]
    bm=loft([[SHN.P(360*i/GN,z+.012*math.sin(2*2*math.pi*i/GN+1),o+(.010*math.sin(6*2*math.pi*i/GN+z*11)+.006*math.sin(3*2*math.pi*i/GN) if 1.0<z<1.33 else 0)) for i in range(GN)] for z,o in rows],"calf_l","Trousers",X,caps=(0,0)); outward(bm); smooth(bm,1.2)
