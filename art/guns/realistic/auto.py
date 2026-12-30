"""Reads shapes straight off an old gun's measurements while building: o=Old('Bernadetta_M92FS'); o.side(5) = outlines from the side, cleaned; o.rows(...) = a grip's rows for bits.grip; o.sec(i,x) = half a cross-section."""
import os,re,json,numpy as np
from outline import trace,simple,dp
H=os.path.dirname(os.path.abspath(__file__))
def clean(P,e=.0045):      # nearly level or upright edges made so
    P=[list(p) for p in P]; n=len(P)
    for k in (1,0):
        for i in range(n):
            a,b=P[i],P[(i+1)%n]
            if abs(a[k]-b[k])<e and abs(a[1-k]-b[1-k])>3*e: m=(a[k]+b[k])/2; a[k]=b[k]=m
    return [tuple(p) for i,p in enumerate(P) if max(abs(p[0]-P[i-1][0]),abs(p[1]-P[i-1][1]))>.002]
class Old:
    def __init__(s,key):
        s.d=np.load(f'{H}/data/{key}.npz'); g=[g for g in json.load(open(H+'/data/inventory.json')) if re.sub(r'[^A-Za-z0-9]+','_',g['gun'])==key][0]; s.p=[p for p in g['parts'] if p['c']=='MeshPart']
    def box(s,i): return tuple(s.p[i]['cf'][:3]),tuple(s.p[i]['s'])
    def m(s,i,k):      # a map in the gun's own directions
        a=s.d[f'{i}{k}']; r=s.p[i]['cf'][3:]
        if r[0]<-.9 and r[4]>.9: a=s.d[f"{i}{k if k[1]=='y' else ('-' if k[0]=='+' else '+')+k[1]}"]; a=a[::-1,::-1] if k[1]=='y' else a[:,::-1]
        return a
    def side(s,i,tol=1.05,view='+z',big=12):      # [[outer, hole, hole ..], ..] biggest first
        a=s.m(i,view); c,z=s.box(i); u,v={'z':(0,1),'y':(0,2),'x':(2,1)}[view[1]]; nv,nu=a.shape; out=[]
        for L in trace(~np.isnan(a)): out.append([clean([(x/nu*z[u]-z[u]/2+c[u],y/nv*z[v]-z[v]/2+c[v]) for x,y in simple(l,tol)]) for l in L if len(l)>=big])
        ar=lambda P:abs(sum(P[j-1][0]*P[j][1]-P[j][0]*P[j-1][1] for j in range(len(P)))); return sorted([[p for p in o if len(p)>2] for o in out if o and len(o[0])>2],key=lambda o:-ar(o[0]))
    def rows(s,i,y0,y1,z0,gw=0,tol=.005,x0=-99,x1=99,n=80):
        c,z=s.box(i); L=s.m(i,'+z')+c[2]-z0; R=s.m(i,'-z')-c[2]+z0; nv,nu=L.shape; X=c[0]-z[0]/2+(np.arange(nu)+.5)/nu*z[0]; o=[]
        for r in range(nv):
            y=c[1]-z[1]/2+(r+.5)/nv*z[1]
            if not y0<=y<=y1: continue
            w=np.nanmin(np.vstack([np.where(np.isnan(L[r]),0,L[r]),np.where(np.isnan(R[r]),0,R[r])]),0); w=np.where((X>x0)&(X<x1),w,0); 
            if w.max()<.012: continue
            W=np.quantile(w[w>.6*w.max()],.6); ok=np.nonzero(w>gw+.003)[0]
            if not len(ok): continue
            f=np.nonzero(w>=W-.004)[0]; a,b=ok[0],ok[-1]; h=z[0]/nu/2; o.append((y,X[a]-h,X[f[0]],X[f[-1]],X[b]+h,W,w[a],w[b]))
        o=np.array(o); 
        def go(a,b):
            t=(o[a:b+1,0]-o[a,0])/(o[b,0]-o[a,0]); q=np.abs(o[a:b+1,1:6]-o[a,1:6]-t[:,None]*(o[b,1:6]-o[a,1:6])).max(1); k=q.argmax(); return go(a,a+k)[:-1]+go(a+k,b) if q[k]>tol else [a,b]
        k=go(0,len(o)-1); return [tuple(round(float(v),4) for v in o[j,:6]) for j in k],float(np.median(o[k,6])),float(np.median(o[k,7]))
    def sec(s,i,x,z0=0,tol=.004):      # what slices.py prints for one x, as [(w,y)..] left and right
        c,z=s.box(i); a=s.m(i,'+z'); nv,nu=a.shape; n=int((x-c[0]+z[0]/2)/z[0]*nu); Y=c[1]-z[1]/2+(np.arange(nv)+.5)/nv*z[1]; o=[]
        for k,g in (('+z',1),('-z',-1)): l=s.m(i,k)[:,n]*g+c[2]-z0; q=~np.isnan(l); o.append([tuple(p) for p in dp(np.c_[Y[q],l[q]],tol)])
        return o
def blobs(o,i):      # every separate piece of a part seen from the side: its box, and how far out it reaches left and right (w from z=0)
    from scipy import ndimage as nd
    a,b=o.m(i,'+z'),o.m(i,'-z'); c,z=o.box(i); nv,nu=a.shape; l,n=nd.label(~np.isnan(a),np.ones((3,3)))
    for k in range(1,n+1):
        q=l==k; y,x=np.nonzero(q)
        if len(y)<6: continue
        f=lambda v,j,m:round(float((v)/m*z[j]-z[j]/2+c[j]),3); print(f"  x {f(x.min(),0,nu)}..{f(x.max()+1,0,nu)} y {f(y.min(),1,nv)}..{f(y.max()+1,1,nv)} left {np.nanquantile(a[q],[.1,.5,1]).round(3)+round(c[2],3)} right {-(np.nanquantile(b[q],[.1,.5,1]).round(3)-round(c[2],3))}")
def rnd(P,lo=9,hi=62,k=.27):      # rounds an outline's soft corners: each becomes two
    from math import atan2,degrees,hypot; O=[]; n=len(P)
    for i in range(n):
        a,b,c=P[i-1],P[i],P[(i+1)%n]; t=abs((degrees(atan2(c[1]-b[1],c[0]-b[0])-atan2(b[1]-a[1],b[0]-a[0]))+180)%360-180); la,lc=hypot(a[0]-b[0],a[1]-b[1]),hypot(c[0]-b[0],c[1]-b[1])
        if lo<t<hi and min(la,lc)>.02: d=min(k*la,k*lc,.06); O+=[(b[0]+(a[0]-b[0])*d/la,b[1]+(a[1]-b[1])*d/la),(b[0]+(c[0]-b[0])*d/lc,b[1]+(c[1]-b[1])*d/lc)]
        else: O.append(b)
    return O
if __name__=='__main__':
    import sys; o=Old(sys.argv[1]); i=int(sys.argv[2]); print(*[tuple(round(v,3) for v in r) for r in (lambda q:q[0]+[(q[1],q[2])])(o.rows(i,*map(float,sys.argv[3:]))) ])
