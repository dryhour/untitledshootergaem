# Graverobber's Reinforce: a pressed steel plate (3 x 3 studs, laid in rows over a block), the angle iron down its edges, the bracket on
# its corners, and the impact driver that bolts it on. ReinforceFx puts them together. Saves reinforce.blend
# Blender: front -Y, up Z, 1 unit = 1 stud. The plates lie on the block at y=0 and come out toward -Y.
import os; HERE_=os.path.dirname(os.path.abspath(__file__))+'/'
src=open(HERE_+'build_gadgets.py').read(); src=src[:src.index('OB=[')].replace("Strap Wire Flash'","Strap Wire Flash Armor Edge DCase Red Lamp'"); exec(src)
def bolt(m,X,r=.062,h=.045): m.lathe([(r*1.45,0),(r*1.38,h*.34),(r,h*.34),(r,h*.86),(r*.80,h*1.05)],6,'Bare',X,cap=(0,1),ph=.3)
def plate():
    m=Mesh(); O=lambda x,y,z:T(x,y,z)@FRONT; H=1.485
    m.box((0,-.030,0),(2*H,.060,2*H),'Armor',.012)
    for s in(-1,1): m.box((0,-.072,s*(H-.135)),(2*H,.076,.27),'Armor',.016); m.box((s*(H-.135),-.070,0),(.27,.072,2*H-.54),'Armor',.016)
    # three pressed ribs with sloping ends
    for i in(-1,0,1):
        z=i*.76; w,h,d=1.13,.25,.085; k=.075
        vs=[(-w,-.055,z-h),(w,-.055,z-h),(w,-.055,z+h),(-w,-.055,z+h),(-w+k,-.055-d,z-h+k),(w-k,-.055-d,z-h+k),(w-k,-.055-d,z+h-k),(-w+k,-.055-d,z+h-k)]
        import bmesh as B; bm=B.new(); v=[bm.verts.new(p) for p in vs]; [bm.faces.new([v[j] for j in f]) for f in((0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7))]; B.ops.recalc_face_normals(bm,faces=bm.faces[:])
        B.ops.bevel(bm,geom=[e for e in bm.edges if not e.is_boundary],offset=.016,segments=1,affect='EDGES',profile=.5); m.bm(bm,'Armor')
    # the two latches over the middle rib that lock it to its neighbours, with a hazard band
    for s in(-1,1):
        m.box((s*.985,-.150,0),(.30,.040,.30),'Edge',.012); m.box((s*.985,-.176,0),(.20,.020,.085),'Hazard',.004)
        for q in(-1,1): bolt(m,O(s*.985,-.168,q*.098),.026,.024)
    # bolts round the frame
    for a in(-1.32,-.44,.44,1.32):
        for s in(-1,1): bolt(m,O(a,-.110,s*1.35)); 
    for s in(-1,1):
        for a in(-.44,.44): bolt(m,O(s*1.35,-.106,a))
    # hinge knuckles over the seam: the left ones between the next plate's right ones
    for s in(-1,1):
        for z in((-.95,.05) if s<0 else(-.45,.55)): m.lathe([(.058,0),(.058,.40)],7,'Edge',T(s*1.5,-.080,z),cap=(1,1))
    return m
def angle():     # up Z, 3 long; the block's corner is at the origin, the block toward +x +y
    m=Mesh(); L=.44; o=.235
    m.box((L/2-o/2,-o/2,0),(L+o,o,3.0),'Edge',.030); m.box((-o/2,L/2,0),(o,L,3.0),'Edge',.030)
    for z in(-1.2,-.4,.4,1.2): bolt(m,T(.24,-o+.004,z)@FRONT,.055,.040); bolt(m,T(-o+.004,.24,z)@RY(-pi/2),.055,.040)
    for z in(-.8,0,.8):        # pressed gussets
        m.box((.10,-o-.004,z),(.40,.020,.10),'Edge',.006); m.box((-o-.004,.10,z),(.020,.40,.10),'Edge',.006)
    return m
def cap():       # over a top corner: the block toward +x +y -z
    m=Mesh(); L=.62; o=.285
    m.box(((L-o)/2,-o/2,(o-L)/2),(L+o,o,L+o),'Edge',.036); m.box((-o/2,L/2,(o-L)/2),(o,L,L+o),'Edge',.036); m.box((L/2,L/2,o/2),(L,L,o),'Edge',.036)      # side by side, so no two faces share a place
    for a,b in((.12,-.38),(.42,-.08)): bolt(m,T(a,-o+.004,b)@FRONT,.070,.050); bolt(m,T(-o+.004,a,b)@RY(-pi/2),.070,.050)
    bolt(m,T(.14,.14,o-.004),.090,.060); return m
def driver():    # held like a pistol: the grip's middle at the origin
    m=Mesh(); A=lambda y,z=.30:T(0,y,z)@FRONT      # +z of a lathe runs forward (-Y)
    m.lathe([(.075,-.305),(.112,-.290),(.128,-.255),(.132,-.02),(.128,.10)],14,'DCase',A(0),cap=(1,0)); m.lathe([(.136,.09),(.136,.135),(.120,.150),(.108,.27),(.080,.32),(.072,.335)],14,'Steel',A(0),cap=(1,1))
    m.lathe([(.052,.33),(.058,.340),(.058,.420),(.046,.430)],12,'Bare',A(0),cap=(0,1)); m.lathe([(.026,.42),(.026,.52)],6,'Bare',A(0),cap=(0,0)); m.lathe([(.040,.50),(.050,.515),(.050,.650),(.043,.660),(.034,.660),(.030,.62)],10,'Steel',A(0),cap=(1,1))
    for i in range(4): m.box((0,.235-i*.035,.30),(.270,.014,.13),'Dark',.002)     # vents
    m.box((0,.03,.425),(.075,.34,.030),'Rubber',.010); m.lathe([(.026,0),(.026,.020)],8,'Lamp',T(0,-.135,.170)@FRONT,cap=(0,1))
    g=[(.150,.215),(-.020,.215),(-.035,.12),(.000,-.02),(.030,-.21),(.180,-.21),(.150,-.02),(.128,.10)]; m.prism(g,-.068,.068,'DCase',.022)
    m.prism([(.160,.150),(.140,.150),(.118,.10),(.140,-.02),(.170,-.20),(.196,-.20),(.166,-.02),(.146,.10)],-.056,.056,'Rubber',.010); m.prism([(.004,.05),(.030,.05),(.052,-.18),(.026,-.18)],-.058,.058,'Rubber',.008)
    m.prism([(-.075,.195),(-.030,.200),(-.022,.085),(-.045,.080)],-.028,.028,'Red',.010)
    m.box((0,.075,-.245),(.200,.300,.070),'DCase',.018); m.box((0,.070,-.330),(.225,.350,.110),'Steel',.022); m.box((0,-.108,-.330),(.10,.012,.05),'Lamp',.002); [m.box((x*.114,.07,-.33),(.012,.20,.05),'Rubber',.004) for x in(-1,1)]
    return m
OBS=[plate().obj('RePlate'),angle().obj('ReAngle'),cap().obj('ReCap'),driver().obj('ReDriver')]
for o in OBS:
    print('TRIS',o.name,sum(len(p.vertices)-2 for p in o.data.polygons),[round(x,3) for x in o.dimensions]); o.data.uv_layers.new(name='UVMap')
def unwrap(objs,want):
    bpy.context.view_layer.update()
    for o in bpy.context.view_layer.objects: o.select_set(o.name in [x.name for x in objs])
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(50),island_margin=0); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
    for o in objs:         # what is never seen gets less of the sheet, whole islands at a time
        bm=bmesh.from_edit_mesh(o.data); uv=bm.loops.layers.uv.active; seen=set(); k=lambda v:(round(v.x,5),round(v.y,5))
        for f in bm.faces:
            if f.index in seen: continue
            isl=[]; q=[f]; seen.add(f.index)
            while q:
                a=q.pop(); isl.append(a)
                for l in a.loops:
                    for l2 in l.edge.link_loops:
                        g=l2.face
                        if g.index not in seen and {k(l[uv].uv),k(l.link_loop_next[uv].uv)}=={k(l2[uv].uv),k(l2.link_loop_next[uv].uv)}: seen.add(g.index); q.append(g)
            s=want(o.name,isl)
            for a in isl:
                for l in a.loops: l[uv].uv*=s
        bmesh.update_edit_mesh(o.data)
    bpy.ops.uv.pack_islands(rotate=True,margin_method='FRACTION',margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
def want(n,isl):
    N=sum((f.normal*f.calc_area() for f in isl),V((0,0,0))).normalized(); c=sum((f.calc_center_median() for f in isl),V((0,0,0)))/len(isl)
    if n=='RePlate': return .22 if N.y>.9 else 1.
    if n=='ReAngle': return .06 if (N.y>.9 and c.y<.1) or (N.x>.9 and c.x<.1) or (N.y>.9 or N.x>.9) else .8
    if n=='ReCap': return .06 if N.x>.9 or N.y>.9 or N.z<-.9 else 1.
    return 1.
unwrap(OBS[:3],want); unwrap(OBS[3:],want); bpy.ops.wm.save_as_mainfile(filepath=HERE_+'reinforce.blend')
