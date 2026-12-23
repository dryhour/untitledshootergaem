# The defuser: a rugged handheld unit with a screen, eight keys, an aerial and two test leads. Built as whoever holds it sees it
# (right +X, away +Y, up Z, 1 unit = 1 stud), then turned round for Studio. The screen, keys and edges are where BombController's
# hands and bar expect them. Saves defuser.blend
import os; HERE_=os.path.dirname(os.path.abspath(__file__))+'/'
src=open(HERE_+'build_gadgets.py').read(); src=src[:src.index('OB=[')].replace("Strap Wire Flash'","Strap Wire Flash Navy Copper Red Lamp DCase DScreen DKey DGo Lead'"); exec(src)
def defuser():
    m=Mesh(); UP=T(0,0,0)
    # case: two shells with a seal between, a deck, and rubber on the corners and the sides where it is held
    m.box((0,0,.012),(.84,.64,.070),'DCase',.020); m.box((0,0,-.030),(.815,.615,.022),'Rubber',0); m.box((0,0,-.075),(.84,.64,.075),'DCase',.022)
    m.box((0,0,.047),(.79,.60,.012),'Poly',.004)
    for x in(-1,1):
        for y in(-1,1): m.box((x*.392,y*.292,-.030),(.100,.100,.180),'Rubber',.026); m.lathe([(.018,.058),(.018,.064),(.010,.067)],6,'Bare',T(x*.392,y*.292,0),cap=(0,1))
        m.box((x*.428,0,-.030),(.040,.400,.120),'Rubber',.012)
        for i in range(7): m.box((x*.448,-.165+i*.055,-.030),(.018,.026,.105),'Rubber',.006)
    # screen in a steel bezel, deeper on the far side for the lamps and switches
    m.box((0,.13,.050),(.70,.24,.012),'DScreen',0)
    m.box((0,.2715,.060),(.770,.045,.030),'Steel',.008); m.box((0,-.0005,.060),(.770,.022,.030),'Steel',.008)
    for x in(-1,1): m.box((x*.3665,.13,.060),(.034,.262,.030),'Steel',.008)
    for i,k in enumerate(('Lamp','Lamp','Red')): m.lathe([(.013,.072),(.013,.080),(.007,.086)],8,k,T(-.30+i*.045,.2715,0),cap=(0,1))
    for x in(.20,.27): m.lathe([(.015,.073),(.015,.083)],6,'Bare',T(x,.2715,0),cap=(0,1)); m.lathe([(.007,0),(.009,.040),(.005,.046)],6,'Bare',T(x,.2715,.080)@RX(.35 if x<.25 else-.35),cap=(0,1))
    for x in(.165,.305): m.box((x,.2715,.088),(.010,.040,.034),'Hazard',.003)
    # keys in a well
    m.box((0,-.145,.052),(.72,.262,.010),'Rubber',.003)
    for i in range(8): m.box((-.27+(i%4)*.18,-.080-(i//4)*.13,.066),(.130,.090,.034),'DGo' if i==7 else 'DKey',.010)
    # far side: a connector plate, a round socket, the leads' plugs and a hinged lug for a lanyard
    m.box((0,.324,-.030),(.60,.026,.095),'Steel',.007); X=lambda x,z=-.030:T(x,.330,z)@RX(-pi/2)
    m.lathe([(.040,0),(.040,.030),(.034,.034),(.034,.050),(.026,.050),(.026,.020)],12,'Bare',X(.20),cap=(0,1))
    for x in(-.255,.255): 
        for z in(-.060,0): m.lathe([(.010,0),(.010,.010)],6,'Bare',X(x,z),cap=(0,1))
    # the aerial: a knuckle, then folded up and out over the far right corner
    m.lathe([(.030,0),(.030,.030),(.020,.036)],10,'Steel',T(.325,.330,-.02)@RX(-pi/2),cap=(0,1)); A=T(.325,.362,-.02)@RX(-pi/2+.62)
    m.lathe([(.022,-.01),(.022,.050),(.016,.060),(.013,.330),(.019,.336),(.019,.365),(.010,.374)],10,'Rubber',A)
    # leads: out of their plugs, over, and down to the bomb, a clip on each
    for x,ex,mat,b in((-.17,-.26,'Wire',.0),(-.05,.04,'Lead',.03)):
        m.lathe([(.024,0),(.024,.045),(.016,.055),(.014,.085)],10,mat,X(x),cap=(0,1))
        E=V((ex,.560,-.470)); q=lambda k:x+(ex-x)*k      # (they turn down behind the case, out of the holder's sight)
        m.tube([(x,.41,-.030),(x,.465+b*.5,-.004),(q(.1),.520+b,-.022),(q(.3),.560+b,-.090),(q(.55),.570+b*.7,-.190),(q(.8),.566+b*.3,-.310),(q(.95),.562,-.410),tuple(E)],.0125,mat,8)
        C=T(*E)@RX(pi+.04); m.lathe([(.015,-.01),(.022,.010),(.022,.085),(.017,.095)],8,mat,C)      # its boot; +z runs on down the lead
        for s in(-1,1): m.prism([(s*.004,.06),(s*.024,.075),(s*.030,.13),(s*.010,.235),(s*.002,.235),(s*.007,.13)],-.014,.014,'Bare',.002,C)
    # back: a battery door and two belt loops
    m.box((0,-.05,-.116),(.50,.30,.016),'Poly',.006); [m.box((x,.18,-.120),(.10,.05,.030),'Steel',.006) for x in(-.2,.2)]
    m.v=[M.Rotation(pi,4,'Z')@v for v in m.v]; return m
o=defuser().obj('Defuser'); print('TRIS',o.name,sum(len(p.vertices)-2 for p in o.data.polygons),[round(x,3) for x in o.dimensions]); o.data.uv_layers.new(name='UVMap'); o.select_set(True); bpy.context.view_layer.objects.active=o
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(58),island_margin=0); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
# the lettering gets more of the sheet, the back (never seen) less
bm=bmesh.from_edit_mesh(o.data); uv=bm.loops.layers.uv.active; n=[x.name for x in o.data.materials]
def want(f): k=n[f.material_index]; return 1.9 if k=='DScreen' and f.normal.z>.5 else 1.5 if k in('DKey','DGo') and f.normal.z>.5 else .5 if f.normal.z<-.9 else 1
seen=set()
for f in bm.faces:       # whole islands at a time, by the biggest scale asked for in them
    if f.index in seen: continue
    isl=[]; q=[f]; seen.add(f.index)
    while q:
        a=q.pop(); isl.append(a)
        for l in a.loops:
            for l2 in l.edge.link_loops:
                g=l2.face
                if g.index not in seen and {(round(l[uv].uv.x,5),round(l[uv].uv.y,5)),(round(l.link_loop_next[uv].uv.x,5),round(l.link_loop_next[uv].uv.y,5))}=={(round(l2[uv].uv.x,5),round(l2[uv].uv.y,5)),(round(l2.link_loop_next[uv].uv.x,5),round(l2.link_loop_next[uv].uv.y,5))}: seen.add(g.index); q.append(g)
    S=[want(a) for a in isl]; s=max(S) if max(S)>1 else min(S) if all(x<1 for x in S) else 1
    for a in isl:
        for l in a.loops: l[uv].uv*=s
bmesh.update_edit_mesh(o.data)
bpy.ops.uv.pack_islands(rotate=True,margin_method='FRACTION',margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.wm.save_as_mainfile(filepath=HERE_+'defuser.blend')
