"""blender -b -P sightline.py -- <blend> : looks along the irons as the game does (GunModels' Irons, as shares of the gun's box) and names every part the line goes through. The front post itself may be touched."""
import bpy,sys,os,re,json; from mathutils import Vector as V; from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index('--')+1:]; H=os.path.dirname(os.path.abspath(__file__)); G={'m4':'Klobb M4-A1 TACTICAL','c8':'C8-Tactical','police':'Klobb POLICE M4-A1','xr177':'Klobb XR177','m16':'Klobb M-16-A1','m1911':'Klobb M1911','px9109':'Hawk & Little PX9109L','aceshot':'AceShot .45','scarl':'Forge Tac SCAR L','scarh':'Forge Tac SCAR H','kalash':'Kalash-200','mp5':'Charlie and Satina MP-5','e22':'E22','awper':'AWPer','usp':'Charlie and Satina USP .45','hipower':'Bloxxing Hi-Power','p226':'Hawk & Little P226'}
RG=json.load(open(H+'/guns.json')); G.update({k:v['gun'] for k,v in RG.items()})
src=open(H+'/../../../src/ReplicatedStorage/Shared/GunModels.luau').read(); inv={g['gun']:g for g in json.load(open(H+'/data/inventory.json'))}
for f in a:
    k=os.path.basename(f)[:-6]; n=G[k]; m=re.search(r'\["'+re.escape(n)+r'"\] = \{.*?Irons = \{ \{ ([\d.]+), ([\d.]+) \}, \{ ([\d.]+), ([\d.]+) \} \}',src); ps=[p for p in inv[n]['parts'] if p['c']=='MeshPart']
    lo=[min(p['cf'][i]-p['s'][i]/2 for p in ps) for i in range(3)]; hi=[max(p['cf'][i]+p['s'][i]/2 for p in ps) for i in range(3)]; u=[float(x) for x in m.groups()]; z=(([p for p in ps if p['n'] in('Barrel','Trigger')] or [p for p in ps if p['n']=={'Charlie and Satina USP .45':'Muzzle','E22':'Magazine','AWPer':'Constant'}.get(n,'Part')])[0]['cf'][2]) if 'z' not in RG.get(k,{}) else RG[k]['z']
    at=lambda s,t:V((lo[0]+(hi[0]-lo[0])*s,-z,lo[1]+(hi[1]-lo[1])*t)); A,B=at(*u[:2]),at(*u[2:]); d=(B-A).normalized(); bpy.ops.wm.open_mainfile(filepath=f); hit=[]
    for o in bpy.data.objects:
        t=BVHTree.FromPolygons([(v.co+o.location)[:] for v in o.data.vertices],[p.vertices[:] for p in o.data.polygons]); p=A-d*.25; far=(B-p).length+.1; q=p.copy()
        while True:
            h=t.ray_cast(q,d,far-(q-p).length)
            if h[0] is None: break
            hit.append(f"{o.name} at x {h[0].x:.2f}"); q=h[0]+d*1e-4
    print('SIGHT',n,f'rear {A.x:.2f},{A.z:.3f} front {B.x:.2f},{B.z:.3f}:',hit or 'clear')
