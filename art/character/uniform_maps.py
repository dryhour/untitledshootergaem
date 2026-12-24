"""The base uniform's normal map: weave, creases and stitching on the shirt and trousers, grain on the leather. Its metalness comes from the
buckle and studs already painted.  SEX=m|f blender -b PlayerBase[Female].blend --python uniform_maps.py"""
import bpy,sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import cfg, numpy as np
sc=bpy.context.scene; sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=2; sc.cycles.samples=8; sc.cycles.use_denoising=False; TX=f"{H}/textures/{cfg.OUT}_Uniform_"
O={n:next(o for o in bpy.data.objects if o.type=="MESH" and o.name.endswith("_"+n)) for n in("Shirt","Trousers","Boots","Belt")}; im=bpy.data.images.new("n",1024,1024,alpha=False); im.colorspace_settings.name="Non-Color"
for n,o in O.items():
    m=bpy.data.materials.new("N_"+n); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; cloth=n in("Shirt","Trousers")
    geo=N("ShaderNodeNewGeometry"); P=geo.outputs["Position"]; q=N("ShaderNodeSeparateXYZ"); L(P,q.inputs[0])
    def M(op,a,b=0.,c=0.):
        z=N("ShaderNodeMath"); z.operation=op
        for i,v in enumerate((a,b,c)): L(v,z.inputs[i]) if isinstance(v,bpy.types.NodeSocket) else setattr(z.inputs[i],"default_value",v)
        return z.outputs[0]
    def noise(s,d,st):
        mp=N("ShaderNodeMapping"); mp.inputs[3].default_value=st; L(P,mp.inputs[0]); z=N("ShaderNodeTexNoise"); L(mp.outputs[0],z.inputs["Vector"]); z.inputs["Scale"].default_value=s; z.inputs["Detail"].default_value=d; return z.outputs[0]
    if cloth:
        ridge=lambda s,st:M("POWER",M("SUBTRACT",1.,M("ABSOLUTE",M("SUBTRACT",M("MULTIPLY",noise(s,3,st),2.),1.))),5.)
        rib=M("SINE",M("MULTIPLY",M("ADD",q.outputs[0],M("MULTIPLY",q.outputs[1],.6)),900.))
        h=M("ADD",M("ADD",M("MULTIPLY",noise(17,4,(1,1,1.8)),3.),M("MULTIPLY",ridge(12,(1,1,2.3)),1.2)),M("ADD",M("MULTIPLY",noise(190,4,(1,1,1)),.42),M("MULTIPLY",rib,.10 if n=="Shirt" else .04)))
    else: h=M("ADD",M("MULTIPLY",noise(32,5,(1,1,1)),.6),M("MULTIPLY",noise(180,4,(1,1,1)),.5))
    b=N("ShaderNodeBump"); b.inputs["Strength"].default_value=.75 if cloth else .45; b.inputs["Distance"].default_value=.0055 if cloth else .0036; L(h,b.inputs["Height"]); d=N("ShaderNodeBsdfDiffuse"); L(b.outputs[0],d.inputs["Normal"]); u=N("ShaderNodeOutputMaterial"); L(d.outputs[0],u.inputs[0]); i=N("ShaderNodeTexImage"); i.image=im; t.nodes.active=i
    o.data.materials.clear(); o.data.materials.append(m); o.hide_render=False; o.hide_set(False)
for o in bpy.context.view_layer.objects: o.select_set(o in O.values())
bpy.context.view_layer.objects.active=O["Shirt"]; bpy.ops.object.bake(type="NORMAL",normal_space="TANGENT",use_clear=True,margin=8); im.filepath_raw=TX+"Normal.png"; im.file_format="PNG"; im.save()
r=bpy.data.images.load(TX+"Roughness.png"); r.colorspace_settings.name="Non-Color"; w=r.size[0]; a=np.array(r.pixels[:],np.float32).reshape(w,w,4)[...,0]; y,x=np.mgrid[:w,:w]
k=np.zeros((w,w,4),np.float32); k[...,3]=1; k[...,:3]=(np.clip((.485-a)/.05,0,1)*((x>w/2)&(y<w/2))*.9)[...,None]
g=bpy.data.images.new("m",w,w,alpha=False); g.colorspace_settings.name="Non-Color"; g.pixels.foreach_set(k.ravel()); g.filepath_raw=TX+"Metalness.png"; g.file_format="PNG"; g.save(); print("BAKED",cfg.OUT,"metal %.2f%%"%((k[...,0]>.4).mean()*100))
