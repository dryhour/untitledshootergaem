"""Ace has no mouth: his `jaw` turns the lower half of his face plate (muzzle, its ribs, the filters, the cheek plates) as one stiff piece. Good for 0 to 10 degrees."""
import numpy as np, mouth
from lite import plug
S=3.483333
def weight(m,o,c,b):
    """agents.weight, but for his goggles and the band they sit on"""
    import agents
    if "Head" in o and c[1]>.02 and 5.35<c[2]<5.8: return 60      # the back of his neck
    if "Head" in o and c[1]<-.30 and 5.76<c[2]<5.97 or "Head" in o and m=="Dark" and 5.69<c[2]<6.05 and c[1]<-.1: return 220
    if 3.5<c[2]<4.15 and m in("Steel","Dark","Rubber") and "Hands" not in o and abs(c[0])<.6: return 3      # the pistons round his waist
    return agents.weight(m,o,c,b)
def mouthed(ao,agents):
    import bpy
    line=np.array([(-.084,-.41,5.60),(0,-.42,5.60),(.084,-.41,5.60)]); mouth.bones(ao,line); o=bpy.data.objects["PlayerBase_Head"]; me=o.data; P=mouth.coords(o); mn=[m.name.split(".")[0] for m in me.materials]; p=list(range(len(P)))
    def r(a):
        while p[a]!=a: p[a]=p[p[a]]; a=p[a]
        return a
    for e in me.edges: p[r(e.vertices[0])]=r(e.vertices[1])
    C={}; [C.setdefault(r(f.vertices[0]),[]).append(f) for f in me.polygons]; R=mouth.rows(o); n=0
    for L in C.values():
        vs=sorted({i for f in L for i in f.vertices}); q=P[vs]; lo,hi=q.min(0),q.max(0); m=mn[L[0].material_index]; c=(lo+hi)/2
        if m=="Web" and lo[2]>5.4 and lo[2]<5.45 and hi[1]<0:      # the chin strap gives
            w=1-mouth.ss(q[:,2],5.50,5.85)
        elif lo[2]>5.44 and c[2]<5.70 and hi[1]<.05 and c[1]<-.1 and not(m=="Rubber" and (len(L)==41 or len(L)==63)) and not m=="Web": w=np.ones(len(vs)); n+=len(L)      # (the microphone stays)
        else: continue
        for i,k in zip(vs,w):
            if k>.01: R[i]={**{b:x*(1-k) for b,x in R[i].items()},"jaw":float(k)}
    mouth.write(o,R); print("FIX jaw plate faces",n)
    plug(o,"Frame",[[(.285*k*np.sin(a),-.02-.345*k*np.cos(a),z) for a in np.linspace(-1.15,1.15,7)] for z,k in((5.56,.74),(5.70,.95),(5.86,1),(6.03,.93))],"head")
    plug(o,"Frame",[[(.25*k*np.sin(a),.02-.20*k*np.cos(a),z) for a in np.linspace(np.pi-1.2,np.pi+1.2,7)] for z,k in((5.40,.62),(5.60,.80),(5.72,.95),(5.98,1))],"head")
