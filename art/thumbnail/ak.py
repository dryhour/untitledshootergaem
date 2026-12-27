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
def tools(root):
    """shape makers; what they make hangs under root"""
    sc=bpy.context.scene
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
    return add,box,lathe,pin,plate,loft
def build():
    sc=bpy.context.scene; root=bpy.data.objects.new("AK",None); sc.collection.objects.link(root)
    steel=surface("AK steel","Steel",(.150,.143,.142),(5,5,5),(.28,.50),.85,1); dark=surface("AK dark","Steel",(.105,.100,.098),(5,5,5),(.35,.60),.6,.6); bright=surface("AK bright","Bright",(.7,.7,.72),(6,6,6),(.2,.4),1)
    wood=surface("AK wood","Wood",(.58,.20,.072),(3.2,3.2,3.2),(.22,.42),0,.55,(.62,.36,.17)); wood.node_tree.nodes["Principled BSDF"].inputs["Coat Weight"].default_value=.45; wood.node_tree.nodes["Principled BSDF"].inputs["Coat Roughness"].default_value=.18; hole=bpy.data.materials.new("AK hole"); hole.use_nodes=True; hole.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.003,.003,.003,1)
    add,box,lathe,pin,plate,loft=tools(root)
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
def build12(skin):
    """the Kalash-200 as it is in the game: black, modern, skin on the handguard, magazine, grip and stock. Same axes; 0 = front of the handguard on the bore. Measured off the game's model, .16 m a stud"""
    sc=bpy.context.scene; root=bpy.data.objects.new("AK12",None); sc.collection.objects.link(root); add,box,lathe,pin,plate,loft=tools(root); rad=math.radians
    black=surface("AK black","Steel",(.021,.022,.026),(6,6,6),(.30,.48),.45,.45,(.30,.31,.33)); poly=surface("AK polymer","Polymer",(.030,.031,.035),(7,7,7),(.42,.62)); bright=surface("AK bright","Bright",(.60,.58,.57),(6,6,6),(.22,.42),1); hole=bpy.data.materials.new("AK hole"); hole.use_nodes=True; hole.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.003,.003,.003,1)
    # barrel, brake, front sight, gas block and tube
    lathe([(-.300,.0072),(.02,.0085)],0,black); lathe([(-.330,.0098),(-.327,.0118),(-.268,.0118),(-.264,.0100)],0,black,bev=.0008); lathe([(-.3302,.0062),(-.300,.0062)],0,hole)
    for y in(-.318,-.302,-.286): box(y,y+.0075,-.0040,.0040,.0245,hole,bev=.0005)
    lathe([(-.222,.0122),(-.182,.0122)],0,black); plate([(-.219,.006),(-.186,.006),(-.190,.034),(-.193,.060),(-.208,.060),(-.212,.034)],.0135,black,bev=.0016)
    for s in(1,-1): plate([(-.211,.052),(-.190,.052),(-.192,.066),(-.198,.069),(-.207,.066)],.0032,black,x=s*.0068,bev=.0008)
    plate([(-.212,-.016),(-.190,-.016),(-.186,0),(-.216,0)],.0085,black)
    lathe([(-.122,.0130),(-.084,.0130)],0,black); plate([(-.121,.004),(-.086,.004),(-.086,.0345),(-.104,.0345),(-.121,.020)],.0190,black,bev=.002); plate([(-.122,-.018),(-.105,-.018),(-.101,0),(-.124,0)],.0090,black); lathe([(-.104,.0092),(.01,.0092)],.0250,black); lathe([(-.112,.0065),(-.100,.0065)],.0250,bright,20)
    # handguard: skin, two slots, rails above and below
    loft([(0,.0065,.0185,.0215,0),(.004,.0065,.0200,.0240,0),(.194,.0065,.0205,.0245,0),(.198,.0065,.0195,.0230,0)],skin,p=6,bev=.0008)
    for y in(.022,.082): box(y,y+.046,.0165,.0235,.0415,hole,bev=.0018)
    box(.004,.196,.0128,.0140,.0418,hole,bev=0)
    for s in(1,-1):
        for y in(.022,.050,.078,.106): box(y,y+.017,-.0085,-.0045,.0014,hole,x=s*.0203,bev=.0005)
        pin(.186,-.006,.0036,s,bright,.0014,.0204); pin(.012,-.006,.0036,s,bright,.0014,.0200)
    box(0,.196,-.0235,-.0165,.0200,black); y=.003
    while y<.19: box(y,y+.0055,-.0275,-.0225,.0205,black,bev=.0007); y+=.0102
    box(0,.330,.0290,.0400,.0200,black); y=.003
    while y<.325: box(y,y+.0055,.0390,.0445,.0215,black,bev=.0007); y+=.0102
    # receiver: slab sides, the long window with the bolt, cover, ribs, pins
    plate([(.134,-.030),(.440,-.030),(.446,-.010),(.442,.016),(.424,.0480),(.330,.0480),(.322,.036),(.200,.036),(.196,-.010),(.134,-.022)],.0400,black,bev=.0030); plate([(.205,.030),(.424,.030),(.436,.012),(.205,.012)],.0432,black,bev=.0022); box(.205,.436,-.0040,-.0010,.0424,black,bev=.0010)
    box(.198,.280,.0100,.0255,.0444,bright,bev=.0016); [box(y,y+.0016,.0115,.0240,.0450,hole,bev=0) for y in(.214,.246)]; box(.262,.272,.013,.022,.066,bright,x=-.012,bev=.003)
    for s in(1,-1):
        [pin(y,z,.0036,s,black,.0016,.0200) for y,z in((.215,-.020),(.300,-.020),(.345,-.020),(.420,-.018))]; [pin(y,-.012,.0044,s,bright,.0014,.0200) for y in(.318,.358)]
        plate([(.366,.004),(.374,.006),(.383,-.018),(.376,-.024),(.368,-.020)],.0030,bright,x=s*.0212,bev=.0010); pin(.374,.000,.0060,s,black,.0034,.0200)
        for k in range(5): box(.336+.013*k,.342+.013*k,.018,.0275,.0016,black,x=s*.0220,bev=.0007)
    # rear sight on the rail
    box(.332,.420,.0465,.0540,.0220,black,bev=.002); plate([(.334,.052),(.418,.052),(.414,.064),(.372,.067),(.350,.060),(.336,.060)],.0180,black,bev=.0016); [box(.400,.412,.060,.0700,.0048,black,x=s*.0072,bev=.001) for s in(1,-1)]
    # magazine: curved forward, skin, ribs, floor plate
    C=V((0,-.150,-.105)); secs=[]; n=16; arc=lambda a,off:(C.y+(.400+off)*math.cos(a),C.z-(.400+off)*math.sin(a))
    for i in range(n+1): a=rad(-13+31*i/n); secs.append((*arc(a,0),.0132,.0375-.0015*i/n,math.degrees(math.pi/2+a)))
    loft(secs,skin,n=36,p=7,bev=.0008); a=rad(18.3); loft([(*arc(a,0),.0146,.0385,math.degrees(math.pi/2+a)),(*arc(a+.018,0),.0146,.0385,math.degrees(math.pi/2+a))],skin,p=8,bev=.0012)
    for off,w,a0,a1 in((-.021,.0026,-3,16),(-.004,.0026,-3,16),(.013,.0026,-3,16)):
        for s in(1,-1):
            bm=bmesh.new(); P=[]
            for i in range(n+1): a=rad(a0+(a1-a0)*i/n); q=[arc(a,off-w),arc(a,off+w)]; P.append([bm.verts.new((s*x,*q[j])) for x,j in((.0124,0),(.0146,0),(.0146,1),(.0124,1))])
            for a_,b_ in zip(P,P[1:]): [bm.faces.new((a_[j],a_[(j+1)%4],b_[(j+1)%4],b_[j])) for j in range(4)]
            bm.faces.new(P[0]); bm.faces.new(P[-1]); add(bm,skin,.0009,2)
    box(.208,.300,-.040,-.026,.0370,black,bev=.003); plate([(.300,-.030),(.314,-.030),(.309,-.058),(.302,-.060)],.011,black)
    # trigger and guard, grip
    g=[(.296,-.030),(.299,-.056),(.308,-.066),(.350,-.066),(.360,-.058),(.366,-.030)]; h=[(y+d,z+.0030) for (y,z),d in zip(g,(.0032,.003,.0015,-.0015,-.003,-.0032))]; plate(g+h[::-1],.0135,black,bev=.0008); plate([(.326,-.028),(.334,-.028),(.332,-.042),(.324,-.055),(.321,-.053),(.326,-.041)],.0070,bright,bev=.001)
    loft([(.386,-.026,.0150,.0290,72),(.392,-.050,.0148,.0230,70),(.400,-.080,.0160,.0220,70),(.409,-.112,.0165,.0235,72),(.414,-.134,.0160,.0245,74),(.415,-.140,.0135,.0215,74)],skin,n=36,p=2.8); [box(.372+.0070*k+.004,.410+.0070*k,-.060-.016*k,-.0585-.016*k,.0325,skin,bev=.0006,rot=-16) for k in range(5)]
    # stock: folding joint, tube, skin cheek, black butt with a cut-out
    box(.440,.456,-.026,.014,.0360,black,bev=.003); lathe([(.450,.0145),(.62,.0145)],-.0065,black); box(.452,.520,-.0260,.0110,.0250,black,bev=.004); [box(y,y+.004,-.0200,.0050,.0262,hole,bev=.001) for y in(.470,.482,.494)]
    plate([(.508,.0150),(.624,.0150),(.632,.0060),(.628,-.0310),(.590,-.0330),(.532,-.0330),(.516,-.0140)],.0380,skin,bev=.0055,seg=4); [pin(y,-.022,.0040,s,bright,.0014,.0190) for y in(.545,.612) for s in(1,-1)]
    plate([(.622,.0160),(.655,.0160),(.660,.0100),(.660,-.0900),(.654,-.0960),(.612,-.0960),(.600,-.0860),(.586,-.0360),(.622,-.0340)],.0300,poly,bev=.0040,seg=4); plate([(.606,-.046),(.632,-.046),(.632,-.080),(.616,-.080)],.0308,hole,bev=.003); box(.656,.672,-.0970,.0170,.0340,poly,bev=.0045); y=-.090
    while y<.010: box(.668,.6745,y,y+.0045,.0330,poly,bev=.0012); y+=.0095
    plate([(.545,-.033),(.600,-.033),(.590,-.043),(.556,-.043)],.0120,poly)
    return root
