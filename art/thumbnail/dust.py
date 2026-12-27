"""Dust thrown off the ground by a shock: streaks of it shot upward, softer the higher they get, hanging haze round them; repeats from left to right.   python3 dust.py out.npz seed      (seconds) flames.py draws it"""
import sys,numpy as np
from scipy.ndimage import map_coordinates as mc,gaussian_filter as gf
out,seed=sys.argv[1],int(sys.argv[2]); W,H,nx,nz=3.2,1.5,1024,480; rg=np.random.default_rng(seed); x,z=np.meshgrid(np.arange(nx)*W/nx,(np.arange(nz)+.5)*H/nz,indexing="ij"); F=np.hypot(*np.meshgrid(np.fft.fftfreq(nx,W/nx),np.fft.rfftfreq(nz*2,H/nz),indexing="ij"))
def fbm(lo,hi,p): g=np.fft.irfft2(np.fft.rfft2(rg.standard_normal((nx,nz*2)))*np.where((F>lo)&(F<hi),np.maximum(F,1e-6)**-p,0),s=(nx,nz*2)); return g/g.std()
def at(a,px,pz): return mc(a,((px%W)/W*nx,(pz%(2*H))/H*nz),order=1,mode="grid-wrap")
a,b,c,d,e=fbm(.3,3,1.8),fbm(1.2,14,1.9),fbm(1.2,14,1.9),fbm(2,120,1.55),fbm(4,160,1.35)
top=(.34+.17*a[:,:1]+.05*b[:,:1]).clip(.10,.95); lean=.35*c[:,:1]*.2; px=x+z*lean+.035*b[:,:nz]*(.3+z); pz=z+.05*c[:,:nz]
rays=at(d,px,pz*.22+.3); fine=at(e,px+.02*c[:,:nz],pz*.45); puff=at(d,px*.8+.7,pz*.8); y=z/top
dens=np.clip(1-y,0,1)**1.35*(np.exp(-z/.10)*.9+.52+.34*rays*np.clip(1.2-y,0,1)+.26*puff+.16*fine)+.10*np.exp(-(z/.38)**2)*(1+.6*puff); dens=np.clip(dens,0,None)
k=gf(dens,6,mode="wrap"); light=np.clip(.62+.9*(k-np.roll(np.roll(k,-14,1),10,0))/(k+.12)+.16*puff+.12*fine-.25*np.exp(-z/.12),.06,1.25)
np.savez_compressed(out,hot=light.T[::-1].astype(np.float16),soot=dens.T[::-1].astype(np.float16),size=(W,H)); print("dust",dens.shape,round(float(dens.max()),2))
