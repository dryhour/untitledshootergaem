# faces that lie on (or almost on) each other and look the same way
import json,sys,math,collections,bpy
import numpy as np
BODY="T=[];O=[];names=[];UV=[];MA=[];CP=[];PO=[];LO=[]\nfor o in bpy.data.objects:\n    if o.type!='MESH' or o.users_collection[0].name not in('LayoutParts','Props','WallRecesses','WallShells'): continue\n    me=o.data; me.calc_loop_triangles(); M=np.array(o.matrix_world); V=np.array([v.co[:] for v in me.vertices]); V=V@M[:3,:3].T+M[:3,3]\n    I=np.array([t.vertices[:] for t in me.loop_triangles]); T.append(V[I]); CP+=list(comp(o)[I[:,0]]); PO+=[t.polygon_index for t in me.loop_triangles]; LO+=[t.loops[:] for t in me.loop_triangles]; uu=np.array([d.uv[:] for d in me.uv_layers[0].data]); UV.append(uu[np.array([t.loops[:] for t in me.loop_triangles])]); MA+=[me.materials[0].name if me.materials else '']*len(I); O+= [len(names)]*len(I); names.append(o.name)\nT=np.concatenate(T); O=np.array(O); n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); L=np.linalg.norm(n,axis=1); ok=L>1e-3; T=T[ok];O=O[ok];CP=np.array(CP)[ok];PO=np.array(PO)[ok];LO=np.array(LO)[ok];UV=np.concatenate(UV)[ok];MA=np.array(MA)[ok];n=n[ok]/L[ok,None]; c=T.mean(1); d=(n*c).sum(1)\nlo=T.min(1);hi=T.max(1)\nG=0.045\n# sweep by normal key then d\nkey=np.round(n*50).astype(int); B=collections.defaultdict(list)\nfor i,k in enumerate(map(tuple,key)): B[k].append(i)\ndef clip(a,b): # area of overlap of two triangles in 2d\n    P=[tuple(p) for p in a]\n    def ar(q): return .5*sum(q[i][0]*q[(i+1)%len(q)][1]-q[(i+1)%len(q)][0]*q[i][1] for i in range(len(q)))\n    b=[tuple(p) for p in b]\n    if ar(b)<0: b=b[::-1]\n    for i in range(3):\n        p,q=b[i],b[(i+1)%3]; s=lambda r:(q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0]); N=[]\n        for j in range(len(P)):\n            u,v=P[j],P[(j+1)%len(P)]; su,sv=s(u),s(v)\n            if su>=0: N.append(u)\n            if (su>0)!=(sv>0) and su!=sv: t=su/(su-sv); N.append((u[0]+(v[0]-u[0])*t,u[1]+(v[1]-u[1])*t))\n        P=N\n        if len(P)<3: return 0\n    return abs(ar(P))\nfrom mathutils.bvhtree import BVHTree\nfrom mathutils import Vector\nbvh=BVHTree.FromPolygons([tuple(v) for v in T.reshape(-1,3)],[(3*i,3*i+1,3*i+2) for i in range(len(T))])\nDIRS=None\ndef seen(pt,nn):\n    nn=Vector(nn); u=nn.orthogonal().normalized(); w=nn.cross(u); o=Vector(pt)+nn*.012; k=0\n    for a,b in((0,0),(.6,0),(-.6,0),(0,.6),(0,-.6)):\n        v=(nn+u*a+w*b).normalized(); h=bvh.ray_cast(o,v,6)\n        if h[0] is None or (h[3]>1.2 and h[1].dot(v)<0): k+=1\n    return k>=2\ndef uvat(i,p):\n    a,b,cc=T[i]; v0,v1,v2=b-a,cc-a,p-a; d00,d01,d11,d20,d21=v0@v0,v0@v1,v1@v1,v2@v0,v2@v1; D=d00*d11-d01*d01\n    v=(d11*d20-d01*d21)/D; w=(d00*d21-d01*d20)/D; return UV[i][0]*(1-v-w)+UV[i][1]*v+UV[i][2]*w\ndef alike(p,q):\n    if MA[p]!=MA[q]: return False\n    pt=(c[p]+c[q])/2; e=uvat(p,pt)-uvat(q,pt); e=e-np.round(e); return np.abs(e).max()<.02\nR=collections.defaultdict(lambda:[0,0,None,0]); \nfor k,ix in B.items():\n    ix=np.array(ix)\n    # include neighbours keys for tilted noise is skipped: flat things share the key\n    ix=ix[np.argsort(d[ix])]; dd=d[ix]; a=np.abs(n[ix[0]]); ax=[q for q in range(3) if q!=int(a.argmax())]; m=a.max()\n    for i in range(len(ix)):\n        j1=np.searchsorted(dd,dd[i]+G,'right'); J=ix[i+1:j1]\n        if not len(J): continue\n        p=ix[i]; s=J[np.all((lo[J][:,ax]<hi[p][ax]-1e-3)&(hi[J][:,ax]>lo[p][ax]+1e-3),axis=1)]\n        for q in s:\n            A=clip(T[p][:,ax],T[q][:,ax])/m\n            if A>.02 and abs(d[q]-d[p])<LIM and not alike(p,q) and seen((c[p]+c[q])/2+n[p]*abs(d[q]-d[p])/2,n[p]):\n                PAIRS.append((p,q,A)) ; e=tuple(sorted((names[O[p]],names[O[q]]))); r=R[e+('SAME' if abs(d[q]-d[p])<.012 else 'NEAR',)]; r[0]+=A; r[1]+=1; g=abs(d[q]-d[p]); r[3]=max(r[3],g)\n                if r[2] is None or A>r[2][0]: x=(c[p]+c[q])/2; r[2]=(round(A,2),round(float(g),3),[round(x[0],1),round(x[2],1),round(-x[1],1)],[round(float(v),1) for v in (n[p][0],n[p][2],-n[p][1])])\n"

import numpy as np
LIM=.026; GAP=.04; PAIRS=[]; CC={}
def comp(o):
    me=o.data
    if me.name in CC: return CC[me.name]
    N=len(me.vertices); par=np.arange(N)
    # join by position, so split seams stay together
    pos={}; 
    def f(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for e in me.edges: a,b=f(e.vertices[0]),f(e.vertices[1]); par[a]=b
    r=np.array([f(k) for k in range(N)]); CC[me.name]=r; return r
FIXED=('Floor','ASite','BSite','Ramp','FullCover','HalfCover')
fx=lambda n: any(n==k or n.startswith(k+'.') for k in FIXED) and n!='Ramp.005'
import collections
moved=collections.Counter(); biggest={}
for o in list(bpy.data.objects): # crates that overlap a neighbour: a hair smaller
    if o.name in ('FullCover.037','FullCover.011','FullCover.024','FullCover.033','FullCover.025','FullCover.027','FullCover.036','FullCover.035','FullCover.013'):
        me=o.data
        if me.users>1: o.data=me=me.copy()
        ce=sum((v.co for v in me.vertices),me.vertices[0].co*0)/len(me.vertices)
        for v in me.vertices: v.co=ce+(v.co-ce)*(1-.08/6)
for turn in range(5):
    PAIRS.clear(); exec(BODY); 
    print('ZF turn',turn,'pairs',len(PAIRS),'area %.1f'%sum(x[2] for x in PAIRS))
    if not PAIRS: break
    area=collections.Counter()
    for t in range(len(T)): area[(O[t],CP[t])]+=L[ok][t]/2
    push={}; At=L[ok]/2
    gone=set(); cover=collections.defaultdict(float); npoly=collections.Counter(zip(O.tolist(),PO.tolist())); uvset={}
    level=[(p,q,A) for p,q,A in PAIRS if abs(d[p]-d[q])<.003 and MA[p]==MA[q]]
    by=collections.defaultdict(list)
    for p,q,A in level: by[p].append((q,A)); by[q].append((p,A))
    # a face that lies wholly on others of the same material is a duplicate
    pol=collections.defaultdict(list)
    for t in range(len(T)): pol[(int(O[t]),int(PO[t]))].append(t)
    cand=sorted({(int(O[t]),int(PO[t])) for t in by},key=lambda k:sum(At[t] for t in pol[k])); dead=set(); lined=set()
    for k in cand:
        if fx(names[k[0]]) or bpy.data.objects[names[k[0]]].data.users>1: continue
        cov=sum(A for t in pol[k] for q,A in by.get(t,[]) if (int(O[q]),int(PO[q])) not in dead and (int(O[q]),int(PO[q]))!=k); tot=sum(At[t] for t in pol[k])
        if cov>=.985*tot: dead.add(k)
    for k in cand:
        if k in dead or k in lined or fx(names[k[0]]) or bpy.data.objects[names[k[0]]].data.users>1: continue
        o=sorted(((A,q) for t in pol[k] for q,A in by.get(t,[]) if (int(O[q]),int(PO[q])) not in dead and (int(O[q]),int(PO[q]))!=k and (int(O[q]),int(PO[q])) not in lined),reverse=True)
        if not o or (O[o[0][1]],CP[o[0][1]])!=(O[pol[k][0]],CP[pol[k][0]]): continue # other pieces get pushed instead
        q=o[0][1]; lined.add(k); me=bpy.data.objects[names[k[0]]].data; ul=me.uv_layers[0].data
        for t in pol[k]:
            for v in range(3): ul[int(LO[t][v])].uv=tuple(uvat(q,T[t][v]))
    print('ZF  duplicates',len(dead),'area %.1f'%sum(sum(At[t] for t in pol[k]) for k in dead),'lined up',len(lined))
    for p,q,A in PAIRS:
        if (int(O[p]),int(PO[p])) in dead or (int(O[q]),int(PO[q])) in dead: continue
        a,b=(p,q) if d[p]>=d[q] else (q,p)
        ka,kb=(O[a],CP[a]),(O[b],CP[b]); g=d[a]-d[b]
        if ka==kb: continue
        fa,fb=fx(names[O[a]]),fx(names[O[b]])
        if fa and fb: continue
        small=min(ka,kb,key=lambda k:(area[k],k)); mv=kb if fa else ka if fb else small
        nn=n[a]
        def key(m): return (names[m[0]],int(m[1]),tuple((np.round(nn,1)+0.).tolist()),round(float(d[a]),1))
        other=kb if mv==ka else ka
        if moved[key(mv)]>=.09 or (fb if mv==kb else fa):
            if (fb if other==kb else fa) or moved[key(other)]>=.09: continue
            mv=other
        if mv==ka: need=GAP-g
        elif g<.012 and not fa: need=GAP+g
        else: need=-(GAP-g)
        f=a if mv==ka else b; P=push.setdefault(mv,{}); dk=(tuple(np.round(n[f],3).tolist()),round(float(d[f]),3))
        if dk not in P or abs(P[dk][2])<abs(need): P[dk]=(n[f],float(d[f]),need,key(mv))
    for (oi,cp),P in push.items():
        o=bpy.data.objects[names[oi]]; me=o.data
        if me.users>1:
            v=np.zeros(3)
            for nn,dd,need,k in P.values():
                r=need-v@nn
                if r*need>0: v+=nn*r
                moved[k]+=abs(need)
            o.location=[o.location[k]+float(v[k]) for k in range(3)]; continue
        M4=np.array(o.matrix_world); M=M4[:3,:3]; co=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); W=co@M.T+M4[:3,3]; mine=CC[me.name]==cp; mv_=np.zeros_like(W)
        for nn,dd,need,k in P.values():
            on=mine&(np.abs(W@nn-dd)<.004); r=need-mv_[on]@nn; r=np.where(r*need>0,r,0); mv_[on]+=r[:,None]*nn; moved[k]+=abs(need); biggest[k]=max(biggest.get(k,0),float(np.linalg.norm(mv_,axis=1).max()))
        co+=np.linalg.solve(M,mv_.T).T; me.vertices.foreach_set('co',co.ravel()); me.update()
    drop=collections.defaultdict(set)
    for oi,po in dead: drop[names[oi]].add(po)
    import bmesh
    for nm,ps in drop.items():
        me=bpy.data.objects[nm].data; bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.faces[i] for i in ps],context='FACES'); bm.to_mesh(me); bm.free(); me.update(); CC.pop(me.name,None)
    bpy.context.view_layer.update()
for k in list(R)[:0]: pass
print('ZF faces moved',len(moved),'most',[(k,round(v,3)) for k,v in moved.most_common(4)],'furthest vertex',sorted(((round(v,3),k) for k,v in biggest.items()),reverse=True)[:4])
for e,r in sorted(R.items(),key=lambda t:-t[1][0])[:15]: print('ZF left',e,'%.2f'%r[0],r[1:])
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
