"""The outlines of a gun's parts as numbers, in studs from the gun's middle: python3 outline.py <gun file name> [part number ...]"""
import sys,os,json,re,numpy as np
try: from scipy import ndimage as nd
except ImportError:      # Blender's own Python has no scipy
    class nd:
        def label(m):
            m=np.asarray(m); L=np.zeros(m.shape,int); n=0; h,w=m.shape
            for y,x in zip(*np.nonzero(m)):
                if L[y,x]: continue
                n+=1; L[y,x]=n; S=[(y,x)]
                while S:
                    a,b=S.pop()
                    for c,d in ((a+1,b),(a-1,b),(a,b+1),(a,b-1)):
                        if 0<=c<h and 0<=d<w and m[c,d] and not L[c,d]: L[c,d]=n; S.append((c,d))
            return L,n
H=os.path.dirname(os.path.abspath(__file__))
def trace(m):   # border of the biggest blob, as pixel corners, going round
    lab,n=nd.label(m); out=[]
    for i in range(1,n+1):
        q=lab==i
        if q.sum()<12: continue
        out.append(loops(q))
    return out
def loops(q):
    p=np.pad(q,1); E={}
    for y,x in zip(*np.nonzero(p)):
        if not p[y-1,x]: E.setdefault((x,y),[]).append((x+1,y))
        if not p[y,x+1]: E.setdefault((x+1,y),[]).append((x+1,y+1))
        if not p[y+1,x]: E.setdefault((x+1,y+1),[]).append((x,y+1))
        if not p[y,x-1]: E.setdefault((x,y+1),[]).append((x,y))
    L=[]
    while E:
        s=a=next(iter(E)); r=[a]
        while True:
            b=E[a].pop(); 
            if not E[a]: del E[a]
            if b==s: break
            r.append(b); a=b
        L.append(np.array(r,float)-1)
    return sorted(L,key=len,reverse=True)
def dp(P,e):
    if len(P)<3: return P
    a,b=P[0],P[-1]; d=b-a; n=np.hypot(*d); q=np.abs(d[0]*(P[:,1]-a[1])-d[1]*(P[:,0]-a[0]))/n if n else np.hypot(*(P-a).T); i=q.argmax()
    return np.vstack([dp(P[:i+1],e)[:-1],dp(P[i:],e)]) if q[i]>e else np.array([a,b])
def simple(P,e):
    i=np.hypot(*(P-P[0]).T).argmax(); return np.vstack([dp(P[:i+1],e)[:-1],dp(np.vstack([P[i:],P[:1]]),e)[:-1]])
if __name__=='__main__':
    key=sys.argv[1]; d=np.load(f'{H}/data/{key}.npz'); g=[g for g in json.load(open(H+'/data/inventory.json')) if re.sub(r'[^A-Za-z0-9]+','_',g['gun'])==key][0]
    parts=[p for p in g['parts'] if p['c']=='MeshPart']
    for i in (map(int,sys.argv[2:]) if len(sys.argv)>2 else range(len(parts))):
        p=parts[i]; c=p['cf'][:3]; s=p['s']; print(f"\n## {i} {p['n']}  middle {c}  size {s}")
        for k,(u,v) in {'+z':(0,1),'+y':(0,2),'+x':(2,1)}.items():
            a=d[f'{i}{k}']; nv,nu=a.shape
            for L in trace(~np.isnan(a)):
                for j,l in enumerate(L):
                    q=simple(l,1.05)
                    if len(q)>2: print(f"  {'side' if k=='+z' else 'top' if k=='+y' else 'end'}{' hole' if j else ''}: "+' '.join(f"({x/nu*s[u]-s[u]/2+c[u]:.3f},{y/nv*s[v]-s[v]/2+c[v]:.3f})" for x,y in q))
