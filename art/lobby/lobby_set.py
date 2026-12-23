# The lobby's background: a lookout on a rooftop above the war-torn town, seen from one still camera.
# Axes: the camera stands over (0,0) and looks along +z; +x is left on screen. City street at y 1, the roof on top of it at y RT.
import sys,os; HERE_='/Users/drp/Desktop/CodingProjects/untitledshootergaem/art/towers/spawns/'; HL=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0,HERE_)
s2=open(HERE_+'select_set.py').read(); s2=s2[:s2.index('# ------------------------------------------------------------------ the road and its pavements')]
exec(compile(s2.replace("os.path.dirname(os.path.abspath(__file__))+'/'","'"+HERE_+"'",1),'sel','exec'))
RT=38.0; OUT.clear(); R=random.Random(3); h=pi/2
PL,BK,CO,BL=('WallPlaster',48),('WallBrick',24),('WallConcrete',24),('WallBlock',24)
def ground(m,x0,x1,z0,z1,y,T,zone='S'): mb(zone,m).face([Vector(v) for v in((x0,y,z1),(x1,y,z1),(x1,y,z0),(x0,y,z0))],[(a/T,b/T) for a,b in((x0,-z1),(x1,-z1),(x1,-z0),(x0,-z0))])
def wq(m,pts,T,flip=False):      # a wall face with its texture at true scale, sideways from its first edge
    p=[Vector(v) for v in pts]; p=p[::-1] if flip else p; U=(p[1]-p[0]).normalized(); W=p[0]; tile(m,p,[((q-W).dot(U)+W.x+W.z,q.y) for q in p],T)
# ================================================================== the roof (built at y 1, lifted at the end)
ZE=34.0; XL,XR,ZB=44,-44,-14
bite=[(9.6,ZE),(8.4,30.6),(9.0,28.2),(6.2,26.4),(5.4,23.6),(2.6,22.7),(.6,20.6),(-2.2,21.6),(-4.4,21.0),(-5.6,23.9),(-8.0,25.0),(-7.6,28.4),(-9.4,30.4),(-8.8,ZE)]
def floorpoly(): return [(XR,ZB),(XR,ZE)]+bite[::-1]+[(XL,ZE),(XL,ZB)]
from mathutils.geometry import tessellate_polygon
fp=floorpoly(); V=[Vector((x,1,z)) for x,z in fp]; tr=tessellate_polygon([[Vector((x,z,0)) for x,z in fp]])
for t in tr:
    w=[V[i] for i in t]; n=(w[1]-w[0]).cross(w[2]-w[0]); w=w if n.y>0 else w[::-1]; tile('Ground',w,[(v.x+5,-v.z+7) for v in w],24)
TH=1.3
for (a,b),(c,d) in zip(bite,bite[1:]):       # the broken slab: concrete with the bars sticking out, brick below it
    for y1,y0,m,o in((1,1-TH,'WallConcrete',0),(1-TH,-9,'WallBrick',.35)):
        n=Vector((d-b,0,-(c-a))); p=[(a,y0,b),(c,y0,d),(c,y1,d),(a,y1,b)]
        q=[Vector(v) for v in p]; N=(q[1]-q[0]).cross(q[2]-q[0]); mid=Vector((0,0,40))-q[0]; wq(m,p,24,flip=N.dot(mid)<0)
q=P('S',0,0,0,1,seed=9)
for (a,b),(c,d) in zip(bite[1:-1],bite[2:-1]):
    L=math.dist((a,b),(c,d)); N=Vector((-(d-b),0,c-a)).normalized(); N=N if N.z>0 or abs(N.x)>.9 and N.x*(a)<0 else -N
    for i in range(max(1,int(L/1.1))):
        f=(i+.5)/max(1,int(L/1.1)); s=Vector((a+(c-a)*f,-.55,b+(d-b)*f)); l=q.r.uniform(1.0,2.6); q.tube('Kit',[s-N*.2,s+N*l*.55,s+N*l*.85+Vector((q.r.uniform(-.5,.5),q.r.uniform(-.9,.7),0))],.055,8,4)
# the parapet: plaster, a stone coping, broken off either side of the bite
PH=3.3; PT=1.0
def parapet(x0,x1,z,jag0=0,jag1=0,seed=1):       # x0<x1, inside face toward the camera (-z)
    r=random.Random(seed); n=max(2,int((x1-x0)/1.5)); xs=[x0+(x1-x0)*i/n for i in range(n+1)]
    def top(x): 
        t=PH
        if jag0: t=min(t,.5+(x-x0)*.85+r.uniform(-.35,.35))
        if jag1: t=min(t,.5+(x1-x)*.85+r.uniform(-.35,.35))
        return max(.35,t)
    hs=[top(x) for x in xs]
    for (a,b),(c,d) in zip(zip(xs,hs),zip(xs[1:],hs[1:])):
        wq('WallPlaster',[(c,1,z-PT),(a,1,z-PT),(a,1+b,z-PT),(c,1+d,z-PT)],48); wq('WallPlaster',[(a,-9,z),(c,-9,z),(c,1+d,z),(a,1+b,z)],48); tile('WallBrick',[Vector(v) for v in((a,1+b,z),(c,1+d,z),(c,1+d,z-PT),(a,1+b,z-PT))],[(a,0),(c,0),(c,PT),(a,PT)],24)
        if b>=PH-1e-6 and d>=PH-1e-6: q.box('Kit',(a+.02,PH,z-PT-.28),(c-.02,PH+.42,z+.28),14 if q.r.random()<.8 else 13,'',bev=.09)
    for x,hh,s in((xs[0],hs[0],-1),(xs[-1],hs[-1],1)): wq('WallBrick',[(x,1,z),(x,1,z-PT),(x,1+hh,z-PT),(x,1+hh,z)],24,flip=s<0)
    q.box('Kit',(x0,0,z-PT-.22),(x1,.45,z-PT),14,'z+ y-')
parapet(10.4,XL,ZE,jag0=1,seed=3); parapet(XR,-9.6,ZE,jag1=1,seed=4)
for z0,z1 in((-14,2),(2,18),(18,ZE-PT)):           # the right-hand side wall, just in the corner of the eye when the view sways
    wq('WallPlaster',[(XR+PT,1,z0),(XR+PT,1,z1),(XR+PT,1+PH,z1),(XR+PT,1+PH,z0)],48,flip=(Vector((0,0,z1-z0)).cross(Vector((0,1,0))).x<0)); q.box('Kit',(XR-.28,PH,z0),(XR+PT+.28,PH+.42,z1),14,'y-')
# the stair house on the left: door, small window, a tin lid
HX0,HX1,HZ0,HZ1,HH=15.5,36.0,22.0,ZE,10.4
f=Face((HX0+HX1)/2,HZ0,pi,HX1-HX0,*PL); L=HX1-HX0; dx=5.2      # x along the wall runs to the right on screen
f.wall(-L/2,dx-2.1,0,HH); f.wall(dx+2.1,L/2,0,HH); f.wall(dx-2.1,dx+2.1,7.6,HH); f.reveal(dx-2.1,dx+2.1,.0,7.6,.8); f.pane(dx-2.1,dx+2.1,0,7.6,.6,2); q2=f.q
q2.box('Kit',(dx+1.3,3.3,-.6),(dx+1.6,4.0,-.3),9,'z-'); [q2.box('Kit',(a,.0,0),(a+.35,7.9,.15),14,'z- y-') for a in(dx-2.45,dx+2.1)]; q2.box('Kit',(dx-2.7,7.6,-.05),(dx+2.7,8.1,.55),14,'z-')
f.bw=6; window_x=-4.6
wq('WallPlaster',[(HX0,1,HZ1),(HX0,1,HZ0),(HX0,1+HH,HZ0),(HX0,1+HH,HZ1)],48,flip=(Vector((0,0,HZ0-HZ1)).cross(Vector((0,1,0))).x>0))
q.box('Kit',(HX0-.7,HH,HZ0-.9),(HX1+.7,HH+.35,HZ1+.6),14,''); q.box('Kit',(HX0-.45,HH+.35,HZ0-.6),(HX1+.45,HH+.8,HZ1+.3),6,'y-')
# a wall lamp's place is left bare: a conduit and a breaker box instead
q2.tube('Kit',[(-1.0,HH,.14),(-1.0,5.4,.14)],.07,8,5); q2.box('Kit',(-1.6,3.9,0),(-.4,5.5,.42),2,'z-','z+',bev=.05); q2.tube('Kit',[(-1.0,3.9,.14),(-1.0,.2,.14)],.07,8,5)
for (x0,y0),(x1,y1) in (((HX0+2,HZ0+3),(HX0+2,HZ0+3)),): aerial(x0,1+HH+.8,y0,8.5)
# ---- the post: netting off the stair house over a map table, a radio, stores
net('S',[(HX0+.4,10.2,HZ0-.4),(HX0+.4,10.2,ZE-1.4),(8.4,7.4,ZE-3.0),(8.0,7.2,HZ0+1.0)][::-1],[(8.0,8.1,HZ0+1.0),(8.4,8.3,ZE-3.0)],.7,5,3)
sheet('S','Leaf',[(8.4,7.4,ZE-3.0),(HX0+.2,9.6,ZE-1.6),(HX0+.2,3.4,ZE-1.6),(9.0,3.0,ZE-2.6)],3,4,3,.2,2,whole=True,thick=.05); sheet('S','Leaf',[(8.0,7.2,HZ0+1.0),(HX0+.4,10.2,HZ0-.4),(HX0+.4,8.3,HZ0-.5),(8.1,5.9,HZ0+.95)],3,4,1,.15,2,whole=True,thick=.05)
table('S',13.0-1.0,27.6,pi+.06,5.4)
crate('S',25.2,20.2,.1); crate('S',28.4,20.3,-.12); crate('S',26.6,20.2,.32,3.78); crate('S',16.9,20.4,.05,1,(3.6,1.7,2.2)); crate('S',17.0,20.4,-.09,2.86,(3.6,1.7,2.2)); barrel('S',13.6,20.6,0); barrel('S',12.0,22.2,6)
jersey('S',12.8,32.0-.6,.02,4)
# ---- the lookout on the right: a bag wall along the parapet, turning in, with ammunition behind it
sandbags('S',[(-13.0,32.1),(-30.5,32.1)],8); sandbags('S',[(-31.2,31.2),(-31.2,24.0)],6); sandbags('S',[(-13.6,31.0),(-13.2,27.2)],4)
crate('S',-24.6,28.9,.12,1,(4.2,2.2,2.6)); crate('S',-24.4,29.0,-.05,3.36,(4.2,2.2,2.6)); crate('S',-28.2,28.4,.3); crate('S',-18.0,29.6,-.22,1,(2.9,1.6,2.0)); barrel('S',-34.6,30.4,0); barrel('S',-37.0,29.2,6); pallet('S',-35.6,25.4,.3); pallet('S',-35.6,25.5,.2,1.48); tyre('S',-39.6,27.0,3)
mast('S',-38.0,31.4-.4,19)
# a water tank on its stand and pipes along the wall
rub=random.Random(2)
def bits(x,z,rad,n,hh,seed,y=1):
    r=random.Random(seed); b=P('S',x,z,0,y)
    for _ in range(n):
        a=r.uniform(0,6.28); d=rad*math.sqrt(r.random()); s=r.choice([.14,.2,.28,.42,.62])*(1.2-d/rad*.5); yy=hh*max(0,1-d/rad)*r.uniform(.2,1); X,Z=x+d*math.cos(a),z+d*math.sin(a)
        if inbite(X,Z): continue
        T=Matrix.Translation((d*math.cos(a),yy+s*.18,d*math.sin(a)))@Matrix.Rotation(r.uniform(0,6),4,'Y')@Matrix.Rotation(r.uniform(-.5,.5),4,'X')@Matrix.Rotation(r.uniform(-.4,.4),4,'Z'); w=s*r.uniform(.7,1.6); b.box('Kit',(-w,-s*.45,-s),(w,s*.45,s),r.choice([14,14,6,11,13]),'',T=T,bev=s*.18 if s>.4 else 0)
def inbite(x,z):
    c=False; n=len(bite)
    for i in range(n):
        (a,b),(e,g)=bite[i],bite[i-1]
        if (b>z)!=(g>z) and x<(e-a)*(z-b)/(g-b)+a: c=not c
    return c
for a in((9.8,27.5,3.4,34,.7,1),(-9.6,27,3.0,30,.6,2),(3,19.2,3.6,26,.25,3),(-6,20.4,3.0,22,.25,4),(11,33,2.2,16,.9,5),(-11,33,2.2,16,.9,6),(-22,14,9,16,.03,7),(12,12,8,14,.03,8)): bits(*a)
for a in(((XR+1.2,8),(XR+1.2,30),(1,0),3.2,.8,3),((-32.4,32.8),(-43,32.8),(0,-1),3.0,.7,4),((HX0+6,HZ0-.2),(HX0+15,HZ0-.2),(0,-1),1.8,.35,5)): dune('S',*a[:3],a[3],a[4],a[5],solid=False)
for x,z,s in((9.2,32.2,.5),(-10.4,32.0,.55),(15.2,21.4,.5),(-41.6,31,.7),(-33,32.4,.45),(8.6,25.4,.35),(35.0,21.4,.5)): grass('S',x,z,s,1.02)
# a cable from the breaker box over the floor to the table, and spent cases by the bags
q.tube('Camp',[(HX0+2.2,.06,HZ0-.5),(HX0-.6,.06,HZ0-1.2),(HX0-2.4,.06,HZ0+.6),(HX0-2.2,.06,HZ0+3),(HX0-3,.06,HZ0+4.6)],.06,3,4)
# lift everything so far onto the building
ROOF={('R',m):b for (z,m),b in OUT.items()}
for b in ROOF.values(): b.v=[(x,y+RT-1,z) for x,y,z in b.v]
OUT.clear()
# ================================================================== the town
ground('Ground',-14.5,14.5,60,392,1,24); ground('Ground',-700,700,33,60,1.0,24); ground('Sand',-1000,1000,-60,33,.7,16); ground('Sand',-1000,1000,60,1000,.82,16)
for s in(1,-1):
    a,b=sorted((s*14.5,s*20.2)); ground('WallConcrete',a,b,62,392,1.55,24); q=P('S',0,0,0,1,seed=5)
    for i in range(0,54): z=62+i*6; a,b=sorted((s*14,s*14.55)); q.box('Kit',(a,-.1,z+.02),(b,.58,z+5.98),14 if i%3 else 13,'y-')
LX,RX=20,-20
def roofs(x,z,w,d,H,seed,n=3):       # what people leave on their roofs
    r=random.Random(seed); 
    for i in range(n):
        X,Z=x+r.uniform(-.38,.38)*w,z+r.uniform(-.36,.36)*d; k=r.choice('ttaadbbb')
        if k=='t': tank(X,H,Z)
        elif k=='a': aerial(X,H,Z,r.uniform(6,10))
        elif k=='d': dish(X,H,Z,r.uniform(2.4,3.9))
        else: b=P('S',X,Z,r.choice([0,h]),H,seed=seed+i); bw,bh,bd=r.uniform(3,5),r.uniform(6,8),r.uniform(3,4.5); b.box('Kit',(-bw,0,-bd),(bw,bh,bd),r.choice([14,13,6]),'y-'); b.box('Kit',(-bw-.4,bh,-bd-.4),(bw+.4,bh+.4,bd+.4),14,''); b.quad('Kit',[(-1.6,0,-bd-.04),(-4.2+.9,0,-bd-.04),(-3.3,6*bh/8,-bd-.04),(-1.6,6*bh/8,-bd-.04)][::1],5,full=True)
def hs(x,z,ry,L,fl,mt,seed,det=0,depth=24,broken=0,**k):
    f_,H=house(x,z,ry,L,fl,*mt,seed,det=det,depth=depth,broken=broken,**k); c=f_.q.p((0,0,-depth/2)); back=f_.q; y=H+.6
    tile(mt[0],[back.p(v) for v in((L/2,0,-depth),(-L/2,0,-depth),(-L/2,H+1.2,-depth),(L/2,H+1.2,-depth))],[(L,0),(0,0),(0,H+1.2),(L,H+1.2)],mt[1])
    if not broken: roofs(c.x,c.z,L if abs(math.sin(ry))<.5 else depth,depth if abs(math.sin(ry))<.5 else L,1+y,seed,3 if L>30 else 2)
    return H
# down the avenue. Left on screen first, then right: low near the roof so the eye runs over them, taller further on
z=62
for L_,fl,mt,sd,br in((36,2,PL,3,0),(34,3,CO,8,1),(40,3,PL,12,0),(34,4,BK,17,1),(42,3,PL,22,0),(38,4,CO,25,0),(40,3,PL,28,1),(36,4,BK,29,0)): hs(LX+R.uniform(0,1),z+L_/2,-h,L_-.6,fl,mt,sd,1 if z<170 else 0,24,br,balc=.4); z+=L_
z=62
for L_,fl,mt,sd,br in((40,3,PL,31,0),(32,2,BK,37,0),(38,3,CO,41,1),(40,3,PL,44,0),(36,4,CO,47,1),(40,3,PL,52,0),(38,4,PL,57,0),(36,3,BK,58,1)): hs(RX-R.uniform(0,1),z+L_/2,h,L_-.6,fl,mt,sd,1 if z<170 else 0,24,br,balc=.4); z+=L_
# the streets behind, seen over their roofs
FA=[PL,PL,CO,BK,BL]
def tower(x,z,ry,w,H,d,seed,bite,y=0,zone='S'):
    r=random.Random(seed); q=P(zone,x,z,ry,y); per=[(-w/2,d/2),(w/2,d/2),(w/2,-d/2),(-w/2,-d/2)]; u=0
    for k in range(4):
        a,b=per[k],per[(k+1)%4]; L=math.dist(a,b); n=int(L/4); hh=[H-(bite*14*max(0,math.sin(t/n*3.1+k+seed))*r.uniform(.4,1.2)) for t in range(n+1)]; hh[0]=hh[-1]=H-bite*4
        for t in range(n):
            p_=lambda t:(a[0]+(b[0]-a[0])*t/n,a[1]+(b[1]-a[1])*t/n); (x0,z0),(x1,z1)=p_(t),p_(t+1); mb(zone,'Facade').face([q.p(v) for v in((x0,0,z0),(x1,0,z1),(x1,hh[t+1],z1),(x0,hh[t],z0))],[((u+L*t/n)/24,0),((u+L*(t+1)/n)/24,0),((u+L*(t+1)/n)/24,hh[t+1]/24),((u+L*t/n)/24,hh[t]/24)])
        u+=L
    yy=H-bite*15-1; mb(zone,'WallConcrete').face([q.p(v) for v in((-w/2,yy,d/2),(w/2,yy,d/2),(w/2,yy,-d/2),(-w/2,yy,-d/2))],[(0,0),(w/24,0),(w/24,d/24),(0,d/24)])
r=random.Random(21)
for s in(1,-1):
    for col,(x,fl0) in enumerate(((66,2),(112,3),(160,3))):
        z=66+col*6
        while z<360:
            L_=r.choice([28,32,36,40]); fl=min(5,fl0+r.choice([0,0,1])+(1 if z>200 else 0)); 
            if col==0 and z<230: hs(s*(x-22),z+L_/2,h if s>0 else -h,L_-1,fl,r.choice(FA),r.randrange(999),0,30,1 if r.random()<.25 else 0,shop=0)
            else: tower(s*x+r.uniform(-3,3),z+L_/2,r.uniform(-.04,.04),32,12*fl+r.choice([0,0,6]),L_-2,r.randrange(999),.35 if r.random()<.35 else 0); 
            if col and r.random()<.5: tank(s*x+r.uniform(-9,9),12*fl-.8,z+L_/2) if 0 else None
            z+=L_+(9 if r.random()<.25 else 0)
# ---------------- the two towers at the end of the avenue, torn open at the top
src3=open(HERE_+'../build.py').read(); a_=src3.index('def boxt('); b_=src3.index('def heap(m)'); NS=dict(math=math,random=random,Vector=Vector,Matrix=Matrix,pi=pi); 
exec(compile(src3[src3.index('def cell(k,a,b)'):src3.index('# ---------------------------------------------------------------- layout solids')]+src3[a_:b_],'b','exec'),NS)
def wreck(x,y,z,ry,sx,sy,zone='S'):      # bare floors and columns where the walls have gone
    M=Matrix.Translation((x,y,z))@Matrix.Rotation(ry,4,'Y')@Matrix.Diagonal((sx,sy,sx,1))
    for fn,m in((NS['collapsed'],'WallConcrete'),(NS['collapsedbits'],'Kit')): t=MB(); fn(t); d=mb(zone,m); i=len(d.v); d.v+=[tuple(M@Vector(p)) for p in t.v]; d.f+=[tuple(a+i for a in f) for f in t.f]; d.uv+=t.uv
def hero(x,z,ry,H,seed,flip):
    tower(x,z,ry,40,H,40,seed,.5); wreck(x,H-16,z,ry+flip,2.35,1.75)
    c=P('S',x,z,ry,0); [c.box('Kit',(-20.8,yy,-20.8),(20.8,yy+1.6,20.8),14,'y-') for yy in(36,84,132) if yy<H-20]
hero(41,404,.10,184,5,pi); hero(-37,388,-.14,156,9,pi*.5+pi)
for a in((104,430,.1,40,96,30,2,.6),(-104,420,-.1,44,108,30,3,.8),(150,470,.3,40,120,30,4,.6),(-160,480,-.3,48,132,30,5,1),(0,560,.0,64,96,30,6,.5),(210,420,.3,44,84,30,7,0),(-216,400,-.25,44,96,30,8,.7),(80,560,.1,48,132,30,9,.4),(-90,570,-.1,48,120,30,10,1),(262,520,.4,56,132,30,11,.8),(-270,520,-.4,56,120,30,12,.4),(290,380,.5,48,72,30,13,.5),(-300,370,-.5,48,84,30,14,0),(210,250,.1,40,60,34,15,.4),(-212,240,-.1,40,72,34,16,.5),(214,160,.1,36,60,34,17,0),(-210,150,0,40,60,34,18,.3),(330,280,.4,48,84,30,19,.5),(-330,260,-.4,48,72,30,20,.7)): tower(*a)
wreck(-104,96,420,.3,1.8,1.5); wreck(112,60,210,0,1.6,1.3) if 0 else None
def minaret(x,z,s=1):
    q=P('S',x,z,0,0); m=mb('S','WallPlaster')
    for r0,y0,r1,y1 in((6,0,6,30),(6,30,4.6,31),(4.6,31,4.2,72),(4.2,72,6.6,75),(6.6,75,6.6,78),(6.6,78,3.2,78.2),(3.2,78.2,3.2,90),(3.2,90,4.1,91),(4.1,91,3.6,95),(3.6,95,2.0,99),(2.0,99,.15,103),(.15,103,.1,108)):
        for j in range(14): a,b=2*pi*j/14,2*pi*(j+1)/14; m.face([q.p((r*s*math.sin(t),y*s,r*s*math.cos(t))) for r,y,t in((r0,y0,a),(r0,y0,b),(r1,y1,b),(r1,y1,a))],[(j*.12,y0/48),((j+1)*.12,y0/48),((j+1)*.12,y1/48),(j*.12,y1/48)])
def dome(x,y,z,rad):
    q=P('S',x,z,0,y); m=mb('S','WallPlaster'); pr=[(rad*1.02,0),(rad*1.02,rad*.3)]+[(rad*math.cos(t*pi/16)**.85,rad*.3+rad*1.05*math.sin(t*pi/16)) for t in range(0,9)]
    for (r0,y0),(r1,y1) in zip(pr,pr[1:]):
        for j in range(18): a,b=2*pi*j/18,2*pi*(j+1)/18; m.face([q.p((r_*math.sin(t),yy,r_*math.cos(t))) for r_,yy,t in((r0,y0,a),(r0,y0,b),(max(r1,.02),y1,b),(max(r1,.02),y1,a))],[(j*.1,y0/48),((j+1)*.1,y0/48),((j+1)*.1,y1/48),(j*.1,y1/48)])
    q.tube('Kit',[(0,rad*1.3,0),(0,rad*1.3+5,0)],.25,9,5)
minaret(-74,300,1.02); minaret(-118,318,.86); dome(-96,48,318,15); tower(-96,318,0,40,49,34,77,0); minaret(128,352,.95)
# hills behind it all
m=mb('S','Hills'); G=[]
for i in range(61):
    t=-1.05+2.1*i/60; row=[]
    for j in range(9):
        d=700+j*36; s=j/8; rise=math.sin(min(1,s*1.1)*pi/2)**1.3; H=(62+70*nz(t*2.6+7,2,4)+34*nz(t*7+1,s*1.6,8)-16*abs(nz(t*17+3,s*2.4,6)))*rise+nz(t*30,s*8,5)*7*rise; row.append(Vector((math.sin(t)*d,-14+H,math.cos(t)*d)))
    G.append(row)
for i in range(60):
    for j in range(8):
        q_=[G[i][j],G[i][j+1],G[i+1][j+1],G[i+1][j]]
        for t in((0,1,2),(0,2,3)) if (i+j)%2 else((0,1,3),(1,2,3)): w=[q_[k] for k in t]; n=(w[1]-w[0]).cross(w[2]-w[0]); w=w if n.y>0 else w[::-1]; m.face(w,[((v.x)/70,(v.y*1.3+v.z*.35)/70) for v in w])
# ---------------- in the avenue
S_=P('S',0,0,0,0)
for a,b,s in(((20,24,78),(-20,30,82),3.2),((20,34,118),(-20,24,124),3),((20,30,168),(-20,34,172),3)): S_.tube('Camp',[(a[0]+(b[0]-a[0])*t/10,a[1]+(b[1]-a[1])*t/10-s*4*t/10*(1-t/10),a[2]+(b[2]-a[2])*t/10) for t in range(11)],.09,3,3)
jersey('S',-6,112,.1,7); jersey('S',2,113,-.1,7); jersey('S',9,146,.2,7); sandbags('S',[(-13,106),(-5,108)],4); hesco('S',8,110,pi,2); container('S',-9.6,176,.35); truckless=0
for a in((15,104,8,44,4.2,3),(-15,138,8,44,4.6,4),(12,206,11,50,5.5,5),(-13,250,11,40,5,6),(4,84,4,14,.1,7),(0,300,12,40,4,8)): rubble(*a)
for x,z,hh,l,sd in((-17.4,96,24,(3,-2),5),(17.2,132,26,(-3,-2.5),9),(-17,196,25,(3,2),11),(17,238,24,(-2,2),13),(52,58,24,(2,-2),15),(-56,57,26,(2,-2),17)): palm('S',x,z,hh,l,sd,solid=False)
for x,z in((30,54),(-34,55)): olive('S',x,z,15,int(abs(x)),1)
# washing and sun cloths on the nearer roofs
def washing(a,b,seed,n=5):
    r=random.Random(seed); A,B_=Vector(a),Vector(b); U=(B_-A).normalized(); S_.tube('Camp',[A+(B_-A)*t/6-Vector((0,.5*4*t/6*(1-t/6),0)) for t in range(7)],.05,3,3); [P('S',v.x,v.z,0,v.y-6.2).tube('Kit',[(0,0,0),(0,6.4,0)],.12,12,5) for v in(A,B_)]
    for i in range(n): t=(i+.5+r.uniform(-.15,.15))/n; w=r.uniform(1.1,1.9); l=r.uniform(2.6,4.2); c=A+(B_-A)*t-Vector((0,.5*4*t*(1-t)+.02,0)); S_.card('Camp',[c-U*w-Vector((0,l,0))+U.cross(Vector((0,1,0)))*.35,c+U*w-Vector((0,l,0))+U.cross(Vector((0,1,0)))*.2,c+U*w,c-U*w],r.choice([9,10,13,2,13]),4,((0,0),(.8,0),(.8,1),(0,1)))
washing((23,33.8,74),(40,33.8,78),1); washing((-24,45.4,70),(-41,45.4,74),2,5); washing((-24,33.8,114),(-40,33.8,118),3)
OUT.update(ROOF)
# split so nothing passes the mesh limit and what cannot be seen is not made
EYE=Vector((0,RT+6.2,0)); new={}; cut=0
for (z,m),b in OUT.items():
    for f in b.f:
        pts=[Vector(b.v[i]) for i in f]; c=sum(pts,Vector())/len(pts); n=Vector((0,0,0))
        for i in range(1,len(pts)-1): n+=(pts[i]-pts[0]).cross(pts[i+1]-pts[0])
        # the camera only turns, it never moves: faces turned away from it, or outside its widest view, can go
        if m!='Leaf' and n.length>1e-9 and all(n.dot(EYE-p)<=-.02*n.length*max(1,(EYE-p).length*.02) for p in pts): cut+=1; continue
        if all(p.z<2 and True for p in pts) or all(abs(p.x)>(p.z+4)*2.4+8 for p in pts): cut+=1; continue
        zn='R' if z=='R' else 'T1' if c.z<190 and c.x>0 else 'T2' if c.z<190 else 'T3'
        new.setdefault((zn,m),MB()).face([tuple(p) for p in pts],[b.uv[i] for i in f])
print('CUT',cut); OUT.clear(); OUT.update(new)
if __name__=='__main__':
    s1=open(HERE_+'build_spawns.py').read(); exec(s1[s1.index('def finish(coll)'):s1.index('for t in TRUCKS:        # clear')])
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear(); finish('SPAWNS'); bpy.ops.wm.save_as_mainfile(filepath=HL+'lobby.blend')
