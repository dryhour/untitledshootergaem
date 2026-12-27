"""Falling water for the operator pictures: a curtain that pours from a line in the air, its spray, its mist, loose drops. `from opkit import *` first; places in studs, sizes given in metres (S studs each)."""
from opkit import *
def falling(name,foam=1.0,seed=0.0,thin=.0):
    """water of a curtain; uv: metres along it and metres down. Clear dark ropes, white where air is beaten into it, holes where it has torn; "keep" fades it out"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; uv=N("ShaderNodeUVMap").outputs[0]
    def noise(sx,sy,det,rough,dist,off):
        mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(sx,sy,1); mp.inputs["Location"].default_value=(off+seed,off*1.7+seed,seed); L(uv,mp.inputs[0]); n=N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=1; n.inputs["Detail"].default_value=det; n.inputs["Roughness"].default_value=rough; n.inputs["Distortion"].default_value=dist; L(mp.outputs[0],n.inputs[0]); return n.outputs[0]
    def ramp(a,x0,x1,y0=0,y1=1): r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHSTEP"; L(a,r.inputs[0]); [setattr(r.inputs[i+1],"default_value",v) for i,v in enumerate((x0,x1,y0,y1))]; return r.outputs[0]
    def math_(op,a,b):
        q=N("ShaderNodeMath"); q.operation=op
        for i,v in enumerate((a,b)): L(v,q.inputs[i]) if hasattr(v,"links") else setattr(q.inputs[i],"default_value",v)
        return q.outputs[0]
    big=noise(3.2,.42,5,.55,.5,3.1); rope=noise(13,.75,8,.62,.7,7.7); hair=noise(46,2.2,6,.66,.35,1.3); ka=N("ShaderNodeAttribute"); ka.attribute_name="keep"; ha=N("ShaderNodeAttribute"); ha.attribute_name="air"
    body=math_("ADD",math_("MULTIPLY",big,.45),math_("ADD",math_("MULTIPLY",rope,.40),math_("MULTIPLY",hair,.15)))
    white=math_("MULTIPLY",ramp(math_("ADD",body,math_("MULTIPLY",ha.outputs["Fac"],.07)),.500,.600),foam); hole=ramp(body,.385+thin,.470+thin)
    bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.9; bu.inputs["Distance"].default_value=.11; L(math_("ADD",math_("MULTIPLY",rope,1.0),math_("MULTIPLY",hair,.35)),bu.inputs["Height"])
    clear=N("ShaderNodeBsdfTransparent"); clear.inputs[0].default_value=(.60,.79,.84,1); sh=N("ShaderNodeBsdfGlossy"); sh.inputs["Roughness"].default_value=.07; sh.inputs[0].default_value=(.95,.98,1,1); L(bu.outputs[0],sh.inputs["Normal"]); fr=N("ShaderNodeFresnel"); fr.inputs[0].default_value=1.55; L(bu.outputs[0],fr.inputs["Normal"]); deep=N("ShaderNodeBsdfTranslucent"); deep.inputs[0].default_value=(.045,.200,.245,1); L(bu.outputs[0],deep.inputs["Normal"])
    a1=N("ShaderNodeMixShader"); a1.inputs[0].default_value=.50; L(clear.outputs[0],a1.inputs[1]); L(deep.outputs[0],a1.inputs[2]); a2=N("ShaderNodeMixShader"); L(fr.outputs[0],a2.inputs[0]); L(a1.outputs[0],a2.inputs[1]); L(sh.outputs[0],a2.inputs[2])
    df=N("ShaderNodeBsdfDiffuse"); df.inputs[0].default_value=(.80,.90,.95,1); tl=N("ShaderNodeBsdfTranslucent"); tl.inputs[0].default_value=(.80,.90,.94,1); [L(bu.outputs[0],q.inputs["Normal"]) for q in(df,tl)]; w1=N("ShaderNodeMixShader"); w1.inputs[0].default_value=.5; L(df.outputs[0],w1.inputs[1]); L(tl.outputs[0],w1.inputs[2]); a3=N("ShaderNodeMixShader"); L(white,a3.inputs[0]); L(a2.outputs[0],a3.inputs[1]); L(w1.outputs[0],a3.inputs[2])
    # near its torn edges the fade eats the thin parts first
    al=math_("MULTIPLY",hole,1.0); k=ka.outputs["Fac"]; al=math_("MULTIPLY",al,ramp(math_("ADD",math_("MULTIPLY",k,1.35),math_("SUBTRACT",rope,.75)),.0,.28)); no=N("ShaderNodeBsdfTransparent"); a4=N("ShaderNodeMixShader"); L(al,a4.inputs[0]); L(no.outputs[0],a4.inputs[1]); L(a3.outputs[0],a4.inputs[2]); L(a4.outputs[0],N("ShaderNodeOutputMaterial").inputs[0]); return m
def curtain(A,B,top,floor,mat,side,off=0.0,lag=.5,amp=.05,part=None,seed=1,slope=0.0):
    """from A to B (B under the drone), from height `top` to `floor`; `lag`: how far, in metres, its foot hangs back at B; part(P): how much is left of it at a place (1 all, 0 none)"""
    g=np.random.default_rng(seed); run=B-A; L_=run.length/S; d=run.normalized(); H_=(top-floor)/S; nx,nz=int(L_*70),70; ph=g.uniform(0,6.28,14); fq=g.uniform(1.5,15,14); vs=[];kp=[];ai=[];uvs=[]
    for j in range(nz+1):
        v=j/nz; z=top-(top-floor)*v
        for i in range(nx+1):
            u=i/nx*L_; bend=sum(math.sin(fq[k]*u+ph[k]+v*(.6+.25*k%2))/(1+fq[k]*.35) for k in range(14)); y=off+amp*bend*(.25+1.1*v)+slope*math.sqrt(v)
            front=L_-lag*math.sqrt(v)-u; e=max(0,min(1,front/.22)); P=A+d*u*S+side*y*S; P.z=z+(1-v)*S*.012*math.sin(u*5+ph[3]); q=(part(P) if part else 1)*min(1,max(0,.06+(v+.012*math.sin(u*9+ph[1])+.012*math.sin(u*31+ph[2]))/.16)); vs.append(tuple(P)); kp.append(e*q); ai.append(v**1.4+max(0,1-front/.7)*.5+(1-q)*1.2); uvs.append((u,v*H_))
    fs=[(j*(nx+1)+i,j*(nx+1)+i+1,(j+1)*(nx+1)+i+1,(j+1)*(nx+1)+i) for j in range(nz) for i in range(nx)]; me=bpy.data.meshes.new("curtain"); me.from_pydata(vs,[],fs); [me.attributes.new(n,"FLOAT","POINT").data.foreach_set("value",x) for n,x in(("keep",kp),("air",ai))]; uv=me.uv_layers.new(); vi=np.empty(len(me.loops),np.int32); me.loops.foreach_get("vertex_index",vi); uv.data.foreach_set("uv",np.array(uvs,np.float32)[vi].ravel()); [setattr(f,"use_smooth",True) for f in me.polygons]; me.materials.append(mat); o=bpy.data.objects.new("curtain",me); link(o); return o
def drop_mat():
    """clear drops: they mirror the sky, bend what is behind them, and catch the light"""
    m=bpy.data.materials.new("Drops"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; r=N("ShaderNodeBsdfRefraction"); r.inputs["IOR"].default_value=1.33; r.inputs[0].default_value=(.93,.98,1,1); r.inputs["Roughness"].default_value=.02; g=N("ShaderNodeBsdfGlossy"); g.inputs["Roughness"].default_value=.05; f=N("ShaderNodeFresnel"); f.inputs[0].default_value=1.5; a=N("ShaderNodeMixShader"); L(f.outputs[0],a.inputs[0]); L(r.outputs[0],a.inputs[1]); L(g.outputs[0],a.inputs[2]); tl=N("ShaderNodeBsdfTranslucent"); tl.inputs[0].default_value=(.85,.95,1,1); b=N("ShaderNodeMixShader"); b.inputs[0].default_value=.34; L(a.outputs[0],b.inputs[1]); L(tl.outputs[0],b.inputs[2]); L(b.outputs[0],N("ShaderNodeOutputMaterial").inputs[0]); return m
def spray(D,mat):
    """D: (place, velocity in m/s, radius in metres); round when slow, drawn out when fast"""
    import bmesh
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1); v0=np.array([v.co for v in bm.verts],np.float32); f0=np.array([[v.index for v in f.verts] for f in bm.faces],np.int32); bm.free(); n=len(D); vs=np.empty((n,len(v0),3),np.float32); g=np.random.default_rng(5)
    for i,(P,v,r) in enumerate(D):
        sp=v.length; R=np.array((v.normalized() if sp>1e-6 else V((0,0,1))).to_track_quat("Z","Y").to_matrix(),np.float32); k=1+min(sp*.16,1.5); q=v0*(1+.16*np.sin(v0[:,[1,2,0]]*3+g.uniform(0,6,3))); q=q*np.array((r*k**-.35,r*k**-.35,r*k)); q[:,:2]*=np.clip(1-.28*v0[:,2:3]*(k-1),.25,1.5); vs[i]=(q@R.T)*S+np.array(P)
    me=bpy.data.meshes.new("spray"); me.from_pydata(vs.reshape(-1,3),[],(f0[None]+np.arange(n)[:,None,None]*len(v0)).reshape(-1,3)); me.polygons.foreach_set("use_smooth",np.ones(len(me.polygons),bool)); me.materials.append(mat); o=bpy.data.objects.new("spray",me); link(o); return o
def thrown(P,v,t): return P+(v*t+V((0,0,-4.9*t*t)))*S,v+V((0,0,-9.8*t))
def mist(A,B,floor,high,wide,k,col=(.82,.92,.97),seed=0):
    """fine spray hanging at the foot: thick on the line, thinning up and out"""
    d=(B-A); L_=d.length; import bmesh
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); me=bpy.data.meshes.new("mist"); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new("mist",me); link(o); o.location=(A+B)/2; o.location.z=floor+high*S/2+.02; o.scale=(L_+wide*S,wide*2*S,high*S); o.rotation_euler=(0,0,math.atan2(d.y,d.x))
    m=bpy.data.materials.new("Mist"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; v=N("ShaderNodeVolumeScatter"); v.inputs["Color"].default_value=(*col,1); v.inputs["Anisotropy"].default_value=.35; co=N("ShaderNodeTexCoord"); s=N("ShaderNodeSeparateXYZ"); L(co.outputs["Generated"],s.inputs[0]); ge=N("ShaderNodeNewGeometry"); n=N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=.55; n.inputs["Detail"].default_value=6; n.inputs["Roughness"].default_value=.62; n.inputs["Distortion"].default_value=.6; mp=N("ShaderNodeMapping"); mp.inputs["Location"].default_value=(seed,seed,0); L(ge.outputs["Position"],mp.inputs[0]); L(mp.outputs[0],n.inputs[0])
    def ex(src,code):
        a=src
        for op,b in code: q=N("ShaderNodeMath"); q.operation=op; L(a,q.inputs[0]); q.inputs[1].default_value=b; a=q.outputs[0]
        return a
    def mul(a,b): q=N("ShaderNodeMath"); q.operation="MULTIPLY"; L(a,q.inputs[0]); L(b,q.inputs[1]); return q.outputs[0]
    across=ex(s.outputs[1],(("SUBTRACT",.5),("ABSOLUTE",0),("MULTIPLY",-2),("ADD",1),("POWER",1.6))); upw=ex(s.outputs[2],(("MULTIPLY",-1),("ADD",1),("POWER",2.6))); ends=ex(s.outputs[0],(("SUBTRACT",.5),("ABSOLUTE",0),("MULTIPLY",-2),("ADD",1),("MULTIPLY",5),("MINIMUM",1)))
    c=N("ShaderNodeMapRange"); c.interpolation_type="SMOOTHSTEP"; c.inputs[1].default_value=.36; c.inputs[2].default_value=.66; L(n.outputs[0],c.inputs[0]); L(ex(mul(mul(across,upw),mul(ends,c.outputs[0])),(("MULTIPLY",k),)),v.inputs["Density"]); L(v.outputs[0],N("ShaderNodeOutputMaterial").inputs[1]); me.materials.append(m); o.visible_shadow=False; return o
