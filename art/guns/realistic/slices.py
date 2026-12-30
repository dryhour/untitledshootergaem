"""Cross-sections of an old gun's part, off its measurements: python3 slices.py <gun> <part no> x|y <at> [at ...]
At each x (or y): where the left side (+z) and the right side (-z) are, as few points as follow it to .004 studs. Studs of the gun; '|' is a gap."""
import sys,os,json,re,numpy as np
from outline import dp
H=os.path.dirname(os.path.abspath(__file__)); key,i,ax=sys.argv[1],int(sys.argv[2]),sys.argv[3]
d=np.load(f'{H}/data/{key}.npz'); g=[g for g in json.load(open(H+'/data/inventory.json')) if re.sub(r'[^A-Za-z0-9]+','_',g['gun'])==key][0]; p=[p for p in g['parts'] if p['c']=='MeshPart'][i]; c,s=p['cf'][:3],p['s']
for t in map(float,sys.argv[4:]):
    print(f'{p["n"]} {ax}={t}')
    for k in ('+z','-z'):
        a=d[f'{i}{k}']*(1 if k=='+z' else -1)+c[2]; nv,nu=a.shape
        n=int((t-c[0]+s[0]/2)/s[0]*nu) if ax=='x' else int((t-c[1]+s[1]/2)/s[1]*nv)
        if not 0<=n<(nu if ax=='x' else nv): print('  outside'); break
        l=a[:,n] if ax=='x' else a[n]; m=len(l); q=c[1]-s[1]/2+(np.arange(m)+.5)/m*s[1] if ax=='x' else c[0]-s[0]/2+(np.arange(m)+.5)/m*s[0]; out=[]; r=[]
        for u,z in list(zip(q,l))+[(0,np.nan)]:
            if np.isnan(z):
                if len(r)>1: out.append(' '.join(f'({u:.3f},{z:.3f})' for u,z in dp(np.array(r),.004)))
                r=[]
            else: r.append((u,z))
        print('  '+('left ' if k=='+z' else 'right')+' '+' | '.join(out))
