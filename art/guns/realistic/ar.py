"""Parts of the other AR rifles that the M4 lacks, in the M4's own coordinates, so wraps run on from part to part. guns.py puts the guns together. Outlines are read off the old parts' measurements (outline.py, depth.py)."""
from kit import *
Z=.0536
BOX={}      # name: middle and size of the old part, in the M4's coordinates
def carry(part):      # C8-Tactical, Police M4-A1 (numbers as in the Police M4, moved by q)
    BOX['Carry Handle']=((.6343,.7367,.0706),(1.31253,.33423,.2863)); c=part('Carry Handle')
    q=lambda *P:[(x+.0782,y-.0029) for x,y in P]; both=lambda pts,w:side(q(*pts),-w,w); h=lambda y:y-.0029; X=lambda x:x+.0782
    # the handle: one outline with its long window, and a sighting groove along the top
    b=both([(-.100,.600),(.92,.600),(.92,.9055),(-.040,.828),(-.080,.808),(-.100,.769)],.0705); b=bev(b,.010,40)
    b=cut(b,both([(.049,.668),(-.018,.683),(-.031,.704),(-.018,.769),(.039,.789),(.775,.789),(.806,.774),(.818,.743),(.818,.712),(.806,.683),(.775,.668)],.3))
    t=lambda x:.828+(x+.040)*(.901-.828)/.84
    G=[]
    for x,f in ((-.2,.798),(1.0,.8373)): y=h(t(x)); G.append([(X(x),y+.03,-.052),(X(x),y-.002,-.050),(X(x),h(f),-.036),(X(x),h(f),.036),(X(x),y-.002,.050),(X(x),y+.03,.052)])      # open all the way: the sight line runs along it
    b=cut(b,loft(G)); c.add(b)
    # the clamp on the rail, its lugs and thumb nuts on the left, nut heads on the right
    c.add(end([(-.0895,h(.592)),(-.0895,h(.650)),(-.070,h(.668)),(.066,h(.668)),(.0825,h(.650)),(.0825,h(.592))],X(-.096),X(.92)))
    for x in (.014,.812):
        c.add(end([(-.096,h(.574)),(-.096,h(.650)),(-.080,h(.662)),(.088,h(.676)),(.100,h(.662)),(.100,h(.5725)),(-.078,h(.5725))],X(x-.050),X(x+.064)))
        c.add(lathe([(.105,.049),(.146,.049),(.1577,.036)],h(.626),n=7,axis='w',at=X(x+.002)))
        c.add(lathe([(-.09,.028),(-.1040,.022)],h(.622),n=6,axis='w',at=X(x+.002)))
    # the rear block with its two ears, and the sloping foot behind it
    r=both([(.900,.640),(.900,.899),(.914,.907),(1.050,.907),(1.083,.877),(1.083,.838),(1.100,.800),(1.100,.640)],.083)
    r=cut(r,end([(-.043,h(.833)),(.043,h(.833)),(.056,h(.907)),(.060,h(.95)),(-.060,h(.95)),(-.056,h(.907))],X(.60),X(1.4))); c.add(r)
    c.add(loft([[(x,y,w*s) for x,y in q((.930,.631),(1.212,.631),(1.153,.779),(1.120,.800),(.930,.800))] for w,s in ((-.070,1),(.070,1))]))
    # peep sight on its slide, elevation wheel, windage knob
    ay=h(.8685); p=side(q((1.004,.825),(1.030,.825),(1.030,.890),(1.022,.899),(1.004,.899)),-.032,.032); p=cut(p,lathe([(.9,.0135),(1.3,.0135)],ay,n=6)); c.add(p,keep=True)
    c.add(lathe([(h(.728),.0905),(h(.752),.0905)],0,n=8,axis='y',at=X(.965)))
    c.add(lathe([(-.084,.068),(-.114,.068),(-.1268,.050)],h(.812),n=9,axis='w',at=X(1.000)))
def guard(part):      # Police M4-A1, XR177: the round handguard in two halves, holes along the top and bottom, grooves round it
    BOX['Handguard']=((-.9619,.3875,.0536),(1.56063,.47909,.45729)); g=part('Handguard'); y0=.3875; A,B=-1.7422,-.1816
    ky,kw=.2395,.2287; dy=.008
    def ring(x,k,d=0):      # k: size, d: depth of a groove (not across the strips with the holes, nor the seam)
        a,b=ky*k,kw*k; Q=[(.046,a-dy),(.052,a-.002)]
        for t in (50,25): Q.append(((b-d)*math.cos(math.radians(t)),(a-d)*math.sin(math.radians(t))))
        Q+=[(b-d,.009),(b-max(d,.009),0)]; R=Q+[(w,-v) for w,v in Q[:-1][::-1]]; R=R+[(-w,v) for w,v in R[::-1]]; return [(x,y0+v,w) for w,v in R]
    f=lambda x:.832+(x+1.70)*(1-.832)/1.49; L=[ring(-1.704,.775),ring(-1.688,f(-1.688))]
    for i in range(6): x=-1.356+i*.1885; L+=[ring(x-.013,f(x)),ring(x-.005,f(x),.0085),ring(x+.005,f(x),.0085),ring(x+.013,f(x))]
    L+=[ring(-.205,1),ring(B,.915)]; b=loft(L)
    H=[]
    for i in range(7):
        x=-1.4505+i*.1885
        for s in (1,-1): H.append(top([(x-.036,0),(x-.020,-.026),(x+.020,-.026),(x+.036,0),(x+.020,.026),(x-.020,.026)],y0+s*(ky*f(x)-dy-.020),y0+s*.4))
    b=cut(b,*H); b.data.materials.append(None); b.data.materials.append(None)
    for p in b.data.polygons:
        if abs(p.center.z)<.02 and abs(p.normal.y)>.95 and abs(abs(p.center.y-y0)-(ky*f(p.center.x)-dy-.020))<.004: p.material_index=1
    for s in (1,-1): v=y0+s*.150; Q=[(A+.06,v,-.09),(B-.03,v,-.09),(B-.03,v,.09),(A+.06,v,.09)]; g.sheet(Q if s>0 else Q[::-1])      # the heat shield under the holes
    g.add(b,keep=True)
    g.add(lathe([(A,.060),(A,.128),(A+.010,.150),(-1.690,.150)],y0,n=12))
def pmag(part):      # C8-Tactical: the polymer magazine
    BOX['Magazine']=((.2441,-.2898,.0586),(.58105,1.30115,.17518)); m=part('Magazine'); c=.005; q=lambda x,y:(x+.0781,y-.0183)
    F=[(.013,.329),(.013,-.038),(.002,-.197),(-.018,-.350),(-.055,-.545),(-.098,-.775)]; K=[(.455,.300),(.455,-.048),(.440,-.250),(.412,-.450),(.370,-.670),(.330,-.862)]
    def ring(f,b,k=.0795,e=.022):
        (a,u),(d,v)=q(*f),q(*b); l=lambda t:(a+(d-a)*t,u+(v-u)*t); n=d-a
        return [(*l(e/n),c-k),(*l(1-e/n),c-k),(*l(1),c-k+e),(*l(1),c+k-e),(*l(1-e/n),c+k),(*l(e/n),c+k),(*l(0),c+k-e),(*l(0),c-k+e)]
    m.add(loft([ring(a,b) for a,b in zip(F,K)]))
    at=lambda i,t:(lambda j,s:((F[j][0]+(F[j+1][0]-F[j][0])*s,F[j][1]+(F[j+1][1]-F[j][1])*s),(K[j][0]+(K[j+1][0]-K[j][0])*s,K[j][1]+(K[j+1][1]-K[j][1])*s)))(min(int(i),4),i-min(int(i),4))
    def P(i,t): (a,u),(d,v)=at(i,t); return q(a+(d-a)*t,u+(v-u)*t)
    # raised panels down each side: a long one at the top by the well, then ribs across the lower half
    for s in (1,-1):
        w=lambda k:c+s*k
        def pad(i0,i1,t0,t1,h=.0860,e=.007):
            O=[P(i0,t0),P(i0,t1),P(i1,t1),P(i1,t0)]; mx=sum(p[0] for p in O)/4; my=sum(p[1] for p in O)/4; I=[(x+(e if x<mx else -e),y+(e if y<my else -e)) for x,y in O]
            return loft([[(x,y,w(.074)) for x,y in O],[(x,y,w(.0795)) for x,y in O],[(x,y,w(h)) for x,y in I]])
        m.add(pad(1.05,1.70,.17,.60),pad(1.05,1.70,.70,.90))
        for i in (1.95,2.70,3.45,4.15): m.add(pad(i,i+.42,.12,.88))
    # three ridges on the front and on the back edge
    for i in (2.0,2.8,3.6):
        for t,o in ((0,-1),(1,1)):
            a,b=P(i,t),P(i+.35,t); m.add(loft([[(a[0]-o*.02,a[1],w),(a[0]+o*.0095,a[1]-.010,w),(b[0]+o*.0095,b[1]+.004,w),(b[0]-o*.02,b[1],w)] for w in (c-.050,c+.050)]))
    fl=side([q(*p) for p in ((-.125,-.793),(-.110,-.752),(.345,-.862),(.319,-.9219),(.290,-.9219))],c-.0876,c+.0876); m.add(fl,bevel=.008,angle=75)
    for s in (1,-1): m.add(side([q(*p) for p in ((.132,.300),(.455,.290),(.437,.360),(.427,.379),(.240,.379),(.132,.329))],c+s*.044,c+s*.0790))
    m.add(lathe([(.105,.008),(.215,.026),(.252,.043),(.480,.045)],.322,w=c,n=5))
import m4
def shifted(name,f,*a,dx=0,dy=0):      # solids of one of m4.py's parts, moved
    p=Part(name,Z); f(p,*a)
    for o,_ in p.solids: o.data.transform(Matrix.Translation((dx,dy,0)))
    return p.solids
def handle(r):      # the older receivers' own carry handle with the sight in it (numbers as in the XR177, moved by q)
    q=lambda *P:[(x-.0955,y+.1249) for x,y in P]; h=lambda y:y+.1249; X=lambda x:x-.0955; both=m4.both
    b=both(q((.068,.440),(.068,.626),(.098,.676),(.158,.706),(1.106,.7953),(1.156,.775),(1.215,.656),(1.255,.616),(1.265,.576),(1.300,.520),(1.395,.496),(1.525,.386),(1.525,.360),(.300,.360)),.0645); b=bev(b,.009,40)
    b=cut(b,both(q((.197,.469),(.125,.489),(.099,.545),(.099,.600),(.125,.651),(.197,.676),(.965,.676),(1.050,.640),(1.097,.575),(1.093,.517),(1.036,.469)),.3))
    G=[]
    for x,f in ((.02,.690),(.60,.722),(1.4,.722)): y=h(.706+(x-.158)*.0942); G.append([(X(x),y+.06,-.046),(X(x),y-.002,-.043),(X(x),h(f),-.032),(X(x),h(f),.032),(X(x),y-.002,.043),(X(x),y+.06,.046)])
    b=cut(b,loft(G)); r.add(b)
    r.add(lathe([(-.100,.046),(-.094,.052),(.094,.052),(.100,.046)],h(.1205),n=10,axis='w',at=X(.112)))      # the lug round the front pin
    p=side(q((1.128,.700),(1.150,.700),(1.150,.772),(1.143,.780),(1.128,.780)),-.026,.026); p=cut(p,lathe([(.9,.0125),(1.3,.0125)],h(.748),n=6)); r.add(p,keep=True)
    r.add(lathe([(-.060,.074),(-.082,.074),(-.0885,.062)],h(.665),n=12,axis='w',at=X(1.105))); r.add(lathe([(-.08,.022),(-.0935,.018)],h(.665),n=6,axis='w',at=X(1.105)))
    r.add(lathe([(.060,.030),(.071,.024)],h(.665),n=6,axis='w',at=X(1.105)))
def part177(part):
    BOX['Part XR177']=((1.1748,.3614,.0536),(2.76313,1.11764,.34939)); r=part('Part XR177'); m4.receiver(r,True); handle(r)
def trigger(part):      # XR177, M-16-A1
    BOX['Trigger']=((.8230,-.0451,.0536),(.11134,.20573,.05444)); t=part('Trigger'); q=lambda *P:[(x-.0955,y+.1249) for x,y in P]
    t.add(m4.both(q((.863,-.067),(.868,-.082),(.905,-.112),(.926,-.150),(.930,-.200),(.918,-.248),(.926,-.2729),(.950,-.262),(.970,-.215),(.974,-.165),(.966,-.110),(.956,-.067)),.0272),bevel=.008,angle=70)
def screws(part):      # XR177, M-16-A1: the pins through the receiver
    BOX['Screws']=((.6146,.0487,.0536),(1.24464,.46326,.22752)); s=part('Screws')
    for x,y,w,r,n in ((.118,.1205,.1138,.0350,8),(1.2972,.1060,.094,.0350,8)): s.add(lathe([(-w,r*.6),(-w+.006,r),(w-.006,r),(w,r*.6)],y+.1249,n=n,axis='w',at=x-.0955))
    for x,y,w,r in ((.790,.032,.094,.015),(.949,-.022,.094,.015),(.680,-.2928,.074,.015),(1.019,-.2928,.074,.015)): s.add(lathe([(-w,r),(w,r)],y+.1249,n=6,axis='w',at=x-.0955))
def mag20(part):      # XR177, M-16-A1: the straight steel magazine
    BOX['20rd 5.56x45 NATO STD Magazine']=((.3019,-.1233,.0536),(.43973,.87469,.16594)); m=part('20rd 5.56x45 NATO STD Magazine'); X=lambda x:x-.0955; h=lambda y:y+.1249
    def ring(y,yb,k=.0755,e=.020): a,b=X(.187),X(.608); return [(a+e,h(y),-k),(b-e,h(yb),-k),(b,h(yb),-k+e),(b,h(yb),k-e),(b-e,h(yb),k),(a+e,h(y),k),(a,h(y),k-e),(a,h(y),-k+e)]
    m.add(loft([ring(.130,.130),ring(-.640,-.660)]))
    for s in (1,-1):
        for x0,x1 in ((.262,.322),(.388,.448),(.512,.572)): m.add(loft([[(X(x0-g),h(-.630+g*.5),s*w),(X(x1+g),h(-.630+g*.5),s*w),(X(x1+g),h(.02),s*w),(X(x0-g),h(.02),s*w)] for g,w in ((.006,.07),(.006,.0755),(-.006,.0815))]))
        m.add(side([(X(x),h(y)) for x,y in ((.300,.12),(.607,.12),(.607,.180),(.595,.189),(.397,.189),(.317,.165))],s*.040,s*.0755))
    m.add(side([(X(x),h(y)) for x,y in ((.177,-.632),(.617,-.654),(.617,-.6855),(.600,-.6855),(.177,-.660))],-.0829,.0829),bevel=.007,angle=60)
    m.add(lathe([(X(.225),.008),(X(.335),.026),(X(.362),.043),(X(.590),.045)],h(.150),n=5))
# ---- M-16-A1, numbers as in the gun itself, moved by q
def u16(x): return x-.3236
def v16(y): return y+.1245
def q16(*P): return [(u16(x),v16(y)) for x,y in P]
def part16(part):
    BOX['Part M16']=((-.3236,.2676,.0536),(7.27501,1.30669,.34939)); r=part('Part M16'); m4.receiver(r,True); handle(r)
    y=v16(.268)      # birdcage, two rings, the long thin barrel growing towards the handguard
    fh=lathe([(u16(-3.638),.062),(u16(-3.625),.070),(u16(-3.600),.070),(u16(-3.560),.066),(u16(-3.420),.066),(u16(-3.408),.078),(u16(-3.330),.078),(u16(-3.318),.070)],y,n=12); fh=cut(fh,lathe([(u16(-3.7),.040),(u16(-3.43),.040)],y,n=6))
    sl=[(u16(-3.590),y),(u16(-3.575),y+.018),(u16(-3.455),y+.018),(u16(-3.440),y),(u16(-3.455),y-.018),(u16(-3.575),y-.018)]; fh=cut(fh,*[turnx(side(sl,.02,.2),a,y) for a in (0,-72,-144,72,144)]); r.add(fh,keep=True)
    r.add(lathe([(u16(-3.305),.062),(u16(-3.290),.068),(u16(-3.250),.068),(u16(-3.240),.050),(u16(-.70),.050)],y,n=14)); r.add(lathe([(u16(-2.02),.058),(u16(-1.94),.058)],y,n=10))
    r.solids+=shifted('f',m4.frontsight,dx=-.7975,dy=-.0265)
    # butt plate with its trap door and two screws
    bp=[(3.478,-.440),(3.488,-.510),(3.538,-.510),(3.558,-.490),(3.638,.190),(3.638,.345),(3.618,.368),(3.558,.368)]; r.add(m4.both(q16(*bp),.075)); r.add(loft([[(x,y,w*s) for x,y in q16(*[p for p in bp])] for w,s in ((-.075,1),(.075,1))]) if 0 else m4.both(q16((3.50,-.36),(3.560,-.36),(3.630,.190),(3.630,.335),(3.612,.355),(3.568,.355)),.105),bevel=.030,angle=60)
    r.add(side(q16((3.585,-.20),(3.608,-.20),(3.6385,.06),(3.6150,.06)),-.055,.055))
def furniture16(part):      # handguard, stock, grip: one mesh in the old gun too
    BOX['Unfinished']=((.4321,-.0191,.0536),(5.63653,1.30577,.44383)); f=part('Unfinished')
    # the three-cornered handguard: section at the back, tapering to the front, a seam down each side, grooves, holes along the ridge
    Sx=[(.0,.2415),(.030,.2415),(.100,.196),(.165,.075),(.200,-.030),(.2219,-.105),(.2219,-.135),(.195,-.180),(.105,-.225)]
    def ring(x,kw,kt,kb,d=0):
        P=[(max(0,w*kw-(d if w>.12 else 0)),v*(kt if v>0 else kb)+(0 if w<.15 else 0)) for w,v in Sx[1:]]; P=P+[(-w,v) for w,v in P[::-1]]; return [(u16(x),v16(.268)+v,w) for w,v in P]
    fw=lambda x:.655+(x+2.02)*(1-.655)/2.12; ft=lambda x:.79+(x+2.02)*(1-.79)/2.12; fb=lambda x:.50+(x+2.02)*(1-.50)/2.12; full=lambda x,k=1,d=0:ring(x,fw(x)*k,ft(x)*k,fb(x)*k,d)
    L=[full(-2.063,.90),full(-2.035)]
    for i in range(6): x=-1.72+i*.29; L+=[full(x-.012),full(x-.004,1,.008),full(x+.004,1,.008),full(x+.012)]
    L+=[full(.085),full(.135,.90),full(.1562,.80)]; b=loft(L); H=[]
    for i in range(8):
        x=-1.80+i*.235; y=v16(.268)+.2415*ft(x)-.028; H.append(top([(u16(x+a),w) for a,w in ((-.048,0),(-.030,-.019),(.030,-.019),(.048,0),(.030,.019),(-.030,.019))],y,y+.3))
    f.add(cut(b,*H),keep=True)
    # stock: rounded top, straight belly, down to the toe
    def ringS(x,t,bm,k=1): m=t-.170*k; return [(u16(x),v16(y),w*k) for w,y in ((.045,t),(.092,t-.040),(.113,m),(.096,bm+.045),(.055,bm),(-.055,bm),(-.096,bm+.045),(-.113,m),(-.092,t-.040),(-.045,t))]
    st=lambda x:.011-(x-1.875)*(.508/1.469)
    S=[ringS(1.757,.340,.100,.90),ringS(1.795,.390,.060),ringS(1.900,.390,.002),ringS(3.344,.390,st(3.344))]; S+=[[(u16(x),v16(y),w) for (x,y,w) in ((3.574 if j in(0,1,2,7,8,9) else 3.490,yy-v16(0),ww) for j,(xx,yy,ww) in enumerate(ringS(3.484,.390,-.517)))]]
    f.add(loft(S))
    f.solids+=shifted('g',m4.grip,False,dx=.0050,dy=.0010)
ALL={'Carry Handle':carry,'Handguard':guard,'Magazine':pmag,'Part XR177':part177,'Trigger':trigger,'Screws':screws,'mag20':mag20,'Part M16':part16,'Unfinished':furniture16}
def build():
    P=[]; part=lambda n:(P.append(Part(n,Z)),P[-1])[1]
    for f in ALL.values(): f(part)
    return [p.finish() for p in P],P
