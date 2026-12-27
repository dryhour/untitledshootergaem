"""Small things for the scope picture: rounds in flight, a muzzle flash, drops of water."""
import bpy,math,random
import numpy as np
from mathutils import Vector as V,Matrix
def copper():
    m=bpy.data.materials.new("Copper"); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(1,.58,.27,1); b.inputs["Metallic"].default_value=.85; b.inputs["Roughness"].default_value=.28; return m
ROWS=[(-1.30,.30),(-1.27,.34),(-.95,.40),(-.42,.40),(-.40,.365),(-.28,.365),(-.26,.40),(.02,.40),(.25,.385),(.50,.345),(.75,.275),(.95,.195),(1.12,.115),(1.22,.065),(1.25,.03)]
def bullet(sc,m,at,go,size,n=64):
    vs=[(r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n),y) for y,r in ROWS for i in range(n)]; k_=len(ROWS); fs=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for k in range(k_-1) for i in range(n)]+[tuple(range(n))[::-1],tuple(range((k_-1)*n,k_*n))]
    me=bpy.data.meshes.new("round"); me.from_pydata(vs,[],fs); [setattr(f,"use_smooth",True) for f in me.polygons]; me.materials.append(m); o=bpy.data.objects.new("round",me); sc.collection.objects.link(o); o.matrix_world=Matrix.Translation(at)@go.to_track_quat("Z","Y").to_matrix().to_4x4()@Matrix.Scale(size,4); return o
def flash(sc,at,eye,size,k,N=384):
    """a small star of burning gas that faces us"""
    y,x=np.mgrid[0:N,0:N]/(N-1)*2-1; r=np.hypot(x,y); a=np.arctan2(y,x); g=np.random.default_rng(3); f=np.exp(-(r/.16)**2)*1.2
    for i in range(7): b=i*2*math.pi/7+g.uniform(-.25,.25); l=g.uniform(.45,.95); u=x*np.cos(b)+y*np.sin(b); q=-x*np.sin(b)+y*np.cos(b); w=.10*np.clip(1-u/l,0,1)+.004; f=np.maximum(f,np.exp(-(q/w)**2)*np.clip(1-u/l,0,1)**.8*(u>0))
    f=np.clip(f,0,1); im=np.zeros((N,N,4),np.float32); im[...,0]=1; im[...,1]=.22+.68*f; im[...,2]=.04+.66*f**2; im[...,3]=np.clip(f*1.3,0,1)*np.clip((1-r)*6,0,1); im[...,:3]*=im[...,3:]      # float pictures hold colour already weighted by alpha
    i=bpy.data.images.new("flash",N,N,alpha=True,float_buffer=True); i.pixels.foreach_set(im.ravel()); i.pack(); m=bpy.data.materials.new("flash"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); n=t.nodes.new("ShaderNodeTexImage"); n.image=i; e=t.nodes.new("ShaderNodeEmission"); e.inputs[1].default_value=k; t.links.new(n.outputs[0],e.inputs[0]); tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); t.links.new(n.outputs[1],mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(e.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    s=size/2; me=bpy.data.meshes.new("flash"); me.from_pydata([(-s,-s,0),(s,-s,0),(s,s,0),(-s,s,0)],[],[(0,1,2,3)]); u=me.uv_layers.new(); [setattr(l,"uv",c) for l,c in zip(u.data,((0,0),(1,0),(1,1),(0,1)))]; me.materials.append(m); o=bpy.data.objects.new("flash",me); sc.collection.objects.link(o); o.matrix_world=Matrix.Translation(at)@(eye-at).to_track_quat("Z","Y").to_matrix().to_4x4(); o.visible_shadow=False; o.visible_diffuse=False
def beads(sc,objs,eye,look,n,S):
    """drops standing on what faces up or toward us, near the eye"""
    dg=bpy.context.evaluated_depsgraph_get(); C=[];W=[]; rg=np.random.default_rng(2)
    for o in objs:
        ev=o.evaluated_get(dg); me=ev.to_mesh(); M=o.matrix_world; N=M.to_3x3().inverted().transposed()
        for p in me.polygons:
            c=M@p.center; d=c-eye; nn=(N@p.normal).normalized()
            if d.dot(look)>.1 and d.length<3.2 and nn.dot(d)<0 and nn.z>-.25: C.append((c,nn,[M@me.vertices[i].co for i in p.vertices])); W.append(p.area)
        ev.to_mesh_clear()
    if not C: print("BEADS none"); return
    W=np.array(W); vs=[];fs=[]; pick=rg.choice(len(C),n,p=W/W.sum()); U=8; Hh=4
    for i in pick:
        c,nn,v=C[i]; w=rg.dirichlet(np.ones(len(v))); P=sum((q*float(k) for q,k in zip(v,w)),V((0,0,0))); r=float(rg.uniform(.0006,.0019)**1.0)*S; M=nn.to_track_quat("Z","Y").to_matrix(); b=len(vs)
        for j in range(Hh):
            th=j/Hh*math.pi/2; [vs.append(tuple(P+M@V((math.cos(th)*math.cos(2*math.pi*k/U)*r,math.cos(th)*math.sin(2*math.pi*k/U)*r,math.sin(th)*r*.62)))) for k in range(U)]
        vs.append(tuple(P+nn*r*.62)); fs+=[(b+j*U+k,b+j*U+(k+1)%U,b+(j+1)*U+(k+1)%U,b+(j+1)*U+k) for j in range(Hh-1) for k in range(U)]+[(b+(Hh-1)*U+k,b+(Hh-1)*U+(k+1)%U,b+Hh*U) for k in range(U)]
    m=bpy.data.materials.new("Water"); m.use_nodes=True; q=m.node_tree.nodes["Principled BSDF"]; q.inputs["Base Color"].default_value=(1,1,1,1); q.inputs["Roughness"].default_value=.02; q.inputs["IOR"].default_value=1.33; q.inputs["Transmission Weight"].default_value=1
    me=bpy.data.meshes.new("beads"); me.from_pydata(vs,[],fs); [setattr(f,"use_smooth",True) for f in me.polygons]; me.materials.append(m); o=bpy.data.objects.new("beads",me); sc.collection.objects.link(o); o.visible_shadow=False; print("BEADS",n)
