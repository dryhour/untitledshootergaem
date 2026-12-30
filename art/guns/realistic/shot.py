"""Pictures of a built gun: sh turn.sh look blender -b -P shot.py -- <file.blend> <out folder> <width> <view,view..>
Views: left right front34 rear34 top under first (as held), and near:<x>,<y>,<side> for a close look. EEVEE, with the game's own gun surfaces from the main checkout."""
import bpy,sys,math,os
from mathutils import Vector as V
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]); out=a[1]; W=int(a[2]); views=a[3].split(';'); wire='wire' in a[4:]
T='/Users/drp/Desktop/CodingProjects/untitledshootergaem/art/guns/tex/'; sc=bpy.context.scene; os.makedirs(out,exist_ok=True)
sc.render.engine='BLENDER_EEVEE_NEXT'; sc.eevee.taa_render_samples=32; sc.eevee.use_raytracing=True; sc.render.threads_mode='FIXED'; sc.render.threads=2; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'
KIND={'Gun Steel':('Steel',1.6),'Gun Bright Steel':('Bright',1.6),'Gun Polymer':('Polymer',1.6),'Gun Grip':('Grip',1.1),'Gun Wood':('Wood',2.4),'Gun Scope':('Polymer',1.6),'':('Bright',1.6)}
import json; H=os.path.dirname(os.path.abspath(__file__)); key=os.path.basename(a[0])[:-6]; look=json.load(open(H+'/looks.json'))[key]
def srgb(h): return [((c/12.92) if c<=.04045 else ((c+.055)/1.055)**2.4) for c in (int(h[i:i+2],16)/255 for i in (0,2,4))]
def mat(var,col):
    k,tile=KIND[var]; m=bpy.data.materials.new(var+col); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']; N,L=t.nodes.new,t.links.new; u=N('ShaderNodeUVMap'); mp=N('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(2.19/tile,)*3; L(u.outputs[0],mp.inputs[0])
    def im(s,cs): n=N('ShaderNodeTexImage'); n.image=bpy.data.images.load(T+f'{k}_{s}.png',check_existing=True); n.image.colorspace_settings.name=cs; L(mp.outputs[0],n.inputs[0]); return n.outputs[0]
    x=N('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; L(im('Color','sRGB'),x.inputs[6]); x.inputs[7].default_value=(*srgb(col),1); L(x.outputs[2],b.inputs['Base Color']); L(im('Rough','Non-Color'),b.inputs['Roughness']); L(im('Metal','Non-Color'),b.inputs['Metallic'])
    nm=N('ShaderNodeNormalMap'); L(im('Normal','Non-Color'),nm.inputs[1]); L(nm.outputs[0],b.inputs['Normal']); return m
if 'moved' in a[4:]:      # what moves, moved as far as moves.json says
    for n,m in json.load(open(H+'/moves.json'))[key].items(): d=V((m['dir'][0],-m['dir'][2],m['dir'][1])).normalized(); bpy.data.objects[n].location+=d*m['far']
wrap=[q[5:] for q in a[4:] if q.startswith('wrap=')]; tile=[float(q[5:]) for q in a[4:] if q.startswith('tile=')]; WR={'m4':{'M4 STD Grip','30rd 5.56x45 NATO STD Magazine','Stock','Part','M4 Railed Handguard'}}; WR['c8']=WR['m4']|{'Magazine'}; WR['police']=WR['m4']|{'Handguard'}; WR['xr177']=WR['police']|{'20rd 5.56x45 NATO STD Magazine'}; WR['m16']=WR['xr177']|{'Unfinished'}; WR['scarl']={'Part','Grip','30rd 5.56x45 NATO STD Magazine'}; WR['scarh']={'Part','Grip','Magazine'}; WR.update(kalash={'Constant2','Magazine'},mp5={'Part','Stock'},e22={'Part2'},awper={'Part','Stock'}); PIS={'m1911':2.0,'px9109':2.0,'aceshot':2.55}; [WR.__setitem__(k,{'Slide','Wood'}) for k in PIS]; PIS.update(usp=1.75,hipower=1.85,p226=2.3); WR.update(usp={'Slide','Base'},hipower={'Slide','Wood'},p226={'Slide','Plates'}); WIDE=PIS.get(key,7.6 if key=='m16' else {**{'scarl':6.75,'mp5':3.7,'awper':8.6,'e22':5.9},**({key:json.load(open(H+'/guns.json'))[key]['wide']} if 'wide' in json.load(open(H+'/guns.json')).get(key,{}) else {})}.get(key,6.5))
if 'wrap' in json.load(open(H+'/guns.json')).get(key,{}): WR[key]=set(json.load(open(H+'/guns.json'))[key]['wrap'])
if wrap:
    wm=bpy.data.materials.new('wrap'); wm.use_nodes=True; t=wm.node_tree; b=t.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.45; u=t.nodes.new('ShaderNodeUVMap'); mp=t.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1/tile[0],)*3; off=[float(z) for q in a[4:] if q.startswith('offset=') for z in q[7:].split(',')] or [0,0]; mp.inputs['Location'].default_value=(*off,0); n=t.nodes.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(wrap[0]); t.links.new(u.outputs[0],mp.inputs[0]); t.links.new(mp.outputs[0],n.inputs[0]); t.links.new(n.outputs[0],b.inputs['Base Color'])
for o in bpy.data.objects:
    if o.type=='MESH' and wrap and o.name in WR[key]: o.data.materials.clear(); o.data.materials.append(wm); continue
    if o.type=='MESH' and o.name in look: o.data.materials.clear(); o.data.materials.append(mat(*look[o.name]))
if wire:
    m=bpy.data.materials.new('line'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(.1,.9,1,1); m.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=1
    for o in list(bpy.data.objects):
        if o.type=='MESH': o.data.materials.append(m); q=o.modifiers.new('w','WIREFRAME'); q.thickness=.0025; q.use_replace=False; q.material_offset=1
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(.62,.68,.75,1); bg.inputs[1].default_value=.75
sc.render.film_transparent=False
def sun(d,e,c=(1,1,1),s=.15): l=bpy.data.lights.new('s','SUN'); l.energy=e; l.color=c; l.angle=s; o=bpy.data.objects.new('s',l); sc.collection.objects.link(o); o.rotation_euler=V(d).to_track_quat('-Z','Y').to_euler()
def area(p,size,e): l=bpy.data.lights.new('a','AREA'); l.size=size; l.energy=e; o=bpy.data.objects.new('a',l); sc.collection.objects.link(o); o.location=p; o.rotation_euler=(-V(p)).to_track_quat('-Z','Y').to_euler()
sun((.35,.5,-1),3.2,(1,.96,.9)); sun((-.3,-.6,-.6),2.2); area((-3,-5,4),4,420); area((3,5,3),4,420); area((0,0,-6),5,120)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
def look_from(p,t,fov=None,ortho=None):   # game studs in, Blender out
    B=lambda q:V((q[0],-q[2],q[1])); cam.location=B(p); cam.rotation_euler=(B(t)-B(p)).to_track_quat('-Z','Y').to_euler(); cam.data.type='ORTHO' if ortho else 'PERSP'; cam.data.clip_start=.01
    if ortho: cam.data.ortho_scale=ortho
    if fov: cam.data.angle=math.radians(fov)
TALL={'usp','hipower','p226'}; REG=json.load(open(H+'/guns.json')).get(key,{})
for v in views:
    h=.52 if key in PIS or key in('mp5','e22','awper') else .36; Z=.054; h=.72 if key in TALL else h; WIDE=PIS.get(key,REG.get('wide',WIDE)); h=max(.3,REG['tall']*1.06) if 'tall' in REG else h
    if v=='left': look_from((0,0,20),(0,0,0),ortho=WIDE)
    elif v=='right': look_from((0,0,-20),(0,0,0),ortho=WIDE)
    elif v=='top': look_from((0,20,0),(0,0,0),ortho=WIDE)
    elif v=='front34': q=WIDE/6.5*(1.3 if WIDE<3.1 else 1.12); look_from((-4.6*q,1.5*q,3.6*q),(-.25*q,-.05,0),fov=48); h=max(h,.5)
    elif v=='rear34': q=WIDE/6.5*(1.55 if WIDE<3.1 else 1.2); look_from((4.4*q,1.7*q,-3.8*q),(.2*q,-.05-.05*(WIDE<3.1),0),fov=48); h=max(h,.5+.08*(WIDE<3.1))
    elif v=='under': look_from((-2.5,-3.2,3),(.4,-.1,0),fov=48); h=.5
    elif v=='first': look_from((2.62,1.42,1.28),(-9,1.0,.2),fov=70); h=.5625
    elif v.startswith('near:'): x,y,s,d=[float(q) for q in v[5:].split(',')]; look_from((x-.35*d,y+.45*d,s*d),(x,y,0),fov=45); h=.6
    sc.render.resolution_x=W; sc.render.resolution_y=int(W*h); sc.render.filepath=f"{out}/{v.replace(':','_').replace(',','_')}{'_wire' if wire else ''}{'_wrap' if wrap else ''}{'_moved' if 'moved' in a[4:] else ''}.png"; bpy.ops.render.render(write_still=True)
