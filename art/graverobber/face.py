"""Her own face on the woman's shared head: the source body's East Asian share of the blend turned up (only the head's part of it is used), then small touches by hand.
The eyes stay where the skeleton has them."""
import os,numpy as np; from mathutils.kdtree import KDTree
H=os.path.dirname(os.path.abspath(__file__)); SRC=H+"/../character/source/"
def raw():
    V=np.array([[float(x) for x in l.split()[1:4]] for l in open(SRC+"base.obj") if l.startswith("v ")]); T={}
    for n in("caucasian","asian","african"):
        d=np.zeros_like(V)
        for l in open(SRC+f"female/{n}-female-young.target"):
            if l.strip() and l[0]!="#": i,*p=l.split(); d[int(i)]=[float(x) for x in p]
        T[n]=d
    V=V+sum(T.values())/3; own=T["asian"]-sum(T.values())/3
    for n,w in(("universal-female-young-averagemuscle-averageweight",.6),("universal-female-young-maxmuscle-averageweight",.4),("female-young-averagemuscle-averageweight-idealproportions",.6)):
        for l in open(SRC+f"female/{n}.target"):
            if l.strip() and l[0]!="#": i,*p=l.split(); V[int(i)]+=w*np.array([float(x) for x in p])
    sw=lambda A:np.stack([A[:,0],-A[:,2],A[:,1]],1)*.1; return sw(V),sw(own)
def asian(c,amount=1.):
    """-> how far each head vertex (studs) moves"""
    V,D=raw(); D-=np.array([0,1,0])*0; k=(V[:,2]>.53)&(abs(V[:,0])<.12); V,D=V[k],D[k]; e0=np.array((.02844,-.10975,.6737)); e1=np.array((.10623,-.3955,5.8784)); s=e1[0]/e0[0]; A=np.eye(3)*s; t=e1-A@e0; t[0]=0
    q=c[(c[:,2]>5.45)&(c[:,1]<.1)]
    for it in range(25):      # settle the source head onto the game's: nearest points, an affine fit
        P=V@A.T+t; T=KDTree(len(P)); [T.insert(p,i) for i,p in enumerate(P)]; T.balance(); j=np.array([T.find(p)[1] for p in q]); X=np.hstack([V[j],np.ones((len(j),1))]); w=np.linalg.lstsq(X,q,rcond=None)[0]; A=w[:3].T; t=w[3]; A[0,1]=A[0,2]=A[1,0]=A[2,0]=0; t[0]=0
    P=V@A.T+t; print("FACE fit",np.round(np.diag(A),2),"off",round(float(np.median(np.linalg.norm(P[j]-q,axis=1))),4)); M=D@A.T
    T=KDTree(len(P)); [T.insert(p,i) for i,p in enumerate(P)]; T.balance(); out=np.zeros_like(c)
    for i,p in enumerate(c):
        n=T.find_n(p,8); w=np.array([1/(d+.004)**2 for *_,d in n]); out[i]=(M[[j for _,j,_ in n]]*w[:,None]).sum(0)/w.sum()
    k=(c[:,2]>5.45)&(c[:,1]<.15); X=np.hstack([c,np.ones((len(c),1))]); out-=X@np.linalg.lstsq(X[k],out[k],rcond=None)[0]      # (shorter people: the whole head sits lower there)
    # what the eyes would move by is taken off again round them, so that the lids stay on the eyeballs
    el=np.linalg.norm(c-e1,axis=1).argsort()[:40]; er=np.linalg.norm(c-e1*(-1,1,1),axis=1).argsort()[:40]
    for ids,ctr in((el,e1),(er,e1*(-1,1,1))): g=np.exp(-(np.linalg.norm((c-ctr)/(.085,.12,.07),axis=1))**2); out-=g[:,None]*out[ids].mean(0)
    f=np.clip((c[:,2]-5.42)/.10,0,1)*np.clip((.10-c[:,1])/.15,0,1); return out*(f*amount)[:,None]
def shape(o):
    me=o.data; c=np.array([v.co[:] for v in me.vertices]); d=asian(c,1.0); print("FACE asian moves up to",np.round(abs(d).max(0),3)); c+=d
    sx=np.sign(c[:,0]); ax=np.abs(c[:,0]); A=lambda q,s:np.exp(-(((np.stack([ax,c[:,1],c[:,2]],1)-np.array(q))/np.array(s))**2).sum(1)); d=np.zeros_like(c)
    # the lids: a low, smooth fold; the outer corner a touch up, the inner corner drawn down and in
    r=np.stack([ax-.1062,c[:,2]-5.8784],1); up=A((.106,-.455,5.902),(.050,.05,.016)); d[:,2]-=.0075*up; d[:,1]-=.0025*up
    lo=A((.106,-.450,5.856),(.050,.05,.012)); d[:,2]+=.0022*lo; d[:,1]-=.003*lo
    d[:,2]+=.0055*A((.158,-.425,5.880),(.020,.05,.022)); inn=A((.056,-.455,5.876),(.016,.04,.018)); d[:,2]-=.0050*inn; d[:,1]-=.003*inn
    puff=A((.108,-.45,5.925),(.055,.06,.020)); d[:,1]-=.007*puff
    ch=A((.175,-.38,5.755),(.07,.09,.055)); d[:,0]+=sx*.008*ch; d[:,1]-=.006*ch
    jw=A((.17,-.33,5.52),(.08,.14,.07)); d[:,0]-=sx*.010*jw
    lip=np.exp(-((ax/.085)**2+((c[:,2]-5.600)/.035)**2+((c[:,1]+.50)/.07)**2)); d[:,0]-=sx*.10*ax*lip      # a smaller mouth
    c+=d; me.vertices.foreach_set("co",c.ravel()); me.update()
