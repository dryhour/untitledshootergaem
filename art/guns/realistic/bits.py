"""Shapes that many guns share, on top of kit.py: grips swept down a leaning line, trigger guards, slanted serrations, slotted screws, checkering, sights."""
from kit import *
from mathutils import Matrix
both=lambda pts,w:side(pts,-w,w)
def grip(rows,w,wf,wb,wf2=None):
    """a chamfered grip as one loft from below upward: rows of (y, front, front of the flat side, back of the flat side, back); w = half width, wf/wb = half width of the front and back strap. A row may carry its own half width as a sixth number"""
    R=[]
    for r in rows:
        y,a,b,c,d=r[:5]; h=r[5] if len(r)>5 else w; f,g=min(wf,h),min(wb,h); R.append([(a,y,-f),(b,y,-h),(c,y,-h),(d,y,-g),(d,y,g),(c,y,h),(b,y,h),(a,y,f)])
    return loft(R)
def at(rows,k,y):      # the k-th number of a grip's rows at a height
    for p,q in zip(rows,rows[1:]):
        if p[0]<=y<=q[0]: t=(y-p[0])/(q[0]-p[0]); return p[k]+(q[k]-p[k])*t
    return rows[0][k] if y<rows[0][0] else rows[-1][k]
def ring(P,H,w,b=.006,angle=30): return bev(cut(both(P,w),both(H,w*3)),b,angle)      # a plate with a hole through it, edges broken
def bow(pairs,w,wi,round_=1):      # a trigger guard from (outer point, inner point) pairs, swept with a rounded section
    return loft([[(*o,-wi),(*o,wi),((o[0]+i[0])/2,(o[1]+i[1])/2,w),(*i,wi),(*i,-wi),((o[0]+i[0])/2,(o[1]+i[1])/2,-w)] for o,i in pairs])
def serr(xs,y0,y1,w,d,hw,lean=0,ref=None,sides=(1,-1),flat=0):
    """tools that cut serrations into both sides: xs at height ref, leaning back by `lean` studs per stud downward"""
    ref=y1 if ref is None else ref; T=[]
    for x in xs:
        for q in sides:
            f=lambda y:[(x+(ref-y)*lean-hw,y,q*(w+.002)),(x+(ref-y)*lean+hw,y,q*(w+.002))]+([(x+(ref-y)*lean+flat,y,q*(w-d)),(x+(ref-y)*lean-flat,y,q*(w-d))] if flat else [(x+(ref-y)*lean,y,q*(w-d))])
            T.append(loft([f(y0),f(y1)]))
    return T
def screw(c,x,y,q,w0,w1,r,deg=35,slot=.0032,n=12,hexed=False):      # a screw head from w0 out to w1, slotted or with a hexagon socket
    k=lathe([(q*w0,r),(q*(w1-.004),r),(q*w1,r-.004)],y,n=n,axis='w',at=x); h=min(q*(w1-.005),q*(w1+.2)),max(q*(w1-.005),q*(w1+.2))
    k=cut(k,lathe([(h[0],r*.5),(h[1],r*.5)],y,n=6,axis='w',at=x) if hexed else turnw(box(x-r*2,x+r*2,y-slot,y+slot,*h),deg,x,y)); c.add(k,keep=True)
def disc(c,x,y,q,w0,w1,r,n=12,ch=.004): c.add(lathe([(q*w0,r),(q*(w1-ch),r),(q*w1,r-ch)],y,n=n,axis='w',at=x))      # a pin's or button's end
def inset(W,m):      # how far inside an outline a point is, for checkering
    A=sum(W[i][0]*W[(i+1)%len(W)][1]-W[(i+1)%len(W)][0]*W[i][1] for i in range(len(W))); s=1 if A>0 else -1
    return lambda p:all(s*((t[0]-q[0])*(p.y-q[1])-(t[1]-q[1])*(p.x-q[0]))/math.hypot(t[0]-q[0],t[1]-q[1])>m for q,t in ((W[i],W[(i+1)%len(W)]) for i in range(len(W))))
def checker(part,W,q,w,h,a=.030,b=.0185,u=(-.3405,.9402),border=.0215,holes=(),n=20):
    """checkering as loose diamonds lying on a grip plate at w, h high; W convex"""
    u=V(u).normalized(); v=V((u.y,-u.x)); ins=inset(W,border); O=V((sum(p[0] for p in W)/len(W),sum(p[1] for p in W)/len(W)))
    for i in range(-n,n+1):
        for j in range(-n,n+1):
            if (i+j)%2: continue
            p=O+u*a*i+v*b*j; Q=[p+u*a,p+v*b,p-u*a,p-v*b]
            if not all(ins(d) for d in Q) or any((p-V(s[:2])).length<s[2] for s in holes): continue
            for k in range(4): t=[(*Q[k],q*(w-.0001)),(*Q[(k+1)%4],q*(w-.0001)),(*p,q*(w+h))]; part.sheet(t[::-1] if q>0 else t)
def straps(x_of,ys,w,d=.005,h=.006,back=False):      # grooves across a front or back strap
    s=-1 if back else 1; return [both([(x_of(y)-s*.02,y-h*(1+.02/d)),(x_of(y)-s*.02,y+h*(1+.02/d)),(x_of(y)+s*d,y)],w) for y in ys]
def rear(pts,w,notch,y): r=bev(both(pts,w),.004,50); return cut(r,end([(-notch,y),(notch,y),(notch,y+.2),(-notch,y+.2)],min(p[0] for p in pts)-.1,max(p[0] for p in pts)+.1))      # a rear sight and its notch
def bored(x0,x1,r,bore,y,n=14,deep=.14,crown=.005): return cut(lathe([(x0,r-crown),(x0+crown,r),(x1,r)],y,n=n),lathe([(x0-.1,bore),(x0+deep,bore)],y,n=10))
def union(a,*b): return cut(a,*b,op='UNION')
from auto import Old,rnd
from reg import reg
def guard(o,i,w,x0,x1,y0,y1,k=0,hi=62,big=.004,hole=None):      # the trigger guard out of an old part's own outline, rounder: what of it lies in the box
    q=o.side(i)[k]; g=both(rnd(q[0],hi=hi),w); area=lambda P:abs(sum(P[j-1][0]*P[j][1]-P[j][0]*P[j-1][1] for j in range(len(P))))/2
    for h in ([hole] if hole else q[1:]):
        if area(h)>big: g=cut(g,both(rnd(h,hi=hi),w*3))
    return cut(g,box(x0,x1,y0,y1,-1,1),op='INTERSECT')
def mir(U): return U+[(-a,b) for a,b in U[::-1]]      # half a cross-section (w,y) from the bottom up, made whole
def maker(*F):      # build() out of (part name, middle plane, function) triples
    def build():
        P=[]
        for n,z,f in F: p=Part(n,z); f(p); P.append(p)
        return [p.finish() for p in P],P
    return build
def leaned(a,b):      # x at a height on a leaning line: x=a-b*y
    return lambda y:a-b*y
def magbody(f,k,h,rows,wf=.55,c=.04):      # a magazine's body: f = its front line, k = depth; rows (y, how much of the width)
    return loft([[(f(y),y,-h*wf*t),(f(y)+c,y,-h*t),(f(y)+k,y,-h*t),(f(y)+k,y,h*t),(f(y)+c,y,h*t),(f(y),y,h*wf*t)] for y,t in rows])
def lips(m,f,k,h,y0,y1,tip=.004):      # feed lips with a round between them, above the body
    for q in (1,-1): m.add(side([(f(y0)+.02,y0-.01),(f(y0)+k,y0-.01),(f(y1)+k-.004,y1),(f(y1)+k*.42,y1),(f(y1)+k*.36,y0+(y1-y0)*.55),(f(y0)+.02,y0+(y1-y0)*.45)],q*h*.52,q*h*.86),bevel=.003,angle=60)
    m.add(lathe([(f(y1)+tip,.008),(f(y1)+tip+.012,.020),(f(y1)+tip+.032,.029),(f(y1)+k*.95,.029)],y0+(y1-y0)*.42,n=8))
def witness(m,f,k,h,ys,at=.62,r=.0125):      # the round holes to count by
    for q in (1,-1):
        for y in ys: m.add(lathe([(q*(h-.001),r),(q*(h+.002),r),(q*(h+.002),r-.0045),(q*(h-.001),r-.0045)],y,n=8,axis='w',at=f(y)+k*at))
def well(f,k,h,y0,y1,a=.014,b=.010,wf=.55,c=.04): return magbody(lambda y:f(y)-a,k+a+b,h,[(y0,1),(y1,1)],wf,c+a*.4)      # the hole a magazine goes in
def sec(H,x0,x1): return end(mir(H),x0,x1)      # a bar with half its cross-section (w,y) given from the bottom up
def secs(*R): return loft([[(x,y,w) for w,y in mir(H)] for x,H in R])      # the same with a cross-section of its own at every x
def band(P,h,wf,wb,c=.05):      # a curved magazine: pairs of (front point, back point) from below upward, flat sides, narrower front and back
    R=[]
    for f,b in P:
        f,b=V(f),V(b); d=(b-f).normalized(); p,q=f+d*c,b-d*c; R.append([(*f,-wf),(*p,-h),(*q,-h),(*b,-wb),(*b,wb),(*q,h),(*p,h),(*f,wf)])
    return loft(R)
def groove(pts,q,w,d,r=.008):      # a tool that sinks a line of points into the side at w, d deep
    T=[]
    for a,b in zip(pts,pts[1:]):
        a,b=V(a),V(b); u=(b-a).normalized()*r; n=V((-u.y,u.x)); P=[a-u+n,a-u-n,b+u-n,b+u+n]; T.append(side(P,min(q*(w-d),q*(w+.1)),max(q*(w-d),q*(w+.1))))
    return T
def speck(x,y,w): return box(x-.0004,x+.0004,y-.0004,y+.0004,w-.0004,w+.0004)      # holds the size of an old mesh's box where nothing can be seen
def borrow(gun,name):      # a part another gun already has: built there, the rest of that gun thrown away
    import importlib; objs,P=importlib.import_module(gun).build(); keep=[p for p in P if p.name==name][0]
    for p in P:
        if p is not keep: bpy.data.objects.remove(p.obj)
    return keep
def knob(ax,lo,hi,r,cx,o,n=10,d=.007):      # a turret's knob with a notched rim; ax 'y' standing (o = its w), 'w' sideways (o = its height)
    P=[(cx+(r-(d if j%2 else 0))*math.cos(j*math.pi/n),o+(r-(d if j%2 else 0))*math.sin(j*math.pi/n)) for j in range(2*n)]
    return loft([[(a,u,b) if ax=='y' else (a,b,u) for a,b in P] for u in (lo,hi)])
def glass(g,ay,*R): [g.add(lathe([(x-.003,r-.004),(x,r),(x+.006,r)] if q<0 else [(x-.006,r),(x,r),(x+.003,r-.004)],ay,n=14)) for x,r,q in R]      # a scope's lenses: (x, radius, -1 front or 1 back)
def mir2(U): return U+[(y,-w) for y,w in U[::-1]]      # a half cross-section (y,w), bottom up, closed on the other side
class Whole:      # a part whose shapes are given sideways from the gun's own middle (or from a plane c of the gun) instead of the part's
    def __init__(s,p,c=0): s.p,s.c=p,c
    def add(s,*o,**k):
        for q in o: move(q,Matrix.Translation((0,0,s.c-s.p.z0)))
        s.p.add(*o,**k); return s
def butt(R,w,c=.045):      # a stock swept from (point under, point on top) stations, rounded all round; c = how deep the rounding goes
    P=[]
    for a,b in R:
        a,b=V(a),V(b); u=(b-a).normalized(); H=[(w*.55,a),(w*.88,a+u*c*.45),(w,a+u*c*1.5),(w,b-u*c*1.35),(w*.85,b-u*c*.45),(w*.5,b)]; P.append([(p.x,p.y,h) for h,p in H]+[(p.x,p.y,-h) for h,p in H[::-1]])
    return loft(P)
