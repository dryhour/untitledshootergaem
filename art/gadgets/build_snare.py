# The bear trap (Graverobber's gadget) and the fog canister (Reaper's ability): one sheet. Saves snare.blend
# Trap: hinges along x, one jaw standing (its teeth to -Y, toward the other: the same mesh turned half round z). Jaw's origin is its hinge line.
import os; HERE_=os.path.dirname(os.path.abspath(__file__))+'/'
src=open(HERE_+'build_gadgets.py').read(); src=src[:src.index('OB=[')].replace("Strap Wire Flash'","Strap Wire Flash Navy Lamp Copper Iron'"); exec(src)
R0=1.0; HZ=.16   # the jaws' radius, and how high over the floor their hinges are
def bar(m,pts,w,t,mat,side):     # a flat bar along pts; `side`: the way its width lies
    P=[V(p) for p in pts]; S=V(side).normalized(); vs=[]; k=len(P)
    for i in range(k):
        d=(P[min(i+1,k-1)]-P[max(i-1,0)]).normalized(); n=d.cross(S).normalized()*t/2; b=.22*min(w,t)
        for a,c in((-1,-1),(1,-1),(1,1),(-1,1)): vs.append(P[i]+S*a*w/2+n*c)
    fs=[(i*4+j,i*4+(j+1)%4,i*4+4+(j+1)%4,i*4+4+j) for i in range(k-1) for j in range(4)]+[(3,2,1,0),(k*4-4,k*4-3,k*4-2,k*4-1)]
    bm=bmesh.new(); q=[bm.verts.new(v) for v in vs]; [bm.faces.new([q[i] for i in f]) for f in fs]; bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    m.bm(bm,mat)
def jaw():
    m=Mesh(); n=22; ARC=[pi*i/n for i in range(n+1)]; y=.052
    # a heavy flat bar bent to a half circle, its feet turned round the hinge pins
    P=[(R0*cos(a),y,.97*R0*sin(a)) for a in ARC]; bar(m,P,.085,.15,'Steel',(0,1,0))
    P=[((R0+.052)*cos(a),y+.012,.97*(R0+.052)*sin(a)) for a in ARC[1:-1]]; bar(m,P,.10,.035,'Bare',(0,1,0))   # a worn rib round the outside
    for s in(-1,1): m.lathe([(.075,-.075),(.090,-.065),(.090,.065),(.075,.075)],12,'Steel',T(s*R0,y*.4,0)@SIDE,cap=(1,1))
    # the teeth: forged spikes toward the other jaw, off its middle so that the two rows mesh
    N=9
    for i in range(N):
        a=pi*(i+.72)/(N+.2); c=V((R0*cos(a),y-.035,.97*R0*sin(a))); L=.21 if i%2==0 else .16; tx=V((-sin(a),0,cos(a))); rd=V((cos(a),0,sin(a)))
        B=[c+tx*.075+rd*.052,c-tx*.075+rd*.052,c-tx*.075-rd*.052,c+tx*.075-rd*.052]; M1=[c+V((0,-L*.45,0))+(p-c)*.62 for p in B]; tip=[c+V((0,-L,0))+(p-c)*.10-rd*.02 for p in B]
        vs=B+M1+tip; fs=[(j,(j+1)%4,4+(j+1)%4,4+j) for j in range(4)]+[(4+j,4+(j+1)%4,8+(j+1)%4,8+j) for j in range(4)]+[(8,9,10,11),(3,2,1,0)]; bm=bmesh.new(); q=[bm.verts.new(v) for v in vs]; [bm.faces.new([q[k] for k in f]) for f in fs]; bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.bm(bm,'Bare')
    return m
def base():
    m=Mesh(); z=-HZ
    # the frame: a long bar under the hinges and one across, with feet
    m.box((0,0,z+.055),(2.42,.24,.07),'Steel',.018); m.box((0,0,z+.100),(.26,1.72,.055),'Steel',.016)
    for s in(-1,1):
        m.box((0,s*.80,z+.045),(.34,.16,.07),'Steel',.016); m.lathe([(.040,.0),(.040,.05),(.022,.066)],6,'Bare',T(.09,s*.80,z+.075),cap=(0,1)); m.lathe([(.040,.0),(.040,.05),(.022,.066)],6,'Bare',T(-.09,s*.80,z+.075),cap=(0,1))
        # hinge posts: two ears and the pin through them
        for x in(R0-.125,R0+.125): m.prism([(-.11,z+.08),(.11,z+.08),(.085,.065),(.04,.105),(-.04,.105),(-.085,.065)],s*x-.022,s*x+.022,'Steel',.008)
        m.lathe([(.030,-.20),(.030,.20)],8,'Bare',T(s*R0,0,0)@SIDE); 
        # the spring: a leaf folded back on itself, its upper arm with an eye round the jaws' feet
        Q=[(s*(R0+.02),0,-.02),(s*1.22,0,-.005),(s*1.46,0,.045),(s*1.70,0,.075),(s*1.83,0,.055),(s*1.89,0,.0),(s*1.86,0,-.055),(s*1.74,0,-.095),(s*1.46,0,-.105),(s*1.10,0,-.105)]
        P=[]; 
        for i in range(len(Q)-1):
            for k in range(2):
                a,b=V(Q[i]),V(Q[i+1]); P.append(a.lerp(b,k/2))
        P.append(V(Q[-1])); bar(m,P,.30,.034,'Bare',(0,1,0)); m.box((s*1.62,0,-.012),(.075,.36,.20),'Steel',.012); m.lathe([(.040,0),(.040,.045),(.02,.06)],6,'Bare',T(s*1.62,0,.085),cap=(0,1))
    # the pan in the middle on its post, with a tread, and the trigger dog that holds a jaw down
    m.lathe([(.055,z+.12),(.055,-.02)],8,'Steel',T(0,0,0),cap=(0,0)); m.lathe([(.30,-.022),(.335,-.012),(.335,.010),(.30,.020),(.265,.020),(.255,.008)],20,'Iron',cap=(1,1))
    for a in range(3): m.box((0,0,.013),(.44,.030,.018),'Bare',.005,RZ(a*pi/3))
    m.box((.0,.50,-.005),(.055,.42,.030),'Bare',.008,RX(.05)); m.box((0,.715,-.03),(.13,.05,.12),'Steel',.01)
    # its chain, with a ring and a spike, lying round the end
    ang=.0; p=V((-1.72,-.16,z+.03)); d=V((-.25,-1,0)).normalized(); 
    for i in range(7):
        k=RZ(math.atan2(d.y,d.x)); c=p+d*.085*(i*1.32); L=[(.075*cos(2*pi*j/10)+(.035 if cos(2*pi*j/10)>0 else -.035),.042*sin(2*pi*j/10),0) for j in range(10)]; X=T(*c)@k@RX(.5 if i%2 else -.75); m.tube([tuple(X@V(q)) for q in L],.016,'Bare',5,True); d=(d+V((.17,0,0))).normalized()
    e=p+d*.085*9.6+V((.03,0,0)); m.tube([(e.x+.10*cos(2*pi*j/14),e.y+.10*sin(2*pi*j/14),z+.025) for j in range(14)],.021,'Bare',6,True)
    return m
def canister():
    m=Mesh(); z=0
    # a cast foot with four spread legs
    m.lathe([(.44,.055),(.47,.07),(.47,.115),(.40,.15)],8,'Steel',ph=pi/8,cap=(1,1))
    for i in range(4):
        X=RZ(pi/4+i*pi/2); r3=X.to_3x3().to_4x4(); at=lambda x,y,z:tuple(X@V((x,y,z)))
        m.box(at(.49,0,.085),(.26,.13,.075),'Steel',.016,r3); m.box(at(.61,0,.028),(.13,.19,.056),'Rubber',.014,r3); m.lathe([(.030,.120),(.030,.142),(.018,.152)],6,'Bare',X@T(.545,0,0),cap=(0,1))
    # the body: an olive drum with two pressed ribs, and the vents near the floor
    m.lathe([(.335,.145),(.335,.165)],24,'Dark',cap=(0,0)); m.lathe([(.300,.165),(.300,.335)],24,'Dark',cap=(0,0))
    for i in range(12): a=2*pi*i/12; m.box((.327*cos(a),.327*sin(a),.25),(.055,.060,.19),'Steel',.010,RZ(a))
    m.lathe([(.335,.150),(.375,.150),(.375,.178),(.345,.186)],24,'Steel',cap=(0,0)); m.lathe([(.345,.318),(.380,.326),(.380,.356),(.355,.368)],24,'Steel',cap=(0,0))
    m.lathe([(.355,.366),(.362,.380),(.362,.455),(.378,.468),(.378,.492),(.362,.505),(.362,.640),(.378,.653),(.378,.677),(.362,.690),(.362,.760),(.335,.792),(.20,.812)],24,'Olive',cap=(0,1))
    m.lathe([(.3645,.535),(.3665,.537),(.3665,.608),(.3645,.610)],24,'Band',cap=(0,0))
    # the head: a valve block, a lamp, a pressure gauge and a folded handle
    m.lathe([(.165,.805),(.165,.850),(.140,.868)],8,'Steel',ph=pi/8,cap=(0,1)); m.lathe([(.075,.865),(.075,.935),(.095,.940),(.095,.972),(.080,.980)],12,'Bare',cap=(0,1)); m.lathe([(.040,.978),(.040,1.005),(.022,1.020)],10,'Lamp',cap=(0,1))
    for s in(-1,1): m.box((s*.255,0,.835),(.05,.13,.10),'Steel',.012); m.lathe([(.022,-.045),(.022,.045)],8,'Bare',T(s*.255,0,.862)@SIDE)
    m.tube([(-.285,0,.862),(-.300,0,.99),(-.265,0,1.075),(-.19,0,1.105),(.19,0,1.105),(.265,0,1.075),(.300,0,.99),(.285,0,.862)],.024,'Steel',8); m.tube([(-.15,0,1.105),(.15,0,1.105)],.040,'Rubber',10)
    X=T(0,-.215,.835)@RX(pi/2-.5); m.lathe([(.060,-.02),(.072,-.015),(.072,.022),(.060,.028)],14,'Bare',X,cap=(1,0)); m.lathe([(.058,.024),(.02,.0245)],14,'Glass',X,cap=(0,1))
    m.tube([(0,-.15,.80),(0,-.20,.79),(0,-.24,.80)],.018,'Copper',6); m.tube([(.12,.10,.84),(.24,.20,.86),(.335,.235,.76),(.350,.245,.56),(.330,.235,.35)],.017,'Rubber',6); m.box((.345,.245,.56),(.05,.075,.035),'Steel',.006,RZ(.62))
    # its arming box on the front, with a guarded switch
    m.box((0,-.385,.425),(.23,.085,.15),'Poly',.012); m.box((.045,-.435,.425),(.07,.03,.10),'Hazard',.006); m.lathe([(.020,0),(.020,.018),(.010,.026)],8,'Lamp',T(-.06,-.427,.455)@FRONT,cap=(0,1)); m.lathe([(.024,0),(.024,.016)],8,'Bare',T(-.06,-.427,.395)@FRONT,cap=(0,1))
    return m
O=[base().obj('TrapBase'),jaw().obj('TrapJaw'),canister().obj('FogCanister')]
for o in O: print('TRIS',o.name,sum(len(p.vertices)-2 for p in o.data.polygons),[round(x,3) for x in o.dimensions]); o.data.uv_layers.new(name='UVMap')
bpy.context.view_layer.objects.active=O[0]; [o.select_set(True) for o in O]
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(58),island_margin=0); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True,margin_method='FRACTION',margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
# the whole trap shut, for the hand: the same pieces
def copy(o,X): me=o.data.copy(); me.transform(X); q=bpy.data.objects.new('p',me); bpy.context.scene.collection.objects.link(q); return q
bpy.ops.object.select_all(action='DESELECT'); ps=[copy(O[0],M()),copy(O[1],M()),copy(O[1],RZ(pi))]; [p.select_set(True) for p in ps]; bpy.context.view_layer.objects.active=ps[0]; bpy.ops.object.join(); ps[0].name='BearTrap'
print('TRIS BearTrap',sum(len(p.vertices)-2 for p in ps[0].data.polygons)); bpy.ops.wm.save_as_mainfile(filepath=HERE_+'snare.blend')
