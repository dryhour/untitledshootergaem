# Things held in the hand or thrown: Skull and Bone (Graverobber), CoffinPlank (debris), StrikeRadio (Ace), FireCrackers (Pigeon), GhostOrb (Ghost). One sheet. Saves hand.blend
# Blender: front -Y, up Z, 1 unit = 1 stud
import os,random; HERE_=os.path.dirname(os.path.abspath(__file__))+'/'
src=open(HERE_+'build_gadgets.py').read(); src=src[:src.index('OB=[')].replace("Strap Wire Flash'","Strap Wire Flash Wood Bone Rust White Eye Paper Gold Fuse Tape Clay RScreen Lamp Red'"); exec(src); exec(open(HERE_+'sculpt.py').read())
def pair(name,hi,lo): hi.name=name+'_hi'; hi.data.name=name+'_hi'; lo.name=name; lo.data.name=name; return lo
def centre(*os_): # both twins round the light one's middle
    o=os_[0]; L=[(min(v.co[i] for v in o.data.vertices)+max(v.co[i] for v in o.data.vertices))/2 for i in range(3)]; [q.data.transform(T(-L[0],-L[1],-L[2])) for q in os_]
def skullpair():
    a=mesh('a',*skull(.0125),MATS,MAT['Bone']); b=fewer(a,'b',880); [o.data.transform(M.Scale(.75/1.17,4)) for o in(a,b)]; centre(b,a); return pair('Skull',a,b)
def bonepair():
    a=mesh('a',*bone(.014,1.4,.056),MATS,MAT['Bone']); b=fewer(a,'b',196); centre(b,a); return pair('Bone',a,b)
def ghost():
    h=.0155; P,lo,h=grid((-.52,-.60,-.62),(.52,1.02,.60),h); X=np.abs(P[0]); Q=[X,P[1],P[2]]; Y,Z=P[1],P[2]
    F=ell(P,(0,-.05,.10),(.40,.40,.42))                                                  # the hood
    for y,z,rx,rz in((.12,.02,.38,.37),(.28,-.04,.33,.31),(.44,-.08,.26,.24),(.60,-.10,.18,.17)): F=su(F,ell(P,(0,y,z),(rx,.24,rz)),.10)     # drawn out behind
    F=su(F,cap(P,(0,.66,-.10),(.04,.96,-.02),.085,.012),.07)                              # tails, long and ragged
    F=su(F,cap(Q,(.17,.42,-.12),(.27,.80,-.16),.095,.012),.06); F=su(F,cap(Q,(.25,.14,-.18),(.41,.50,-.30),.10,.012),.06)
    F=su(F,cap(Q,(.20,-.06,-.22),(.31,.12,-.50),.12,.012),.07); F=su(F,cap(P,(0,-.12,-.24),(.05,.10,-.58),.13,.012),.07); F=su(F,cap(Q,(.02,.30,-.20),(.13,.58,-.42),.10,.012),.06)
    F=F+.012*np.sin(X*26+Y*5)*np.clip((-.10-Z)/.2,0,1)                                      # folds of the cloth
    F=ss(F,ell(P,(0,-.10,-.52),(.20,.22,.24)),.06)                                         # hollow under the hem
    e=[X-.155,Y+.40,Z-.13]; c,s=math.cos(-.42),math.sin(-.42); e=[c*e[0]+s*e[2]*-1,e[1],s*e[0]+c*e[2]]; eye=ell(e,(0,0,0),(.108,.17,.080)); eye=np.maximum(eye,e[2]-.012); F=ss(F,eye,.012)
    vs,fs=nets(F,lo,h); a=mesh('a',vs,fs,MATS,MAT['White']); 
    def dark(o):
        out=[]
        for v in o.data.vertices:
            c_=v.co; x=abs(c_.x)-.155; y,z=c_.y+.40,c_.z-.13; u,w=c*x-s*z,s*x+c*z; k=(u/.108)**2+(y/.17)**2+(w/.080)**2; out.append(max(0,min(1,(1.22-k)/.24))*max(0,min(1,(.026-w)/.020)))
        o.data.attributes.new('eye','FLOAT','POINT').data.foreach_set('value',out)
    b=fewer(a,'b',890,True); dark(a); [o.data.transform(M.Scale(1.3/1.417,4)) for o in(a,b)]; centre(b,a); return pair('GhostOrb',a,b)
def plank():
    def one(b):
        m=Mesh(); P=[(-1.28,-.27),(-1.05,-.285),(.9,-.28),(1.18,-.27),(1.02,-.16),(1.36,-.07),(1.08,.02),(1.24,.14),(.98,.20),(1.10,.275),(-1.0,.28),(-1.33,.24),(-1.12,.12),(-1.42,.02),(-1.15,-.10)]
        m.prism([(x,z) for x,z in P],-.065,.065,'Wood',b,M(((0,0,1,0),(1,0,0,0),(0,1,0,0),(0,0,0,1)))); return m
    m=one(.018)
    for x,z in((-.75,.15),(-.72,-.14)): m.lathe([(.034,.0),(.030,.016)],6,'Rust',T(z,-.065,x)@FRONT,cap=(0,1))
    return m
def radio():
    m=Mesh(); zb=-.45; w,h,d=.50,.60,.155; zc=zb+h/2; F=RX(-pi/2)     # screen side is +Y; F: a lathe's +z comes out of it
    m.box((0,0,zc),(w,d,h),'Olive',.030); m.box((0,-.085,zc-.03),(w*.80,.05,h*.80),'Poly',.014)                                   # case, battery
    for i in range(4): m.box((0,-.112,zc-.20+i*.09),(w*.62,.012,.030),'Rubber',.004)
    for sx in(-1,1):
        for sz in(-1,1): m.box((sx*(w/2-.035),0,zc+sz*(h/2-.045)),(.105,d+.030,.125),'Rubber',.020)                              # corner guards
        m.box((sx*(w/2+.008),0,zc),(.024,d*.55,.24),'Poly',.006)
    zs=-.005-0*zc; m.box((0,d/2+.004,zs-.02),(.385,.020,.330),'Poly',.006); m.box((0,d/2+.0165,zs),(.330,.006,.270),'RScreen',0)      # screen in its bezel
    for i in range(4): m.box((-.135+i*.09,d/2+.010,zb+.135),(.062,.022,.034),'Rubber',.006)
    m.box((-.105,d/2+.012,zb+.075),(.115,.026,.042),'Hazard',.006); m.lathe([(.020,0),(.018,.016)],8,'Red',T(.03,d/2,zb+.075)@F,cap=(0,1)); m.lathe([(.013,0),(.011,.012)],6,'Lamp',T(.10,d/2,zb+.075)@F,cap=(0,1)); m.lathe([(.013,0),(.011,.012)],6,'Lamp',T(.15,d/2,zb+.075)@F,cap=(0,1))
    zt=zb+h; m.lathe([(.048,-.01),(.048,.030),(.036,.040),(.036,.075),(.030,.085),(.030,.270),(.022,.290)],8,'Rubber',T(-.155,0,zt),cap=(0,1))   # stub antenna
    m.lathe([(.043,-.01),(.043,.050),(.034,.060)],8,'Bare',T(.10,0,zt),cap=(0,1)); m.lathe([(.030,-.01),(.030,.035),(.024,.042)],8,'Poly',T(.19,0,zt),cap=(0,1)); m.box((-.01,0,zt+.012),(.10,.075,.03),'Poly',.008)
    m.lathe([(.050,-.01),(.050,.022),(.040,.026),(.036,.012)],8,'Steel',T(.12,-.105,zt-.115)@FRONT,cap=(0,0)); m.lathe([(.037,.012),(.012,.016)],8,'Glass',T(.12,-.105,zt-.115)@FRONT,cap=(0,1))     # the laser's eye
    m.tube([(-.245,-.02,zt-.10),(-.300,-.03,zt-.13),(-.315,-.03,zc),(-.300,-.03,zb+.13),(-.245,-.02,zb+.10)],.017,'Strap',4)
    return m
def crackers():
    m=Mesh(); R=random.Random(3); z0,z1=-.40,.12; r=.108; C=[(0,0)]+[(2.03*r*cos(i*pi/3),2.03*r*sin(i*pi/3)) for i in range(6)]
    for i,(x,y) in enumerate(C):
        a=R.uniform(-.018,.018); X=T(x,y,a); E=[(r*.80,z1-.021)] if i else [(r*.80,z1-.021),(.01,z1-.021)]
        if i: m.lathe([(r*.88,z0),(r,z0+.012),(r,z1-.012),(r*.88,z1),(r*.78,z1-.022)],10,'Paper',X,ph=i*.4,cap=(0,0)); m.lathe([(r*.88,z0),(r*.88,z0+.0001)],10,'Clay',X,ph=i*.4,cap=(1,0)); m.lathe([(r+.0025,-.175),(r+.0025,-.105)],10,'Gold',X,ph=i*.4,cap=(0,0))
        else: m.lathe([(r*.88,z0),(r*.88,z0+.0001)],10,'Clay',X,cap=(1,0)); m.lathe([(r,z1-.03),(r,z1-.012),(r*.88,z1),(r*.78,z1-.022)],10,'Paper',X,cap=(0,0))
        m.lathe([(r*.79,z1-.0211),(r*.79,z1-.021)],10,'Clay',X,ph=i*.4,cap=(0,1))
        t=[(x,y,z1-.03+a),(x*.80,y*.80,z1+.045),(x*.22,y*.22,z1+.095)] if i else [(0,0,z1-.03),(0,0,z1+.03),(0,0,z1+.09)]; m.tube(t,.0135,'Fuse',4)
    for z,hh in((-.285,.075),(.005,.075)):        # tape round the bundle: corners eased
        P=[]; 
        for i in range(6):
            for q in(-pi/6,0,pi/6): g_=i*pi/3; P.append((2.03*r*cos(g_)+(r+.008)*cos(g_+q),2.03*r*sin(g_)+(r+.008)*sin(g_+q)))
        n=len(P); m.add([(x,y,z+s_) for s_ in(-hh/2,hh/2) for x,y in P],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],'Tape')
    m.lathe([(.038,z1+.075),(.040,z1+.085),(.040,z1+.120),(.030,z1+.130)],8,'Tape',cap=(1,1)); m.tube([(0,0,z1+.12),(.006,0,z1+.17),(.028,-.01,z1+.215),(.062,-.02,z1+.245),(.085,-.022,z1+.262),(.092,-.02,z1+.285)],.021,'Fuse',6)
    return m
pl=plank()
O=[skullpair(),bonepair(),pl.obj('CoffinPlank'),radio().obj('StrikeRadio'),crackers().obj('FireCrackers'),ghost()]
for o in O[2:5]:
    if o.name!='StrikeRadio': centre(o)
for o in O: me=o.data; [me.uv_layers.remove(u) for u in list(me.uv_layers)]; me.uv_layers.new(name='UVMap'); print('TRIS',o.name,tris(o),[round(x,3) for x in o.dimensions],[round((min(v.co[i] for v in me.vertices)+max(v.co[i] for v in me.vertices))/2,3) for i in range(3)])
for n,a in(('Skull',70),('Bone',80),('GhostOrb',60)): bpy.data.objects[n].data.set_sharp_from_angle(angle=math.radians(a))
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in O]; bpy.context.view_layer.objects.active=O[0]
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=0); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode='OBJECT')
for n,k in(('CoffinPlank',.45),('Bone',.7),('GhostOrb',.8),('StrikeRadio',1.35)):      # what is seen close up gets more of the sheet
    for q in bpy.data.objects[n].data.uv_layers[0].data: q.uv=q.uv*k
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True,margin_method='FRACTION',margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.wm.save_as_mainfile(filepath=HERE_+'hand.blend',compress=True)
