"""The Kalash-200 for a close-up: wood and worn black steel. Metres, muzzle to -Y, up Z, his left +X; 0 = front of the receiver on the bore's height."""
import bpy,bmesh,math,os
from mathutils import Vector as V,Matrix
G=os.path.dirname(os.path.abspath(__file__))+"/../guns/tex/"
def surface(name,kind,col,scale,rough=(.25,.6),metal=None,wear=0,wearcol=(.42,.43,.45),wet=0):
    """a gun surface tinted, with the paint worn off along its edges"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new
    co=N("ShaderNodeTexCoord"); mp=N("ShaderNodeMapping"); mp.inputs["Scale"].default_value=scale; L(co.outputs["Object"],mp.inputs[0])
    def img(k,cs): n=N("ShaderNodeTexImage"); n.image=bpy.data.images.load(G+f"{kind}_{k}.png",check_existing=True); n.image.colorspace_settings.name=cs; n.projection="BOX"; n.projection_blend=.2; L(mp.outputs[0],n.inputs[0]); return n.outputs[0]
    c=img("Color","sRGB"); x=N("ShaderNodeMix"); x.data_type="RGBA"; x.blend_type="MULTIPLY"; x.inputs[0].default_value=1; L(c,x.inputs[6]); x.inputs[7].default_value=(*col,1); out=x.outputs[2]
    r=N("ShaderNodeMapRange"); r.inputs[3].default_value,r.inputs[4].default_value=rough; L(img("Rough","Non-Color"),r.inputs[0]); ro=r.outputs[0]; me=metal
    bw=N("ShaderNodeRGBToBW"); L(c,bw.inputs[0]); bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.25; bu.inputs["Distance"].default_value=.0004; L(bw.outputs[0],bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"]); b.inputs["Metallic"].default_value=metal or 0
    if wear:
        be=N("ShaderNodeBevel"); be.samples=6; be.inputs[0].default_value=.0030; ge=N("ShaderNodeNewGeometry"); d=N("ShaderNodeVectorMath"); d.operation="DOT_PRODUCT"; L(be.outputs[0],d.inputs[0]); L(ge.outputs["Normal"],d.inputs[1]); nz=N("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value=70; nz.inputs["Detail"].default_value=8; nz.inputs["Roughness"].default_value=.7; L(co.outputs["Object"],nz.inputs[0])
        e=N("ShaderNodeMapRange"); e.inputs[1].default_value=.995; e.inputs[2].default_value=.90; L(d.outputs["Value"],e.inputs[0]); s=N("ShaderNodeMath"); s.operation="MULTIPLY"; L(e.outputs[0],s.inputs[0]); q=N("ShaderNodeMapRange"); q.inputs[1].default_value=.40; q.inputs[2].default_value=.54; L(nz.outputs[0],q.inputs[0]); L(q.outputs[0],s.inputs[1]); k=N("ShaderNodeMath"); k.operation="MULTIPLY"; k.inputs[1].default_value=wear; L(s.outputs[0],k.inputs[0])
        y=N("ShaderNodeMix"); y.data_type="RGBA"; L(k.outputs[0],y.inputs[0]); L(out,y.inputs[6]); y.inputs[7].default_value=(*wearcol,1); out=y.outputs[2]
    L(out,b.inputs["Base Color"]); L(ro,b.inputs["Roughness"]); return m
def build():
    sc=bpy.context.scene; root=bpy.data.objects.new("AK",None); sc.collection.objects.link(root)
    steel=surface("AK steel","Steel",(.150,.143,.142),(5,5,5),(.28,.50),.85,1); dark=surface("AK dark","Steel",(.105,.100,.098),(5,5,5),(.35,.60),.6,.6); bright=surface("AK bright","Bright",(.7,.7,.72),(6,6,6),(.2,.4),1)
    wood=surface("AK wood","Wood",(.58,.20,.072),(3.2,3.2,3.2),(.22,.42),0,.55,(.62,.36,.17)); wood.node_tree.nodes["Principled BSDF"].inputs["Coat Weight"].default_value=.45; wood.node_tree.nodes["Principled BSDF"].inputs["Coat Roughness"].default_value=.18; hole=bpy.data.materials.new("AK hole"); hole.use_nodes=True; hole.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.003,.003,.003,1)
    def add(bm,m,bev=.0012,seg=3,smooth=False,sub=0):
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new("ak"); bm.to_mesh(me); bm.free(); me.materials.append(m); o=bpy.data.objects.new("ak",me); sc.collection.objects.link(o); o.parent=root; [setattr(f,"use_smooth",True) for f in me.polygons]
        if bev: q=o.modifiers.new("b","BEVEL"); q.width=bev; q.segments=seg; q.limit_method="ANGLE"; q.angle_limit=math.radians(28); q.harden_normals=True
        elif not smooth:
            b2=bmesh.new(); b2.from_mesh(me); [setattr(e,"smooth",e.calc_face_angle(0)<math.radians(35)) for e in b2.edges]; b2.to_mesh(me); b2.free()
        return o
    def box(y0,y1,z0,z1,w,m,x=0,bev=.0012,rot=0):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=(w,y1-y0,z1-z0),verts=bm.verts); bmesh.ops.rotate(bm,matrix=Matrix.Rotation(math.radians(rot),3,"X"),verts=bm.verts); bmesh.ops.translate(bm,vec=(x,(y0+y1)/2,(z0+z1)/2),verts=bm.verts); return add(bm,m,bev)
    def lathe(rows,z,m,n=40,x=0,bev=.0006):
        """rows of (y, radius)"""
        bm=bmesh.new(); R=[[bm.verts.new((x+r*math.sin(a),y,z+r*math.cos(a))) for a in(2*math.pi*i/n for i in range(n))] for y,r in rows]
        for a,b in zip(R,R[1:]): [bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i])) for i in range(n)]
        bm.faces.new(R[0]); bm.faces.new(R[-1]); return add(bm,m,bev,2)
    def pin(y,z,r,s,m,h=.0016,x=.0165):       # a rivet or pin on a side
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=20,radius1=r,radius2=r*.72,depth=h,matrix=Matrix.Translation((s*(x+h/2),y,z))@Matrix.Rotation(s*math.pi/2,4,"Y")); return add(bm,m,.0004,2)
    def plate(pts,w,m,x=0,bev=.0014,seg=3):
        bm=bmesh.new(); a=[bm.verts.new((x-w/2,y,z)) for y,z in pts]; b=[bm.verts.new((x+w/2,y,z)) for y,z in pts]; n=len(pts); bm.faces.new(a); bm.faces.new(b[::-1]); [bm.faces.new((a[i],b[i],b[(i+1)%n],a[(i+1)%n])) for i in range(n)]; return add(bm,m,bev,seg)
    def loft(secs,m,n=28,p=3.2,bev=0):
        """sections of (middle y,z ; half width x ; half height ; tilt of the section's normal from -Y, degrees), rounded boxes"""
        bm=bmesh.new(); R=[]
        for y,z,hx,hz,t in secs:
            t=math.radians(t); r=[]
            for i in range(n): a=2*math.pi*i/n; c,s=math.cos(a),math.sin(a); u=hx*math.copysign(abs(c)**(2/p),c); v=hz*math.copysign(abs(s)**(2/p),s); r.append(bm.verts.new((u,y+v*math.sin(t),z+v*math.cos(t))))
            R.append(r)
        for a,b in zip(R,R[1:]): [bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i])) for i in range(n)]
        bm.faces.new(R[0]); bm.faces.new(R[-1]); return add(bm,m,bev)
    # receiver, its cover with ribs
    plate([(-.004,.014),(.262,.014),(.264,.004),(.262,-.036),(.250,-.045),(-.004,-.045)],.0330,steel); [box(-.004,.258,.0120,.0150,.0030,steel,x=s*.0158,bev=.0008) for s in(1,-1)]
    bm=bmesh.new(); n=22; ys=[.036]
    for k in range(6): c=.075+.028*k; ys+=[c-.0062,c-.0042,c+.0042,c+.0062]
    ys+=[.250,.262]; R=[]
    for i,y in enumerate(ys):
        k=(i-1)%4 if 0<i<25 else 0; r=.0163+(.0011 if k in(1,2) and 0<i<25 else 0)-(.004 if y==.262 else 0); R.append([bm.verts.new((r*math.cos(a),y,.013+r*1.22*math.sin(a))) for a in(math.pi*j/n for j in range(n+1))])
    for a,b in zip(R,R[1:]): [bm.faces.new((a[j],a[j+1],b[j+1],b[j])) for j in range(n)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); add(bm,steel,.0007,2); box(.254,.270,.016,.030,.011,dark)
    # left side: magazine dimple, rivets, pins, a side rail
    plate([(.030,-.022),(.034,-.018),(.086,-.018),(.090,-.022),(.090,-.036),(.086,-.040),(.034,-.040),(.030,-.036)],.0014,dark,x=.0166,bev=.0005); plate([(.030,-.022),(.034,-.018),(.086,-.018),(.090,-.022),(.090,-.036),(.086,-.040),(.034,-.040),(.030,-.036)],.0014,dark,x=-.0166,bev=.0005)
    for s in(1,-1):
        [pin(y,z,.0033,s,steel) for y,z in((.008,.004),(.021,.004),(.008,-.036),(.021,-.036),(.245,.002),(.245,-.020),(.232,-.034),(.108,-.037),(.171,-.037))]; [pin(y,z,.0042,s,bright,.0012) for y,z in((.128,-.012),(.154,-.012),(.178,-.004))]
    box(.112,.205,-.0045,.0075,.0045,dark,x=.0185,bev=.0009); [pin(y,.0015,.0030,1,bright,.0012,.0207) for y in(.124,.158,.193)]
    plate([(.060,.012),(.066,.016),(.190,.012),(.206,-.006),(.200,-.012),(.180,.002),(.066,.006)],.0016,dark,x=-.0175,bev=.0005)     # selector, on his right
    box(.050,.066,.017,.026,.018,bright,x=-.022,bev=.002)
    # front: trunnion, rear sight, gas tube, handguards, barrel
    box(-.040,.036,.004,.0375,.0290,steel,bev=.003); plate([(-.034,.0375),(.046,.0375),(.046,.0440),(-.010,.0470),(-.034,.0440)],.0135,dark); box(.030,.046,.0430,.0530,.0170,dark); box(.029,.047,.0495,.0540,.0030,hole,bev=0); box(-.012,-.002,.0440,.0505,.0195,dark)
    lathe([(-.300,.0105),(-.030,.0105)],.0265,steel); loft([(-.052,.0275,.0170,.0150,0),(-.060,.0280,.0188,.0170,0),(-.120,.0280,.0192,.0172,0),(-.185,.0278,.0182,.0165,0),(-.192,.0275,.0168,.0150,0)],wood)
    loft([(-.006,-.0160,.0165,.0165,0),(-.012,-.0165,.0205,.0200,0),(-.060,-.0175,.0232,.0222,0),(-.120,-.0170,.0236,.0220,0),(-.175,-.0155,.0212,.0198,0),(-.212,-.0145,.0196,.0182,0),(-.218,-.0140,.0170,.0160,0)],wood,p=3.6)
    loft([(-.216,.006,.0205,.0330,0),(-.236,.006,.0190,.0315,0)],steel,p=4,bev=.0015); pin(-.226,.012,.0040,1,bright,.002,.0198); pin(-.226,.012,.0040,-1,bright,.002,.0198)
    lathe([(-.430,.0078),(-.020,.0088)],0,steel); lathe([(-.300,.0135),(-.270,.0135)],0,steel); plate([(-.312,.010),(-.272,.010),(-.272,.0385),(-.296,.0385),(-.312,.026)],.0190,steel,bev=.002); lathe([(-.300,.0125),(-.268,.0125)],.0265,dark)
    lathe([(-.418,.0024),(-.215,.0024)],-.0150,bright,16); lathe([(-.422,.0034),(-.412,.0034)],-.0150,bright,16)
    # front sight: base, two ears round the post
    lathe([(-.392,.0125),(-.352,.0125)],0,dark); plate([(-.390,.008),(-.354,.008),(-.360,.030),(-.386,.030)],.0150,dark); plate([(-.386,-.020),(-.358,-.020),(-.356,0),(-.388,0)],.0080,dark)
    for s in(1,-1): plate([(-.385,.028),(-.361,.028),(-.362,.050),(-.367,.060),(-.379,.060),(-.384,.050)],.0030,dark,x=s*.0088,bev=.001)
    lathe_z=bmesh.new(); bmesh.ops.create_cone(lathe_z,cap_ends=True,segments=14,radius1=.0018,radius2=.0013,depth=.024,matrix=Matrix.Translation((0,-.373,.042))); add(lathe_z,dark,0)
    # slanted brake
    bm=bmesh.new(); n=36; R=[]
    for y,r in((-.424,.0100),(-.426,.0112),(-.462,.0112),(-.480,.0104)): R.append([bm.verts.new((r*math.sin(a),y+(.016*(math.cos(a)+1)/2 if y<-.45 else 0),r*math.cos(a))) for a in(2*math.pi*i/n for i in range(n))])
    for a,b in zip(R,R[1:]): [bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i])) for i in range(n)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); add(bm,dark,.0006,2); box(-.470,-.440,.006,.014,.010,hole,bev=.001)
    # magazine: curved forward, ribs along its sides
    C=V((0,-.255,-.060)); Rm=.315; secs=[]; ribs=[]
    def arc(a,off): return C.y+(Rm+off)*math.cos(a),C.z-(Rm+off)*math.sin(a)
    M=16
    for i in range(M+1): a=math.radians(-3+36*i/M); y,z=arc(a,0); secs.append((y,z,.0128,.0325,math.degrees(math.pi/2+a)))
    loft(secs,dark,n=32,p=7); e=secs[-1]; a=math.radians(33); y,z=arc(a+.012,0); loft([(y,z,.0148,.0350,math.degrees(math.pi/2+a)),(*arc(a+.030,0),.0148,.0350,math.degrees(math.pi/2+a))],steel,p=8,bev=.001)
    for off,w in((-.021,.0034),(-.007,.0034),(.007,.0034),(.021,.0034)):
        for s in(1,-1):
            bm=bmesh.new(); P=[]
            for i in range(M+1):
                a=math.radians(5+25*i/M); q=[arc(a,off-w),arc(a,off+w)]; P.append([bm.verts.new((s*x,*q[j])) for x,j in((.0120,0),(.0144,0),(.0144,1),(.0120,1))])
            for a,b in zip(P,P[1:]): [bm.faces.new((a[j],a[(j+1)%4],b[(j+1)%4],b[j])) for j in range(4)]
            bm.faces.new(P[0]); bm.faces.new(P[-1]); add(bm,dark,.0008,2)
    plate([(.098,-.044),(.112,-.044),(.106,-.074),(.100,-.076)],.010,dark)      # catch
    # trigger, guard, grip, stock
    g=[(.100,-.046),(.104,-.074),(.114,-.084),(.158,-.084),(.170,-.074),(.176,-.046)]; h=[(y+d,z+.0028) for (y,z),d in zip(g,(.003,.003,.0015,-.0015,-.003,-.003))]
    plate(g+h[::-1],.0120,dark,bev=.0006); plate([(.134,-.044),(.142,-.044),(.140,-.058),(.132,-.070),(.129,-.069),(.134,-.057)],.0070,bright,bev=.001)
    loft([(.192,-.044,.0135,.0200,65),(.200,-.064,.0140,.0190,65),(.210,-.090,.0150,.0195,65),(.222,-.120,.0155,.0205,65),(.228,-.137,.0145,.0200,65),(.230,-.141,.0110,.0160,65)],wood)
    loft([(.258,-.016,.0150,.0215,4),(.285,-.018,.0165,.0215,4),(.340,-.024,.0178,.0260,4),(.420,-.036,.0188,.0360,4),(.500,-.047,.0190,.0470,4),(.516,-.049,.0188,.0480,4)],wood,p=3.4); loft([(.516,-.049,.0190,.0485,4),(.522,-.050,.0186,.0480,4)],steel,p=3.6,bev=.001)
    return root
