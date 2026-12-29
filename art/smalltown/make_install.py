import os, re
H = os.path.dirname(os.path.abspath(__file__)) + '/'
s = open(H + 'install.tpl.luau').read()
for k in ('parts', 'pieces', 'props', 'solids', 'bays'): s = s.replace('@%s@' % k, open(H + k + '.txt').read())
s = s.replace('@ledges@', open(H + 'ledges.luau').read())
open(H + 'install.luau', 'w').write(s); print(len(s))
