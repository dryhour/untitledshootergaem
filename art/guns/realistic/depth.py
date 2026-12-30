"""How far out the old surface is, as a table: python3 depth.py <gun> <part number> <direction> <step in .01 studs>. Numbers are the gun's own x, y or z in hundredths of a stud."""
import sys,os,json,re,numpy as np
H=os.path.dirname(os.path.abspath(__file__)); key,i,k,st=sys.argv[1],int(sys.argv[2]),sys.argv[3],int(sys.argv[4])
d=np.load(f'{H}/data/{key}.npz'); g=[g for g in json.load(open(H+'/data/inventory.json')) if re.sub(r'[^A-Za-z0-9]+','_',g['gun'])==key][0]; p=[p for p in g['parts'] if p['c']=='MeshPart'][i]; c,s=p['cf'][:3],p['s']
a=d[f'{i}{k}']; w='xyz'.index(k[1]); u,v={'z':(0,1),'y':(0,2),'x':(2,1)}[k[1]]; q=(a*(1 if k[0]=='+' else -1)+c[w])*100; nv,nu=a.shape
U=[(x+.5)/nu*s[u]-s[u]/2+c[u] for x in range(nu)]; W=[(y+.5)/nv*s[v]-s[v]/2+c[v] for y in range(nv)]
print('       '+''.join(f'{U[x]*100:5.0f}' for x in range(st//2,nu,st)))
for y in range(nv-1-st//4,-1,-max(st//2,1)): print(f'{W[y]*100:6.0f} '+''.join('    .' if np.isnan(q[y,x]) else f'{q[y,x]:5.0f}' for x in range(st//2,nu,st)))
