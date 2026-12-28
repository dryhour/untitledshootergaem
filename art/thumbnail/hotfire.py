"""Ace's fire, after the render: brighter and with more contrast, and nothing else touched. The fine flames gain the most, the gaps go dark, soft blobs stay down.
   blender -b --factory-startup -t 2 --python hotfire.py -- raw.exr out.exr      (seconds; then grade.py)      Settings: G contrast,pivot; D fine and middle detail; E evens the top and the bottom out; UP gain; SM what a smooth blob gets of it; HOT cap; ORANGE; GAP how dark the gaps go, after grade.py.
   then the finished picture, with all but the fire from the one before:   ... --python hotfire.py -- back before.png graded.png out_mask.npy op_ace.png"""
import os,sys,numpy as np,OpenImageIO as oiio
from os.path import dirname,abspath
sys.path.insert(0,dirname(abspath(__file__))); from lensart import load,blur
E=lambda k,d:[float(v) for v in os.environ.get(k,d).split(",")]
def poly(H,W,P):      # corners in 1920 x 1080 pixels
    y,x=np.mgrid[0:H,0:W]*np.array(1920/W); r=np.zeros((H,W),bool)
    for (x0,y0),(x1,y1) in zip(P,P[1:]+P[:1]):
        if y0!=y1: r^=((y0>y)!=(y1>y))&(x<(x1-x0)*(y-y0)/(y1-y0)+x0)
    return r.astype(np.float32)
def small(a,s):      # a wide blur, worked out on a quarter of the size
    H,W=a.shape; b=a[:H//4*4,:W//4*4].reshape(H//4,4,W//4,4).mean((1,3)); b=blur(b,s/4); yi=np.clip((np.arange(H)-1.5)/4,0,H//4-1.001); xi=np.clip((np.arange(W)-1.5)/4,0,W//4-1.001); y0=yi.astype(int);x0=xi.astype(int); fy=(yi-y0)[:,None]; fx=(xi-x0)[None]
    return (b[y0][:,x0]*(1-fx)+b[y0][:,x0+1]*fx)*(1-fy)+(b[y0+1][:,x0]*(1-fx)+b[y0+1][:,x0+1]*fx)*fy
def whole(c):      # him only, not single dark specks: grown from the middle of the big parts
    r=blur(c.astype(np.float32),5)>.97
    for _ in range(260):
        q=r.copy(); q[1:]|=r[:-1]; q[:-1]|=r[1:]; q[:,1:]|=r[:,:-1]; q[:,:-1]|=r[:,1:]; q&=c
        if (q==r).all(): break
        r=q
    return r
def mask(a,n):
    k=lambda e:next(i for i,c in enumerate(n) if c.endswith(e)); c=a[...,[k("Combined."+x) for x in "RGB"]]; H,W=c.shape[:2]
    m=a[...,k("Mist.Z")]; core=whole(m<.004); core&=blur(core.astype(np.float32),2.2)>.5; near=core.copy(); far=m.copy()      # he and all he holds are nearer than the mist begins: 0 there, and at his edges a part of what is behind
    for ax in(0,1): near=np.any([np.roll(near,s,ax) for s in range(-2,3)],0); far=np.max([np.roll(far,s,ax) for s in range(-3,4)],0)
    away=np.where(near,np.clip((m-.002)/np.maximum(far*.9-.002,1e-3),0,1),1)*(~core); thin=near&(far<.02); away=np.where(thin,1-blur(core.astype(np.float32),.8),away)      # low down the flames are so thick and near that the mist says little: a plain soft edge
    area=poly(H,W,[(150,-60),(1215,-60),(1222,470),(1420,500),(1432,800),(1432,1140),(-60,1140),(-60,560),(150,470)]); area=blur(area,9*W/1920)
    sky=np.clip((blur(c[...,2],2)*1.05-blur(c[...,0],2)*.62)/.05,0,1)      # blue wins: evening sky
    return c,k,(away*area*(1-sky)).astype(np.float32),away
def back(old,new,M,out):
    """the finished picture: the new fire, and all the rest from the old one, so that no glow lies over him"""
    a,_=load(old); b,_=load(new); a,b=a[...,:3],b[...,:3]; m=M[...,None]; l=b@np.array((.2126,.7152,.0722),np.float32); dk,pw=E("GAP",".36,1.0"); b=b*(np.clip(l/dk,.02,1)**pw)[...,None]; r=np.ascontiguousarray((a*(1-m)+b*m).astype(np.float32)); o=oiio.ImageOutput.create(out); o.open(out,oiio.ImageSpec(r.shape[1],r.shape[0],3,"uint8")); o.write_image(r); o.close()
if __name__=="__main__" and sys.argv[-5]=="back": back(sys.argv[-4],sys.argv[-3],np.load(sys.argv[-2]),sys.argv[-1])
elif __name__=="__main__":
    src,out=sys.argv[-2:]; a,n=load(src); a=a.copy(); c,k,M,away=mask(a,n); lum=lambda v:v@np.array((.30,.59,.11)); g,pv=E("G","1.55,.42"); d,d2=E("D",".65,.5"); F=E("F",".05,.16"); SM=E("SM",".40")[0]; ev=E("E","1.0")[0]; up=E("UP",".86")[0]; lo=E("LOW",".03")[0]
    L=np.maximum(lum(c),1e-4); lg=np.log(L); w=M+1e-3; near=np.exp(blur(lg*w,7)/blur(w,7)); wide=np.exp(small(lg*w,70)/small(w,70))      # his dark shape does not count
    mid=np.exp(small(lg*w,22)/small(w,22)); fine=small(np.abs(lg-np.log(near))*w,14)/small(w,14); fine=np.clip((fine-F[0])/(F[1]-F[0]),0,1); fine=fine*fine*(3-2*fine)      # how much is drawn here: 0 in a smooth blob, 1 among fine tongues
    new=pv*(L/pv)**g*np.clip(L/near,.25,3)**d*np.clip(L/mid,.25,3)**d2*np.clip(pv/wide,.15,3)**ev*up*(SM+(1-SM)*fine); new*=np.clip((L-lo*.3)/(lo*1.7),.12,1)
    hc,hs=E('HOT','1.3,.45'); new=np.where(new>hc,hc+(new-hc)/(1+np.maximum(new-hc,0)*hs),new)      # the hottest keep their drawing
    f=(new/L)[...,None]; r=c*f; o_=E('ORANGE','.22')[0]*np.exp(-(np.log(np.maximum(new,1e-4)/.55)/.75)**2); r[...,1]*=1-o_; r[...,0]*=1+o_*.35      # the middle tones stay orange, only the cores go yellow and white
    a[...,[k("Combined."+x) for x in "RGB"]]=c*(1-M[...,None])+r*M[...,None]
    H,W=L.shape; q=oiio.ImageSpec(W,H,len(n),"half"); q.channelnames=n; o=oiio.ImageOutput.create(out); o.open(out,q); o.write_image(np.ascontiguousarray(a.astype(np.float32))); o.close()
    np.save(os.path.splitext(out)[0]+"_mask.npy",M); print("RAW fire percentiles 5 25 50 75 95",np.round(np.percentile(L[M>.9],(5,25,50,75,95)),3),"->",np.round(np.percentile(new[M>.9],(5,25,50,75,95)),3))
