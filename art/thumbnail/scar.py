"""The Forge Tac SCAR H as the game has it (sand coloured body, grip and magazine, black barrel, rails, bolt, butt pad and folding sights), drawn after side views of the game's own model.
Metres, muzzle to -Y, up Z, his left +X, origin at the front of the grip like m4.py. Outlines are in pixels of those views: A() the front half and B() the back half from his left, D() the back half from his right."""
import bpy,bmesh,math
from mathutils import Vector as V,Matrix
K=.1613; Q=224.3; X0=.90; Y=lambda x:(x-X0)*K; Z=lambda py:((462-py)/Q-.205)*K+.042
A=lambda px,py:(Y(-3.52+(px-821)/Q),Z(py)); B=lambda px,py:(Y(-.37+(px-821)/Q),Z(py)); D=lambda px,py:(Y(3.57-(px-821)/Q),Z(py)); ay=lambda px:A(px,0)[0]; by=lambda px:B(px,0)[0]; dy=lambda px:D(px,0)[0]
def build(scale=1.0):
    sc=bpy.context.scene; root=bpy.data.objects.new("SCAR H",None); sc.collection.objects.link(root); root.scale=(scale,)*3
    def mat(n,c,r,m,wear=(0,0,0),k=0,grain=0,dirt=0):
        """a finish that is paler (`wear`, by `k`) on its edges, with uneven gloss, some grain and some dirt in it"""
        x=bpy.data.materials.new(n); x.use_nodes=True; t=x.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new; b.inputs["Metallic"].default_value=m; co=N("ShaderNodeTexCoord").outputs["Object"]
        z=N("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=45; z.inputs["Detail"].default_value=8; L(co,z.inputs[0]); mr=N("ShaderNodeMapRange"); mr.inputs[1].default_value=.3; mr.inputs[2].default_value=.7; mr.inputs[3].default_value=r-.08; mr.inputs[4].default_value=r+.10; L(z.outputs[0],mr.inputs[0]); L(mr.outputs[0],b.inputs["Roughness"])
        dk=N("ShaderNodeMix"); dk.data_type="RGBA"; dk.inputs[6].default_value=(*c,1); dk.inputs[7].default_value=(*[v*.45 for v in c],1); z2=N("ShaderNodeTexNoise"); z2.inputs["Scale"].default_value=11; z2.inputs["Detail"].default_value=9; z2.inputs["Roughness"].default_value=.65; L(co,z2.inputs[0]); q=N("ShaderNodeMapRange"); q.inputs[1].default_value=.48; q.inputs[2].default_value=.78; q.inputs[4].default_value=dirt; L(z2.outputs[0],q.inputs[0]); L(q.outputs[0],dk.inputs[0]); out=dk.outputs[2]
        if k:
            bv=N("ShaderNodeBevel"); bv.inputs[0].default_value=.0024; bv.samples=4; ge=N("ShaderNodeNewGeometry"); d=N("ShaderNodeVectorMath"); d.operation="DOT_PRODUCT"; L(bv.outputs[0],d.inputs[0]); L(ge.outputs["Normal"],d.inputs[1]); e=N("ShaderNodeMapRange"); e.inputs[1].default_value=.97; e.inputs[2].default_value=.80; L(d.outputs["Value"],e.inputs[0]); mu=N("ShaderNodeMath"); mu.operation="MULTIPLY"; L(e.outputs[0],mu.inputs[0]); j=N("ShaderNodeMapRange"); j.inputs[1].default_value=.42; j.inputs[2].default_value=.60; j.inputs[4].default_value=k; L(z.outputs[0],j.inputs[0]); L(j.outputs[0],mu.inputs[1]); w=N("ShaderNodeMix"); w.data_type="RGBA"; L(mu.outputs[0],w.inputs[0]); L(out,w.inputs[6]); w.inputs[7].default_value=(*wear,1); out=w.outputs[2]
        L(out,b.inputs["Base Color"])
        if grain: g=N("ShaderNodeTexNoise"); g.inputs["Scale"].default_value=900; L(co,g.inputs[0]); bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=grain; bu.inputs["Distance"].default_value=.0006; L(g.outputs[0],bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"])
        return x
    pale=(.62,.52,.36); tan=mat("SCAR body",(.40,.285,.145),.44,.25,pale,.75,.15,.55); sand=mat("SCAR magazine",(.45,.335,.185),.46,.3,pale,.8,.1,.6); poly=mat("SCAR grip",(.35,.235,.105),.60,0,pale,.4,.5,.5); steel=mat("SCAR steel",(.030,.036,.046),.34,.85,(.20,.22,.25),.9); rub=mat("SCAR rubber",(.022,.024,.028),.68,0,grain=.5); hole=mat("SCAR hole",(.004,.004,.005),.85,0)
    def add(bm,m,bev=.0016,smooth=False):
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new("scar"); bm.to_mesh(me); bm.free(); me.materials.append(m); o=bpy.data.objects.new("scar",me); sc.collection.objects.link(o); o.parent=root
        if smooth: [setattr(f,"use_smooth",len(f.vertices)==4) for f in me.polygons]
        if bev: q=o.modifiers.new("b","BEVEL"); q.width=bev; q.segments=2; q.limit_method="ANGLE"; q.angle_limit=math.radians(35)
        return o
    def cubes(L,m,bev=.0009):
        bm=bmesh.new()
        for x0,x1,y0,y1,z0,z1 in L: bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation(((x0+x1)/2,(y0+y1)/2,(z0+z1)/2))@Matrix.Diagonal((abs(x1-x0),abs(y1-y0),abs(z1-z0),1)))
        return add(bm,m,bev)
    def rod(y0,y1,r,z,m,n=28,r1=None,x=0,bev=.0008): bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r1 or r,radius2=r,depth=abs(y1-y0),matrix=Matrix.Translation((x,(y0+y1)/2,z))@Matrix.Rotation(math.pi/2,4,"X")); return add(bm,m,bev,True)
    def pin(x0,x1,p,r,m,n=20): bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r,depth=abs(x1-x0),matrix=Matrix.Translation(((x0+x1)/2,*p))@Matrix.Rotation(math.pi/2,4,"Y")); return add(bm,m,.0006,True)
    def plate(pts,w,m,x=0,bev=.0016):
        bm=bmesh.new(); a=[bm.verts.new((x-w/2,y,z)) for y,z in pts]; b=[bm.verts.new((x+w/2,y,z)) for y,z in pts]; bm.faces.new(a); bm.faces.new(b[::-1]); n=len(pts); [bm.faces.new((a[i],b[i],b[(i+1)%n],a[(i+1)%n])) for i in range(n)]; return add(bm,m,bev)
    def loop(outer,inner,w,m,x=0,bev=.0012):
        bm=bmesh.new(); n=len(outer); R=[[bm.verts.new((x+s*w/2,y,z)) for y,z in p] for s in(-1,1) for p in(outer,inner)]
        for i in range(n): j=(i+1)%n; [bm.faces.new(q) for q in((R[0][i],R[0][j],R[1][j],R[1][i]),(R[2][i],R[2][j],R[3][j],R[3][i]),(R[0][i],R[0][j],R[2][j],R[2][i]),(R[1][i],R[1][j],R[3][j],R[3][i]))]
        return add(bm,m,bev)
    slot=lambda f,px0,px1,py0,py1,s,m,out=.0004,w=.0012:plate([f(px0,(py0+py1)/2),f(px0+(4 if px1>px0 else -4),py0),f(px1-(4 if px1>px0 else -4),py0),f(px1,(py0+py1)/2),f(px1-(4 if px1>px0 else -4),py1),f(px0+(4 if px1>px0 else -4),py1)],w,m,s*(.0265+out),.0003)
    z=Z(416)
    # barrel, the long slotted brake, the gas block with its little tower
    rod(ay(1340),ay(1050),.0098,z,steel); rod(ay(1056),ay(1044),.0140,z,steel,24); rod(ay(1044),ay(905),.0100,z,steel,24,.0112); rod(ay(964),ay(952),.0118,z,steel,24); rod(ay(906),ay(900.6),.0072,z,hole,20)
    cubes([(s*.0104,s*.0085,ay(q+26),ay(q),z-.0024,z+.0024) for s in(-1,1) for q in(916,970,1006)],hole,.0004); cubes([(-.0024,.0024,ay(q+26),ay(q),z+.0085,z+.0106) for q in(916,970,1006)],hole,.0004)
    plate([A(1272,430),A(1272,404),A(1280,392),A(1272,384),A(1270,368),A(1284,366),A(1296,374),A(1296,358),A(1322,354),A(1336,364),A(1336,398),A(1322,404),A(1322,430)],.0250,tan)
    # folding front sight between its ears
    plate([A(1306,356),A(1322,356),A(1326,336),A(1324,300),A(1328,272),A(1299,272),A(1300,318),A(1306,340)],.0060,steel); [plate([A(1328,300),A(1328,271),A(1298,271),A(1300,300)],.0030,steel,s*.0092,.0007) for s in(-1,1)]; cubes([(-.0105,.0105,ay(1324),ay(1302),Z(304),Z(298))],steel); rod(ay(1318),ay(1309),.0016,Z(288),steel,12); pin(-.0100,.0100,A(1314,350),.0045,steel)
    # the long upper: rail along its top, ribs, slots, screws
    y0,y1=ay(1334),by(1240); plate([A(1334,430),A(1334,352),B(1240,352),B(1240,430)],.0480,tan,0,.0042); plate([A(1334,394),A(1334,386),B(1240,386),B(1240,394)],.0535,tan,0,.0012); plate([A(1334,433),A(1334,426),B(1240,426),B(1240,433)],.0520,tan,0,.0012)
    P=.0100; n=int((y1-y0-.004)/P); cubes([(-.0078,.0078,y0,y1-.012,Z(355),Z(350))],tan); cubes([(-.0106,.0106,y0+.002+P*i+.0021,y0+.002+P*i+.0079,Z(352),Z(345)) for i in range(n) if y0+.002+P*(i+1)<by(1200)],tan,.0007)
    for s,f in((1,A),(-1,A)):
        for q in(1381,1432,1483): slot(f,q,q+40,369,378,s,hole,-.0022)
        slot(f,1552,1700,370,377,s,hole,-.0022); pin(s*.0225,s*.0262,f(1545,373),.0058,steel,6)
        plate([f(1343,400),f(1498,400),f(1498,429),f(1343,429)],.0045,rub,s*.0250,.0008); cubes([(s*.0270,s*.0280,ay(1343+q*11.2+8),ay(1343+q*11.2+2),Z(428),Z(401)) for q in range(14)],rub,.0005)
    for px in(976,1099,1219,1236): pin(.0220,.0262,B(px,413),.0040,steel,6)
    for px in(1296,1310): pin(-.0262,-.0220,D(px,413),.0032,steel,6)
    # what moves: the charging handle on his left, the port and the bolt in it on the right
    plate([A(1550,414),A(1562,404),A(1622,404),A(1628,414),A(1620,424),A(1562,424)],.0060,steel,.0262,.0014); pin(.0262,.0420,A(1600,414),.0062,steel,16); pin(.0400,.0440,A(1600,414),.0085,steel,16)
    plate([D(1427,412),D(1460,402),D(1640,402),D(1640,424),D(1460,421)],.0020,hole,-.0238,.0004); rod(dy(1612),dy(1467),.0085,Z(412),steel,20,x=-.0195)
    # black rail under it
    plate([A(1341,434),A(1595,434),A(1595,452),A(1341,452)],.0260,rub); m=int((ay(1592)-ay(1344))/P); cubes([(-.0106,.0106,ay(1344)+P*i+.0021,ay(1344)+P*i+.0079,Z(459),Z(450)) for i in range(m)],rub,.0007)
    # lower: magazine well, receiver, trigger in its guard
    low=[B(886,430),B(1240,430),B(1240,476),B(1212,476),B(1196,472),B(1180,492),B(1048,492),B(1046,528),B(914,513),B(914,500),B(921,496),B(921,482),B(912,464),B(886,456)]; plate(low,.0420,tan,0,.0030); plate([B(918,500),B(1048,516),B(1046,530),B(914,514)],.0490,tan,0,.0020); plate([B(1055,440),B(1058,440),B(1058,490),B(1055,490)],.0430,hole,0,0)
    loop([B(1046,492),B(1126,492),B(1126,542),B(1050,542)],[B(1050,494),B(1120,494),B(1120,537),B(1056,537)],.0130,tan); plate([B(1094,492),B(1116,492),B(1116,512),B(1108,532),B(1103,534),B(1107,514),B(1104,502)],.0070,steel,0,.0012)
    plate([B(1036,410),B(1044,406),B(1053,410),B(1053,428),B(1048,432),B(1048,452),B(1040,452),B(1040,432),B(1036,428)],.0060,steel,.0235); plate([B(985,474),B(1030,472),B(1040,465),B(1056,468),B(1057,484),B(1044,489),B(1030,482),B(985,481)],.0055,steel,.0228); [plate([B(1142,446),B(1153,458),B(1146,467),B(1146,486),B(1138,486),B(1138,467),B(1131,460)],.0050,steel,s*.0228) for s in(1,-1)]; pin(-.0265,-.0200,D(1490,470),.0075,steel,6); [pin(-.0222,.0222,B(*q),.0022,steel,12) for q in((1160,444),(1112,483))]
    # straight twenty-round magazine
    plate([B(925,505),B(1038,518),B(1038,640),B(925,626)],.0290,sand,0,.0030); plate([B(923,626),B(1036,642),B(1036,655),B(923,655)],.0325,sand,0,.0022); [plate([B(q,522),B(q+6,522),B(q+6,622),B(q,620)],.0312,sand,0,.0012) for q in(945,1008)]
    # pistol grip
    plate([B(1122,494),B(1180,494),B(1181,518),B(1258,627),B(1180,650),B(1173,640),B(1182,630),B(1164,596),B(1143,574),B(1150,566),B(1138,546),B(1122,540)],.0290,poly,0,.0058); bm=bmesh.new()
    a_,b0=B(1163,524),B(1214,618)
    for i in range(9):
        for j in range(5):
            u=i/8; v=(j-2)*.0058
            for s in(-1,1): bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation((s*.0145,a_[0]+(b0[0]-a_[0])*u+v,a_[1]+(b0[1]-a_[1])*u+v*.45))@Matrix.Rotation(math.radians(30),4,"X")@Matrix.Diagonal((.0010,.0036,.0036,1)))
    add(bm,poly,.0004)
    # folding stock with its cheek piece and rubber pad
    plate([B(1246,354),B(1278,352),B(1284,362),B(1450,382),B(1462,394),B(1582,392),B(1582,592),B(1562,584),B(1546,574),B(1500,484),B(1482,462),B(1430,462),B(1426,476),B(1246,476)],.0400,tan,0,.0050); plate([B(1280,354),B(1284,360),B(1400,370),B(1450,380),B(1460,392),B(1460,402),B(1400,388),B(1280,374)],.0455,tan,0,.0030); cubes([(-.0445/2,.0445/2,by(1278),by(1244),Z(476),Z(450))],tan,.0020); [plate([D(1238,394),D(1262,392),D(1262,462),D(1238,462)],.0030,tan,-.0215)]; cubes([(s*.0206,s*.0196,by(1573),by(1526),Z(404),Z(397)) for s in(-1,1)],hole,.0004)
    bm=bmesh.new()
    for i in range(9): c=B(1506+i*6.4,494+i*9.6); bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation((0,*c))@Matrix.Rotation(math.radians(-30),4,"X")@Matrix.Diagonal((.0320,.0042,.0042,1)))
    add(bm,tan,.0007); plate([B(1577,388),B(1608,384),B(1611,392),B(1598,450),B(1597,530),B(1611,592),B(1605,598),B(1577,592),B(1583,530),B(1584,450)],.0400,rub,0,.0040)
    # back sight
    plate([B(1204,358),B(1204,338),B(1236,336),B(1246,326),B(1258,328),B(1262,342),B(1256,354)],.0300,steel,0,.0020); plate([B(1239,330),B(1251,330),B(1251,300),B(1254,292),B(1249,278),B(1241,278),B(1236,292),B(1239,300)],.0150,steel,0,.0014); [pin(s*.0150,s*.0225,B(1247,340),.0085,steel,18) for s in(-1,1)]
    return root,V((0,ay(900),z)),V((-.027,(dy(1467)+dy(1612))/2,Z(412)))      # the gun, its muzzle, its port
if __name__=="__main__":
    import sys
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; r,m,p=build(); print("muzzle",m,"port",p); w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.45,.45,.47,1)
    for at,e in(((-1.2,-1.2,1.4),30),((1.3,-.6,1.2),24),((-.4,1,1.2),20)): l=bpy.data.lights.new("a","AREA"); l.energy=e; l.size=.6; o=bpy.data.objects.new("a",l); sc.collection.objects.link(o); o.location=at; o.rotation_euler=(-V(at)).to_track_quat("-Z","Y").to_euler()
    c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera=c; c.data.clip_start=.01; c.data.angle=math.radians(34); rr=sc.render; rr.engine="CYCLES"; sc.cycles.samples=10; sc.cycles.use_denoising=True; rr.resolution_x,rr.resolution_y=960,420; sc.view_settings.view_transform="AgX"
    for i,(at,to) in enumerate((((1.75,-.10,.02),(0,-.10,.0)),((-1.75,-.10,.02),(0,-.10,.0)),((.75,-1.0,.30),(0,-.15,.0)))): c.location=at; c.rotation_euler=(V(to)-V(at)).to_track_quat("-Z","Y").to_euler(); rr.filepath=f"{sys.argv[-1]}{i}.png"; bpy.ops.render.render(write_still=True)
