"""Puts a part that was rendered again (CROP="x0,x1,y0,y1") into the whole raw picture, soft at its edges.   blender -b --factory-startup --python patch.py -- whole.exr part.exr x0,x1,y0,y1 out.exr"""
import sys,numpy as np,OpenImageIO as oiio
from os.path import dirname,abspath
sys.path.insert(0,dirname(abspath(__file__))); from lensart import load
w,p,box,out=sys.argv[-4:]; a,n=load(w); b,k=load(p); assert n==k; H,W=a.shape[:2]; x0,x1,y0,y1=[float(v) for v in box.split(",")]; y,x=np.mgrid[0:H,0:W]; e=np.minimum.reduce((x-x0*W-3,x1*W-3-x,y-(1-y1)*H-3,(1-y0)*H-3-y)); f=np.clip(e/24,0,1)[...,None]
d=np.abs(a-b)[...,:3][(e>0)&(e<24)]; print("through the seam: median difference",round(float(np.median(d)),4)); a=a*(1-f)+b*f; s=oiio.ImageSpec(W,H,len(n),"half"); s.channelnames=n; o=oiio.ImageOutput.create(out); o.open(out,s); o.write_image(np.ascontiguousarray(a.astype(np.float32))); o.close()
