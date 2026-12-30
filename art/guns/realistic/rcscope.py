"""RC Scope (the sniper scopes' own glass; two parts: the lenses and the body), off rays through the old one"""
import kit; from bits import *
kit.TILE=1.6; kit.FACE=(-.5,0)
A=.0044; W0=.0299      # the tube's axis against the body's middle
def body(s):
    f=Whole(s); n=16
    t=lathe([(-1.0916,.1520),(-1.0800,.1600),(-1.0400,.1600),(-1.0300,.1560),(-.9900,.1560),(-.9800,.1600),(-.7900,.1600),(-.3080,.0870),(.5260,.0870),(.5860,.1220),(.6350,.1220),(.6400,.1100),(.7300,.1220),(1.0100,.1220),(1.0200,.1140),(1.0500,.1140),(1.0600,.1220),(1.0800,.1220),(1.0916,.1150)],A,w=W0,n=n)
    t=cut(t,lathe([(-2,.1330),(-1.0000,.1330),(-.99,.1000),(-.97,.1000)],A,w=W0,n=n),lathe([(1.0200,.0750),(1.0300,.0980),(2,.0980)],A,w=W0,n=n)); f.add(t,keep=True)
    for i in range(12): f.add(turnx(box(.8000,.9500,A+.1100,A+.1290,W0-.0110,W0+.0110),i*30+15,A,W0)) 
    # turrets: windage on the right, elevation on top, parallax opposite, on one saddle
    f.add(bev(loft([[(x,A+r*math.sin(a),W0+r*math.cos(a)) for a in [(j+.5)*math.pi/4 for j in range(8)]] for x,r in ((-.0560,.1150),(.1570,.1150))]),.010,50))
    f.add(knob('y',.1300,.2210,.0800,.0500,W0,12,.007)); f.add(lathe([(.08,.0660),(.1350,.0660)],0,w=W0,n=12,axis='y',at=.0500)); f.add(lathe([(-.1941,-.0+.0660),(-.1850,.0740),(-.1300,.0740),(-.1200,.0600),(-.05,.0600)],A,n=12,axis='w',at=.0500)); f.add(knob('w',-.1880,-.1350,.0790,.0500,A,12,.006)) if 0 else None
    f.add(lathe([(.10,.0600),(.1300,.0600),(.1400,.0520)],A,n=10,axis='w',at=.0500))
    # two rings on a rail clamp
    for x0,x1 in ((-.2360,-.1420),(.3400,.4330)):
        f.add(bev(lathe([(x0,.1150),(x1,.1150)],A,w=W0,n=n),.006,50)); m=(x0+x1)/2
        for q in (1,-1): f.add(bev(box(x0,x1,A-.0200,A+.0200,min(W0+q*.10,W0+q*.1420),max(W0+q*.10,W0+q*.1420)),.007,50)); f.add(lathe([(-.03,.0140),(.0260,.0140)],0,w=W0+q*.1280,n=6,axis='y',at=m))
        f.add(bev(box(x0,x1,-.1500,-.0700,W0-.0550,W0+.0550),.007,50))
    k=both([(-.2360,-.2210),(.4330,-.2210),(.4330,-.1200),(-.2360,-.1200)],.0830); f.add(cut(bev(move(k,Matrix.Translation((0,0,W0))),.010,50),box(-1,1,-.3,-.1700,W0-.0500,W0+.0500),box(-.1000,.3000,-.1450,-.05,-.4,.4)),keep=True)
    for x in (-.1700,.3700): f.add(lathe([(W0-.0950,.0260),(W0+.0950,.0260)],-.1550,n=6,axis='w',at=x))
def lens(p):
    glass(p,.0044,(-1.0662,.1370,-1),(1.0662,.1000,1))
reg(globals(),'RC Scope',['Lens','Body'],{},{'Body'},0)
build=maker(('Lens',.0299,lens),('Body',0,body))
