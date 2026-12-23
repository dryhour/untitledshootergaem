"""Load the CC0 MakeHuman base body, blend a neutral athletic adult, return body-only arrays (Blender axes, metres)."""
import numpy as np, os, json, cfg
SRC=os.path.join(os.path.dirname(os.path.abspath(__file__)),"source")
MIX={"cau":1/3,"asi":1/3,"afr":1/3,"avg":0.55,"mus":0.45,"ideal":0.6}
U="-female-young"
if cfg.F: MIX={"female/caucasian"+U:1/3,"female/asian"+U:1/3,"female/african"+U:1/3,"female/universal"+U+"-averagemuscle-averageweight":.6,"female/universal"+U+"-maxmuscle-averageweight":.4,"female"+"/female-young-averagemuscle-averageweight-idealproportions":.6}
def target(n,N):
    d=np.zeros((N,3))
    for l in open(os.path.join(SRC,n+".target")):
        if l.strip() and l[0]!="#":
            p=l.split(); d[int(p[0])]=[float(x) for x in p[1:4]]
    return d
def load():
    V=[];VT=[];groups={};g=None
    for l in open(os.path.join(SRC,"base.obj")):
        if l.startswith("v "): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith("vt "): VT.append([float(x) for x in l.split()[1:3]])
        elif l.startswith("g "): g=l.split()[1]; groups.setdefault(g,[])
        elif l.startswith("f "):
            c=[tuple(int(i) for i in p.split("/")[:2]) for p in l.split()[1:]]
            groups[g].append(([a[0]-1 for a in c],[a[1]-1 for a in c]))
    V=np.array(V)
    for n,w in MIX.items(): V+=w*target(n,len(V))
    V=np.stack([V[:,0],-V[:,2],V[:,1]],1)*0.1      # decimetres, Y up -> metres, Z up, facing -Y
    return V,np.array(VT),groups
