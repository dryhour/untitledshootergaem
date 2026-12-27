# the shot and the electricity (run inside scene.py)
def card(at,size,img,k,look=None,spin=0,aspect=1):
    """a flat picture turned to the camera; img: H x W x 4 array, light added by its alpha"""
    h,w_=img.shape[:2]; im=bpy.data.images.new("card",w_,h,alpha=True,float_buffer=True); im.pixels.foreach_set(img.astype(np.float32).ravel()); im.pack()
    m=bpy.data.materials.new("card"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); i=t.nodes.new("ShaderNodeTexImage"); i.image=im; e=t.nodes.new("ShaderNodeEmission"); e.inputs[1].default_value=k; t.links.new(i.outputs[0],e.inputs[0]); tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); t.links.new(i.outputs[1],mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(e.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    me=bpy.data.meshes.new("card"); x,y=size*aspect/2,size/2; me.from_pydata([(-x,-y,0),(x,-y,0),(x,y,0),(-x,y,0)],[],[(0,1,2,3)]); u=me.uv_layers.new(); [setattr(l,"uv",c) for l,c in zip(u.data,((0,0),(1,0),(1,1),(0,1)))]; me.materials.append(m)
    o=bpy.data.objects.new("card",me); sc.collection.objects.link(o); z=(C-at).normalized(); X=(look-z*look.dot(z)).normalized() if look is not None else V((0,0,1)).cross(z).normalized(); M=Matrix((X,z.cross(X),z)).transposed()@Matrix.Rotation(spin,3,"Z"); o.matrix_world=Matrix.Translation(at)@M.to_4x4(); o.visible_shadow=False; o.visible_diffuse=False; o.visible_glossy=False; return o
N=512; yy,xx=np.mgrid[0:N,0:N]/(N-1)*2-1; rr=np.hypot(xx,yy); ang=np.arctan2(yy,xx)
def cloud(seed,p=1.75):
    """soft drifting noise, about -1..1"""
    g=np.random.default_rng(seed); fx_,fy_=np.meshgrid(np.fft.fftfreq(N)*N,np.fft.fftfreq(N)*N); k=np.hypot(fx_,fy_); k[0,0]=1; z=np.fft.ifft2(np.fft.fft2(g.standard_normal((N,N)))*np.where(k<2,0,k**-p)*np.exp(-(k/150)**2)).real; return z/(2*z.std())
soft=lambda e0,e1,x_:(lambda t_:t_*t_*(3-2*t_))(np.clip((x_-e0)/(e1-e0),0,1))
def flash(seed=3):
    """burning gas out of the brake: a tongue forward (+x) and jets out of the side ports, ragged by noise"""
    n1,n2=cloud(seed,1.6),cloud(seed+1,1.6); X_=xx+n1*.055; Y_=yy+n2*.055; f=np.zeros((N,N))
    for a0,l,wd in((0,1.25,.20),(1.25,.62,.13),(-1.25,.62,.13),(.40,.80,.10),(-.36,.86,.10),(2.0,.38,.12),(-2.0,.38,.12)):
        u=(X_+.42)*math.cos(a0)+Y_*math.sin(a0); q_=-(X_+.42)*math.sin(a0)+Y_*math.cos(a0); t_=np.clip(u/l,0,1); w_=wd*(.25+1.1*np.sqrt(t_)*(1-t_)**.7*1.6); f=np.maximum(f,np.exp(-(q_/w_)**2*2.2)*(1-t_)**1.1*(u>-.04))
    f=np.maximum(f,np.exp(-((X_+.40)**2+Y_**2)/.014)); f=np.clip(f*(1+.55*cloud(seed+2,1.3)),0,1.2)*soft(1,.8,np.maximum(np.abs(xx),np.abs(yy))); h=np.clip(f,0,1); im=np.zeros((N,N,4)); im[...,0]=1; im[...,1]=.16+.72*h**.9; im[...,2]=.02+.78*h**2.2; im[...,3]=soft(.03,.75,f); return im
def puff(seed,col,dens=.8):
    n1,n2=cloud(seed),cloud(seed+50); q_=rr+.42*n1; al=soft(.95,.15,q_)*soft(1,.72,rr); sh=np.clip(.80+.9*(np.roll(n1,(-16,12),(0,1))-n1)+.35*yy+.12*n2,.3,1.6); im=np.zeros((N,N,4)); im[...,:3]=np.array(col)*sh[...,None]; im[...,3]=al*dens*(.75+.25*np.clip(n2,-1,1)); return im
far=(hit-mz).length/S
card(mz+shot*.17*S,.44*S,flash(),3.0,look=shot)
for i,(dd,s_,kk) in enumerate(((.10,.40,.17),(.28,.46,.13))): card(mz+shot*dd*S+V((0,0,rnd(.05,.2)*S)),s_*S,puff(5+i,(.66,.60,.56),kk),.5,spin=rnd(0,6))
# the bullet, and the air it tears
brass=bpy.data.materials.new("Copper"); brass.use_nodes=True; b_=brass.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value=(.85,.42,.20,1); b_.inputs["Metallic"].default_value=1; b_.inputs["Roughness"].default_value=.22
def spun(rows,n=40):
    vs=[];fs=[]
    for y_,r_ in rows: vs+=[(r_*math.cos(2*math.pi*i/n),r_*math.sin(2*math.pi*i/n),y_) for i in range(n)]
    for k in range(len(rows)-1): fs+=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for i in range(n)]
    fs+=[tuple(range(n))[::-1],tuple(range((len(rows)-1)*n,len(rows)*n))]; me=bpy.data.meshes.new("spun"); me.from_pydata(vs,[],fs); [setattr(f,"use_smooth",True) for f in me.polygons]; return me
def put(me,m,at,d_,s_): me.materials.append(m); o=bpy.data.objects.new("spun",me); sc.collection.objects.link(o); o.matrix_world=Matrix.Translation(at)@d_.to_track_quat("Z","Y").to_matrix().to_4x4()@Matrix.Scale(s_,4); return o
B0=mz+shot*far*.60*S; BL=C+(B0-C)*.52; aimb=(hit-BL).normalized(); go=(BL-mz).normalized(); lead=(go*.75+aimb*.25).normalized(); LB=.105*S      # nearer to us than the straight line: from here it still lies on it
put(spun([(-1.0,.40),(-.95,.44),(-.7,.47),(-.68,.44),(-.62,.44),(-.60,.47),(.0,.47),(.3,.44),(.6,.35),(.85,.22),(1.02,.10),(1.08,.03)]),brass,BL,lead,LB)
side=lead.cross(V((0,0,1))).normalized(); upb=side.cross(lead); L=(BL-mz).length/S; at_=lambda k_:mz+(BL-mz)*k_     # k_: 0 at the muzzle, 1 at the bullet
line([at_(.10),at_(.97)],.020,glow("Trace",(1,.62,.30),5),False)
def soft_mat(name,col,k):
    """light that fades by the mesh's own "keep" values"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); c_=t.nodes.new("ShaderNodeAttribute"); c_.attribute_name="keep"; e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); t.links.new(c_.outputs["Fac"],mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(e.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m
airm=soft_mat("Air",(.62,.84,1),1.5)
def ring(k_,rad,w_,al):
    """a ring of squeezed air round the bullet's path: a shallow cone, bright at its rim"""
    n_=72; vs=[];ks=[]; c0=at_(k_); ph=rnd(0,6)
    for rf,af,bk in((.55,0,.10),(.82,.30,.03),(.95,1,0),(1.0,.35,0),(1.06,0,0)):
        for i in range(n_): a_=2*math.pi*i/n_; w1=1+.02*math.sin(a_*5+ph); vs.append(tuple(c0+(side*math.cos(a_)+upb*math.sin(a_))*rad*rf*w1*S+go*bk*rad*S)); ks.append(af*al*(.7+.3*math.sin(a_*3+ph)))
    me=bpy.data.meshes.new("ring"); me.from_pydata(vs,[],[(q_*n_+i,q_*n_+(i+1)%n_,(q_+1)*n_+(i+1)%n_,(q_+1)*n_+i) for q_ in range(4) for i in range(n_)]); me.attributes.new("keep","FLOAT","POINT").data.foreach_set("value",ks); me.materials.append(airm); o=bpy.data.objects.new("ring",me); sc.collection.objects.link(o); o.visible_shadow=False; o.visible_diffuse=False
for k_,rad,al in((.975,.082,.55),(.90,.115,.34),(.78,.125,.22),(.62,.12,.14)): ring(k_,rad,.05,al)
def helix(a0,r0,m,rad,turns,k0,k1):
    n_=260; line([at_(k0+(k1-k0)*i/n_)+(side*math.cos(a0+turns*2*math.pi*i/n_)+upb*math.sin(a0+turns*2*math.pi*i/n_))*r0*S*(1.25-.75*i/n_)+V((rnd(-1,1),rnd(-1,1),rnd(-1,1)))*.014 for i in range(n_+1)],rad,m,False)
for a0 in(0,2.1,4.2): helix(a0,.050,thin if a0 else core,.0075,6,.30,1.0)
for i in range(9): bolt(BL-lead*rnd(.2,1.0)*LB,BL-lead*rnd(.6,2.6)*LB+(side*rnd(-1,1)+upb*rnd(-1,1))*.17*S,.0075,None,2,core if i<4 else thin,5)
lamp_=bpy.data.lights.new("b","POINT"); lamp_.energy=60; lamp_.color=(.4,.7,1); lamp_.shadow_soft_size=.2; o=bpy.data.objects.new("b",lamp_); sc.collection.objects.link(o); o.location=BL-lead*.25*S+upb*.18*S
# case thrown out of the rifle
put(spun([(-1,.42),(-.92,.42),(-.90,.36),(-.86,.36),(-.84,.42),(.45,.40),(.62,.28),(1,.28),(1,.24),(.6,.24),(-.8,.36)]),brass,root.matrix_world@V((.13,-.03,.27)),V((.5,.2,.8)),.045*S)
# electricity on him: all over the ledge he lies on
RM=root.matrix_world; je_=lambda x,y,z:je.matrix_world@V((x,y,z)); see=(C-J("head")).normalized()*.10*S
for y0,y1,z0 in((-.55,-.98,.045),): bolt(RM@V((.03,y0,z0)),RM@V((.03,y1,z0)),.009,.08,2,core,6)
HP=p.at("pelvis"); SP=p.at("spine_03"); hd_=p.at("head")
for A_,T_ in((hd_+V((0,.10,.16)),(-.25,.4,.75)),(hd_+V((-.08,.10,.10)),(-.75,.3,.50)),(hd_+V((-.1,.10,0)),(-.95,.2,.10)),(SP+V((0,.05,.16)),(.10,.4,.85)),(HP+V((0,0,.12)),(.30,.3,.70)),(HP+V((.1,.1,.10)),(.75,.3,.45)),(p.at("calf_l")+V((0,0,.05)),(.55,.3,.42)),(p.at("upperarm_r"),(-.75,.1,-.12))): bolt(je_(*A_),je_(*(A_+V(T_))),rnd(.018,.028),None,6)
for x_,z_,tx,tz in((.05,.04,.16,-.85),(.60,.10,.78,-.62)): bolt(je_(x_,-.12,z_)+see,je_(tx,-.32,tz)+see*2.2,.017,None,5)
for b0,b1 in(("lowerarm_l","upperarm_l"),("lowerarm_r","spine_01")): bolt(J(b0)+see,J(b1)+see*1.6,.012,.3,3)
# Recruit's flame wall, across Mid behind them
fire=bpy.data.materials.new("Fire"); fire.use_nodes=True; t=fire.node_tree; t.nodes.clear(); uv=t.nodes.new("ShaderNodeUVMap"); im=t.nodes.new("ShaderNodeTexImage"); im.image=bpy.data.images.load(H+"../vfx/tex/FireSheet.png"); t.links.new(uv.outputs[0],im.inputs[0])
cl=t.nodes.new("ShaderNodeAttribute"); cl.attribute_name="keep"; mu=t.nodes.new("ShaderNodeMath"); mu.operation="MULTIPLY"; t.links.new(im.outputs[1],mu.inputs[0]); t.links.new(cl.outputs["Fac"],mu.inputs[1]); e=t.nodes.new("ShaderNodeEmission"); e.inputs[1].default_value=2.6; wm=t.nodes.new("ShaderNodeMix"); wm.data_type="RGBA"; wm.blend_type="MULTIPLY"; wm.inputs[0].default_value=1; wm.inputs[7].default_value=(1,.86,.42,1); t.links.new(im.outputs[0],wm.inputs[6]); t.links.new(wm.outputs[2],e.inputs[0]); tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); t.links.new(mu.outputs[0],mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(e.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0])
hp=aa.matrix_world@u.at("hand_l"); WA=V((hp.x,hp.y,F))+V((-.4,.5,0)); WB=V((-13.6,WA.y+3.5,F))
def sheet(off,hgt,u0,wide,lean):
    nx,nz_=60,14; vs=[];uvs=[];ks=[]
    for i in range(nx+1):
        k_=i/nx; b_=WA+(WB-WA)*k_; hh=hgt*S*(.72+.28*math.sin(k_*11+u0*5)+.16*math.sin(k_*27+u0))*min(1,k_*5+.55)
        for j_ in range(nz_+1): z_=j_/nz_; vs.append((b_.x+lean*z_*z_,b_.y+off+.35*math.sin(k_*14+z_*3+u0),F+hh*z_)); uvs.append((u0+k_*(WB-WA).length/wide,z_*.95+u0*.37)); ks.append(min(1,z_*14+.35)*(1-z_)**.75*min(1,k_*30+.2)*min(1,(1-k_)*16)*1.7)
    fs=[(i*(nz_+1)+j_,(i+1)*(nz_+1)+j_,(i+1)*(nz_+1)+j_+1,i*(nz_+1)+j_+1) for i in range(nx) for j_ in range(nz_)]; me=bpy.data.meshes.new("fire"); me.from_pydata(vs,[],fs); ul=me.uv_layers.new(); [setattr(d_,"uv",uvs[l_.vertex_index]) for d_,l_ in zip(ul.data,me.loops)]; at=me.attributes.new("keep","FLOAT","POINT"); at.data.foreach_set("value",ks); me.materials.append(fire); o=bpy.data.objects.new("fire",me); sc.collection.objects.link(o); o.visible_shadow=False; o.visible_diffuse=False
for i,(o_,h_,u_,w_) in enumerate(((0,2.7,.0,6),(.7,3.1,.37,8),(-.6,2.0,.71,4.5),(1.3,2.8,.55,5))): sheet(o_,h_,u_,w_,rnd(-1,1))
for i in range(90): k_=rnd(0,1); A_=WA+(WB-WA)*k_+V((rnd(-1.5,1.5),rnd(-1.5,1),rnd(.5,3.6)*S)); line([A_,A_+V((rnd(-.2,.2),0,rnd(.05,.28)))],rnd(.012,.026),glow("ember",(1,.42,.10),6))
card(hp+V((-.25,-.1,.15)),.34*S,(lambda f_:np.dstack((np.ones((N,N)),.25+.6*f_,.04+.5*f_**2,soft(.0,1,f_)**1.3*.9)))(np.clip((1-rr/(.62+.30*cloud(77)))*1.6,0,1)),2.6); fl=bpy.data.lights.new("f","POINT"); fl.energy=260; fl.color=(1,.45,.12); fl.shadow_soft_size=.4; o=bpy.data.objects.new("f",fl); sc.collection.objects.link(o); o.location=hp+V((-.6,-.7,.4))
