"""The Airstrike for Ace's picture: the game's own jet and bomb (strike/jet.npz, read out of Studio), its explosions (blast.py's results), sparks, rubble. `from opkit import *` first; places in studs."""
from opkit import *
J=np.load(H+"strike/jet.npz")
def soft(name,col,k,edge=False):
    """light that fades by the mesh's own "keep" values; edge: and towards its outline too, for a round body of light"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); c_=t.nodes.new("ShaderNodeAttribute"); c_.attribute_name="keep"; e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); f_=c_.outputs["Fac"]
    if edge: lw=t.nodes.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value=.5; iv=t.nodes.new("ShaderNodeMath"); iv.operation="SUBTRACT"; iv.inputs[0].default_value=1; t.links.new(lw.outputs["Facing"],iv.inputs[1]); pw=t.nodes.new("ShaderNodeMath"); pw.operation="POWER"; pw.inputs[1].default_value=2; t.links.new(iv.outputs[0],pw.inputs[0]); mu=t.nodes.new("ShaderNodeMath"); mu.operation="MULTIPLY"; t.links.new(f_,mu.inputs[0]); t.links.new(pw.outputs[0],mu.inputs[1]); f_=mu.outputs[0]
    t.links.new(f_,mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(e.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m
def streaks(name,rows,m,EYE,c_=5,N=10):
    """soft streaks that face the eye; rows of (points along it, width at its head, strength), brightest and widest at the head, nothing at the tail"""
    vs=[];ks=[];fs=[]
    for P,wd,k_ in rows:
        b0=len(vs); n=len(P)
        for i,q in enumerate(P):
            u=i/(n-1); d=P[min(i+1,n-1)]-P[max(i-1,0)]; x_=d.cross(EYE-q).normalized(); a=k_*u**1.6*min(1,(1-u)*9+.35)
            for j in range(c_): s=j/(c_-1)*2-1; vs.append(tuple(q+x_*wd*(.25+.75*u)*s/2)); ks.append(a*(1-s*s))
        fs+=[(b0+i*c_+j,b0+i*c_+j+1,b0+(i+1)*c_+j+1,b0+(i+1)*c_+j) for i in range(n-1) for j in range(c_-1)]
    me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.attributes.new("keep","FLOAT","POINT").data.foreach_set("value",ks); me.materials.append(m); o=bpy.data.objects.new(name,me); link(o); o.visible_shadow=False; o.visible_diffuse=False; o.visible_glossy=False; return o
def painted(tid):
    n="Jet "+tid[-4:]
    if n in bpy.data.materials: return bpy.data.materials[n]
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]
    if tid:
        a=J["tex_"+tid][::-1].astype(np.float32)/255; im=bpy.data.images.new(n,a.shape[1],a.shape[0]); im.pixels.foreach_set(np.dstack((a,np.ones(a.shape[:2],np.float32))).ravel()); im.pack(); i=m.node_tree.nodes.new("ShaderNodeTexImage"); i.image=im; m.node_tree.links.new(i.outputs[0],b.inputs["Base Color"]); b.inputs["Roughness"].default_value=.48; b.inputs["Metallic"].default_value=.35
    else: b.inputs["Base Color"].default_value=(.02,.025,.03,1); b.inputs["Roughness"].default_value=.06
    return m
def part(k,mirror=False,middle=False):
    v=J[k+"_v"].astype(float).copy(); f=J[k+"_f"].astype(int); g=J[k+"_g"].astype(int); uv=J[k+"_u"]
    if middle: v-=(v.min(0)+v.max(0))/2
    if mirror: v[:,0]*=-1; f=f[:,::-1]; g=g[:,::-1]
    v=np.stack((-v[:,0],v[:,2],v[:,1]),1)      # Roblox's up is y; here z, and the nose +y
    me=bpy.data.meshes.new(k); me.from_pydata(v.tolist(),[],f.tolist()); u=me.uv_layers.new(name="UVMap"); c=uv[g.ravel()].copy(); c[:,1]=1-c[:,1]; u.data.foreach_set("uv",c.astype(np.float32).ravel()); me.materials.append(painted(str(J[k+"_t"]))); [setattr(p,"use_smooth",True) for p in me.polygons]; me.set_sharp_from_angle(angle=math.radians(35)); return me
def jet(at,way,bank,scale=3.2,burn=26):
    """the FighterJet, its nose along `way`, rolled by `bank` degrees, its burner lit; the missiles are gone (they are the bombs)"""
    d=way.normalized(); x=d.cross(V((0,0,1))).normalized(); z=x.cross(d); R=Matrix((x,d,z)).transposed()@Matrix.Rotation(math.radians(bank),3,"Y"); M=Matrix.Translation(at)@R.to_4x4()@Matrix.Scale(scale,4); out=[]
    for k in J["names"]:
        k=str(k)
        if k.startswith("Missile"): continue
        for mir in((False,True) if k=="FuelTank_L" else (False,)): o=bpy.data.objects.new("jet "+k,part(k,mir)); link(o); o.matrix_world=M; out.append(o)
    n0=J["Nozzle_v"]; c=(n0.min(0)+n0.max(0))/2; q=lambda y,r,a:M@V((-c[0]+r*math.cos(a),float(n0[:,2].min())+.5+y,float(c[1])+r*math.sin(a)))      # the burner: a soft cone of light, white blue at the nozzle, orange behind
    for nm,col,L,r0,k in(("burner",(1,.42,.12),6.2,.46,burn*.35),("burner core",(.62,.78,1),3.0,.30,burn)):
        vs=[];ks=[]; na,nl=24,12
        for i in range(nl+1): u=i/nl; vs+=[tuple(q(-L*u,r0*(1-u)**.75+.01,2*math.pi*j/na)) for j in range(na)]; ks+=[(1-u)**1.5*.8]*na
        me=bpy.data.meshes.new(nm); me.from_pydata(vs,[],[(i*na+j,i*na+(j+1)%na,(i+1)*na+(j+1)%na,(i+1)*na+j) for i in range(nl) for j in range(na)]); me.attributes.new("keep","FLOAT","POINT").data.foreach_set("value",ks); me.materials.append(soft(nm,col,k,True)); o=bpy.data.objects.new(nm,me); link(o); o.visible_shadow=False; o.visible_diffuse=False; out.append(o)
    return out,M
def bomb(at,way,scale=4.8):
    d=way.normalized(); x=d.cross(V((0,0,1))).normalized(); M=Matrix.Translation(at)@Matrix((x,d,x.cross(d))).transposed().to_4x4()@Matrix.Scale(scale,4); o=bpy.data.objects.new("bomb",part("MissileTip_L",middle=True)); link(o); o.matrix_world=M; return o
def fireball(name,flame,thick,soot=(.030,.027,.026)):
    """what blast.py made: glows by its heat, from dark red to yellow white, as thick as there is gas; what has burnt out is soot that catches the light"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; at_=lambda n:(lambda q:(setattr(q,"attribute_name",n),q.outputs["Fac"])[1])(N("ShaderNodeAttribute"))
    def ma(op,a,b): q=N("ShaderNodeMath"); q.operation=op; [L(v,q.inputs[i]) if hasattr(v,"links") else setattr(q.inputs[i],"default_value",v) for i,v in enumerate((a,b))]; return q.outputs[0]
    he,de=at_("heat"),at_("dens"); rp=N("ShaderNodeValToRGB"); el=rp.color_ramp.elements; el[0].position=.10; el[0].color=(0,0,0,1); el[1].position=1; el[1].color=(3.4,2.9,1.5,1)
    for q_,c_ in((.20,(.16,.012,0,1)),(.34,(.72,.12,0,1)),(.50,(1.25,.42,.004,1)),(.68,(2.1,1.12,.16,1)),(.84,(2.8,2.15,.80,1))): e_=el.new(q_); e_.color=c_
    L(ma("MULTIPLY",he,float(E_("HEAT","1.12"))),rp.inputs[0]); ss=N("ShaderNodeMapRange"); ss.interpolation_type="SMOOTHSTEP"; ss.inputs[1].default_value=.10; ss.inputs[2].default_value=.70; ss.inputs[4].default_value=thick; L(ma("MAXIMUM",de,he),ss.inputs[0]); s_=ss.outputs[0]
    e=N("ShaderNodeEmission"); L(rp.outputs[0],e.inputs[0]); L(ma("MULTIPLY",s_,flame),e.inputs[1]); a=N("ShaderNodeVolumeAbsorption"); a.inputs[0].default_value=(0,0,0,1); L(ma("MULTIPLY",s_,.75),a.inputs[1]); c=N("ShaderNodeVolumeScatter"); c.inputs[0].default_value=(*[v*2.5 for v in soot],1); c.inputs["Anisotropy"].default_value=.1; L(ma("MULTIPLY",s_,.25),c.inputs[1]); a1=N("ShaderNodeAddShader"); a2=N("ShaderNodeAddShader"); L(e.outputs[0],a1.inputs[0]); L(a.outputs[0],a1.inputs[1]); L(a1.outputs[0],a2.inputs[0]); L(c.outputs[0],a2.inputs[1]); L(a2.outputs[0],N("ShaderNodeOutputMaterial").inputs[1]); return m
def smoke(name,thick,col):
    """the grey smoke the game throws out round it (5e5e5e)"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; a=N("ShaderNodeAttribute"); a.attribute_name="dens"; r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHSTEP"; r.inputs[1].default_value=.08; r.inputs[2].default_value=.8; r.inputs[4].default_value=thick; L(a.outputs["Fac"],r.inputs[0]); v=N("ShaderNodeVolumeScatter"); v.inputs[0].default_value=(*col,1); v.inputs["Anisotropy"].default_value=.2; L(r.outputs[0],v.inputs[1]); b=N("ShaderNodeVolumeAbsorption"); b.inputs[0].default_value=(*col,1); L(r.outputs[0],b.inputs[1]); s=N("ShaderNodeAddShader"); L(v.outputs[0],s.inputs[0]); L(b.outputs[0],s.inputs[1]); L(s.outputs[0],N("ShaderNodeOutputMaterial").inputs[1]); return m
def sparks(c,far,n,EYE,clear,floor,near=.25):
    """thrown out from c in every direction, `far` studs at most, falling a little: rows for streaks()"""
    R=[]
    for _ in range(n):
        d=V((random.gauss(0,1),random.gauss(0,1),abs(random.gauss(.25,.9)))).normalized(); l=far*rnd(near,1)**.8; ln=far*rnd(.06,.20); P=[]
        for i in range(8): s=l-ln*(1-i/7); P.append(c+d*s+V((0,0,-.0045*s*s)))
        if min(q.z for q in P)<floor+.15 or min((q-EYE).length for q in P)<16 or any((q-EYE).normalized().cross((k-EYE).normalized()).length<a for k,a in clear for q in P): continue
        R.append((P,far*(.0009+.0040*random.random()**4),rnd(.35,1)))
    return R
def rubble(places,floor):
    """broken lumps of the ground in the air"""
    import bmesh
    m=bpy.data.materials.new("Rubble"); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(.055,.048,.042,1); b.inputs["Roughness"].default_value=.95; out=[]
    for q,s in places:
        if q.z<floor+s: continue
        bm=bmesh.new(); [bm.verts.new(V((rnd(-1,1),rnd(-1,1),rnd(-.7,.7))).normalized()*rnd(.55,1.1)) for _ in range(14)]; bmesh.ops.convex_hull(bm,input=bm.verts); me=bpy.data.meshes.new("rubble"); bm.to_mesh(me); bm.free(); me.materials.append(m); o=bpy.data.objects.new("rubble",me); link(o); o.location=q; o.scale=(s*rnd(.7,1.3),s,s*rnd(.6,1)); o.rotation_euler=(rnd(0,6),rnd(0,6),rnd(0,6)); out.append(o)
    return out
