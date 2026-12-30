"""Pictures of a gun's measurements: python3 oldview.py <gun file name> <out folder>. Shaded relief of each part from its sides, 6 pixels to .01 stud, with a grid in studs from the gun's middle."""
import sys,os,json,numpy as np
from PIL import Image,ImageDraw
H=os.path.dirname(os.path.abspath(__file__)); inv={g['gun']:g for g in json.load(open(H+'/data/inventory.json'))}
def shade(a,step=.01):
    f=np.nan_to_num(a,nan=np.nanmin(a)-.1); gy,gx=np.gradient(f,step); n=np.stack([-gx,-gy,np.ones_like(f)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
    L=np.array([-.45,.6,.66]); s=np.clip((n@L),0,1)*.75+.2; return np.where(np.isnan(a),1.,s)
if __name__=='__main__':
    key,out=sys.argv[1:3]; os.makedirs(out,exist_ok=True); d=np.load(f'{H}/data/{key}.npz'); 
    for i,n in enumerate(d['names']):
        rows=[]
        for k in ('+z','-z','+y','-y','+x','-x'):
            a=d[f'{i}{k}']; s=Image.fromarray((shade(a)[::-1]*255).astype('uint8')); K=min(6,1500//max(a.shape)); K=max(K,3); s=s.resize((a.shape[1]*K,a.shape[0]*K),Image.NEAREST); g=ImageDraw.Draw(s)
            u0=-a.shape[1]*.005; v0=-a.shape[0]*.005
            for t in np.arange(-3,3.01,.1):
                x=(t-u0)/.01*K; y=s.height-(t-v0)/.01*K
                if 0<=x<s.width: g.line([(x,0),(x,6 if round(t*10)%5 else 14)],fill=0); g.text((x+1,0),f'{t:.1f}',fill=0)
                if 0<=y<s.height: g.line([(0,y),(6,y)],fill=0); g.text((8,y-5),f'{t:.1f}',fill=0)
            rows.append((k,s))
        def col(R): W=max(s.width for _,s in R); H_=sum(s.height+18 for _,s in R); im=Image.new('L',(W,H_),235); y=0; dr=ImageDraw.Draw(im); [ (dr.text((2,y+3),f'{n} {k}',fill=0),im.paste(s,(0,y+16))) or None for (k,s),y in zip(R,np.cumsum([0]+[s.height+18 for _,s in R])) ]; return im
        c=[col(rows[:4]),col(rows[4:])]; im=Image.new('L',(c[0].width+c[1].width+20,max(c[0].height,c[1].height)),235); im.paste(c[0],(0,0)); im.paste(c[1],(c[0].width+20,0)); im.save(f'{out}/{i:02d}.png'); print(i,n,im.size)
