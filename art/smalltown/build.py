"""Builds the look of the small Nuked Town (quickplay): blender -b -t 4 -P build.py, then again with WALL=1. It is the big map's own builder
(art/towers/build.py) run over layout.json (from layout.py), with what stood on the big map's roofs and outskirts put elsewhere."""
import os
H = os.path.dirname(os.path.abspath(__file__)) + '/'; T = H + '../towers/'
s = open(T + 'build.py').read()
def sub(a, b, n=1):
    global s
    assert s.count(a) >= 1 if n == 0 else s.count(a) == n, (s.count(a), a[:70]); s = s.replace(a, b)
def line(start, new):       # the whole line that starts so
    global s
    a = s.index('\n' + start) + 1; s = s[:a] + new + s[s.index('\n', a):]
sub("D='/private/tmp/claude-501/s/928775789549/scratchpad/towers/'", "D=%r" % H)
sub("D+'tex_v2/'", "D+'../towers/tex/'", 0)
sub("st=[(int((0-X0)/G),int((-147-Z0)/G))]", "st=[(int((0-X0)/G),int((-232-Z0)/G))]")      # where people are
line("deck=Prism()", "deck=None"); line("decks=[p for p in ramps]", "decks=list(ramps)")          # the catwalk is plain blocks here
sub("def on_outer(x,z): return x<-138 or x>138 or z<-494 or z>-136", "def on_outer(x,z): return x<-88 or x>138 or z<-494 or z>-221")
line("row((-149,-122)", "row((-99,-207),(-99,-418),pi/2,7); row((149,-207),(149,-418),-pi/2,7); row((-80,-508),(156,-508),0,7); row((-100,-206.4),(136,-206),pi,7)")
sub("(('TowerA',-205,-190,.2),('TowerB',-222,-300,.1),('TowerC',-200,-400,-.1),('TowerA',-190,-520,.7)", "(('TowerA',-160,-235,.2),('TowerB',-176,-320,.1),('TowerC',-152,-405,-.1),('TowerA',-150,-520,.7)")
sub("('TowerC',215,-160,0),('TowerB',150,-60,.3),('TowerA',50,-48,0),('TowerC',-50,-55,.1),('TowerB',-150,-50,-.2),('Minaret',-172,-345,0)", "('TowerC',215,-200,0),('TowerB',150,-145,.3),('TowerA',50,-133,0),('TowerC',-50,-140,.1),('TowerB',-130,-135,-.2),('Minaret',-126,-365,0)")
sub("((-48,-243,0),(-90,-241,pi/2),(50,-256,-pi/2),(-66,-302,pi/2),(47,-189,0),(-21,-410,pi),(62,-476,0),(-68,-476,0),(-125,-440,.0),(128,-440,0))", "((-47,-275,0),(25,-415,pi),(62,-476,0),(-60,-476,0),(-76,-440,.0),(128,-440,0))")
sub("((-176,-240,1.2,1.5),", "((-126,-275,1.2,1.5),"); sub("(-100,-92,2.9,1.4)", "(-70,-172,2.9,1.4)")
sub("(('Heap',-45,-205,0),('Heap',-50,-330,1),('Tank',12,-190,0),('Antenna',18,-200,.4),('Heap',46,-240,2),('Antenna',-38,-300,0),('Heap',-40,-411,.6),('Tank',-88,-227,0),('Antenna',-120,-310,0),('Tank',-125,-318,0),('Antenna',30,-420,1),('Heap',85,-255,.9),('Antenna',92,-262,0),",
    "(('Heap',44,-265,0),('Heap',-23,-335,1),('Tank',12,-270,0),('Antenna',22,-270,.4),('Heap',36,-338,2),('Antenna',-23,-352,0),('Antenna',-80,-322,0),('Tank',-66,-322,0),('Antenna',30,-408,1),('Heap',130,-318,.9),('Tank',40,-388,0),('Antenna',70,-256,0),")
# what moves in the wind on the patio (flowers, faded cloths, strings of bulbs) isn't in it here: install.luau takes those pieces from the big map
sub("PA=MB()", "PA=MB(); STILL=PA; WINDY=MB()")
sub("PA.face([p-t*L_*.5,p+s*L_*.36+v*.06", "WINDY.face([p-t*L_*.5,p+s*L_*.36+v*.06")
sub("    tube(PA,[WF.p(x,PY,.15)", "    tube(WINDY,[WF.p(x,PY,.15)")
sub("for x0,x1 in((14.4,20.3),(26.2,32.0)):\n", "PA=WINDY\nfor x0,x1 in((14.4,20.3),(26.2,32.0)):\n")
sub("for x in(12.6,23.4,35.0):\n", "PA=STILL\nfor x in(12.6,23.4,35.0):\n")
sub("# strings of bulbs from the pergola to the houses across, rising from the pergola\n", "PA=WINDY\n")
sub("# pots, only in corners\n", "PA=STILL\n")
sub("(p,1.03,q) for p,q in pts", "(p,1.05,q) for p,q in pts"); sub("(75,7.02,-385.7),(94.3,7.02,-385.7),(94.3,7.02,-403),(75,7.02,-403)", "(75,7.04,-385.7),(94.3,7.04,-385.7),(94.3,7.04,-403),(75,7.04,-403)")
sub("towers2.blend", "smalltown.blend")
if os.environ.get('WALL'):      # only for the wall at the catwalk's end, which export.py takes out of it
    sub("smalltown.blend", "wall.blend"); sub("layout.json", "layout_wall.json"); sub("'opn_v4.json'", "'wall_opn.json'"); sub("'stats2.json'", "'wall_stats.json'")
exec(compile(s, T + 'build.py', 'exec'))
