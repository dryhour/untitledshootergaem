"""The Scan's outline (yellow, FFE14D, seen through walls) round everyone it caught, on the finished picture so that it stays pure.   blender -b --factory-startup --python ping.py -- picture.png masks.png out.png
masks.png: one of them in red, one in green, one in blue."""
import sys,numpy as np,OpenImageIO as oiio
def load(f): i=oiio.ImageInput.open(f); a=i.read_image("float"); i.close(); return a[...,:3]
def blur(a,s):
    r=int(s*3)+1; k=np.exp(-(np.arange(-r,r+1)/s)**2/2); k/=k.sum()
    for ax in(0,1): a=np.apply_along_axis(lambda v:np.convolve(np.pad(v,r),k,"valid"),ax,a)
    return a
p,m_,out=sys.argv[-3:]; a=load(p); M=load(m_); u=a.shape[1]/1920; Y=np.array((1,.882,.302)); G=np.array((1,.70,.10)); st=lambda x,lo,hi:np.clip((x-lo)/(hi-lo),0,1)
for i in range(3):
    m=st(M[...,i],.25,.75)
    if m.sum()<20: continue
    d=blur(m,5.4*u); line=st(d,.06,.20)*(1-st(m,.4,.8)); core=st(d,.20,.36)*(1-st(m,.4,.8)); far=1-m*.86      # just the outline: the light falls outward
    for s,k in((10,.8),(30,.7),(80,.45)): a=1-(1-np.clip(a,0,1))*(1-np.clip(blur(line,s*u)*far,0,1)[...,None]*k*G*1.5).clip(0,1)
    a=a*(1-line[...,None])+Y*line[...,None]; a=a+(np.array((1,.97,.72))-a)*core[...,None]*.75
o=oiio.ImageOutput.create(out); o.open(out,oiio.ImageSpec(a.shape[1],a.shape[0],3,"uint8")); o.write_image(np.ascontiguousarray(np.clip(a,0,1).astype(np.float32))); o.close(); print("PING done")
