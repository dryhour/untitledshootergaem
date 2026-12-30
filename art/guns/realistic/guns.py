"""blender -b -P guns.py -- <folder with the built .blend files> [gun ..]: puts guns together from shared parts (one mesh for every gun that used the same old mesh), each at its old place. Saves <folder>/<gun>.blend and _mesh.npz."""
import bpy,sys,os,json,re,numpy as np; from mathutils import Vector as V
H=os.path.dirname(os.path.abspath(__file__)); a=sys.argv[sys.argv.index('--')+1:]; inv={g['gun']:g for g in json.load(open(H+'/data/inventory.json'))}
# old mesh number: (file, part)
LIB={'4687713629':('m4','M4 STD Grip'),'4687702444':('m4','30rd 5.56x45 NATO STD Magazine'),'4676209826':('m4','Release'),'4687704359':('m4','Stock'),'4676212875':('m4','Switch'),'4676208387':('m4','Catch'),'4691143510':('m4','Part'),'4676192984':('m4','Charging Handle'),'4691187535':('m4','M4 Railed Handguard'),'4676196012':('m4','Bolt'),'4691583051':('m4','Carry Handle'),'4687714979':('m4','Barrel'),'4687740987':('m4','Front Sight'),
 '4691178917':('ar','Carry Handle'),'4687731726':('ar','Handguard'),'4515386485':('ar','Magazine'),'4676205337':('ar','Part XR177'),'4676218789':('ar','Trigger'),'4676214442':('ar','Screws'),'4676204374':('ar','20rd 5.56x45 NATO STD Magazine'),'4676192317':('ar','Part M16'),'4676194526':('ar','Unfinished'),
 '4545664251':('colt','Hammer'),'4545663362':('colt','Trigger'),'4545657537':('colt','Frame'),'4545658051':('colt','Slide'),'4545660313':('colt','Constant'),'4545661781':('colt','Wood'),'4545668154':('colt','Magazine'),'4666680700':('colt','Trigger PX'),'4820885955':('colt','Slide Ace'),'4820887296':('colt','Constant Ace'),'4357277365':('colt','Trigger Ace'),
 '4900681266':('scar','Sight Base'),'4900680737':('scar','Sight Post'),'4900676180':('scar','Front Sight'),'4900668147':('scar','Grip'),'4900666213':('scar','Bolt'),'4900665576':('scar','Stock End'),'4900663094':('scar','Part'),'4900669870':('scar','Barrel'),'4900671804':('scar','Release Rig'),'4900673934':('scar','Constant'),'4900677893':('scar','Catch Rig'),
 '4900701001':('scar','Constant H'),'4900686620':('scar','Part H'),'4900694264':('scar','Bolt H'),'4900712114':('scar','Magazine H')}
SIZED={'4900665576'}      # meshes the old guns used in more than one size
GUNS={'c8':'C8-Tactical','police':'Klobb POLICE M4-A1','xr177':'Klobb XR177','m16':'Klobb M-16-A1','m1911':'Klobb M1911','px9109':'Hawk & Little PX9109L','aceshot':'AceShot .45','scarl':'Forge Tac SCAR L','scarh':'Forge Tac SCAR H'}
looks=json.load(open(H+'/looks.json'))
for key in a[1:] or GUNS:
    g=inv[GUNS[key]]; bpy.ops.wm.read_factory_settings(use_empty=True); have={}; out={}; tot=0
    for f in {LIB[str(p['id'])][0] for p in g['parts'] if p['c']=='MeshPart'}:
        with bpy.data.libraries.load(f'{a[0]}/{f}.blend') as (s,d): d.objects=list(s.objects); names=list(s.objects)
        for n,o in zip(names,d.objects): have[f,n]=o
    for p in g['parts']:
        if p['c']!='MeshPart': continue
        o=have[LIB[str(p['id'])]].copy(); bpy.context.scene.collection.objects.link(o); vs=o.data.vertices; lo=V([min(v.co[i] for v in vs) for i in range(3)]); hi=V([max(v.co[i] for v in vs) for i in range(3)])
        x,y,z=p['cf'][:3]; nm=p['n'] if p['n']+'|v' not in out else p['n']+' 2'
        if str(p['id']) in SIZED:
            o.data=o.data.copy(); vs=o.data.vertices; k=V((p['s'][0]/(hi.x-lo.x),p['s'][2]/(hi.y-lo.y),p['s'][1]/(hi.z-lo.z)))
            for v in vs: v.co=V((v.co.x*k.x,v.co.y*k.y,v.co.z*k.z))
            lo=V((lo.x*k.x,lo.y*k.y,lo.z*k.z)); hi=V((hi.x*k.x,hi.y*k.y,hi.z*k.z))
        o.location=V((x,-z,y))-(lo+hi)/2; s=np.array([hi.x-lo.x,hi.z-lo.z,hi.y-lo.y]); e=np.abs(s-p['s']).max(); o['part']=nm; tot+=len(o.data.polygons)
        out[nm+'|v']=np.array([(v.co.x+o.location.x,v.co.z+o.location.z,-(v.co.y+o.location.y)) for v in vs]); out[nm+'|f']=np.array([q.vertices[:] for q in o.data.polygons])
        if e>.002: print(f"   {p['n']}: size differs by {e:.4f}")
    for o in list(bpy.data.objects):
        if not o.users_collection: bpy.data.objects.remove(o)
    for o in bpy.data.objects: o.name='~'
    for o in bpy.data.objects: o.name=o['part']
    np.savez_compressed(f'{a[0]}/{key}_mesh.npz',**out); bpy.ops.wm.save_as_mainfile(filepath=f'{a[0]}/{key}.blend'); print(f"{GUNS[key]}: {len(bpy.data.objects)} parts, {tot} triangles (limit 6000){'' if tot<=6000 else '  TOO MANY'}")
