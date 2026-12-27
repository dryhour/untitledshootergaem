"""The Klobb M4-A1 TACTICAL as the game has it (rails, front sight, ribbed magazine, slotted stock, its EOTech), drawn after side views of the game's own model.
Metres, muzzle to -Y, up Z, his left +X, origin at the front of the grip: the same place as rifle.py. Outlines are in pixels of those views: A() the front half, B() the back half."""
import bpy,bmesh,math
from mathutils import Vector as V,Matrix
K=.1613; Y=lambda x:(x-.813)*K; Z=lambda y:(y-.414)*K+.042
A=lambda px,py:(Y(.65-(px-821)/194),Z((462-py)/194)); B=lambda px,py:(Y(3.65-(px-821)/194),Z((462-py)/194))
def build(scale=1.0,dot=(1,.02,.02),c8=False):
    """c8: the C8-Tactical, the same rifle with a carry handle for a sight and green furniture (2c651d)"""
    sc=bpy.context.scene; root=bpy.data.objects.new("M4 Tactical",None); sc.collection.objects.link(root); root.scale=(scale,)*3
    def mat(n,c,r,m,wear=0,grain=.0):
        """dark finish, a little paler where it is handled, with fine scratches in the gloss"""
        x=bpy.data.materials.new(n); x.use_nodes=True; t=x.node_tree; b=t.nodes["Principled BSDF"]; N=t.nodes.new; L=t.links.new; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=r; b.inputs["Metallic"].default_value=m; co=N("ShaderNodeTexCoord").outputs["Object"]
        z=N("ShaderNodeTexNoise"); z.inputs["Scale"].default_value=60; z.inputs["Detail"].default_value=8; L(co,z.inputs[0]); mr=N("ShaderNodeMapRange"); mr.inputs[1].default_value=.3; mr.inputs[2].default_value=.7; mr.inputs[3].default_value=r-.09; mr.inputs[4].default_value=r+.10; L(z.outputs[0],mr.inputs[0]); L(mr.outputs[0],b.inputs["Roughness"])
        if wear:
            bv=N("ShaderNodeBevel"); bv.inputs[0].default_value=.0022; bv.samples=4; ge=N("ShaderNodeNewGeometry"); d=N("ShaderNodeVectorMath"); d.operation="DOT_PRODUCT"; L(bv.outputs[0],d.inputs[0]); L(ge.outputs["Normal"],d.inputs[1]); e=N("ShaderNodeMapRange"); e.inputs[1].default_value=.97; e.inputs[2].default_value=.80; L(d.outputs["Value"],e.inputs[0]); k=N("ShaderNodeMath"); k.operation="MULTIPLY"; L(e.outputs[0],k.inputs[0]); L(mr.outputs[0],k.inputs[1]); k2=N("ShaderNodeMath"); k2.operation="MULTIPLY"; k2.inputs[1].default_value=wear; L(k.outputs[0],k2.inputs[0]); mx=N("ShaderNodeMix"); mx.data_type="RGBA"; L(k2.outputs[0],mx.inputs[0]); mx.inputs[6].default_value=(*c,1); mx.inputs[7].default_value=(.34,.36,.40,1); L(mx.outputs[2],b.inputs["Base Color"])
        if grain: g=N("ShaderNodeTexNoise"); g.inputs["Scale"].default_value=900; L(co,g.inputs[0]); bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=grain; bu.inputs["Distance"].default_value=.0006; L(g.outputs[0],bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"])
        return x
    steel=mat("M4T steel",(.055,.068,.092),.32,.85,1.3); rail=mat("M4T rail",(.042,.051,.068),.40,.6,1.2); poly=mat("M4T polymer",(.030,.036,.047),.46,0,0,.35); bright=mat("M4T bolt",(.52,.53,.55),.24,1); grey=mat("M4T sight",(.060,.064,.072),.42,.6,1.1); hole=mat("M4T hole",(.004,.004,.005),.8,0); mag=steel
    if c8: poly=mat("C8 polymer",(.0252,.130,.0123),.46,0,.5,.35); mag=poly; steel=mat("C8 steel",(.0110,.0232,.0356),.34,.7,1.3); rail=mat("C8 rail",(.0252,.130,.0123),.44,.1,.6)
    def add(bm,m,bev=.0016,smooth=False):
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new("m4t"); bm.to_mesh(me); bm.free(); me.materials.append(m); o=bpy.data.objects.new("m4t",me); sc.collection.objects.link(o); o.parent=root
        if smooth: [setattr(f,"use_smooth",len(f.vertices)==4) for f in me.polygons]
        if bev: q=o.modifiers.new("b","BEVEL"); q.width=bev; q.segments=2; q.limit_method="ANGLE"; q.angle_limit=math.radians(35)
        return o
    def cubes(L,m,bev=.0009):
        """[(x0,x1,y0,y1,z0,z1)] as one object"""
        bm=bmesh.new()
        for x0,x1,y0,y1,z0,z1 in L: bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation(((x0+x1)/2,(y0+y1)/2,(z0+z1)/2))@Matrix.Diagonal((x1-x0,y1-y0,z1-z0,1)))
        return add(bm,m,bev)
    def rod(y0,y1,r,z,m,n=28,r1=None,x=0,bev=.0008):
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r1 or r,radius2=r,depth=abs(y1-y0),matrix=Matrix.Translation((x,(y0+y1)/2,z))@Matrix.Rotation(math.pi/2,4,"X")); return add(bm,m,bev,True)
    def pin(x0,x1,y,z,r,m,n=20): bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r,depth=x1-x0,matrix=Matrix.Translation(((x0+x1)/2,y,z))@Matrix.Rotation(math.pi/2,4,"Y")); return add(bm,m,.0006,True)
    def plate(pts,w,m,x=0,bev=.0016):
        bm=bmesh.new(); a=[bm.verts.new((x-w/2,y,z)) for y,z in pts]; b=[bm.verts.new((x+w/2,y,z)) for y,z in pts]; bm.faces.new(a); bm.faces.new(b[::-1]); n=len(pts); [bm.faces.new((a[i],b[i],b[(i+1)%n],a[(i+1)%n])) for i in range(n)]; return add(bm,m,bev)
    def loop(outer,inner,w,m,x=0,bev=.0012):
        """a plate with a window: outline and window have as many corners, paired"""
        bm=bmesh.new(); n=len(outer); R=[[bm.verts.new((x+s*w/2,y,z)) for y,z in p] for s in(-1,1) for p in(outer,inner)]
        for i in range(n): j=(i+1)%n; [bm.faces.new(q) for q in((R[0][i],R[0][j],R[1][j],R[1][i]),(R[2][i],R[2][j],R[3][j],R[3][i]),(R[0][i],R[0][j],R[2][j],R[2][i]),(R[1][i],R[1][j],R[3][j],R[3][i]))]
        return add(bm,m,bev)
    z=.042
    # barrel and the slotted brake
    y=lambda px:A(px,380)[0]; rod(y(1482),y(1270),.0092,z,steel); rod(y(1500),y(1478),.0135,z,steel,24); rod(y(1514),y(1503),.0125,z,steel,24); rod(y(1527),y(1514),.0140,z,steel,24); rod(y(1577),y(1566),.0142,z,steel,24); rod(y(1577.4),y(1572),.0062,z,hole,20); rod(y(1568),y(1524),.0072,z,hole,16)
    bm=bmesh.new()
    for i in range(6): a=math.radians(30+60*i); bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation((math.cos(a)*.0112,(y(1570)+y(1522))/2,z+math.sin(a)*.0112))@Matrix.Rotation(-a,4,"Y")@Matrix.Diagonal((.0056,abs(y(1570)-y(1522)),.0062,1)))
    add(bm,steel,.001)
    # front sight: two legs, a post between its ears, the gas block round the barrel
    plate([A(1336,300),A(1341,284),A(1322,284),A(1268,344),A(1268,356),A(1284,356),A(1317,318),A(1317,356),A(1284,356),A(1284,366),A(1336,366)],.0125,steel); plate([A(1338,362),A(1338,402),A(1312,404),A(1308,392),A(1286,392),A(1276,362)],.024,steel); rod(y(1330),y(1322),.002,A(0,292)[1],steel); [plate([A(1341,284),A(1338,268),A(1326,268),A(1322,284)],.0028,steel,s*.0052,.0006) for s in(-1,1)]
    # railed handguard: an eight-sided tube with holes, four rails with teeth
    ya,yb=y(1270),y(990); zc=(A(0,340)[1]+A(0,430)[1])/2+.002; H=.0335; bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=8,radius1=.0268,radius2=.0268,depth=yb-ya,matrix=Matrix.Translation((0,(ya+yb)/2,zc))@Matrix.Rotation(math.pi/2,4,"X")@Matrix.Rotation(math.pi/8,4,"Z")); add(bm,rail,.0014)
    P=.0101; n=int((yb-ya)/P); base=[];teeth=[]
    for i in range(n): c=ya+P*(i+.5)+((yb-ya)-n*P)/2; w=.0029; teeth+=[(-.0106,.0106,c-w,c+w,zc+H-.0042,zc+H),(-.0106,.0106,c-w,c+w,zc-H,zc-H+.0042),(H-.0042,H,c-w,c+w,zc-.0106,zc+.0106),(-H,-H+.0042,c-w,c+w,zc-.0106,zc+.0106)]
    base+=[(-.0078,.0078,ya,yb,zc+.022,zc+H-.0038),(-.0078,.0078,ya,yb,zc-H+.0038,zc-.022),(.022,H-.0038,ya,yb,zc-.0078,zc+.0078),(-H+.0038,-.022,ya,yb,zc-.0078,zc+.0078)]; cubes(base,rail); cubes(teeth,rail,.0007)
    bm=bmesh.new()
    for i in range(7):
        for a in(45,135,225,315): r=math.radians(a); bmesh.ops.create_cone(bm,cap_ends=True,segments=14,radius1=.0040,radius2=.0040,depth=.0012,matrix=Matrix.Translation((math.cos(r)*.0246,ya+.018+i*(yb-ya-.036)/6,zc+math.sin(r)*.0246))@Matrix.Rotation(-r+math.pi/2,4,"Y"))
    add(bm,hole,0,True)
    rod(yb,y(958),.0290,zc-.001,steel,24,.0262); rod(y(984),y(978),.0310,zc-.001,steel,24)
    # upper: flat top with its rail, the port with the bolt behind it, forward assist, handle at the back
    yf,yr=B(1562,0)[0],B(1262,0)[0]; zt=B(0,339)[1]; plate([B(1562,350),B(1262,350),B(1240,372),B(1240,404),B(1262,416),B(1548,416),B(1562,400)],.0330,steel); m=int((yr-yf-.004)/P); cubes([(-.0078,.0078,yf,yr,zt-.009,zt-.0036)],steel); cubes([(-.0106,.0106,yf+.004+P*(i+.5)-.0029,yf+.004+P*(i+.5)+.0029,zt-.0042,zt) for i in range(m)],steel,.0007)
    y0,y1=B(1560,0)[0],B(1432,0)[0]; z0,z1=B(0,392)[1],B(0,366)[1]; cubes([(-.0171,-.0150,y0,y1,z0,z1)],hole,0); rod(y0+.003,y1-.004,.0084,(z0+z1)/2,bright,24,x=-.0118); cubes([(-.0192,-.0165,y0-.002,y1+.002,z0-.0105,z0-.0015)],steel); pin(-.0200,-.0165,y1+.001,z0-.006,.0022,steel); rod(B(1418,0)[0],B(1392,0)[0],.0056,B(0,384)[1],steel,18,x=-.0195)
    cubes([(-.0215,.0215,B(1272,0)[0],B(1255,0)[0],B(0,352)[1],B(0,344)[1]),(-.0065,.0065,B(1290,0)[0],B(1255,0)[0],B(0,354)[1],B(0,346)[1])],steel)
    # lower: receiver, magazine well, trigger and its guard, pins, catch and switch
    plate([B(1553,414),B(1262,414),B(1250,404),B(1246,420),B(1290,440),B(1345,456),B(1380,456),B(1420,456),B(1426,494),B(1546,494),B(1552,440)],.0290,steel); plate([B(1552,430),B(1428,430),B(1424,495),B(1548,495)],.0345,steel); loop([B(1424,452),B(1350,452),B(1340,486),B(1356,501),B(1426,501)],[B(1416,456),B(1362,456),B(1356,484),B(1364,495),B(1416,495)],.0085,steel); plate([B(1396,452),B(1384,452),B(1380,470),B(1385,488),B(1391,488),B(1389,470)],.0050,steel)
    for px,py,r in((1356,436,.0042),(1441,433,.0044),(1330,424,.0034)): b=B(px,py); pin(-.0180,.0180,b[0],b[1],r,steel)
    g=B(1350,430); pin(.0150,.0205,g[0],g[1],.0060,steel); plate([(g[0]-.018,g[1]+.002),(g[0],g[1]+.004),(g[0],g[1]-.004),(g[0]-.018,g[1]-.002)],.0035,steel,.0205); c=B(1436,418); plate([(c[0]-.003,c[1]+.010),(c[0]+.004,c[1]+.010),(c[0]+.004,c[1]-.010),(c[0]-.003,c[1]-.010)],.004,steel,.0170); pin(-.0215,-.016,B(1410,440)[0],B(1410,440)[1],.0042,steel)
    # magazine: thirty rounds, bent forward, ribs pressed into its sides
    f_=[(1546,488),(1549,520),(1553,560),(1563,626)]; b_=[(1426,488),(1429,535),(1436,585),(1450,632)]; plate([B(*q) for q in f_]+[B(1482,646)]+[B(*q) for q in b_[::-1]],.0225,mag); plate([B(1566,622),B(1568,632),B(1482,653),B(1446,639),B(1447,628),B(1484,641)],.0262,mag)
    for k in(.22,.42,.62,.80):
        e=[tuple(b_[i][j]+(f_[i][j]-b_[i][j])*k for j in(0,1)) for i in range(4)]; e[-1]=(e[-1][0],e[-1][1]+2); w=3.2; plate([B(q[0]-w,q[1]+8) for q in e]+[B(q[0]+w,q[1]+8) for q in e[::-1]],.0256,mag,0,.0010)
    # pistol grip with finger rests, checkered sides
    plate([B(1296,436),B(1352,452),B(1353,488),B(1344,502),B(1337,514),B(1346,526),B(1341,537),B(1329,538),B(1312,582),B(1306,596),B(1226,573),B(1229,558),B(1288,482),B(1282,452)],.0265,poly,0,.0050)
    a_,b0=B(1318,500),B(1262,572); bm=bmesh.new()
    for i in range(9):
        for j in range(4):
            u=i/8; v=(j-1.5)*.0066; py_=a_[0]+(b0[0]-a_[0])*u+v*.9; pz_=a_[1]+(b0[1]-a_[1])*u+v*.35
            for s in(-1,1): bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation((s*.0133,py_,pz_))@Matrix.Rotation(math.radians(38),4,"X")@Matrix.Diagonal((.0010,.0040,.0040,1)))
    add(bm,poly,.0004)
    # tube and the sliding stock
    rod(B(1262,0)[0],B(1100,0)[0],.0142,B(0,386)[1],steel,28); rod(B(1262,0)[0],B(1246,0)[0],.0180,B(0,386)[1],steel,24)
    plate([B(1186,372),B(948,372),B(930,372),B(943,549),B(962,546),B(1022,497),B(1034,494),B(1084,456),B(1130,460),B(1186,420),B(1190,410)],.0225,poly,0,.0032); plate([B(1190,364),B(945,364),B(945,404),B(1180,412)],.0400,poly,0,.0070); plate([B(945,361),B(922,361),B(941,552),B(964,549)],.0350,poly,0,.0040); plate([B(1100,455),B(1083,455),B(1083,478),B(1100,478)],.0150,poly)
    cubes([(s*.0193-.0014,s*.0193+.0014,B(q+44,0)[0],B(q,0)[0],B(0,py+3)[1],B(0,py-3)[1]) for s in(-1,1) for q in(950,1012,1076,1138) for py in(390,404)],poly,.0010); cubes([(-.0119,.0119,B(1002,0)[0],B(954,0)[0],B(0,436)[1],B(0,425)[1])],hole,.0005)
    if c8:      # the carry handle, on the rail where the sight would be
        f=B(0,0)[0]*0+Y(-.09); q=Y(1.21); u=lambda P:[(a,zt+b) for a,b in P]
        loop(u([(f,-.002),(f+.010,.016),(f+.028,.043),(f+.044,.049),(q-.050,.049),(q-.044,.053),(q-.006,.053),(q,.046),(q,-.002)]),u([(f+.036,.009),(f+.038,.016),(f+.048,.034),(f+.056,.0375),(q-.066,.0375),(q-.062,.036),(q-.056,.032),(q-.052,.026),(q-.050,.009)]),.0190,steel,0,.0024)
        cubes([(-.0135,.0135,f+.004,q-.002,zt-.003,zt+.007)],steel,.0016); [plate(u([(q-.046,.044),(q-.040,.0600),(q-.016,.0600),(q-.008,.050),(q-.008,.044)]),.0040,steel,x) for x in(-.0095,.0095)]; cubes([(-.0060,.0060,q-.034,q-.030,zt+.050,zt+.0605)],steel,.0010); pin(.0095,.0165,q-.026,zt+.050,.0068,steel,24); pin(-.0150,-.0095,q-.022,zt+.046,.0045,steel); [pin(.0125,.0200,y_,zt+.001,.0062,steel,18) for y_ in(f+.045,q-.055)]
        cubes([(-.0035,.0035,f+.060+.012*k_,f+.066+.012*k_,zt+.0488,zt+.0502) for k_ in range(7)],hole,0)
        return root,V((0,y(1579),z)),V((-.022,(y0+y1)/2,(z0+z1)/2))
    # the EOTech: base, body with its battery in front, hood round the window, buttons at the back
    cy=Y(.953); b=zt; w=.0235; cubes([(-.0135,.0135,cy-.036,cy+.036,b-.003,b+.010)],grey); plate([(cy-.012,b+.006),(cy+.039,b+.006),(cy+.039,b+.024),(cy+.032,b+.030),(cy-.012,b+.030)],.0420,grey,0,.0030)
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=28,radius1=.0135,radius2=.0135,depth=.044,matrix=Matrix.Translation((0,cy-.024,b+.0185))@Matrix.Rotation(math.pi/2,4,"Y")); add(bm,grey,.0015,True); pin(-.0255,-.0215,cy-.024,b+.0185,.0118,grey,28); pin(.0215,.0235,cy-.024,b+.0185,.0100,grey,28)
    def hood(y0,y1,zz,wo,wi,top,ti):
        bm=bmesh.new(); O=[(-wo,b+.018),(-wo,top-.010),(-wo+.008,top),(wo-.008,top),(wo,top-.010),(wo,b+.018)]; I_=[(-wi,b+.022),(-wi,ti-.006),(-wi+.005,ti),(wi-.005,ti),(wi,ti-.006),(wi,b+.022)]; R=[[bm.verts.new((x,q,z_)) for x,z_ in p] for q in(y0,y1) for p in(O,I_)]
        for i in range(6): j=(i+1)%6; [bm.faces.new(q) for q in((R[0][i],R[0][j],R[1][j],R[1][i]),(R[2][i],R[2][j],R[3][j],R[3][i]),(R[0][i],R[0][j],R[2][j],R[2][i]),(R[1][i],R[1][j],R[3][j],R[3][i]))]
        return add(bm,grey,.0012)
    hood(cy+.002,cy+.036,0,w,w-.0042,b+.064,b+.0585); [pin(-.004+s*.011,.004+s*.011,cy+.0385,b+.016,.0035,rail) for s in(-1,1)]
    gl=bpy.data.materials.new("M4T glass"); gl.use_nodes=True; q=gl.node_tree; q.nodes.clear(); N=q.nodes.new; tr=N("ShaderNodeBsdfTransparent"); tr.inputs[0].default_value=(.80,.90,.95,1); gs=N("ShaderNodeBsdfGlossy"); gs.inputs[0].default_value=(.55,.75,1,1); gs.inputs["Roughness"].default_value=.03; fr=N("ShaderNodeFresnel"); fr.inputs[0].default_value=1.7; ms=N("ShaderNodeMixShader"); q.links.new(fr.outputs[0],ms.inputs[0]); q.links.new(tr.outputs[0],ms.inputs[1]); q.links.new(gs.outputs[0],ms.inputs[2]); q.links.new(ms.outputs[0],N("ShaderNodeOutputMaterial").inputs[0])
    [cubes([(-w+.004,w-.004,cy+q_-.0006,cy+q_+.0006,b+.024,b+.060)],gl,0) for q_ in(.008,.031)]
    return root,V((0,y(1579),z)),V((-.022,(y0+y1)/2,(z0+z1)/2))      # the gun, its muzzle, its port
if __name__=="__main__":
    import sys
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; r,m,p=build(c8="c8" in sys.argv); w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.45,.45,.47,1)
    for at,e in(((-1.2,-1.2,1.4),40),((1.3,-.6,1.2),30),((-.4,1,1.2),25)): l=bpy.data.lights.new("a","AREA"); l.energy=e; l.size=.6; o=bpy.data.objects.new("a",l); sc.collection.objects.link(o); o.location=at; o.rotation_euler=(-V(at)).to_track_quat("-Z","Y").to_euler()
    c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera=c; c.data.clip_start=.01; c.data.angle=math.radians(34); rr=sc.render; rr.engine="CYCLES"; sc.cycles.samples=12; sc.cycles.use_denoising=True; rr.resolution_x,rr.resolution_y=1000,480; sc.view_settings.view_transform="AgX"; rr.film_transparent=False
    for i,(at,to) in enumerate((((-1.75,-.15,.05),(0,-.15,.02)),((1.75,-.15,.05),(0,-.15,.02)),((-.75,-.95,.28),(0,-.20,.02)))): c.location=at; c.rotation_euler=(V(to)-V(at)).to_track_quat("-Z","Y").to_euler(); rr.filepath=f"{sys.argv[-1]}{i}.png"; bpy.ops.render.render(write_still=True)
