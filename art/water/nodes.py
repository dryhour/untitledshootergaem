"""G: short ways to wire up a material's nodes (from art/towers/truck/bake.py, which is not in the repo)"""
import bpy
class G:
    def __init__(s,m): m.use_nodes=True; s.t=m.node_tree; s.t.nodes.clear()
    def n(s,kind_,**k):
        q=s.t.nodes.new(kind_); [setattr(q,a,b) for a,b in k.items()]; return q
    def l(s,a,b): s.t.links.new(a,b)
    def set(s,sock,v):
        if isinstance(v,bpy.types.NodeSocket): s.l(v,sock)
        else: sock.default_value=v
    def m(s,op,a,b=0.,c=0.): q=s.n('ShaderNodeMath',operation=op); s.set(q.inputs[0],a); s.set(q.inputs[1],b); s.set(q.inputs[2],c); return q.outputs[0]
    def ss(s,x,a,b): q=s.n('ShaderNodeMapRange',interpolation_type='SMOOTHSTEP'); s.set(q.inputs[0],x); q.inputs[1].default_value=a; q.inputs[2].default_value=b; return q.outputs[0]
    def mix(s,a,b,f,mode='MIX'):
        q=s.n('ShaderNodeMix',data_type='RGBA',blend_type=mode); s.set(q.inputs[0],f); w=lambda v:(*v,1) if isinstance(v,tuple) and len(v)==3 else v; s.set(q.inputs[6],w(a)); s.set(q.inputs[7],w(b)); return q.outputs[2]
    def noise(s,vec,scale,det=5,rough=.6,stretch=None):
        if stretch: mp=s.n('ShaderNodeMapping'); mp.inputs[3].default_value=stretch; s.l(vec,mp.inputs[0]); vec=mp.outputs[0]
        q=s.n('ShaderNodeTexNoise'); s.l(vec,q.inputs['Vector']); q.inputs['Scale'].default_value=scale; q.inputs['Detail'].default_value=det; q.inputs['Roughness'].default_value=rough; return q.outputs[0]
