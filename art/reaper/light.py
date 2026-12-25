"""art/agents/lite.py as it was on 2026-12-25, with one rule more: a corner only moves along its own side of a seam of the picture's
layout, and no triangle turns over in the layout. For a body that is baked afterwards on the light mesh, where nothing may lie on anything else."""
"""Fewer triangles for a finished, unwrapped, weighted character, without touching its textures.

    import lite; lite.run(objects, 9400, ...)          # see run() and README.md

Edges are collapsed onto one of their own two ends, cheapest first over the whole character at once, so every corner that is
left still has the exact place, UV, normal and bone weights it had: the pictures already uploaded keep working, and the old
smooth shading stays (as custom normals). Faces that are hard to see count for less, small things that hardly stand out from
what is under them go whole, and the two sides of mouth.py's slit are kept on top of each other."""
import bpy,heapq,math,random,numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
S=3.483333
def tris(o): return sum(len(p.vertices)-2 for p in o.data.polygons)
def dirs(n):
    g=math.pi*(3-5**.5); return [V((math.cos(g*i)*math.sqrt(1-z*z),math.sin(g*i)*math.sqrt(1-z*z),z)) for i in range(n) for z in[1-2*(i+.5)/n]]
class Mesh: pass
def load(objs,s):
    """everything in one set of lists; a corner is [vertex, uv, normal]"""
    M=Mesh(); M.P=[]; M.F=[]; M.UV=[]; M.N=[]; M.mat=[]; M.ob=[]; M.W=[]; M.slit=[]; M.vo=[]; M.sharp=[]
    for k,o in enumerate(objs):
        me=o.data; b=len(M.P); me.calc_loop_triangles(); u=(me.uv_layers.get("UVMap") or me.uv_layers[0]).data; cn=me.corner_normals; gn=[g.name for g in o.vertex_groups]; sl=me.attributes.get("slit"); mn=[m.name.split(".")[0] if m else "" for m in me.materials] or [""]
        for i,v in enumerate(me.vertices): M.P.append(tuple(x*s for x in v.co)); M.W.append({gn[g.group]:g.weight for g in v.groups if g.weight>0}); M.slit.append(sl.data[i].value if sl else 0); M.vo.append(k)
        for t in me.loop_triangles:
            if len(set(t.vertices))<3: continue
            M.F.append([b+i for i in t.vertices]); M.UV.append([tuple(u[l].uv) for l in t.loops]); M.N.append([tuple(cn[l].vector) for l in t.loops]); M.mat.append(mn[t.material_index]); M.ob.append(k)
    return M
def seen(M,extra=(),n=64,reach=9.):
    """how much of the sky each face sees, 0..1, the character standing at rest"""
    P=[V(p) for p in M.P]; T=BVHTree.FromPolygons(P,M.F); D=dirs(n); out=np.zeros(len(M.F))
    for i,f in enumerate(M.F):
        a,b,c=(P[k] for k in f); m=(b-a).cross(c-a)
        if m.length<1e-12: continue
        m.normalize(); q=(a+b+c)/3+m*.002; t=w=0
        for d in D:
            k=d.dot(m)
            if k>.05: t+=k; w+=k*(T.ray_cast(q,d,reach)[0] is None)
        out[i]=w/t
    return out,T
def unseen(M,vis,rigid=("head",),keep=.07,extra=300):
    """faces in the dark of a rigid limb, further than `keep` from any that is seen: gone"""
    P=np.array(M.P); C=np.array([P[f].mean(0) for f in M.F]); T=BVHTree.FromPolygons([V(p) for p in M.P],M.F); D=dirs(extra); cand=[]
    for i,f in enumerate(M.F):
        if vis[i]>0 or not all(sum(M.W[v].get(b,0) for b in rigid)>.97 for v in f): continue
        a,b,c=(V(M.P[k]) for k in f); m=(b-a).cross(c-a)
        if m.length<1e-12: cand.append(i); continue
        m.normalize(); q=(a+b+c)/3+m*.002
        if not any(d.dot(m)>.03 and T.ray_cast(q,d,9.)[0] is None for d in D): cand.append(i)
    dark=np.zeros(len(M.F),bool); dark[cand]=True
    if not cand: return dark
    from mathutils.kdtree import KDTree
    lit=np.where(~dark)[0]; K=KDTree(len(lit)); [K.insert(C[i],int(i)) for i in lit]; K.balance()
    for i in cand:
        r=max(np.linalg.norm(P[v]-C[i]) for v in M.F[i])
        for _,j,d in K.find_n(C[i],24):      # (a lit neighbour under something else, like the hat itself, does not count: only those of the same skin)
            if M.mat[j]==M.mat[i] and d<keep+r: dark[i]=False; break
    return dark
def run(objs,budget,s=S,weight=None,floors=None,protect=(),rigid=("head",),drop=True,cull=True,slit_pairs=9,quiet=False,seam=.12,stretch=1.,image=None,colour=.09):
    """objs: the character's skinned meshes (eyes and mouth too if they are to count). budget: triangles for all of them together.
    weight: function(material, object name, centre in studs, {bone: weight}) -> how much its shape matters (1: normal; face 4, hands 2 ...).
    floors: {object name: triangles it keeps at least}. protect: materials whose parts are never dropped whole. rigid: bones whose unseen insides are cut away.
    image: the character's colour sheet (a .png path), so that no triangle ends up showing the wrong part of it; colour: studs a wholly wrong colour counts as.
    The objects' meshes are replaced; UVMap, weights, material slots, `slit` stay. Returns {name: (before, after)}."""
    before={o.name:tris(o) for o in objs}; M=load(objs,s); vis,_=seen(M); nF=len(M.F); alive=[True]*nF
    if cull:
        d=unseen(M,vis,rigid)
        for i in np.where(d)[0]: alive[i]=M.mat[i]=="Plug"
        if not quiet: print("LITE unseen faces cut away",int(d.sum()))
    P,F,UV,N=M.P,M.F,M.UV,M.N; nV=len(P); VF=[set() for _ in range(nV)]; cnt=[0]*len(objs)
    for i,f in enumerate(F):
        if alive[i]: cnt[M.ob[i]]+=1; [VF[v].add(i) for v in f]
    total=sum(cnt); low=[(floors or {}).get(o.name,0) for o in objs]
    # little things: a buckle stays a buckle or goes whole, it does not turn into a splinter
    c0=list(range(nV)); up=[1.]*nF
    def root(a,p):
        while p[a]!=a: p[a]=p[p[a]]; a=p[a]
        return a
    for i,f in enumerate(F):
        if alive[i]: r=root(f[0],c0); c0[root(f[1],c0)]=r; c0[root(f[2],c0)]=r
    g0={}; [g0.setdefault(root(f[0],c0),[]).append(i) for i,f in enumerate(F) if alive[i]]
    for L in g0.values():
        q=np.array([P[v] for i in L for v in F[i]]); k=min(max((.25/max(np.linalg.norm(q.max(0)-q.min(0)),1e-3))**2,1),16)
        for i in L: up[i]=k
    # charts: faces joined where both ends of an edge have one UV
    par=list(range(nF)); E={}
    for i,f in enumerate(F):
        if alive[i]:
            for k in range(3): a,b=f[k],f[(k+1)%3]; E.setdefault((a,b) if a<b else (b,a),[]).append(i)
    cl=lambda a,b:abs(a[0]-b[0])<2e-5 and abs(a[1]-b[1])<2e-5
    def cor(i,v): return F[i].index(v)
    odd=set()
    for (a,b),L in E.items():
        if len(L)==2:
            i,j=L
            if cl(UV[i][cor(i,a)],UV[j][cor(j,a)]) and cl(UV[i][cor(i,b)],UV[j][cor(j,b)]): par[root(i,par)]=root(j,par)
        elif len(L)>2: odd.update((a,b))
    ch=[root(i,par) for i in range(nF)]
    # the measure of error: squared distance to the planes of the faces that were there, by their area
    Q=[[0.]*10 for _ in range(nV)]; FN=[None]*nF; AR=[0.]*nF; IM=[0.]*nF
    def cross(a,b,c): x,y,z=b[0]-a[0],b[1]-a[1],b[2]-a[2]; p,q,r=c[0]-a[0],c[1]-a[1],c[2]-a[2]; return y*r-z*q,z*p-x*r,x*q-y*p
    def plane(v,n,p,w):
        a,b,c=n; d=-(a*p[0]+b*p[1]+c*p[2]); q=Q[v]
        for k,x in enumerate((a*a,a*b,a*c,a*d,b*b,b*c,b*d,c*c,c*d,d*d)): q[k]+=w*x
    names=[o.name for o in objs]
    for i,f in enumerate(F):
        if not alive[i]: continue
        n=cross(*(P[v] for v in f)); l=math.sqrt(sum(x*x for x in n)); AR[i]=l/2
        if l<1e-12: FN[i]=(0,0,1); continue
        FN[i]=n=tuple(x/l for x in n); c=tuple(sum(P[v][k] for v in f)/3 for k in range(3)); im=(.22+.78*min(1,vis[i]*1.6))
        if weight: im*=weight(M.mat[i],names[M.ob[i]],c,M.W[f[0]])
        if len({max(M.W[v],key=M.W[v].get) if M.W[v] else "" for v in f})>1: im*=1.5      # joints
        im*=up[i]; IM[i]=im; [plane(v,n,P[f[0]],AR[i]*im) for v in f]
    for (a,b),L in E.items():
        edge=len(L)==1; sm=len(L)==2 and ch[L[0]]!=ch[L[1]]
        if not(edge or sm): continue
        A,B=P[a],P[b]; e=tuple(B[k]-A[k] for k in range(3)); l=math.sqrt(sum(x*x for x in e))
        if l<1e-9: continue
        for i in L:
            m=FN[i]; n=(e[1]*m[2]-e[2]*m[1],e[2]*m[0]-e[0]*m[2],e[0]*m[1]-e[1]*m[0]); w=l*l*IM[i]*(4. if edge else seam); n=tuple(x/l for x in n); plane(a,n,A,w); plane(b,n,A,w)
    BE=lambda v:{w for i in VF[v] for w in F[i] if w!=v and sum(w in F[j] for j in VF[v])==1}      # what it shares an open edge with
    lock=set(odd); mate={}
    sl={}
    for v in range(nV):
        if M.slit[v]: sl.setdefault((M.vo[v],abs(M.slit[v])),{})[M.slit[v]>0]=v
    for q in sl.values():
        if len(q)==2: mate[q[True]]=q[False]; mate[q[False]]=q[True]
    left=len(mate)//2; ends=set()
    if mate: ends={w for v in mate for w in BE(v) if w not in mate}; lock|=ends
    ver=[0]*nV; H=[]; tick=0
    def ev(q,p): x,y,z=p; return q[0]*x*x+q[4]*y*y+q[7]*z*z+2*(q[1]*x*y+q[2]*x*z+q[5]*y*z+q[3]*x+q[6]*y+q[8]*z)+q[9]
    def cost(u,v):
        c=max(ev(Q[u],P[v]),0)+max(ev(Q[v],P[v]),0); a,b=P[u],P[v]; L=(a[0]-b[0])**2+(a[1]-b[1])**2+(a[2]-b[2])**2; has=set(); lone=0
        for i in VF[v]: has.add(ch[i])
        both=VF[u]&VF[v]; on={ch[i] for i in both}
        for i in VF[u]:
            if i in both: continue
            if ch[i] not in has: lone+=AR[i]*IM[i]
            elif ch[i] not in on: lone+=.3*AR[i]*IM[i]
        return c+stretch*lone*L+1e-7*L
    SKIP=("Eye","Mouth","Glow"); look=None
    if image:
        im=bpy.data.images.load(image); im.colorspace_settings.name="Non-Color"; w_,h_=im.size; a_=np.empty(w_*h_*4,np.float32); im.pixels.foreach_get(a_); a_=a_.reshape(h_,w_,4)[...,:3]; r_=max(w_//512,1); a_=a_[:h_//r_*r_,:w_//r_*r_].reshape(h_//r_,r_,w_//r_,r_,3).mean((1,3)); h_,w_=a_.shape[:2]; TX=a_.tolist(); bpy.data.images.remove(im)
        F0=[f[:] for f in F]; U0=[u[:] for u in UV]; key=[(M.ob[i],M.mat[i]) for i in range(nF)]; by={}; [by.setdefault(key[i],[]).append(i) for i in range(nF) if not any(q in names[M.ob[i]] for q in SKIP)]; VP=[V(p) for p in P]; BT={k:BVHTree.FromPolygons(VP,[F0[i] for i in L]) for k,L in by.items()}
        def tex(u): return TX[min(max(int(u[1]*h_),0),h_-1)][min(max(int(u[0]*w_),0),w_-1)]
        def bary(p,a,b,c):
            e,f,g=b-a,c-a,p-a; d00,d01,d11,d20,d21=e.dot(e),e.dot(f),f.dot(f),g.dot(e),g.dot(f); q=d00*d11-d01*d01
            if abs(q)<1e-18: return 1/3,1/3,1/3
            v=(d11*d20-d01*d21)/q; w=(d00*d21-d01*d20)/q; v=min(max(v,0),1); w=min(max(w,0),1-v); return 1-v-w,v,w
        def look(u,v,both):
            """how wrong the colours round u would be with it moved onto v"""
            e=0.; pv=VP[v]; side={}
            for i in both: side[ch[i]]=UV[i][cor(i,v)]
            for i in VF[u]:
                if i in both or key[i] not in BT: continue
                f=F[i]; k=cor(i,u); q=[pv if w==u else VP[w] for w in f]; t=UV[i][:]
                if ch[i] in side: t[k]=side[ch[i]]
                else:
                    o_=[UV[j][cor(j,v)] for j in VF[v] if ch[j]==ch[i]]
                    if o_: t[k]=min(o_,key=lambda z:(z[0]-t[k][0])**2+(z[1]-t[k][1])**2)
                ar=(q[1]-q[0]).cross(q[2]-q[0]).length/2; d=0.
                for m in((.34,.33,.33),(.7,.15,.15),(.15,.7,.15),(.15,.15,.7)):
                    p=q[0]*m[0]+q[1]*m[1]+q[2]*m[2]; h=BT[key[i]].find_nearest(p); j=by[key[i]][h[2]]; x=bary(h[0],*(VP[z] for z in F0[j])); z=U0[j]; c0=tex((sum(x[g]*z[g][0] for g in range(3)),sum(x[g]*z[g][1] for g in range(3)))); c1=tex((sum(m[g]*t[g][0] for g in range(3)),sum(m[g]*t[g][1] for g in range(3)))); d+=sum((c0[g]-c1[g])**2 for g in range(3))/3
                e+=ar*IM[i]*d/4
            return e*colour*colour*4
    def push(u,v):
        nonlocal tick
        if u in lock: return
        if u in mate:
            if left<=slit_pairs or not(v in ends or v in mate and (M.slit[u]>0)==(M.slit[v]>0) and v in BE(u)) : return
            a=mate[u]; b=mate.get(v,v); c=cost(u,v)+cost(a,b)
        else: c=cost(u,v)
        tick+=1; heapq.heappush(H,(c,tick,u,v,ver[u],ver[v],0))
    nb=lambda v:{w for i in VF[v] for w in F[i] if w!=v}
    def fits(u,v,strict=.2):
        both=VF[u]&VF[v]
        if not both or len(both)>2: return None
        nu,nv=nb(u),nb(v)
        if len(nu&nv)!=len(both): return None
        bu=BE(u)
        if bu and (len(both)!=1 or v not in bu or len(bu)!=2): return None
        if len(VF[u]|VF[v])<=4 and not bu: return None      # (a tetrahedron)
        to=[(ch[i],UV[i][cor(i,u)],UV[i][cor(i,v)]) for i in both]
        for i in VF[u]:
            if i in both: continue
            t=UV[i]; k=cor(i,u); m=next((z for c_,y,z in to if c_==ch[i] and cl(y,t[k])),None)
            if m is None: return None
            a,b=t[(k+1)%3],t[(k+2)%3]; area=lambda o:(a[0]-o[0])*(b[1]-o[1])-(b[0]-o[0])*(a[1]-o[1])
            if area(m)*area(t[k])<=0 or abs(area(m))<1e-9: return None
        pv=P[v]
        for i in VF[u]:
            if i in both: continue
            f=F[i]; q=cross(*(pv if w==u else P[w] for w in f)); l=math.sqrt(q[0]*q[0]+q[1]*q[1]+q[2]*q[2]); m=FN[i]
            if l<2e-7 and AR[i]>1e-7 or l>0 and (q[0]*m[0]+q[1]*m[1]+q[2]*m[2])/l<strict: return None
            a=[pv if w==u else P[w] for w in f]; e=max(sum((x-y)**2 for x,y in zip(a[k],a[k-1])) for k in range(3))
            if l/e<.035 and l/e<.6*AR[i]*2/max(max(sum((x-y)**2 for x,y in zip(P[f[k]],P[f[k-1]])) for k in range(3)),1e-12): return None      # no new needles
        return both
    def collapse(u,v,both):
        nonlocal total
        side={}
        for i in both: k=cor(i,v); side[ch[i]]=(UV[i][k],N[i][k])
        old=[(ch[i],UV[i][cor(i,v)],N[i][cor(i,v)]) for i in VF[v]]; to=[(ch[i],UV[i][cor(i,u)],UV[i][cor(i,v)]) for i in both]
        for i in list(VF[u]):
            if i in both:
                alive[i]=False; cnt[M.ob[i]]-=1; total-=1
                for w in F[i]: VF[w].discard(i)
                continue
            k=cor(i,u); n0=N[i][k]; same=[q for q in old if q[0]==ch[i]]; dot=lambda q:sum(a*b for a,b in zip(q,n0))
            m=next((z for c_,y,z in to if c_==ch[i] and cl(y,UV[i][k])),None)
            if m: UV[i][k]=m
            elif same: UV[i][k]=min(same,key=lambda q:(q[1][0]-UV[i][k][0])**2+(q[1][1]-UV[i][k][1])**2)[1]
            b=max(old,key=lambda q:dot(q[2])); N[i][k]=b[2] if dot(b[2])>.75 else n0
            F[i][k]=v; q=cross(*(P[w] for w in F[i])); l=math.sqrt(sum(x*x for x in q)); AR[i]=l/2
            if l>1e-12: FN[i]=tuple(x/l for x in q)
            VF[v].add(i)
        VF[u].clear(); q=Q[u]; w=Q[v]
        for k in range(10): w[k]+=q[k]
        ver[u]+=1; ver[v]+=1
        for w in nb(v): push(v,w); push(w,v)
    # whole small things
    comp=list(range(nV))
    for f,a in zip(F,alive):
        if a: r=root(f[0],comp); comp[root(f[1],comp)]=r; comp[root(f[2],comp)]=r
    C={}
    for i in range(nF):
        if alive[i]: C.setdefault(root(F[i][0],comp),[]).append(i)
    if drop:
        T=BVHTree.FromPolygons([V(p) for p in P],[F[i] for i in range(nF) if alive[i]]); idx=[i for i in range(nF) if alive[i]]
        for r,L in C.items():
            if len(L)>700 or any(M.mat[i] in protect for i in L): continue
            own=set(L); hh=[]; ok=True; area=sum(AR[i] for i in L)
            for i in L:
                if AR[i]<1e-9: continue
                q=sum((V(P[v]) for v in F[i]),V())/3; d=-V(FN[i]); o_=q; far=0
                for _ in range(12):
                    h=T.ray_cast(o_+d*1e-4,d,1.)
                    if h[0] is None: far=None; break
                    j=idx[h[2]]; far+=h[3]+1e-4; o_=h[0]
                    if j in own: continue
                    if V(FN[j]).dot(d)>=0: far=None      # it would show the inside of something: a hole
                    break
                else: far=None
                if far is None:
                    if vis[i]>.02: ok=False; break
                else:
                    e=0
                    if look: t=UV[i]; x=bary(h[0],*(VP[z] for z in F[j])); z=UV[j]; e=math.dist(tex((sum(q[0] for q in t)/3,sum(q[1] for q in t)/3)),tex((sum(x[g]*z[g][0] for g in range(3)),sum(x[g]*z[g][1] for g in range(3)))))/1.73
                    hh.append((far+.5*e,AR[i]*IM[i]/up[i]))
            if not ok or not hh: continue
            hh.sort(); t=max(sum(a*b for a,b in hh)/max(sum(b for _,b in hh),1e-12),.02); c=1.2*sum(b for _,b in hh)*t*t; tick+=1; heapq.heappush(H,(2*c/len(L),tick,-1,(c,L),0,0,0))
    for v in range(nV):
        for w in nb(v): push(v,w)
    dropped=0; worst=0
    while total>budget and H:
        c,_,u,v,a,b,sure=heapq.heappop(H)
        if u<0:
            c0,L=v; n=sum(alive[i] for i in L)
            if not n or cnt[M.ob[L[0]]]-n<low[M.ob[L[0]]]: continue
            if 2*c0/n>c*1.0001: tick+=1; heapq.heappush(H,(2*c0/n,tick,-1,v,0,0,0)); continue
            for i in L:
                if alive[i]:
                    alive[i]=False; cnt[M.ob[i]]-=1; total-=1
                    for w in F[i]: VF[w].discard(i); ver[w]+=1
            dropped+=1; worst=max(worst,c); continue
        if ver[u]!=a or ver[v]!=b or cnt[M.ob[next(iter(VF[u]))] if VF[u] else 0]<=low[M.vo[u]]: continue
        both=fits(u,v)
        if both is None: continue
        if u in mate:
            if left<=slit_pairs: continue
            x=mate[u]; y=mate.get(v,v); b2=fits(x,y)
            if b2 is None: continue
            collapse(u,v,both); b2=fits(x,y)
            if b2: collapse(x,y,b2)
            del mate[u],mate[x]; left-=1
        else:
            if look and not sure:
                k=c+look(u,v,both)
                if k>c*1.05: tick+=1; heapq.heappush(H,(k,tick,u,v,a,b,1)); continue
            collapse(u,v,both)
        worst=max(worst,c)
    out={}
    for k,o in enumerate(objs): out[o.name]=(before[o.name],cnt[k]); store(o,M,k,alive,s)
    if not quiet:
        print(f"LITE total {sum(before.values())} -> {total}; parts dropped whole {dropped}; last error {math.sqrt(max(worst,0)):.4f}; slit pairs {left}")
        for n,(a,b) in out.items(): print(f"LITE   {n:22s} {a:5d} -> {b:5d}")
    return out
def store(o,M,k,alive,s):
    me=o.data; I=[i for i in range(len(M.F)) if alive[i] and M.ob[i]==k]; use=sorted({v for i in I for v in M.F[i]}); at={v:j for j,v in enumerate(use)}; mats=list(me.materials); mn=[m.name.split(".")[0] if m else "" for m in mats]; new=bpy.data.meshes.new(me.name+"_lite")
    new.from_pydata([[x/s for x in M.P[v]] for v in use],[],[[at[v] for v in M.F[i]] for i in I]); [new.materials.append(m) for m in mats]; u=new.uv_layers.new(name="UVMap").data
    assert len(new.polygons)==len(I); nr=[]
    for p,i in zip(new.polygons,I):
        p.use_smooth=True; p.material_index=mn.index(M.mat[i]) if M.mat[i] in mn else 0
        for l,t,n in zip(p.loop_indices,M.UV[i],M.N[i]): u[l].uv=t; nr.append(n)
    a=new.attributes.new("nrm","FLOAT_VECTOR","CORNER"); a.data.foreach_set("vector",np.array(nr,np.float32).ravel())      # (export.py's cutting loses custom normals; this survives it)
    if any(M.slit[v] for v in use): new.attributes.new("slit","INT","POINT").data.foreach_set("value",[M.slit[v] for v in use])
    n=me.name; o.data=new; bpy.data.meshes.remove(me) if me.users==0 else None; new.name=n; [o.vertex_groups.remove(g) for g in list(o.vertex_groups)]; G={}
    for j,v in enumerate(use):
        for b,w in M.W[v].items(): (G.get(b) or G.setdefault(b,o.vertex_groups.new(name=b))).add([j],w,"REPLACE")
    normals(o)
def normals(o):
    """custom normals from the `nrm` attribute (corners that have none get the mesh's own)"""
    a=o.data.attributes.get("nrm")
    if a is None: return
    q=np.empty(len(o.data.loops)*3,np.float32); a.data.foreach_get("vector",q); q=q.reshape(-1,3); l=np.linalg.norm(q,axis=1); q[l>.05]/=l[l>.05][:,None]; q[l<=.05]=0; o.data.normals_split_custom_set([tuple(map(float,x)) for x in q]); o.data.update()
def eyes(o,ao,s=S,cone=78):
    """an eyeball needs only its front: cuts what lies more than `cone` degrees off the way it looks"""
    import bmesh
    c=V(ao.data.bones["eye_l" if o.name.endswith("L") else "eye_r"].head_local); bm=bmesh.new(); bm.from_mesh(o.data); k=math.cos(math.radians(cone))
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if all(-((v.co-c).normalized().y)<k for v in f.verts)],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data); bm.free()
def tuck(head,cloth,ao,s=S,top=5.62,by=.035,skin=("Skin",)):
    """draws the neck's skin in where cloth covers it, so that the coarser collar is not pierced: `cloth` are the meshes with the collar"""
    ts=[]
    for o in cloth: ts.append(BVHTree.FromPolygons([v.co*s for v in o.data.vertices],[p.vertices[:] for p in o.data.polygons]))
    mn=[m.name.split(".")[0] for m in head.data.materials]; vs={i for p in head.data.polygons if mn[p.material_index] in skin for i in p.vertices}; n=0; hit={}
    for i in vs:
        p=head.data.vertices[i].co*s
        if p.z>top: continue
        c=V((0,-.02,p.z)); d=p-c; d.z=0
        if d.length<.05: continue
        d.normalize(); h=min((x[3] for t in ts for x in[t.ray_cast(p-d*.012,d,.25)] if x[0] is not None),default=None)
        if h is not None: hit[i]=d
    for i,d in hit.items(): head.data.vertices[i].co-=d*by/s; n+=1
    head.data.update(); return n
def plug(o,mat,rows,bone):
    """a dark plate inside, so that nobody looks through him where faces were left out: rows of points (studs), bottom to top, seen from outside; painted like one spot of `mat`"""
    import bmesh; me=o.data; import bpy; ns=[m.name.split(".")[0] for m in me.materials]; k=ns.index(mat); me.materials.append(bpy.data.materials.get("Plug") or bpy.data.materials.new("Plug")); kp=len(me.materials)-1; bm=bmesh.new(); bm.from_mesh(me); u=bm.loops.layers.uv["UVMap"]; d=bm.verts.layers.deform.verify()
    f0=max((f for f in bm.faces if f.material_index==k),key=lambda f:f.calc_area()); uv=sum((l[u].uv for l in f0.loops),f0.loops[0][u].uv*0)/len(f0.loops); g=o.vertex_groups[bone].index; V_=[[bm.verts.new([x/S for x in p]) for p in r] for r in rows]
    for r in V_:
        for v in r: v[d][g]=1
    c=np.mean([p for r in rows for p in r],0)/S; c[1]*=.0
    for a,b in zip(V_,V_[1:]):
        for i in range(len(a)-1):
            f=bm.faces.new((a[i],a[i+1],b[i+1],b[i])); f.material_index=kp; f.smooth=True; f.normal_update(); m=f.calc_center_median()
            if f.normal.x*(m.x-c[0])+f.normal.y*(m.y-c[1])<0: f.normal_flip()
            for l in f.loops: l[u].uv=uv
    bm.to_mesh(me); bm.free(); me.update()
