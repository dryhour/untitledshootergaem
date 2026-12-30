"""What the tools need to know about a gun, said once in its own module: reg(globals(),'Makarova',names,moves={part:(direction,how far)},wrap={..},z=its middle plane).
names: the new parts' names in the order of the old gun's mesh parts in data/inventory.json. Fills BOX and writes guns.json, looks.json and moves.json."""
import json,os,re
H=os.path.dirname(os.path.abspath(__file__))
def put(f,key,v):      # two guns may be built at once: one writes at a time
    import fcntl
    with open(H+'/.lock','w') as L:
        fcntl.flock(L,fcntl.LOCK_EX); p=f'{H}/{f}.json'; d=json.load(open(p))
        if d.get(key)==v: return
        d[key]=v; open(p+'.new','w').write('{\n'+',\n'.join(json.dumps(k)+':'+json.dumps(w,separators=(',',':')) for k,w in d.items())+'\n}\n'); os.replace(p+'.new',p)
def reg(g,gun,names,moves={},wrap=(),z=0,borrowed={}):      # borrowed: parts that come out of another gun's file {name: that file}
    key=g['__name__']; P=[p for p in [q for q in json.load(open(H+'/data/inventory.json')) if q['gun']==gun][0]['parts'] if p['c']=='MeshPart']; assert len(P)==len(names),(len(P),len(names))
    g['BOX']={n:(tuple(p['cf'][:3]),tuple(p['s'])) for n,p in zip(names,P) if n}
    def turned(p): r=p['cf'][3:]; return [abs(sum(r[3*i+j]*p['s'][j] for j in range(3))) for i in range(3)] if abs(r[0])<.99 else p['s']
    lo=[min(p['cf'][i]-turned(p)[i]/2 for p in P) for i in range(3)]; hi=[max(p['cf'][i]+turned(p)[i]/2 for p in P) for i in range(3)]
    put('guns',key,{'gun':gun,'parts':{p['id']:n for n,p in zip(names,P) if n},'names':names,'wrap':sorted(wrap),'z':z,'wide':round((hi[0]-lo[0])*1.07,3),'tall':round((hi[1]-lo[1])/(hi[0]-lo[0]),3)}|({'borrowed':borrowed} if borrowed else {}))
    put('looks',key,{n:[p['var'],p['col']] for n,p in zip(names,P) if n}); put('moves',key,{n:{'dir':list(d),'far':f} for n,(d,f) in moves.items()})
