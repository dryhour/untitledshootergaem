"""Draws a whole old gun from its measurements, from the left and the right: python3 old.py <gun file name> <out.png>. Small hollows are filled in (see measure.luau)."""
import sys,json,re,os,numpy as np; from PIL import Image; from oldview import shade
H=os.path.dirname(os.path.abspath(__file__)); key=sys.argv[1]; d=np.load(f'{H}/data/{key}.npz'); g=[g for g in json.load(open(H+'/data/inventory.json')) if re.sub(r'[^A-Za-z0-9]+','_',g['gun'])==key][0]; ps=[p for p in g['parts'] if p['c']=='MeshPart']
S=1500/(7.6 if "16_A1" in key else 6.5) if g["cat"]!="Pistols" else 560; W,HH=1500,(540 if g["cat"]!="Pistols" else 640); out=[]
for k,s in (('+z',1),('-z',-1)):
    im=np.full((HH,W,3),(175,180,184),float); z=np.full((HH,W),-9.)
    for i,p in enumerate(ps):
        a=d[f'{i}{k}']; c,q=p['cf'],p['s']; X=(np.arange(W)-W/2)/S; Y=(HH/2-np.arange(HH))/S; u=np.floor((X-c[0]+q[0]/2)/q[0]*a.shape[1]).astype(int); v=np.floor((Y-c[1]+q[1]/2)/q[1]*a.shape[0]).astype(int); U,V=np.meshgrid(u,v); ok=(U>=0)&(U<a.shape[1])&(V>=0)&(V<a.shape[0]); U,V=U.clip(0,a.shape[1]-1),V.clip(0,a.shape[0]-1)
        dep=np.where(ok,a[V,U],np.nan)+s*c[2]; m=ok&~np.isnan(dep)&(dep>z); z[m]=dep[m]; col=np.array([int(p['col'][j:j+2],16) for j in (0,2,4)]); im[m]=(shade(a)[V,U][m][:,None]*(col*.8+55)*1.15)
    out.append(im.clip(0,255).astype('uint8')[:, ::s])
Image.fromarray(np.concatenate(out)).save(sys.argv[2])
