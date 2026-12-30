"""Parts of the other AR rifles that the M4 lacks, in the M4's own coordinates, so wraps run on from part to part. guns.py puts the guns together. Outlines are read off the old parts' measurements (outline.py, depth.py)."""
from kit import *
Z=.0536
BOX={}      # name: middle and size of the old part, in the M4's coordinates
def carry(part):      # C8-Tactical, Police M4-A1 (numbers as in the Police M4, moved by q)
    BOX['Carry Handle']=((.6343,.7367,.0706),(1.31253,.33423,.2863)); c=part('Carry Handle')
    q=lambda *P:[(x+.0782,y-.0029) for x,y in P]; both=lambda pts,w:side(q(*pts),-w,w); h=lambda y:y-.0029; X=lambda x:x+.0782
    # the handle: one outline with its long window, and a sighting groove along the top
    b=both([(-.100,.600),(.80,.600),(.80,.901),(-.040,.828),(-.080,.808),(-.100,.769)],.0705); b=bev(b,.010,40)
    b=cut(b,both([(.049,.668),(-.018,.683),(-.031,.704),(-.018,.769),(.039,.789),(.795,.789),(.815,.765),(.815,.728),(.735,.668)],.3))
    t=lambda x:.828+(x+.040)*(.901-.828)/.84
    G=[]
    for x,f in ((-.2,.798),(.90,.834)): y=h(t(x)); G.append([(X(x),y+.03,-.052),(X(x),y-.002,-.050),(X(x),h(f),-.036),(X(x),h(f),.036),(X(x),y-.002,.050),(X(x),y+.03,.052)])      # open all the way: the sight line runs along it
    b=cut(b,loft(G)); c.add(b)
    # the clamp on the rail, its lugs and thumb nuts on the left, nut heads on the right
    c.add(end([(-.0895,h(.592)),(-.0895,h(.650)),(-.070,h(.668)),(.066,h(.668)),(.0825,h(.650)),(.0825,h(.592))],X(-.096),X(.92)))
    for x in (.014,.812):
        c.add(end([(-.096,h(.574)),(-.096,h(.650)),(-.080,h(.662)),(.088,h(.676)),(.100,h(.662)),(.100,h(.5725)),(-.078,h(.5725))],X(x-.050),X(x+.064)))
        c.add(lathe([(.105,.049),(.146,.049),(.1577,.036)],h(.626),n=8,axis='w',at=X(x+.002)))
        c.add(lathe([(-.09,.028),(-.1040,.022)],h(.622),n=6,axis='w',at=X(x+.002)))
    # the rear block with its two ears, and the sloping foot behind it
    r=both([(.752,.640),(.740,.690),(.748,.735),(.790,.790),(.790,.899),(.806,.907),(1.050,.907),(1.083,.877),(1.083,.838),(1.100,.800),(1.100,.640)],.083)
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
ALL={'Carry Handle':carry,'Handguard':guard,'Magazine':pmag}
def build():
    P=[]; part=lambda n:(P.append(Part(n,Z)),P[-1])[1]
    for f in ALL.values(): f(part)
    return [p.finish() for p in P],P
