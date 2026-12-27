"""What the eye sees in the scope: the magnified view, dark toward the rim, crosshair; and the same with her outlined in red."""
import bpy,os,numpy as np
import OpenImageIO as oiio
def load(f,names=None):
    i=oiio.ImageInput.open(f); s=i.spec(); a=i.read_image(format="float"); i.close(); a=np.asarray(a).reshape(s.height,s.width,-1); n=list(s.channelnames); return a,n
def rgb(f): a,n=load(f); k=[next(i for i,c in enumerate(n) if c.endswith("Combined."+x)) for x in "RGB"]; return a[...,k].copy()
def save(f,a): a=np.ascontiguousarray(a.astype(np.float32)); o=oiio.ImageOutput.create(f); o.open(f,oiio.ImageSpec(a.shape[1],a.shape[0],a.shape[2],"half")); o.write_image(a); o.close()
def blur(a,s):
    r=int(s*3); k=np.exp(-(np.arange(-r,r+1)/s)**2/2); k/=k.sum(); f=lambda v:np.convolve(np.pad(v,r,mode="edge"),k,"valid"); return np.apply_along_axis(f,0,np.apply_along_axis(f,1,a))
def make(D):
    a=rgb(D+"lens_raw.exr"); m,_=load(D+"mask.png"); m=m[...,3]; N=a.shape[0]; y,x=np.mgrid[0:N,0:N]/(N-1)*2-1; r=np.hypot(x,y); u=N/1000
    def finish(a):
        a=a*(1-np.clip((r-.80)/.20,0,1)**1.8*.93)[...,None]; line=np.zeros((N,N))
        def bar(d,w,on): nonlocal line; line=np.maximum(line,np.clip(w*u/2+.5-np.abs(d)*N/2,0,1)*on)
        # bold enough for a small picture: fine lines near the middle, posts farther out, three marks a side; the line up stops under her chin
        for p,q,end,post in((y,x,.56,.54),(y,-x,.56,.54),(x,y,.66,.64),(x,-y,.225,.62)):
            bar(p,10,(q>.070)&(q<end)); bar(p,28,q>post)
            for k in(.17,.30,.43):
                if k<end: bar(q-k,8,np.abs(p)<.036)
        return a*(1-line*.95)[...,None]      # the red sight itself is put on last, by holo()
    save(D+"lens_plain.exr",finish(a))
    b=np.clip(blur(m,5.5*u)*1.0,0,1); near=np.clip((blur(m,3.8*u)-.03)/.22,0,1); edge=near*(1-m); halo=np.clip(blur(m,16*u)*1.25,0,1)*(1-m)
    red=np.array((3.2,.045,.03)); h=a*(1-edge[...,None]*.96)+red*edge[...,None]+red*.42*halo[...,None]**1.4*(1-edge[...,None]); save(D+"lens_red.exr",finish(h)); print("LENS art done")
def merge(D,box):
    """main_red.exr was only rendered around the scope (box: x0,x1,y0,y1 as Blender counts them): the rest comes from main_plain.exr"""
    a,n=load(D+"main_plain.exr"); b,k=load(D+"main_red.exr"); assert n==k; a=a.copy(); H,W=a.shape[:2]; x0,x1,y0,y1=[int(v) for v in(box[0]*W+2,box[1]*W-2,(1-box[3])*H+2,(1-box[2])*H-2)]; a[y0:y1,x0:x1]=b[y0:y1,x0:x1]
    s=oiio.ImageSpec(W,H,len(n),"half"); s.channelnames=n; o=oiio.ImageOutput.create(D+"red_whole.exr"); o.open(D+"red_whole.exr",s); o.write_image(np.ascontiguousarray(a)); o.close()
def holo(f,out,cx,cy,style=None):
    """the holographic sight, on the finished picture so that its red stays pure: a thin circle with a small dot, both of light, and a soft glow. cx, cy: where, 0..1 from the left and the top"""
    R,wd,dt,gl,dim=[float(v) for v in(style or os.environ.get("HOLO","14.5,2.5,2.8,.42,.55")).split(",")]; i=oiio.ImageInput.open(f); s=i.spec(); a=np.asarray(i.read_image(format="float")).reshape(s.height,s.width,-1)[...,:3].copy(); i.close(); H,W=a.shape[:2]; u=W/1920
    y,x=np.mgrid[0:H,0:W]; r=np.hypot(x+.5-cx*W,y+.5-cy*H)/u; far=np.minimum(np.abs(r-R)-wd/2,r-dt); g=lambda d,w:np.exp(-(np.maximum(d,0)/w)**2)
    light=np.clip(.5-far*u,0,1)[...,None]; near=(g(far,2.6)*gl+g(far,13)*gl*.45)[...,None]; back=np.clip((R+9-r)/9,0,1)[...,None]*dim
    red=np.array((1,.035,.05)); hot=np.array((1,.10,.11)); a=a*(1-back); a=1-(1-a*(1-near*.55))*(1-red*near); a=a*(1-light)+hot*light
    a=np.ascontiguousarray(np.clip(a,0,1).astype(np.float32)); o=oiio.ImageOutput.create(out); o.open(out,oiio.ImageSpec(W,H,3,"uint8")); o.write_image(a); o.close(); print("HOLO done")
if __name__=="__main__":
    import sys; a=sys.argv[sys.argv.index("--")+1:]
    if a[0]=="holo": holo(a[1],a[2],float(a[3]),float(a[4]))
    else: merge(a[0],[float(v) for v in a[1].split(",")])
