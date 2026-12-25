"""Builds the look of the 1v1 map: blender -b -t 3 -P build.py. It is Nuked Town's own builder (art/towers/build.py) run over the
walls of Scrims (layout.json, from layout.py), with what only makes sense in Nuked Town taken out or moved."""
import os, json
H = os.path.dirname(os.path.abspath(__file__)) + '/'; T = H + '../towers/'
s = open(T + 'build.py').read()
def sub(a, b, n=1):
    global s
    assert s.count(a) >= 1 if n == 0 else s.count(a) == n, (s.count(a), a[:70]); s = s.replace(a, b)
sub("D='/private/tmp/claude-501/s/928775789549/scratchpad/towers/'", "D=%r" % H)
sub("if r['folder']!='Signs']", "if r['folder']!='Signs' and r['name']!='Heaven']")      # Heaven is `deck` in the builder
sub("D+'tex_v2/'", "D+'../towers/tex/'", 0)
sub("st=[(int((0-X0)/G),int((-147-Z0)/G))]", "st=[(int((-3-X0)/G),int((-309.5-Z0)/G))]")   # where people are
a = s.index("# the house wall: glazed dado"); b = s.index("# pots, only in corners")        # that house is not here
s = s[:a] + s[b:]
# the low block on the site reaches 8 studs further here: its top and lip go all the way, the glazed panels stay over the patio
sub("PATIO_TOP.face([(75,7.02,-385.7),(94.3,7.02,-385.7),(94.3,7.02,-403),(75,7.02,-403)],[(x/12,-z/12) for x,z in((75,-385.7),(94.3,-385.7),(94.3,-403),(75,-403))])",
    "PATIO_TOP.face([(67.7,7.02,-385.7),(94.3,7.02,-385.7),(94.3,7.02,-403),(67.7,7.02,-403)],[(x/12,-z/12) for x,z in((67.7,-385.7),(94.3,-385.7),(94.3,-403),(67.7,-403))])\n"
    "F=Fr(Vector((67.0,-385.0)),Vector((1,0)),Vector((0,1))); pb(F,-.16,4,6.35,7.04,-.72,.16,14); pb(F,4,8,6.35,7.04,-.72,.16,14,'z- x+')\n"
    "F=Fr(Vector((67.0,-403.0)),Vector((0,1)),Vector((-1,0)))\n"
    "for q in range(4): pb(F,17.28*q/4,17.28*(q+1)/4,6.35,7.04,-.72,.16,14,'z- x- x+' if q else 'z- x+')")
sub("towers2.blend", "scrims.blend")
exec(compile(s, T + 'build.py', 'exec'))
