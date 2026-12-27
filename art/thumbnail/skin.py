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
