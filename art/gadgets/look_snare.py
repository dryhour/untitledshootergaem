import os; H=os.path.dirname(os.path.abspath(__file__))+'/'; s=open(H+'look.py').read()
s=s.replace('tex/Color.png','tex/TrapBase_Color.png').replace("tex/{k}.png","tex/TrapBase_{k}.png"); i=s.index("W=ob['Wheel']"); j=s.index("g=bpy.data.meshes.new('g')")
pose="""
A=float(os.environ.get('OPEN','88')); B,J,F,C=[ob[n] for n in('TrapBase','TrapJaw','FogCanister','BearTrap')]; B.location=(0,0,.16)
J2=bpy.data.objects.new('J2',J.data); sc.collection.objects.link(J2); r=math.radians(A)
J.matrix_world=M.Translation((0,0,.16))@M.Rotation(-r,4,'X'); J2.matrix_world=M.Translation((0,0,.16))@M.Rotation(math.pi,4,'Z')@M.Rotation(-r,4,'X')
F.location=(3.2,0,0); C.location=(0,3.4,.16)
"""
s=s[:i]+pose+s[j:]
k=s.index("for n,f,t,r in("); s=s[:k].replace('render.threads=3','render.threads=1')+"for n,f,t,r in(('s1',(-3.2,-4.6,3.6),(0,.2,.2),(900,620)),('s2',(4.2,-2.6,1.6),(3.2,0,.5),(620,620)),('s3',(-2.6,.2,1.9),(0,3.4,.5),(620,520))):\n    ONLY=0"+s[s.index("\n    if ONLY"):]; exec(s)
