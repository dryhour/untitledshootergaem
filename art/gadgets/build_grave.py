# Graverobber's Coffin: a wall of grave earth with a coffin, skulls and bones in it, and the clods it breaks into. One sheet. Saves grave.blend
# Every piece has a dense twin 'X_hi' the maps are taken from (bake_grave.py). Blender: front -Y, up Z.
import os,random; HERE_=os.path.dirname(os.path.abspath(__file__))+'/'
src=open(HERE_+'build_gadgets.py').read(); src=src[:src.index('OB=[')].replace("Strap Wire Flash'","Strap Wire Flash Soil Wood Bone Root Rust Pit'"); exec(src); exec(open(HERE_+'sculpt.py').read()); RN=random.Random(7)
f3=lambda p,s,o=0:NZ.noise(V(p)*s+V((o,o*1.7,-o)))
W,TOP=5.0,7.8
ztop=lambda x:TOP+.20*f3((x,0,0),.8,3)+.16*f3((x,0,0),2.2,9)-.10
def flat(n,w,h2,o): # smooth noise over (x,z) as an array
    return n
# ---- the coffin's outline (x,z), leaning a little
HX=[(-.78,.15),(-1.62,5.05),(-.95,7.05),(.95,7.05),(1.62,5.05),(.78,.15)]; HX=[(x,z+.12) for x,z in HX][::-1]; LEAN=RY(math.radians(3.5)); 
def shrink(poly,k): c=V((0,3.9)); return [tuple(c+(V(p)-c)*(1-k/((V(p)-c).length))) for p in poly]
def clip(poly,by):  # poly inside the convex `by` (both (x,z))
    s=1 if sum(by[i][0]*by[(i+1)%len(by)][1]-by[(i+1)%len(by)][0]*by[i][1] for i in range(len(by)))>0 else -1; out=poly
    for i in range(len(by)):
        a,b=V(by[i]),V(by[(i+1)%len(by)]); d=lambda p:s*((b.x-a.x)*(p[1]-a.y)-(b.y-a.y)*(p[0]-a.x)); r=[]
        for j in range(len(out)):
            p,q=out[j],out[(j+1)%len(out)]; dp,dq=d(p),d(q)
            if dp>=0: r.append(p)
            if (dp>=0)!=(dq>=0): t=dp/(dp-dq); r.append((p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t))
        out=r
        if not out: break
    return out
def slab(m,poly,y0,y1,mat,bev):      # a board: outline (x,z), from y0 to y1
    m.prism([(-x,z) for x,z in poly],y0,y1,mat,bev,LEAN@M(((0,-1,0,0),(1,0,0,0),(0,0,1,0),(0,0,0,1))))
def coffin(hi):
    m=Mesh(); b=.028 if hi else 0; IN=shrink(HX,.17)
    slab(m,shrink(HX,.06),-.50,.62,'Pit' ,0)                                   # what is inside: dark
    for s in(-1,1):                                                             # rims of both faces
        for i in range(6):
            p,q=HX[i],HX[(i+1)%6]; a,c=shrink(HX,.24)[i],shrink(HX,.24)[(i+1)%6]; slab(m,[p,q,c,a],s*.60,s*1.02,'Wood',b)
    # front lid: four boards, the middle two broken open over the face
    xs=[-1.62,-.80,.02,.78,1.62]; g=.022; cut={1:[(-.80,4.55),(-.62,4.25),(-.45,4.62),(-.25,4.38),(-.10,4.72),(.02,4.50)],2:[(.02,4.10),(.20,4.42),(.38,4.05),(.55,4.36),(.78,3.95)]}
    for i in range(4):
        x0,x1=xs[i]+g,xs[i+1]-g; y=-.90-(.03 if i%2 else 0)
        if i in cut:
            c=[(max(x0,min(x1,x)),z) for x,z in cut[i]]; slab(m,clip([(x0,0),(x1,0)]+c[::-1],IN),y,y+.16,'Wood',b); t=[(x,z+(1.75 if i==1 else 2.1)+.25*math.sin(x*9)) for x,z in c]; slab(m,clip(t+[(x1,8),(x0,8)],IN),y,y+.16,'Wood',b)
        else: slab(m,clip([(x0,0),(x1,0),(x1,8),(x0,8)],IN),y,y+.16,'Wood',b)
    # back: three wide boards, one cracked across
    xs=[-1.62,-.52,.56,1.62]
    for i in range(3):
        x0,x1=xs[i]+g,xs[i+1]-g; y=.74+(.04 if i==1 else 0)
        if i==1: slab(m,clip([(x0,0),(x1,0),(x1,3.0),(.25,3.3),(-.05,2.9),(-.3,3.25),(x0,2.95)],IN),y,y+.16,'Wood',b); slab(m,clip([(x0,3.06),(-.3,3.36),(-.05,3.02),(.25,3.42),(x1,3.12),(x1,8),(x0,8)],IN),y+.03,y+.19,'Wood',b)
        else: slab(m,clip([(x0,0),(x1,0),(x1,8),(x0,8)],IN),y,y+.16,'Wood',b)
    # iron straps across, with nails
    for s in(-1,1):
        for z in(1.35,3.35) if s<0 else(1.7,5.3):
            slab(m,clip([(-3,z-.13),(3,z-.13),(3,z+.13),(-3,z+.13)],shrink(HX,-.02)),s*1.00,s*1.065,'Rust',.012 if hi else 0)
            if hi:
                for k in(-1,-.5,0,.5,1): m.lathe([(.055,0),(.05,.02),(.02,.035)],10,'Rust',LEAN@T(k*(.62+z*.13),s*1.06,z)@(FRONT if s<0 else RX(-pi/2)),cap=(0,1))
    return m
# ---- where the bones go: (x,y,z, turn round z, tilt x, tilt y, size)
SK=[(.06,-.62,5.28,-.12,.08,.10,1.12),(-3.05,-.56,5.55,-.45,.25,.35,1.15),(3.15,-.60,2.05,.5,-.12,-.45,1.2),(-3.0,.58,2.55,pi+.4,.1,.4,1.2),(2.85,.52,5.75,pi-.35,.3,-.25,1.15),(3.95,-.50,6.55,.25,.35,.9,1.0)]
BN=[(-2.9,-.86,2.15,.2,1.15,.3,1.5),(-3.8,-.92,3.5,-.2,.45,.9,1.2),(3.4,-.90,4.55,.1,-.7,1.2,1.4),(2.55,-.92,.75,.0,.2,1.45,1.3),(3.0,.90,3.4,.0,.5,-.9,1.5),(-3.4,.90,5.4,.2,-.35,1.0,1.5),(-2.6,.92,.9,.1,.2,-1.3,1.3),(.42,-.66,4.55,.0,.15,.9,.75)]
RB=[(-3.6,-1,1.3),(3.9,-1,3.35),(-3.2,1,3.85),(3.7,1,1.6)]     # rib arcs: x, side, z
def soil():
    h=.062; P,lo,h=grid((-5.3,-1.45,-.95),(5.3,1.45,8.35),h); X,Y,Z=P; nx,ny,nz_=X.shape
    k=3; xs=X[::k,0,0]; zs=Z[0,0,::k]
    def field(s,o,a,oct=2): 
        g=np.array([[sum(NZ.noise(V((x*s*2**j,o+side,z*s*2**j)))*a/1.9**j for j in range(oct)) for z in zs] for x in xs]); from_x=np.interp; 
        t=np.array([np.interp(Z[0,0,:],zs,r) for r in g]); return np.array([np.interp(X[:,0,0],xs,t[:,j]) for j in range(nz_)]).T
    out=[]
    for side in(0,40): out.append(.74+field(.55,3,.26)+field(1.7,11,.10)+.16*np.clip(1-Z[0,0,:]/2.2,0,1)[None,:]-.12*np.clip((Z[0,0,:]-6.6)/1.2,0,1)[None,:])
    fr,bk=out; tp=np.array([ztop(x) for x in X[:,0,0]]); ed=np.array([[W-.07+.13*NZ.noise(V((s*7,0,z*1.1))) for z in Z[0,0,:]] for s in(0,1)])
    F=np.maximum(-Y-fr[:,None,:],Y-bk[:,None,:]); F=np.maximum(F,Z-tp[:,None,None]); F=np.maximum(F,-.8-Z); F=np.maximum(F,np.where(X<0,-X-ed[0][None,None,:],X-ed[1][None,None,:])); F=-su(-F,-F*0+9,.01)
    # heaps that lie over the coffin's foot and side, so it looks buried
    for c,r in(((-.9,-.86,.1),(1.5,.42,1.15)),((1.25,-.80,.7),(.95,.40,1.3)),((-1.75,-.78,3.0),(.55,.36,1.3)),((1.75,-.75,6.7),(.8,.40,.75)),((.3,.84,.0),(2.0,.46,1.5)),((1.6,.80,4.1),(.55,.38,1.7)),((-1.5,.78,6.8),(.9,.40,.8)),((-4.2,-.6,.2),(1.0,.5,1.0)),((4.1,.6,.3),(1.0,.5,1.1)),((3.7,-.6,-.1),(1.2,.55,.8))): F=su(F,ell(P,c,r),.16)
    # room inside the coffin's broken lid
    F=np.maximum(F,-np.maximum(np.maximum(np.abs(X-.35)-.95,np.abs(Z-5.3)-1.35),Y+.45))
    ST=np.full(F.shape,9.,np.float32); R=random.Random(4)
    for i in range(64):
        s=-1 if i%2 else 1; x,z=R.uniform(-4.7,4.7),R.uniform(-.2,7.5)
        if abs(x)<1.9 and z>.6: continue
        if any(abs(x-q[0])<.95 and abs(z-q[2])<1.0 and q[1]*s>0 for q in SK+BN): continue
        r=R.choice((.13,.17,.22,.30,.42)); q=[P[j]-(x,s*(.76+.1*R.random()),z)[j] for j in range(3)]; Rm=np.array((RZ(R.uniform(0,3))@RX(R.uniform(0,3))@RY(R.uniform(0,3))).to_3x3()); q=[sum(Rm[a][b]*q[b] for b in range(3)) for a in range(3)]
        e=ell(q,(0,0,0),(r*1.25,r*.95,r*.8)); e=np.maximum(e,np.abs(q[0]+q[1]*.6)-r*1.02); ST=np.minimum(ST,e)
    A=np.minimum(F,ST); vs,fs=nets(A,lo,h); o=mesh('soil',vs,fs,MATS,MAT['Soil'])
    ix=[tuple(np.clip(np.round((np.array(v.co)-lo)/h).astype(int),0,np.array(F.shape)-1)) for v in o.data.vertices]; st=np.array([float(np.clip((F[i]-ST[i])/.05+.5,0,1)) for i in ix]); at=o.data.attributes.new('stone','FLOAT','POINT'); at.data.foreach_set('value',st)
    N=[v.normal.copy() for v in o.data.vertices]
    for v,n,s in zip(o.data.vertices,N,st):
        c=v.co; d=.060*f3(c,2.6)+.045*(.5-min(1,NZ.voronoi(c*3.1)[0][0]*1.7))+.026*f3(c,8,5); v.co+=n*d*(1-.85*s)
    o.data.update(); return o
def root(pts,r): m=Mesh(); m.tube(pts,r,'Root',5); return m
def tubes(hi):
    m=Mesh(); R=random.Random(12)
    for x,s,z,L in((-4.3,-1,7.55,2.6),(2.4,-1,7.6,1.9),(4.45,-1,5.4,2.4),(-2.2,1,7.6,2.3),(4.2,1,7.5,2.0),(-4.5,1,4.6,2.6)):
        pts=[]; a=R.uniform(-.5,.5)
        for i in range(7): t=i/6; pts.append((x+a*t*1.4+.17*math.sin(i*1.7+x),s*(.80+.13*math.sin(t*pi)+(.03 if i%2 else -.03)),z-L*t))
        k=len(m.v); m.tube(pts,.052,'Root',4)
        for i in range(7):
            c=V(pts[i]); q=1.1-.75*i/6
            for j in range(4): m.v[k+i*4+j]=c+(m.v[k+i*4+j]-c)*q
    for x,s,z in RB:
        for i in range(3):
            pts=[(x+.62*math.cos(t),s*(.66+.34*math.sin(t)),z+i*.27+.16*math.cos(t*1.0)) for t in [pi*j/(12 if hi else 4) for j in range(13 if hi else 5)]]; m.tube(pts,.058-.006*i,'Bone',8 if hi else 3)
    return m
def place(p): x,y,z,a,b,c,s=p; return T(x,y,z)@RZ(a)@RX(b)@RY(c)@M.Scale(s,4)
SOIL=soil(); print('soil',tris(SOIL)); sv=mesh('skullhi',*skull(.0165),MATS,MAT['Bone']); sm=mesh('skullmid',*skull(.03,True),MATS,MAT['Bone']); sl=fewer(sm,'skulllo',330); bv=mesh('bonehi',*bone(.026,1.4,.062),MATS,MAT['Bone']); bl=fewer(bv,'bonelo',64)
hi=[SOIL,coffin(True).obj('c'),tubes(True).obj('t')]+[copy(sv,place(p)) for p in SK]+[copy(bv,place(p)) for p in BN]
c=coffin(False).obj('c'); t=tubes(False).obj('t'); HID=lambda p:(lambda v:v.y*(-1 if p[1]<0 else 1)<(.42 if abs(p[0])<1 else .50)); rest=[c,t]+[shave(copy(sl,place(p)),HID(p)) for p in SK]+[shave(copy(bl,place(p)),HID(p)) for p in BN]; n=sum(tris(o) for o in rest); print('coffin',tris(c),'tubes',tris(t),'rest',n)
SM=copy(SOIL,M()); q=SM.modifiers.new('s','SMOOTH'); q.factor=.5; q.iterations=5; SM.data=bpy.data.meshes.new_from_object(SM.evaluated_get(bpy.context.evaluated_depsgraph_get())); SM.modifiers.clear(); s=fewer(SM,'s',4480-n); bpy.data.objects.remove(SM); lo_=join([s]+rest,'CoffinWall'); hi_=join(hi,'CoffinWall_hi'); PAIR=[lo_]; [o.data.transform(M.Diagonal((1,.82,1,1))) for o in(lo_,hi_)]
# ---- clods
def clod(name,r,seed,extra):
    h=.045; P,lo,h=grid([-a*1.45-.15 for a in r],[a*1.45+.15 for a in r],h); R=random.Random(seed); F=ell(P,(0,0,0),r); S=np.full(F.shape,9.)
    for i in range(7): v=V((R.gauss(0,1),R.gauss(0,1),R.gauss(0,1))).normalized(); c=[v[j]*r[j]*.72 for j in range(3)]; q=R.uniform(.28,.5)*min(r); F=su(F,ell(P,c,(q*1.2,q,q*1.1)),.12)
    for i in range(4): v=V((R.gauss(0,1),R.gauss(0,1),R.gauss(0,1))).normalized(); F=np.maximum(F,sum(P[j]*v[j] for j in range(3))-sum((v[j]*r[j])**2 for j in range(3))**.5*R.uniform(.72,.92))
    for i in range(4): v=V((R.gauss(0,1),R.gauss(0,1),R.gauss(0,1))).normalized(); c=[v[j]*r[j]*.82 for j in range(3)]; q=R.uniform(.12,.24); S=np.minimum(S,ell(P,c,(q*1.2,q,q*.85)))
    A=np.minimum(F,S); o=mesh('k',*nets(A,lo,h),MATS,MAT['Soil']); ix=[tuple(np.clip(np.round((np.array(v.co)-lo)/h).astype(int),0,np.array(F.shape)-1)) for v in o.data.vertices]; st=[float(np.clip((F[i]-S[i])/.05+.5,0,1)) for i in ix]; o.data.attributes.new('stone','FLOAT','POINT').data.foreach_set('value',st)
    N=[v.normal.copy() for v in o.data.vertices]
    for v,n,s in zip(o.data.vertices,N,st): c=v.co+V((seed*3,0,0)); v.co+=n*(.055*f3(c,2.8)+.045*(.5-min(1,NZ.voronoi(c*3.1)[0][0]*1.7))+.02*f3(c,8,5))*(1-.85*s)
    o.data.update(); ex=[copy(bv,place(p)) for p in extra]; el=[copy(bl,place(p)) for p in extra]; l=fewer(o,'l',244-64*len(extra)); return join([l]+el,name),join([o]+ex,name+'_hi')
PAIR+=[clod('CoffinChunkA',(1.05,.60,.85),1,[(.55,-.30,.35,.3,.9,.7,1.0)])[0],clod('CoffinChunkB',(.80,.52,.62),2,[])[0],clod('CoffinChunkC',(.55,.42,.50),5,[])[0]]
for o in(sv,sm,sl,bv,bl): bpy.data.objects.remove(o)
for o in PAIR: print('TRIS',o.name,tris(o),[round(x,3) for x in o.dimensions],'hi',tris(bpy.data.objects[o.name+'_hi'])); me=o.data; [me.uv_layers.remove(u) for u in list(me.uv_layers)]; me.uv_layers.new(name='UVMap'); me.set_sharp_from_angle(angle=math.radians(62))
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in PAIR]; bpy.context.view_layer.objects.active=PAIR[0]
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=0); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True,margin_method='FRACTION',margin=.003); bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.wm.save_as_mainfile(filepath=HERE_+'grave.blend',compress=True)
