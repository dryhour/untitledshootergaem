"""Compares a built gun with the old model's measurements: python3 check.py <gun file name> <mesh.npz>. For each part: outline from side, top and end (worst and usual distance between the two outlines, in studs) and the box."""
import sys,os,json,re,numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
H=os.path.dirname(os.path.abspath(__file__)); key=sys.argv[1]; d=np.load(f'{H}/data/{key}.npz'); m=np.load(sys.argv[2]); g=[g for g in json.load(open(H+'/data/inventory.json')) if re.sub(r'[^A-Za-z0-9]+','_',g['gun'])==key][0]; parts=[p for p in g['parts'] if p['c']=='MeshPart']; S=200; lo=np.array([-8,-3,-2]); tot=0
R=[g for g in json.load(open(H+'/guns.json')).values() if re.sub(r'[^A-Za-z0-9]+','_',g['gun'])==key and 'names' in g]
A=[None]*3; Bt=[None]*3
for i,p in enumerate(parts):
    n=R[0]['names'][i] if R else p['n'] if p['n'] not in [q['n'] for q in parts[:i]] else p['n']+' 2'
    if n+'|v' not in m: print(n,'IS MISSING'); continue
    v,f=m[n+'|v'],m[n+'|f']; tot+=len(f); c,s=np.array(p['cf'][:3]),np.array(p['s']); nl,nh=v.min(0),v.max(0); e=np.abs(np.r_[nl-(c-s/2),nh-(c+s/2)]).max(); r=[]
    for q,(a,b,k) in enumerate(((0,1,'+z'),(0,2,'+y'),(2,1,'+x'))):
        W,Hh=int(-lo[a]*2*S),int(-lo[b]*2*S); im=Image.new('1',(W,Hh)); dr=ImageDraw.Draw(im); P=(v[:,[a,b]]-lo[[a,b]])*S
        for t in f: dr.polygon([tuple(P[j]) for j in t],fill=1,outline=1)
        new=np.asarray(im); o=~np.isnan(d[f'{i}{k}']); o=o if p['cf'][3]>-.9 else o[:,::-1] if k!='+y' else o[::-1,::-1]; L=[int(round((c[j]-s[j]/2-lo[j])*S)) for j in (a,b)]; w,h=int(round(s[a]*S)),int(round(s[b]*S)); old=np.zeros_like(new); old[L[1]:L[1]+h,L[0]:L[0]+w]=np.asarray(Image.fromarray(o).resize((w,h),0))
        A[q]=new if A[q] is None else A[q]|new; Bt[q]=old if Bt[q] is None else Bt[q]|old
        if not old.any() or not new.any(): r.append('-'); continue
        E=lambda x:x&~nd.binary_erosion(x); dn=nd.distance_transform_edt(~E(new))[E(old)]/S; r.append(f'{dn.max():.3f}/{np.median(dn):.3f}')
    print(f'{n:32s} {len(f):5d} tris  box off by {e:.4f}   outline worst/usual: side {r[0]}  top {r[1]}  end {r[2]}')
for q,n in enumerate(('side','top','end')): print(f'whole gun, {n}: {100*(A[q]&Bt[q]).sum()/(A[q]|Bt[q]).sum():.1f}% of the outline area is shared')
print('TOTAL',tot,'(limit 6000)')
