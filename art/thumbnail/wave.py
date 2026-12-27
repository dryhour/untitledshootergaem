"""The Scan's wave as a volume: dust rolling along the ground, steep and billowing at the head (+X), thin behind.   python3 wave.py out.npz      (seconds; numpy only)
"dens" is the dust, "heat" how much of the scan's light is in it."""
import sys,numpy as np
SIZE=(26.,17.,9.); K=14; n=[int(v*K) for v in SIZE]; rg=np.random.default_rng(5); W=np.fft.rfftn(rg.standard_normal(n)); f=np.sqrt(sum(a**2 for a in np.meshgrid(np.fft.fftfreq(n[0])*K,np.fft.fftfreq(n[1])*K,np.fft.rfftfreq(n[2])*K,indexing="ij")))
def band(lo,hi,p): g=np.fft.irfftn(W*np.where((f>lo)&(f<hi),np.maximum(f,1e-6)**-p,0),n); return g/g.std()
big=band(.06,.45,1.6); puff=1-np.abs(band(.22,1.2,1.7))*.8; fine=1-np.abs(band(.8,4,1.7))*.8      # puffs: round tops, sharp folds
u,v,z=np.meshgrid(*[(np.arange(m)+.5)/m for m in n],indexing="ij"); u=u+.05*(1-(2*v-1)**2)-.04+.018*big      # the middle runs ahead
s=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1))
h=(.16+.50*s(.30,.80,u))*np.sqrt(np.clip((.955-u)/.11,0,1))*s(0,.22,u)*s(0,.16,v)*s(0,.16,1-v); body=h*(.72+.13*big+.42*puff+.20*fine)-z
dens=s(0,.085,body)*(.35+.65*s(.35,.85,u))*(.75+.35*fine); heat=dens*s(.55,.90,u)*np.clip(1-z/.30,0,1)**1.5
np.savez(sys.argv[1],dens=np.clip(dens,0,1.4).astype(np.float16),heat=np.clip(heat,0,1.4).astype(np.float16),size=np.array(SIZE)); print("wave",dens.shape,round(float(dens.mean()),3))
