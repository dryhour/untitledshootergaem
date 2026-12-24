import os,sys; H=os.path.dirname(os.path.abspath(__file__))+'/'; s=open(H+'look.py').read()
B=os.path.exists(H+'tex/Defuser_Color.png')
s=s.replace("tex/Color.png","tex/Defuser_Color.png").replace("tex/{k}.png","tex/Defuser_{k}.png").replace("Flash=(.35,.36,.36))","Flash=(.35,.36,.36),Navy=(.02,.08,.15),Copper=(.5,.2,.1),Red=(.6,.02,.01),Screen=(.1,.14,.06),Lamp=(.1,.8,1),DCase=(.13,.14,.1),DScreen=(.02,.15,.25),DKey=(.1,.1,.1),DGo=(.03,.2,.5),Lead=(.02,.1,.4))").replace("else: q=t.nodes.new('ShaderNodeNormalMap'); t.links.new(i.outputs[0],q.inputs[1])","elif k=='Normal': q=t.nodes.new('ShaderNodeNormalMap'); t.links.new(i.outputs[0],q.inputs[1])")
i=s.index("W=ob['Wheel']"); j=s.index("g=bpy.data.meshes.new('g')")
s=s[:i]+"ob['Defuser'].location=(0,0,.6)\n"+s[j:]
k=s.index("for n,f,t,r in("); s=s[:k]+"for n,f,t,r in(('f1',(0,1.25,1.95),(0,-.06,.55),(900,760)),('f2',(-1.35,-1.4,1.35),(0,-.1,.5),(900,760))):\n    ONLY=0"+s[s.index("\n    if ONLY"):]; exec(s)
