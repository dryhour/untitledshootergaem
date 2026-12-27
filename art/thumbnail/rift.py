"""The Voltage Rift as the game has it since 2026-12-27: a black hole (tex/BlackHole*.png, taken from the game by hole.py): white-hot ring, black middle, pale gas bent round it, dark haze.
Everything in map studs; `n`: the way it opens, `d`: how wide its ring is."""
import bpy,math,os,random
import numpy as np
from mathutils import Vector as V,Matrix
T=os.path.dirname(os.path.abspath(__file__))+"/tex/"
def hole(k,ring):
    """the picture: its own light added on top of what it lets through; ring: how much brighter than white its ring burns"""
    m=bpy.data.materials.new("Black hole"); m.use_nodes=True; m.use_backface_culling=False; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new
    def pic(f,cs): i=N("ShaderNodeTexImage"); i.image=bpy.data.images.load(T+f,check_existing=True); i.image.colorspace_settings.name=cs; i.extension="CLIP"; i.interpolation="Cubic"; return i
    c,a=pic("BlackHole.png","sRGB"),pic("BlackHole_Cover.png","Non-Color"); bw=N("ShaderNodeRGBToBW"); L(c.outputs[0],bw.inputs[0]); r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHSTEP"; r.inputs[1].default_value=.35; r.inputs[2].default_value=1; r.inputs[3].default_value=k; r.inputs[4].default_value=k*ring; L(bw.outputs[0],r.inputs[0])
    tn=N("ShaderNodeMix"); tn.data_type="RGBA"; tn.blend_type="MULTIPLY"; tn.inputs[0].default_value=1; L(c.outputs[0],tn.inputs[6]); tn.inputs[7].default_value=(.80,.90,1,1); e=N("ShaderNodeEmission"); L(tn.outputs[2],e.inputs[0]); L(r.outputs[0],e.inputs[1])
    iv=N("ShaderNodeInvert"); L(a.outputs[0],iv.inputs[1]); tr=N("ShaderNodeBsdfTransparent"); L(iv.outputs[0],tr.inputs[0]); ad=N("ShaderNodeAddShader"); L(tr.outputs[0],ad.inputs[0]); L(e.outputs[0],ad.inputs[1]); L(ad.outputs[0],N("ShaderNodeOutputMaterial").inputs[0]); return m
def soft(name,col,k):
    """round glow, strongest in the middle"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; uv=N("ShaderNodeUVMap"); s=N("ShaderNodeVectorMath"); s.operation="DISTANCE"; s.inputs[1].default_value=(.5,.5,0); L(uv.outputs[0],s.inputs[0]); r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHERSTEP"; r.inputs[1].default_value=.5; r.inputs[2].default_value=.0; L(s.outputs["Value"],r.inputs[0]); p=N("ShaderNodeMath"); p.operation="POWER"; p.inputs[1].default_value=1.7; L(r.outputs[0],p.inputs[0]); e=N("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; tr=N("ShaderNodeBsdfTransparent"); ad=N("ShaderNodeAddShader"); st=N("ShaderNodeMath"); st.operation="MULTIPLY"; st.inputs[1].default_value=k; L(p.outputs[0],st.inputs[0]); L(st.outputs[0],e.inputs[1]); L(tr.outputs[0],ad.inputs[0]); L(e.outputs[0],ad.inputs[1]); L(ad.outputs[0],N("ShaderNodeOutputMaterial").inputs[0]); return m
def card(M,size,m,box=(0,0,1,1)):
    s=size/2; me=bpy.data.meshes.new("rift"); me.from_pydata([(-s,-s,0),(s,-s,0),(s,s,0),(-s,s,0)],[],[(0,1,2,3)]); u=me.uv_layers.new(); a,b,c,d=box; [setattr(l,"uv",q) for l,q in zip(u.data,((a,b),(c,b),(c,d),(a,d)))]; me.materials.append(m); o=bpy.data.objects.new("rift",me); bpy.context.scene.collection.objects.link(o); o.matrix_world=M; o.visible_shadow=False; o.visible_diffuse=False; return o
def build(at,n,d,seed=1,k=1.0,power=900,ring=2.2,spin=0,halo=.10):
    """spin: degrees its long gas streaks lean"""
    rg=random.Random(seed); n=V(n).normalized(); x=V((0,0,1)).cross(n).normalized(); y=n.cross(x); B=Matrix((x,y,n)).transposed().to_4x4(); F=lambda dep,sp:Matrix.Translation(at+n*dep*d)@B@Matrix.Rotation(math.radians(sp),4,"Z")
    U=d/5.45      # its ring is 5.45 studs wide in the picture's 11.4
    card(F(-.05,0),U*12,soft("Rift halo",(.45,.66,1),halo*k)); card(F(0,spin),U*11.4,hole(k,ring)); squash=1
    q=bpy.data.lights.new("rift","AREA"); q.shape="DISK"; q.size=d*.9; q.energy=power; q.color=(.62,.79,1); o=bpy.data.objects.new("rift",q); bpy.context.scene.collection.objects.link(o); o.matrix_world=Matrix.Translation(at+n*.10*d)@B@Matrix.Rotation(math.pi,4,"X"); o.visible_camera=False; o.visible_glossy=False
    rim=lambda a,out=1.0,dep=0:at+(x*math.cos(a)*squash+y*math.sin(a))*d*.5*out+n*dep*d
    # sparks it draws in
    m=bpy.data.materials.new("Rift spark"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(.70,.85,1,1); e.inputs[1].default_value=9*k; t.links.new(e.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    cu=bpy.data.curves.new("sparks","CURVE"); cu.dimensions="3D"; cu.bevel_depth=1; cu.bevel_resolution=1; cu.materials.append(m)
    for _ in range(34):
        a=rg.uniform(0,6.28); o_=rg.uniform(1.05,1.75); l=rg.uniform(.03,.13); P=[rim(a+j*l*.9,o_-j*l*.9,.04+rg.uniform(-.02,.02)) for j in(0,.5,1)]; s=cu.splines.new("POLY"); s.points.add(2)
        for j,(b,p) in enumerate(zip(s.points,P)): b.co=(*p,1); b.radius=d*.0009*(.3+.7*j/2)*rg.uniform(.6,1.4)
    o=bpy.data.objects.new("sparks",cu); bpy.context.scene.collection.objects.link(o); o.visible_shadow=False; o.visible_diffuse=False
    return rim
