"""Oilrig for a close-up: the rig, its solid parts in their own textures, the sea; all of it wet. Run inside Blender with ../oilrig/look/rig.blend open.
Blender axes: x right on the plan, y toward the defenders, z up; studs from the map's middle. X(), Y() turn a place on the plan (layout.py) into them."""
import bpy,json,math,os,random
from mathutils import Vector as V,Matrix
O=os.path.dirname(os.path.abspath(__file__))+"/../oilrig/"; T=O+"look/tex/"; X=lambda x:(x-556)*.6; Y=lambda y:-(y-322)*.6
SOLID=dict(floor=("Deck",(122,138,134)),raised1=("Deck",(158,104,88)),raised2=("Deck",(138,146,156)),raised3=("Deck",(164,168,172)),dais=("Deck",(178,128,76)),ramp=("Deck",(120,124,130)),grate=("Grating",(176,180,186)),wall=("Steel",(196,203,208)),pillar=("Steel",(58,108,164)),cover=("Corr",(190,160,70)),pocket=("Corr",(206,104,48)),crate=("Crate",(150,120,92)),breakable=("Breach",(250,246,236)),siteA=("Deck",(206,128,66)),siteB=("Deck",(84,138,196)))
SIZE=dict(Steel=16,Corr=12,Deck=16,Grating=4,Breach=12,Crate=5); lin=lambda c:tuple((v/255)**2.2 for v in c)
def surface(name,kind,col,box=True,wet=1.0):
    """a texture set tinted `col`; box: laid on from the world's sides, else by the mesh's own UVs; wet: water film, puddles where it lies flat"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new; ge=N("ShaderNodeNewGeometry")
    if box: mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1/SIZE[kind],)*3; L(ge.outputs["Position"],mp.inputs[0]); co=mp.outputs[0]
    else: co=N("ShaderNodeUVMap").outputs[0]
    F=(lambda k:O+f"../towers/tex/BreakCrate_{k}.png") if kind=="Crate" else (lambda k:T+f"{kind}_{k}.png")
    def img(k,cs):
        if not os.path.exists(F(k)): return None
        n=N("ShaderNodeTexImage"); n.image=bpy.data.images.load(F(k),check_existing=True); n.image.colorspace_settings.name=cs; L(co,n.inputs[0])
        if box: n.projection="BOX"; n.projection_blend=.1
        return n.outputs[0]
    mu=N("ShaderNodeMix"); mu.data_type="RGBA"; mu.blend_type="MULTIPLY"; mu.inputs[0].default_value=1; L(img("Color","sRGB"),mu.inputs[6]); mu.inputs[7].default_value=(*[min(1.6,v*1.9) for v in col],1)
    nz=N("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value=.11; nz.inputs["Detail"].default_value=5; L(ge.outputs["Position"],nz.inputs[0]); up=N("ShaderNodeSeparateXYZ"); L(ge.outputs["Normal"],up.inputs[0])
    pu=N("ShaderNodeMapRange"); pu.interpolation_type="SMOOTHSTEP"; pu.inputs[1].default_value=.46; pu.inputs[2].default_value=.54; L(nz.outputs[0],pu.inputs[0]); fl=N("ShaderNodeMath"); fl.operation="GREATER_THAN"; fl.inputs[1].default_value=.9; L(up.outputs[2],fl.inputs[0]); pd=N("ShaderNodeMath"); pd.operation="MULTIPLY"; L(pu.outputs[0],pd.inputs[0]); L(fl.outputs[0],pd.inputs[1])      # puddles
    dk=N("ShaderNodeMix"); dk.data_type="RGBA"; dk.blend_type="MULTIPLY"; L(pd.outputs[0],dk.inputs[0]); L(mu.outputs[2],dk.inputs[6]); dk.inputs[7].default_value=(.45,.47,.50,1); L(dk.outputs[2],b.inputs["Base Color"])
    r=img("Rough","Non-Color"); mr=N("ShaderNodeMapRange"); mr.inputs[3].default_value=.10; mr.inputs[4].default_value=.62; L(r,mr.inputs[0]); L(mr.outputs[0],b.inputs["Roughness"])
    me=img("Metal","Non-Color")
    if me: k=N("ShaderNodeMath"); k.operation="MULTIPLY"; k.inputs[1].default_value=.5; L(me,k.inputs[0]); L(k.outputs[0],b.inputs["Metallic"])
    nm=N("ShaderNodeNormalMap"); nm.inputs[0].default_value=1; L(img("Normal","Non-Color"),nm.inputs["Color"]); 
    if not box: L(nm.outputs[0],b.inputs["Normal"])
    else:      # box projection has no tangents: bump from the colour instead
        bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.45; bu.inputs["Distance"].default_value=.08; bw=N("ShaderNodeRGBToBW"); L(mu.outputs[2],bw.inputs[0]); L(bw.outputs[0],bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"])
    # rings of drops on the water
    vo=N("ShaderNodeTexVoronoi"); vo.inputs["Scale"].default_value=1.1; L(ge.outputs["Position"],vo.inputs[0]); wv=N("ShaderNodeMath"); wv.operation="SINE"; k=N("ShaderNodeMath"); k.operation="MULTIPLY"; k.inputs[1].default_value=46; L(vo.outputs["Distance"],k.inputs[0]); L(k.outputs[0],wv.inputs[0]); fo=N("ShaderNodeMapRange"); fo.inputs[1].default_value=.36; fo.inputs[2].default_value=.05; L(vo.outputs["Distance"],fo.inputs[0]); hh=N("ShaderNodeMath"); hh.operation="MULTIPLY"; L(wv.outputs[0],hh.inputs[0]); L(fo.outputs[0],hh.inputs[1]); b2=N("ShaderNodeBump"); b2.inputs["Strength"].default_value=.35; b2.inputs["Distance"].default_value=.03; L(hh.outputs[0],b2.inputs["Height"]); L(b2.outputs[0],b.inputs["Coat Normal"])
    ct=N("ShaderNodeMapRange"); ct.inputs[3].default_value=.35*wet; ct.inputs[4].default_value=1; L(pd.outputs[0],ct.inputs[0]); L(ct.outputs[0],b.inputs["Coat Weight"]); cr=N("ShaderNodeMapRange"); cr.inputs[3].default_value=.22; cr.inputs[4].default_value=.03; L(pd.outputs[0],cr.inputs[0]); L(cr.outputs[0],b.inputs["Coat Roughness"]); return m
def build():
    sc=bpy.context.scene; TINT=dict(White=(214,218,220),Grey=(150,156,162),Dark=(62,68,76),Red=(186,52,40),Orange=(214,98,38),Yellow=(222,168,44),Blue=(44,92,150),Green=(52,112,84))
    for m in list(bpy.data.materials):
        k,_,c=m.name.partition("_")
        if k in("Steel","Corr","Deck","Grating","Breach"): m.user_remap(surface("O "+m.name,k,lin(TINT.get(c,(190,194,198))),False))
        elif k=="Kit": m.user_remap(surface("O Kit","Kit",(.53,.53,.53),False))
        elif k=="Glow": q=bpy.data.materials.new("O "+m.name); q.use_nodes=True; e=q.node_tree.nodes["Principled BSDF"]; e.inputs["Emission Color"].default_value=(1,.72,.38,1) if c=="Warm" else (1,.06,.03,1); e.inputs["Emission Strength"].default_value=9; m.user_remap(q)
        elif k=="Sea":
            q=surface("O Sea","Sea",(.4,.4,.4),False,.6); m.user_remap(q)
    ms={}
    for folder,name,kind,look,x,y,z,sx,sy,sz,turn in json.load(open(O+"look/rows.json")):
        if look not in SOLID or kind not in "PWRC": continue
        if look not in ms: ms[look]=surface("S "+look,SOLID[look][0],lin(SOLID[look][1]))
        if kind in "PR": v=[(i*.5,j*.5,k*.5) for i in(-1,1) for j in(-1,1) for k in(-1,1)]; f=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
        elif kind=="W": v=[(i*.5,j*.5,k*.5) for i in(-1,1) for j,k in((-1,-1),(-1,1),(1,1))]; f=[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(0,2,5,3)]
        else: v=[(i*.5,j*.5,k*.5) for j in(-1,1) for i,k in((-1,-1),(1,-1),(-1,1))]; f=[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(0,2,5,3)]
        t=math.radians(turn); R=Matrix.Rotation(t,3,"Z" if kind=="R" else "Y"); w=[]
        for p in v: q=R@V((p[0]*sx,p[1]*sy,p[2]*sz))+V((x,y,z)); w.append((q.x,-q.z,q.y))
        me=bpy.data.meshes.new("solid"); me.from_pydata(w,[],f); me.update()
        import bmesh; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free(); me.materials.append(ms[look]); sc.collection.objects.link(bpy.data.objects.new("solid",me))
    for o in sc.objects:
        if o.name.endswith("_Sea"): o.location.z=-58
