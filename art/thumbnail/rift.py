"""The Voltage Rift as the game has it since 2026-12-27: a black hole (tex/BlackHole*_HD.png, taken from the game by hole.py, made sharp by hole_hd.py): white-hot ring, black middle, pale gas bent round it, dark haze.
`floor`: height of the ground; the flat pictures fade out over `rise` studs above it, or they would end there in a hard line.
Everything in map studs; `n`: the way it opens, `d`: how wide its ring is."""
import bpy,math,os,random
import numpy as np
from mathutils import Vector as V,Matrix
T=os.path.dirname(os.path.abspath(__file__))+"/tex/"
def above(t,floor,rise):
    """0 on the ground, 1 from `rise` above it"""
    g=t.nodes.new("ShaderNodeNewGeometry"); s=t.nodes.new("ShaderNodeSeparateXYZ"); t.links.new(g.outputs["Position"],s.inputs[0]); r=t.nodes.new("ShaderNodeMapRange"); r.interpolation_type="SMOOTHSTEP"; r.inputs[1].default_value=floor+.05; r.inputs[2].default_value=floor+rise; t.links.new(s.outputs[2],r.inputs[0]); return r.outputs[0]
def times(t,a,b): m=t.nodes.new("ShaderNodeMath"); m.operation="MULTIPLY"; t.links.new(a,m.inputs[0]); t.links.new(b,m.inputs[1]); return m.outputs[0]
def hole(k,ring,floor,rise):
    """the picture: its own light added on top of what it lets through; ring: how much brighter than white its ring burns"""
    m=bpy.data.materials.new("Black hole"); m.use_nodes=True; m.use_backface_culling=False; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new
    def pic(f,cs): i=N("ShaderNodeTexImage"); i.image=bpy.data.images.load(T+f,check_existing=True); i.image.colorspace_settings.name=cs; i.extension="CLIP"; i.interpolation="Cubic"; return i
    c,a=pic("BlackHole_HD.png","sRGB"),pic("BlackHole_Cover_HD.png","Non-Color"); bw=N("ShaderNodeRGBToBW"); L(c.outputs[0],bw.inputs[0]); r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHSTEP"; r.inputs[1].default_value=.35; r.inputs[2].default_value=1; r.inputs[3].default_value=k; r.inputs[4].default_value=k*ring; L(bw.outputs[0],r.inputs[0])
    tn=N("ShaderNodeMix"); tn.data_type="RGBA"; tn.blend_type="MULTIPLY"; tn.inputs[0].default_value=1; L(c.outputs[0],tn.inputs[6]); tn.inputs[7].default_value=(.80,.90,1,1); e=N("ShaderNodeEmission"); L(tn.outputs[2],e.inputs[0]); up=above(t,floor,rise); L(times(t,r.outputs[0],up),e.inputs[1])
    iv=N("ShaderNodeInvert"); L(times(t,a.outputs[0],up),iv.inputs[1]); tr=N("ShaderNodeBsdfTransparent"); L(iv.outputs[0],tr.inputs[0]); ad=N("ShaderNodeAddShader"); L(tr.outputs[0],ad.inputs[0]); L(e.outputs[0],ad.inputs[1]); L(ad.outputs[0],N("ShaderNodeOutputMaterial").inputs[0]); return m
def soft(name,col,k,floor,rise):
    """round glow, strongest in the middle"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; uv=N("ShaderNodeUVMap"); s=N("ShaderNodeVectorMath"); s.operation="DISTANCE"; s.inputs[1].default_value=(.5,.5,0); L(uv.outputs[0],s.inputs[0]); r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHERSTEP"; r.inputs[1].default_value=.5; r.inputs[2].default_value=.0; L(s.outputs["Value"],r.inputs[0]); p=N("ShaderNodeMath"); p.operation="POWER"; p.inputs[1].default_value=1.7; L(r.outputs[0],p.inputs[0]); e=N("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; tr=N("ShaderNodeBsdfTransparent"); ad=N("ShaderNodeAddShader"); st=N("ShaderNodeMath"); st.operation="MULTIPLY"; st.inputs[1].default_value=k; L(p.outputs[0],st.inputs[0]); L(times(t,st.outputs[0],above(t,floor,rise)),e.inputs[1]); L(tr.outputs[0],ad.inputs[0]); L(e.outputs[0],ad.inputs[1]); L(ad.outputs[0],N("ShaderNodeOutputMaterial").inputs[0]); return m
def card(M,size,m,box=(0,0,1,1)):
    s=size/2; me=bpy.data.meshes.new("rift"); me.from_pydata([(-s,-s,0),(s,-s,0),(s,s,0),(-s,s,0)],[],[(0,1,2,3)]); u=me.uv_layers.new(); a,b,c,d=box; [setattr(l,"uv",q) for l,q in zip(u.data,((a,b),(c,b),(c,d),(a,d)))]; me.materials.append(m); o=bpy.data.objects.new("rift",me); bpy.context.scene.collection.objects.link(o); o.matrix_world=M; o.visible_shadow=False; o.visible_diffuse=False; return o
def build(at,n,d,seed=1,k=1.0,power=900,ring=2.2,spin=0,halo=.10,floor=-1e3,rise=2.6):
    """spin: degrees its long gas streaks lean"""
    rg=random.Random(seed); n=V(n).normalized(); x=V((0,0,1)).cross(n).normalized(); y=n.cross(x); B=Matrix((x,y,n)).transposed().to_4x4(); F=lambda dep,sp:Matrix.Translation(at+n*dep*d)@B@Matrix.Rotation(math.radians(sp),4,"Z")
    U=d/5.45      # its ring is 5.45 studs wide in the picture's 11.4
    card(F(-.05,0),U*12,soft("Rift halo",(.45,.66,1),halo*k,floor,rise)); card(F(0,spin),U*11.4,hole(k,ring,floor,rise)); squash=1
    q=bpy.data.lights.new("rift","AREA"); q.shape="DISK"; q.size=d*.9; q.energy=power; q.color=(.62,.79,1); o=bpy.data.objects.new("rift",q); bpy.context.scene.collection.objects.link(o); o.matrix_world=Matrix.Translation(at+n*.10*d)@B@Matrix.Rotation(math.pi,4,"X"); o.visible_camera=False; o.visible_glossy=False
    rim=lambda a,out=1.0,dep=0:at+(x*math.cos(a)*squash+y*math.sin(a))*d*.5*out+n*dep*d
    # sparks it draws in
    m=bpy.data.materials.new("Rift spark"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(.70,.85,1,1); e.inputs[1].default_value=9*k; t.links.new(e.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    cu=bpy.data.curves.new("sparks","CURVE"); cu.dimensions="3D"; cu.bevel_depth=1; cu.bevel_resolution=1; cu.materials.append(m)
    for _ in range(70):
        a=rg.uniform(0,6.28); o_=rg.uniform(1.05,1.75); l=.015+.12*rg.random()**2; dp=.04+rg.uniform(-.02,.02); P=[rim(a+j/12*l*1.6,o_-j/12*l*.8,dp) for j in range(13)]; s=cu.splines.new("POLY"); s.points.add(12)
        w=.30+1.35*rg.random()**3.5      # mostly fine, a few thick
        for j,(b,p) in enumerate(zip(s.points,P)): b.co=(*p,1); b.radius=d*.0011*max(.05,math.sin(math.pi*min(1,j/12*.9+.08)))*w
    o=bpy.data.objects.new("sparks",cu); bpy.context.scene.collection.objects.link(o); o.visible_shadow=False; o.visible_diffuse=False
    return rim
