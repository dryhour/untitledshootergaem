"""The AWPer, detailed for a close-up. Shape and measures from the game's model (studs, muzzle at -x); here metres, muzzle to -Y, up Z.
The barrel, muzzle and scope are fatter than the game's: it is a thumbnail."""
import bpy,bmesh,math,os
from mathutils import Vector as V,Matrix
W=os.path.dirname(os.path.abspath(__file__))+"/../wraps/Ashen_Seal/"; K=.158
def p(x,y): return ((x-2.3)*K,y*K)          # studs -> (Y, Z)
def mat(name,col,rough,metal=0,**k):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*col,1); b.inputs["Roughness"].default_value=rough; b.inputs["Metallic"].default_value=metal
    for a,v in k.items(): b.inputs[a.replace("_"," ")].default_value=v
    t=m.node_tree; n=t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=900; u=t.nodes.new("ShaderNodeBump"); u.inputs["Strength"].default_value=.06; u.inputs["Distance"].default_value=.0006; t.links.new(n.outputs[0],u.inputs["Height"]); t.links.new(u.outputs[0],b.inputs["Normal"]); return m
def wrap():
    m=bpy.data.materials.new("Ashen Seal"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; c=t.nodes.new("ShaderNodeTexCoord"); mp=t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(4.2,)*3; t.links.new(c.outputs["Object"],mp.inputs[0])
    def img(f,cs): n=t.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(W+f); n.image.colorspace_settings.name=cs; n.projection="BOX"; n.projection_blend=.2; t.links.new(mp.outputs[0],n.inputs[0]); return n.outputs[0]
    hs=t.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Value"].default_value=.75; hs.inputs["Saturation"].default_value=1.3; t.links.new(img("ColorMap.png","sRGB"),hs.inputs["Color"]); t.links.new(hs.outputs[0],b.inputs["Base Color"]); t.links.new(hs.outputs[0],b.inputs["Emission Color"])
    x=t.nodes.new("ShaderNodeMath"); x.operation="MULTIPLY"; x.inputs[1].default_value=5; t.links.new(img("LuminanceMap.png","Non-Color"),x.inputs[0]); t.links.new(x.outputs[0],b.inputs["Emission Strength"]); b.inputs["Roughness"].default_value=.38; return m
def build():
    root=bpy.data.objects.new("AWPer",None); sc=bpy.context.scene; sc.collection.objects.link(root)
    steel=mat("Gun black",(.018,.021,.027),.33,.75); poly=mat("Gun polymer",(.022,.024,.028),.55); bright=mat("Gun bright",(.32,.33,.36),.28,1); gold=mat("Gun gold",(1,.55,.08),.25,1); hole=mat("Gun hole",(.002,.002,.002),.9); skin=wrap()
    glass=bpy.data.materials.new("Lens"); glass.use_nodes=True; b=glass.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(.01,.05,.16,1); b.inputs["Roughness"].default_value=.03; b.inputs["Metallic"].default_value=.55; b.inputs["Coat Weight"].default_value=1; t=glass.node_tree; lw=t.nodes.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value=.35; r=t.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color=(.02,.16,.55,1); r.color_ramp.elements[1].color=(.25,.02,.35,1); t.links.new(lw.outputs[1],r.inputs[0]); t.links.new(r.outputs[0],b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value=.35
    def add(name,me,m,bev=0,seg=3,smooth=True):
        o=bpy.data.objects.new("AWPer "+name,me); sc.collection.objects.link(o); o.parent=root; me.materials.clear(); me.materials.append(m)
        if smooth: [setattr(f,"use_smooth",True) for f in me.polygons]
        if bev: q=o.modifiers.new("b","BEVEL"); q.width=bev; q.segments=seg; q.limit_method="ANGLE"; q.angle_limit=math.radians(28); q.harden_normals=True
        else:
            me.update(); bm=bmesh.new(); bm.from_mesh(me); [setattr(e,"smooth",e.calc_face_angle(0)<math.radians(35)) for e in bm.edges]; bm.to_mesh(me); bm.free()
        return o
    def cut(o,cs):
        for c in cs: q=o.modifiers.new("cut","BOOLEAN"); q.object=c; q.solver="EXACT"; c.hide_render=True; c.hide_viewport=True
        for i,m in enumerate(o.modifiers):
            if m.type=="BEVEL": o.modifiers.move(i,len(o.modifiers)-1); break
    def lathe(name,rows,m,n=48,x=0,z=0,bev=0,turn=0):
        """rows of (Y, radius) from the muzzle back"""
        bm=bmesh.new(); R=[[bm.verts.new((x+r*math.sin(a),y,z+r*math.cos(a))) for a in(2*math.pi*(i+turn)/n for i in range(n))] for y,r in rows]
        for a,b in zip(R,R[1:]): [bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i])) for i in range(n)]
        if rows[0]!=rows[-1]: bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
        else: bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-7)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); return add(name,me,m,bev)
    def box(name,y0,y1,z0,z1,w,m,x=0,bev=.003,rot=None):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=(w,y1-y0,z1-z0),verts=bm.verts)
        if rot: bmesh.ops.rotate(bm,matrix=Matrix.Rotation(math.radians(rot[0]),3,rot[1]),verts=bm.verts)
        bmesh.ops.translate(bm,vec=(x,(y0+y1)/2,(z0+z1)/2),verts=bm.verts); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); return add(name,me,m,bev)
    def plate(name,outline,w,m,hole_=None,bev=.006):
        cu=bpy.data.curves.new(name,"CURVE"); cu.dimensions="2D"; cu.fill_mode="BOTH"; cu.extrude=w/2
        for pts in [outline]+([hole_] if hole_ else []): s=cu.splines.new("POLY"); s.points.add(len(pts)-1); s.use_cyclic_u=True; [setattr(q,"co",(*p(*xy),0,1)) for q,xy in zip(s.points,pts)]
        t=bpy.data.objects.new("t",cu); sc.collection.objects.link(t); bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t)
        me.transform(Matrix(((0,0,1,0),(1,0,0,0),(0,1,0,0),(0,0,0,1)))); bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6); bmesh.ops.dissolve_limit(bm,angle_limit=.01,verts=bm.verts,edges=bm.edges); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free(); return add(name,me,m,bev)
    th=[(2.53+.23*math.cos(a),-.33+.20*math.sin(a)) for a in(2*math.pi*i/28 for i in range(28))]
    plate("stock",[(-.96,.10),(-.90,.15),(2.1,.15),(2.3,.06),(2.8,.05),(3.68,.05),(3.68,-.50),(3.1,-.50),(2.95,-.53),(2.45,-.82),(2.12,-.82),(2.08,-.55),(2.0,-.20),(1.62,-.22),(1.62,-.32),(.85,-.32),(.3,-.17),(-.90,-.17),(-.96,-.12)],.058,skin,th)
    plate("butt",[(3.66,.12),(4.05,.14),(4.12,.05),(4.12,-.70),(4.02,-.78),(3.72,-.76),(3.66,-.6)],.062,poly); plate("cheek",[(2.72,.05),(2.80,.19),(3.62,.19),(3.70,.05)],.066,poly)
    plate("magazine",[(.92,-.28),(1.56,-.28),(1.56,-.60),(.90,-.54)],.040,steel,bev=.003); plate("guard",[(1.60,-.20),(2.06,-.20),(2.06,-.38),(1.98,-.45),(1.70,-.45),(1.60,-.36)],.014,steel,[(1.66,-.22),(2.0,-.22),(2.0,-.36),(1.95,-.40),(1.73,-.40),(1.66,-.34)],.0015); plate("trigger",[(1.86,-.18),(1.92,-.18),(1.90,-.28),(1.82,-.37),(1.80,-.35),(1.85,-.27)],.010,bright,bev=.001)
    box("receiver",p(.42,0)[0],p(2.2,0)[0],.012,.052,.050,steel,bev=.008)
    for x in(-.75,-.1,.6,1.75,2.25,3.3): y,z=p(x,-.02 if x<2.5 else -.1); [lathe_x(add,s*.0300,y,z,.0065,.0035,bright) for s in(1,-1)]
    for s in(1,-1): box("line",p(-.86,0)[0],p(1.5,0)[0],p(0,.085)[1],p(0,.105)[1],.0012,gold,x=s*.0296,bev=0); 
    zb=.036; ym=p(-4.1,0)[0]
    # barrel, with flutes
    lathe("barrel",[(ym+.15,.0150),(p(-.9,0)[0],.0170),(p(-.6,0)[0],.0215),(p(.5,0)[0],.0225)],steel,z=zb)
    # muzzle brake: eight sided, with ports; big, as the first thing in the picture
    mz=lathe("muzzle",[(ym-.012,.0300),(ym-.004,.0400),(ym+.104,.0400),(ym+.112,.0340),(ym+.124,.0340),(ym+.130,.0390),(ym+.165,.0390),(ym+.180,.0220)],steel,n=8,z=zb,bev=.0028,turn=.5)
    cs=[lathe("bore",[(ym-.05,.0215),(ym+.110,.0215)],hole,n=40,z=zb)]
    for k in(0,1): cs+=[box("port",ym+.020+k*.043,ym+.047+k*.043,zb-.013,zb+.013,.2,hole,bev=0),box("port",ym+.020+k*.043,ym+.047+k*.043,zb,zb+.1,.024,hole,bev=0)]
    cut(mz,cs); lathe("liner",[(ym+.004,.0212),(ym+.12,.0212)],hole,n=40,z=zb); lathe("ring",[(ym+.112,.0352),(ym+.124,.0352)],gold,n=8,z=zb,turn=.5)
    # rail and scope
    box("rail",p(.45,0)[0],p(2.0,0)[0],.050,.061,.024,steel,bev=.0015); y=p(.47,0)[0]
    while y<p(1.95,0)[0]: box("tooth",y,y+.0055,.061,.0655,.024,steel,bev=.0008); y+=.0105
    zs=.125; a,b_=p(-.45,0)[0],p(2.45,0)[0]; f=lambda t:a+(b_-a)*t
    body=lathe("scope",[(f(0),.0500),(f(.012),.0530),(f(.05),.0530),(f(.06),.0500),(f(.25),.0490),(f(.36),.0260),(f(.70),.0260),(f(.74),.0360),(f(.93),.0370),(f(.94),.0400),(f(.99),.0400),(f(1),.0370)],steel,n=64,z=zs); cut(body,[lathe("bell",[(f(-.05),.0440),(f(.07),.0440)],hole,n=64,z=zs)])
    dome=[(f(.045)-.010*(1-(r/.0442)**2),max(r,1e-4)) for r in(0,.01,.02,.028,.035,.040,.0442)]; lathe("lens",dome,glass,n=64,z=zs); lathe("scope ring",[(f(.055),.0532),(f(.075),.0532)],gold,n=64,z=zs); lathe("scope ring 2",[(f(.715),.0300),(f(.735),.0300)],gold,n=64,z=zs)
    for t in(.42,.64): lathe("mount",[(f(t)-.012,.0320),(f(t)+.012,.0320)],steel,n=40,z=zs,bev=.002); box("foot",f(t)-.012,f(t)+.012,.060,.100,.034,steel,bev=.003); [box("nut",f(t)-.006,f(t)+.006,.112,.126,.010,bright,x=s*.034,bev=.002) for s in(1,-1)]
    y=f(.53); add_turret(add,(0,y,zs),(0,0,1),steel,gold); add_turret(add,(0,y,zs),(1,0,0),steel,gold)
    # bolt, on his right
    o=lathe("bolt",[(p(1.75,0)[0],.0125),(p(2.3,0)[0],.0125)],bright,z=.040); return root
def cyl(M,r,h,n=32):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r,depth=h,matrix=M); me=bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free(); return me
def lathe_x(add,x,y,z,r,h,m): return add("screw",cyl(Matrix.Translation((x,y,z))@Matrix.Rotation(math.pi/2,4,"Y"),r,h,6),m,.0008)
def add_turret(add,c,d,m,g):
    q=V(d).to_track_quat("Z","Y").to_matrix().to_4x4(); at=lambda h:Matrix.Translation(V(c)+V(d)*h)@q
    add("turret",cyl(at(.034),.017,.022),m,.002); add("turret",cyl(at(.047),.0195,.018,24),m,.002); add("turret",cyl(at(.0575),.0175,.003),g,.0005)
