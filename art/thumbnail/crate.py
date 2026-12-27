"""La Vida's breakable crate (CrateFruit, CrateFish and the plain Towers one) for a close-up: real boards, nails, the red cross, a board shot through. Studs."""
import bpy,bmesh,math,random,os
from mathutils import Vector as V,Matrix,noise
G=os.path.dirname(os.path.abspath(__file__))+"/../guns/tex/"; PAINT=dict(fruit=(.86,.47,.10),fish=(.10,.34,.52),plain=None)
def material(kind,side):
    p=PAINT[kind]; m=bpy.data.materials.new("Crate "+kind); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new
    uv=N("ShaderNodeUVMap"); uv.uv_map="grain"; g=N("ShaderNodeNewGeometry")
    def img(k,cs): n=N("ShaderNodeTexImage"); n.image=bpy.data.images.load(G+f"Wood_{k}.png",check_existing=True); n.image.colorspace_settings.name=cs; L(uv.outputs[0],n.inputs[0]); return n.outputs[0]
    def mix(kind_,f,a,c):
        x=N("ShaderNodeMix"); x.data_type="RGBA"; x.blend_type=kind_
        for i,v in((0,f),(6,a),(7,c)):
            if hasattr(v,"links"): L(v,x.inputs[i])
            else: x.inputs[i].default_value=v if i==0 else (*v,1)
        return x.outputs[2]
    def ramp(s,a,c,x=0,y=1): r=N("ShaderNodeMapRange"); r.interpolation_type="SMOOTHSTEP"; L(s,r.inputs[0]); r.inputs[1].default_value,r.inputs[2].default_value,r.inputs[3].default_value,r.inputs[4].default_value=a,c,x,y; return r.outputs[0]
    def noisy(sc,d=8,r=.65,src=None,stretch=None):
        n=N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=sc; n.inputs["Detail"].default_value=d; n.inputs["Roughness"].default_value=r; q=src or g.outputs["Position"]
        if stretch: z=N("ShaderNodeMapping"); z.inputs["Scale"].default_value=stretch; L(q,z.inputs[0]); q=z.outputs[0]
        L(q,n.inputs[0]); return n.outputs[0]
    def math_(op,a,c):
        x=N("ShaderNodeMath"); x.operation=op
        for i,v in enumerate((a,c)):
            if hasattr(v,"links"): L(v,x.inputs[i])
            else: x.inputs[i].default_value=v
        return x.outputs[0]
    grain=img("Color","sRGB"); wood=mix("MULTIPLY",1,grain,(.62,.46,.33)); bw=N("ShaderNodeRGBToBW"); L(grain,bw.inputs[0]); fine=noisy(3.2,8,.7,uv.outputs[0],(1.2,14,1)); c=wood
    if p: chip=ramp(math_("ADD",fine,math_("MULTIPLY",noisy(.9),.55)),.88,.95); paint=mix("MULTIPLY",1,p,mix("MIX",.62,grain,(1,1,1))); c=mix("MIX",chip,paint,wood)
    each=ramp(g.outputs["Random Per Island"],0,1,.72,1.12); q=N("ShaderNodeCombineColor"); [L(each,q.inputs[i]) for i in range(3)]; c=mix("MULTIPLY",1,c,q.outputs[0])
    # the red cross, brushed over boards and beams alike
    cu=N("ShaderNodeUVMap"); cu.uv_map="face"; sp=N("ShaderNodeSeparateXYZ"); L(cu.outputs[0],sp.inputs[0]); a=math_("ABSOLUTE",math_("SUBTRACT",math_("ABSOLUTE",sp.outputs[0],0),math_("ABSOLUTE",sp.outputs[1],0)),0); ends=math_("ABSOLUTE",sp.outputs[0],0)
    band=math_("MULTIPLY",ramp(math_("ADD",a,math_("MULTIPLY",math_("SUBTRACT",noisy(2.4),.5),.10)),.085,.060),ramp(fine,.36,.46)); band=math_("MULTIPLY",band,math_("MULTIPLY",ramp(ends,.16,.24),ramp(ends,.97,.90))); c=mix("MIX",math_("MULTIPLY",band,.9),c,(.62,.085,.025))
    dirt=ramp(math_("ADD",noisy(.55),math_("MULTIPLY",sp.outputs[1],-.10)),.50,.74,0,.55); c=mix("MULTIPLY",dirt,c,(.45,.36,.27)); L(c,b.inputs["Base Color"]); b.inputs["Roughness"].default_value=.72
    u=N("ShaderNodeBump"); u.inputs["Strength"].default_value=.55; u.inputs["Distance"].default_value=.03; L(math_("ADD",bw.outputs[0],math_("MULTIPLY",fine,.5)),u.inputs["Height"]); L(u.outputs[0],b.inputs["Normal"]); return m
def crate(at,turn,size,kind,seed=1,broken=()):
    """at: the middle of its foot; turn in degrees; broken: (side 0-3, board) that were shot through"""
    R=random.Random(seed); rnd=R.uniform; F=Matrix.Translation(at)@Matrix.Rotation(math.radians(turn),4,"Z")@Matrix.Translation((0,0,size/2)); bm=bmesh.new(); ul=bm.loops.layers.uv.new("grain"); fl=bm.loops.layers.uv.new("face"); nb=bmesh.new(); h=size/2
    def board(M,u0,u1,v0,v1,t0,t1,ends=(0,0)):
        """a board on a side: M takes (u,v,out) to the crate; its grain runs the long way; ends: how ragged"""
        long=(u1-u0)>=(v1-v0); n=9; vs={}; off=(rnd(0,9),rnd(0,9)); w=rnd(-.012,.012)
        for i in(0,1):
            for j in range(n):
                for k in(0,1):
                    a=j/(n-1)
                    if long: x=u0 if i==0 else u1; x+=ends[i]*rnd(-1,.6)*(1 if i==0 else -1)*-1 if ends[i] else 0; p=(x,v0+(v1-v0)*a,(t0,t1)[k]+w)
                    else: y=v0 if i==0 else v1; p=(u0+(u1-u0)*a,y,(t0,t1)[k]+w)
                    vs[i,j,k]=(bm.verts.new(M@V(p)),p)
        fs=[]
        for k in(0,1): fs+=[[(0,j,k),(0,j+1,k),(1,j+1,k),(1,j,k)] for j in range(n-1)]
        for i in(0,1): fs+=[[(i,j,0),(i,j+1,0),(i,j+1,1),(i,j,1)] for j in range(n-1)]
        for j in(0,n-1): fs.append([(0,j,0),(1,j,0),(1,j,1),(0,j,1)])
        for f in fs:
            q=bm.faces.new([vs[a][0] for a in f])
            for l,a in zip(q.loops,f): p=vs[a][1]; s=p if long else (p[1],p[0],p[2]); l[ul].uv=(s[0]*.16+off[0],(s[1]+p[2])*.16+off[1]); l[fl].uv=(p[0]/h,p[1]/h)
    def nail(M,u,v,t): bmesh.ops.create_uvsphere(nb,u_segments=10,v_segments=5,radius=.045,matrix=M@Matrix.Translation((u,v,t))@Matrix.Diagonal((1,1,.45,1)))
    sides=[Matrix.Rotation(math.pi/2*k,4,"Z")@Matrix.Rotation(math.pi/2,4,"X") for k in range(4)]+[Matrix.Identity(4)]; e=.40*size/4.4; m=.62*size/4.4; T=.13
    for s,M in enumerate(sides):
        M=F@M; n=8; bh=(size-.02)/n
        for i in range(n):
            v=-h+.01+bh*i; g_=.022
            if (s,i) in broken: c=rnd(-.5*h,-.25*h) if i%2 else rnd(.22*h,.5*h); gp=rnd(.35,.6); board(M,-h+.05,c-gp,v+g_,v+bh-g_,h-.34,h-.20,(0,.20)); board(M,c+gp,h-.05,v+g_,v+bh-g_,h-.34,h-.20,(.20,0))
            else: board(M,-h+.05,h-.05,v+g_,v+bh-g_,h-.34+rnd(-.02,.02),h-.20+rnd(-.02,.02))
        o=h-.20; board(M,-h,-h+e,-h,h,o,o+.20); board(M,h-e,h,-h,h,o,o+.20); board(M,-h+e+.01,h-e-.01,h-e,h,o,o+.19); board(M,-h+e+.01,h-e-.01,-h,-h+e,o,o+.19); board(M,-m/2,m/2,-h+e+.01,h-e-.01,o,o+.17); board(M,-h+e+.01,-m/2-.01,-m/2,m/2,o,o+.17); board(M,m/2+.01,h-e-.01,-m/2,m/2,o,o+.17)
        for u in(-.62,-.38,.38,.62): [nail(M,u*h,q*m,o+.175) for q in(-.3,.3)]; [nail(M,q*m,u*h,o+.175) for q in(-.3,.3)]
        for u in(-.8,-.4,0,.4,.8): [nail(M,q*(h-e/2),u*h,o+.205) for q in(1,-1)]
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); mt=material(kind,size); ob=[]
    for nm,b_,mm in(("crate",bm,mt),("nails",nb,None)):
        me=bpy.data.meshes.new(nm); b_.to_mesh(me); b_.free(); o=bpy.data.objects.new(nm,me); bpy.context.scene.collection.objects.link(o); ob.append(o)
        if mm is None: mm=bpy.data.materials.get("Crate nail") or bpy.data.materials.new("Crate nail"); mm.use_nodes=True; q=mm.node_tree.nodes["Principled BSDF"]; q.inputs["Base Color"].default_value=(.07,.05,.04,1); q.inputs["Metallic"].default_value=.8; q.inputs["Roughness"].default_value=.5; [setattr(f,"use_smooth",True) for f in me.polygons]
        else: y=o.modifiers.new("b","BEVEL"); y.width=.018; y.segments=2; y.limit_method="ANGLE"; y.angle_limit=math.radians(50)
        me.materials.append(mm)
    core=bpy.data.meshes.new("dark"); c=bmesh.new(); bmesh.ops.create_cube(c,size=size-.75,matrix=F); c.to_mesh(core); c.free(); dk=bpy.data.materials.get("Crate dark") or bpy.data.materials.new("Crate dark"); dk.use_nodes=True; dk.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.012,.010,.008,1); core.materials.append(dk); o=bpy.data.objects.new("dark",core); bpy.context.scene.collection.objects.link(o); return ob
