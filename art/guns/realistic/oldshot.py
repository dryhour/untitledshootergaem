"""python3 oldshot.py <out.png> <gun file name> ...: pictures of old guns out of their measurements, left side and right side, one colour a part, with a grid of .1 studs along the edge (x under, y at the left; the right side runs the other way)"""
import sys,numpy as np; from PIL import Image,ImageDraw; from auto import Old
C=[(235,120,100),(120,190,110),(110,150,235),(235,190,80),(190,120,215),(90,200,205),(225,130,175),(165,150,120),(150,215,160),(210,210,120),(140,140,190),(240,160,130)]
def shot(key,W=1500):
    o=Old(key); lo=np.min([np.array(o.box(i)[0])-np.array(o.box(i)[1])/2 for i in range(len(o.p))],0)-.05; hi=np.max([np.array(o.box(i)[0])+np.array(o.box(i)[1])/2 for i in range(len(o.p))],0)+.05; k=min(W/(hi[0]-lo[0]),700); w,h=int((hi[0]-lo[0])*k),int((hi[1]-lo[1])*k); out=[]
    for s,g in (('+z',1),('-z',-1)):
        Z=np.full((h,w),-9.); I=np.zeros((h,w),int)-1; X=lo[0]+(np.arange(w)+.5)/k; Y=hi[1]-(np.arange(h)+.5)/k
        for i in range(len(o.p)):
            if o.p[i]['cf'][3]<.9 and o.p[i]['cf'][3]>-.9: continue
            a=o.m(i,s); c,z=o.box(i); nv,nu=a.shape; u=((X-c[0])/z[0]+.5)*nu; v=((Y-c[1])/z[1]+.5)*nv; q=np.full((h,w),np.nan); U=(u>=0)&(u<nu); V=(v>=0)&(v<nv); q[np.ix_(V,U)]=a[np.ix_(v[V].astype(int),u[U].astype(int))]+g*c[2]
            m=~np.isnan(q)&(q>Z); Z[m]=q[m]; I[m]=i
        n=max(1,int(k*.012)); dy=(np.roll(Z,n,0)-np.roll(Z,-n,0))/(2*n/k); dx=(np.roll(Z,-n,1)-np.roll(Z,n,1))/(2*n/k); l=np.clip(.8-.35*np.clip(dy,-1.2,1.2)-.18*np.clip(dx,-1.2,1.2),.25,1.25); P=np.full((h,w,3),240.); m=I>=0; P[m]=np.array(C*3,float)[I[m]]*l[m][:,None]
        if g<0: P=P[:,::-1]
        im=Image.fromarray(np.clip(P,0,255).astype('u1')); d=ImageDraw.Draw(im)
        for t in np.arange(np.ceil(lo[0]*10),hi[0]*10): x=(t/10-lo[0])*k; x=w-x if g<0 else x; big=t%5==0; d.line([(x,h),(x,h-(16 if big else 6))],fill=(0,0,0)); big and d.text((x+2,h-14),f'{t/10:.1f}',fill=(0,0,0))
        for t in np.arange(np.ceil(lo[1]*10),hi[1]*10): y=(hi[1]-t/10)*k; big=t%5==0; d.line([(0,y),(16 if big else 6,y)],fill=(0,0,0)); big and d.text((2,y+1),f'{t/10:.1f}',fill=(0,0,0))
        out.append(im)
    return out
if __name__=='__main__':
    K=sys.argv[2:]; R=[]
    for key in K:
        a,b=shot(key); a.save(f'data/photos/{key}_l.png'); b.save(f'data/photos/{key}_r.png'); r=b.width/b.height
        if r<2.2: q=Image.new('RGB',(a.width*2,a.height)); q.paste(a,(0,0)); q.paste(b,(a.width,0))
        else: q=Image.new('RGB',(a.width,a.height*2)); q.paste(a,(0,0)); q.paste(b,(0,a.height))
        R.append(q.resize((1500,int(q.height*1500/q.width))))
    O=Image.new('RGB',(1500,sum(i.height for i in R)),'white'); y=0
    for i in R: O.paste(i,(0,y)); y+=i.height
    O.save(sys.argv[1])
