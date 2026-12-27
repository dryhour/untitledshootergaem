"""grade.py for smoke at night: no fire glow (it turns white smoke yellow-green), the thinnest haze let go to black, the edges let down into the dark:  blender -b --factory-startup --python clean.py -- raw.exr out.png clear nofire nobeam punch vivid      (EDGE: how much light is left at the edges, BLACK: what goes to black)"""
import os,re
F=os.path.join(os.path.dirname(os.path.abspath(__file__)),"grade.py"); s=open(F).read(); E=lambda k,d:os.environ.get(k,d)
for a,b in((r"    if punch:      #","    if False:      #"),(r"remap\(spot\(\.54,\.58,\.86,\.84,380\),0,1,[^)]*\)",f'remap(spot(.52,.56,.80,.86,400),0,1,{E("EDGE",".45")},1)'),(r'(    c=o\["Combined"\])\n',rf'\g<1>; c=mix("LIGHTEN",mix("SUBTRACT",c,({E("BLACK",".012")},)*3),(0,0,0))'+"\n")): s,k=re.subn(a,b,s); assert k==1,(a,k)
exec(compile(s,F,"exec"))
