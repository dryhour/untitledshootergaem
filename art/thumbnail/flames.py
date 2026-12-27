"""Puts the fire of flamesim.py (kept in flames/) into a picture, on see-through sheets that give no light themselves: add lamps.
   import flames; flames.wall(path,height,eye)  flames.sheet(...)  flames.muzzle(...)  flames.sparks(...)      lengths in the scene's own units, `m` = one metre in them"""
import bpy,os,math,random
import numpy as np
from mathutils import Vector as V,Matrix
D=os.path.dirname(os.path.abspath(__file__))+"/flames/"; MATS={}
def fire(name,gain=1.0,heat=1.0,smoke=.35,blue=False):
    """the picture of one fire as a material: orange where it is thin, yellow then white where it burns hardest, and its smoke darkens what is behind"""
    key=(name,gain,heat,smoke,blue)
    if key in MATS: return MATS[key]
    z=np.load(D+name+".npz"); k=z["hot"].astype(np.float32)*heat; s=z["soot"].astype(np.float32); k=k[5:-5]; s=s[5:-5]; n,w=k.shape; v=np.linspace(1,0,n)[:,None]
    if name.startswith("wall"): f=np.clip((1-v)/.30,0,1)**1.3; k=k*f; s=s*f
    if name.startswith("dust"):      # `gain` how light it is, `heat` how dense, `smoke` how much of a glow from the ground stands in it
        li=k/heat; d=s*heat*2.6*np.clip((1-v)/.25,0,1); a=1-np.exp(-d); c=np.array((.055,.044,.036))+li[...,None]**1.2*np.array((.62,.50,.38)); c=(c*gain+smoke*np.array((1.5,.62,.05))*np.exp(-v/.13)[...,None]*(.35+.65*li[...,None])).astype(np.float32); c=c*a[...,None]
    else: c=np.stack((k*2.7,k**1.6*.46,k**2.3*.10),-1)*gain
    if blue: c=c[...,::-1]
    if not name.startswith("dust"): a=1-np.exp(-(k*.55+s*smoke))
    im=np.concatenate((c/np.maximum(a,.02)[...,None],a[...,None]),-1)[::-1]
    i=bpy.data.images.new("fire "+name,w,n,alpha=True,float_buffer=True); i.alpha_mode="CHANNEL_PACKED"; i.pixels.foreach_set(im.astype(np.float32).ravel()); i.pack()
    m=bpy.data.materials.new("fire "+name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; x=N("ShaderNodeTexImage"); x.image=i; x.interpolation="Cubic"; x.extension="REPEAT" if name[:4] in("wall","dust") else "CLIP"
    e=N("ShaderNodeEmission"); tr=N("ShaderNodeBsdfTransparent"); mx=N("ShaderNodeMixShader"); L(x.outputs[0],e.inputs[0]); L(x.outputs[1],mx.inputs[0]); L(tr.outputs[0],mx.inputs[1]); L(e.outputs[0],mx.inputs[2]); L(mx.outputs[0],N("ShaderNodeOutputMaterial").inputs[0]); m["size"]=[float(q) for q in z["size"]]; MATS[key]=m; return m
def plate(co,uv,faces,m):
    me=bpy.data.meshes.new("fire"); me.from_pydata(co,[],faces); u=me.uv_layers.new()
    for l in me.loops: u.data[l.index].uv=uv[l.vertex_index]
    me.materials.append(m); o=bpy.data.objects.new("fire",me); bpy.context.scene.collection.objects.link(o); o.visible_shadow=False; o.visible_diffuse=False; return o
def wall(at,tall,m,name="wall1",shift=0,size=1.0,flip=False,floor=.28,n=70,lean=V((0,0,0)),**k):
    """a row of flames over at(s), s from 0 to 1; tall(s) from 0 to 1 is how far they have grown; m: a metre; size 1 is 3.4 m high"""
    mt=fire(name,**k); W,H=mt["size"]; P=[at(i/n) for i in range(n+1)]; h=[max(floor*.5,tall(i/n))*size for i in range(n+1)]; u=[shift]
    for i in range(n): u.append(u[-1]+(P[i+1]-P[i]).length/(W*m*max(floor,(h[i]+h[i+1])/2)))
    co=[];uv=[]
    for i in range(n+1): co+=[P[i],P[i]+(V((0,0,H))+lean)*m*h[i]]; q=-u[i] if flip else u[i]; uv+=[(q,0),(q,1)]
    return plate(co,uv,[(2*i,2*i+2,2*i+3,2*i+1) for i in range(n)],mt)
def sheet(name,at,ahead,eye,length,pin=(.05,.5),flip=False,**k):
    """one picture facing the eye with its right side towards `ahead`; `pin` (from the left, from the bottom) sits on `at`; length: how long it is"""
    mt=fire(name,**k); W,H=mt["size"]; b=(eye-at).normalized(); r=ahead-b*ahead.dot(b); r=r.normalized() if r.length>.05 else b.orthogonal().normalized(); u=b.cross(r); u=-u if u.z<0 and name=="ball1" else u; u=-u if flip else u; w=length; h=length*H/W
    return plate([at+r*w*(x-pin[0])+u*h*(y-pin[1]) for x,y in((0,0),(1,0),(1,1),(0,1))],[(0,0),(1,0),(1,1),(0,1)],[(0,1,2,3)],mt)
HEATS=[((1,.13,.008),2.2),((1,.22,.02),5),((1,.36,.06),11),((1,.55,.17),22),((1,.76,.42),42)]
def heat(i):
    key=("spark",i)
    if key not in MATS:
        c,s=HEATS[i]; m=bpy.data.materials.new(f"spark {i}"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*c,1); e.inputs[1].default_value=s; t.links.new(e.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); MATS[key]=m
    return MATS[key]
def spark(p,v,m,r,h,rg=random):
    """a glowing speck in flight: p where, v how far it flies while the shutter is open; a thin bent streak, mostly small and dim, now and then a bright one"""
    g=V((0,0,-.12))*v.length; b=V((rg.uniform(-1,1),rg.uniform(-1,1),rg.uniform(-1,1)))*v.length*.05; c=bpy.data.curves.new("spark","CURVE"); c.dimensions="3D"; c.bevel_depth=1; c.bevel_resolution=1; s=c.splines.new("POLY"); s.points.add(5)
    for i,q in enumerate(s.points): x=i/5; q.co=(*(p+v*(x-1)+(b+g)*x*(1-x)*4*.5),1); q.radius=r*m*(.12+.88*math.sin(math.pi*min(1,.12+x*.78))**.8)
    c.materials.append(heat(h)); o=bpy.data.objects.new("spark",c); bpy.context.scene.collection.objects.link(o); o.visible_shadow=False; o.visible_diffuse=False; return o
def sparks(n,where,fly,m,big=.0034,seed=1,hot=.12):
    """where(rg) a place, fly(rg,place) its way in metres; sizes and heat as uneven as real ones"""
    rg=random.Random(seed)
    for _ in range(n): p=where(rg); q=rg.random(); r=big*(.22+.78*q**5); h=min(4,int(1+2.2*rg.random()+(2 if rg.random()<hot else 0))) if q>.3 else rg.randrange(3); spark(p,fly(rg,p)*m*(.25+1.5*rg.random()**2.2),m,r,h,rg)
def muzzle(mz,shot,eye,m,length=.62,gain=1.5):
    """the burst at a barrel's end"""
    for f,l,k in((False,1,1.0),(True,.80,.8)): sheet("muzzle2" if f else "muzzle1",mz+(eye-mz).normalized()*.01*m*(2 if f else 1),shot,eye,length*l*m,pin=(.045,.5),flip=f,gain=gain*k,heat=1.25,smoke=.1)
