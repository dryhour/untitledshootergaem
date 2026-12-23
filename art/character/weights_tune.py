# run inside build_rig.py: smooth the ball joints, keep every finger to itself
def near(c,r0,r1):
    x=np.linalg.norm(P-np.array(c),axis=1); return np.clip((r1-x)/(r1-r0),0,1)
for s in ("_l","_r"):
    relax(W,near(J["upperarm"+s][0],.05,.14),14)
    relax(W,near(J["thigh"+s][0],.07,.16),8)
    relax(W,near(J["lowerarm"+s][0],.045,.09),14)
    relax(W,near(J["calf"+s][0],.05,.11),10)
    fi={f:[ix[f"{f}_0{k}{s}"] for k in "123"] for f in ("thumb","index","middle","ring","pinky")}
    tot=np.stack([W[:,v].sum(1) for v in fi.values()],1); top=tot.argmax(1)
    for n,(f,v) in enumerate(fi.items()):
        lose=np.where((top!=n)[:,None],W[:,v],0); keep=.25
        W[:,v]-=lose*(1-keep); W[:,ix["hand"+s]]+=lose.sum(1)*(1-keep)
mid=P[np.abs(P[:,0])<.004]; mid=mid[(mid[:,2]>.6)&(mid[:,2]<1.1)]; cr=mid[mid[:,2].argmin()]
relax(W,near(cr,.11,.21),220)
W/=W.sum(1,keepdims=True)
