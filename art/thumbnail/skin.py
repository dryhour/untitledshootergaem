"""An agent's painted sheets as Cycles materials."""
import bpy,os
A=os.path.dirname(os.path.abspath(__file__))+"/../"
def paint(objs,folder,name,sat=1.05,val=1.0):
    T=f"{A}{folder}/tex/"; m=bpy.data.materials.new(name+" painted"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]
    def img(t,k,cs): n=t.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(T+f"{name}_{k}.png",check_existing=True); n.image.colorspace_settings.name=cs; return n.outputs[0]
    hs=t.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Saturation"].default_value=sat; hs.inputs["Value"].default_value=val
    t.links.new(img(t,"Color","sRGB"),hs.inputs["Color"]); t.links.new(hs.outputs[0],b.inputs["Base Color"]); t.links.new(img(t,"Rough","Non-Color"),b.inputs["Roughness"]); t.links.new(img(t,"Metal","Non-Color"),b.inputs["Metallic"])
    nm=t.nodes.new("ShaderNodeNormalMap"); nm.inputs[0].default_value=1.3; t.links.new(img(t,"Normal","Non-Color"),nm.inputs["Color"]); t.links.new(nm.outputs[0],b.inputs["Normal"])
    g=None
    if os.path.exists(T+f"{name}_Eye.png"): g=bpy.data.materials.new(name+" eye"); g.use_nodes=True; q=g.node_tree.nodes["Principled BSDF"]; q.inputs["Roughness"].default_value=.08; g.node_tree.links.new(img(g.node_tree,"Eye","sRGB"),q.inputs["Base Color"])
    w=bpy.data.materials.new(name+" glow"); w.use_nodes=True; q=w.node_tree.nodes["Principled BSDF"]; q.inputs["Base Color"].default_value=(.8,.95,1,1); q.inputs["Emission Color"].default_value=(.62,.88,1,1); q.inputs["Emission Strength"].default_value=14
    k=bpy.data.materials.new(name+" mouth"); k.use_nodes=True; q=k.node_tree.nodes["Principled BSDF"]; q.inputs["Roughness"].default_value=.3; i=k.node_tree.nodes.new("ShaderNodeTexImage"); i.image=bpy.data.images.load(A+"agents/Mouth.png",check_existing=True); k.node_tree.links.new(i.outputs[0],q.inputs["Base Color"])
    for o in objs:
        if o.type!="MESH": continue
        n=o.name.split("PlayerBase_")[-1]
        for i,x in enumerate(list(o.data.materials)): o.data.materials[i]=w if n.startswith("Glow") else k if n.startswith("Mouth") else g if n.startswith("Eye") and g else m
def real(objs,m=1.0,grain=1.0):
    """closer to a photograph: light goes a little into skin, pores and uneven colour on heads and hands, weave and wear in cloth; m: a metre in the scene. For what paint() painted."""
    for o in objs:
        if o.type!="MESH": continue
        bare=any(k in o.name for k in("Head","Hand"))
        for i,x in enumerate(list(o.data.materials)):
            if x is None or not x.name.split(".")[0].endswith("painted"): continue
            key=x.name+(" skin" if bare else " cloth"); q=bpy.data.materials.get(key)
            if q is None:
                q=x.copy(); q.name=key; t=q.node_tree; N=t.nodes.new; L=t.links.new; b=next(n for n in t.nodes if n.type=="BSDF_PRINCIPLED"); co=N("ShaderNodeTexCoord").outputs["Object"]
                def noise(sc,d,r=.6): z=N("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=sc; z.inputs["Detail"].default_value=d; z.inputs["Roughness"].default_value=r; L(co,z.inputs[0]); return z.outputs[0]
                def rng(a,x0,x1,y0,y1): r=N("ShaderNodeMapRange"); L(a,r.inputs[0]); [setattr(r.inputs[j+1],"default_value",v) for j,v in enumerate((x0,x1,y0,y1))]; return r.outputs[0]
                c=b.inputs["Base Color"].links[0].from_socket; mx=N("ShaderNodeMix"); mx.data_type="RGBA"; mx.blend_type="MULTIPLY"; mx.inputs[0].default_value=1; L(c,mx.inputs[6]); g=N("ShaderNodeCombineColor"); w=noise(14 if bare else 5,8,.7 if bare else .6); a,z=((.80,1.12) if bare else (.74,1.14)); L(rng(w,.32,.68,a+(.09 if bare else 0),z),g.inputs[0]); [L(rng(w,.32,.68,a-(.04 if bare else 0),z-(.02 if bare else 0)),g.inputs[j]) for j in(1,2)]; L(g.outputs[0],mx.inputs[7]); L(mx.outputs[2],b.inputs["Base Color"])
                nm=b.inputs["Normal"].links[0].from_node; nm.inputs[0].default_value=1.5 if bare else 1.55; bu=N("ShaderNodeBump"); bu.inputs["Distance"].default_value=(.0013 if bare else .0014)*m*grain; bu.inputs["Strength"].default_value=.55; L(noise(330 if bare else 230,3,.7),bu.inputs["Height"]); L(nm.outputs[0],bu.inputs["Normal"]); L(bu.outputs[0],b.inputs["Normal"])
                r=b.inputs["Roughness"].links[0].from_socket; ma=N("ShaderNodeMath"); ma.operation="MULTIPLY"; L(r,ma.inputs[0]); L(rng(noise(30,5),.35,.65,.74 if bare else .86,1.04),ma.inputs[1]); L(ma.outputs[0],b.inputs["Roughness"])
                if bare: b.inputs["Subsurface Weight"].default_value=.16; b.inputs["Subsurface Radius"].default_value=(1,.32,.16); b.inputs["Subsurface Scale"].default_value=.011*m
                else: b.inputs["Sheen Weight"].default_value=.02; b.inputs["Sheen Roughness"].default_value=.5
            o.data.materials[i]=q
