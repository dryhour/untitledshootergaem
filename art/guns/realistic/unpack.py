"""Puts the slices of a gun's measurements (measure.luau, saved by the Studio tool as text files) together: data/<gun>.npz.
   python3 unpack.py <folder with the tool results>"""
import sys,os,re,json,base64,subprocess,numpy as np
D=os.path.dirname(os.path.abspath(__file__))+'/data/'; got={}
for f in sorted(os.listdir(sys.argv[1])):
    t=open(os.path.join(sys.argv[1],f),errors='ignore').read() if f.endswith('.txt') else ''
    m=re.match(r'\s*SLICE\|(.*?)\|(\d+)\|',t)
    if m: got.setdefault(m[1],{})[int(m[2])]=t[m.end():][:90000].strip()      # slices are 90000 long
for gun,s in got.items():
    try: parts=json.loads(''.join(s[k] for k in sorted(s)))
    except Exception as e: print(gun,'not whole',e); continue
    o={'names':np.array([p['n'] for p in parts]),'ids':np.array([p['id'] for p in parts]),'sizes':np.array([p['s'] for p in parts])}
    for i,p in enumerate(parts):
        for k,(nu,nv,b) in p['maps'].items():
            raw=subprocess.run(['zstd','-dc'],input=base64.b64decode(b),capture_output=True).stdout
            a=np.frombuffer(raw,'<u2').reshape(nv,nu).astype(float); w='xyz'.index(k[1]); a=np.where(a>0,((a-1)/4000-.5)*p['s'][w],np.nan)
            o[f'{i}{k}']=a.astype('f4')      # how far out along that direction the surface is from the part's middle (studs); [v,u]
    np.savez_compressed(D+re.sub(r'[^A-Za-z0-9]+','_',gun)+'.npz',**o); print(gun,len(parts))
