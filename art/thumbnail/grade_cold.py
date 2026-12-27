"""grade.py for pictures lit by pale blue light instead of fire: its last glow is meant for flames and turns blue-white green, so here it is blue. Same words after --."""
import sys,os; H=os.path.dirname(os.path.abspath(__file__))+"/"; s=open(H+"grade.py").read()
for a,b in(("(.9,.35,.05)","(.62,.72,.82)"),("(3,1.6,.25)","(.55,1.0,1.5)")): assert s.count(a)==1,a; s=s.replace(a,b)
exec(compile(s,"grade_cold.py","exec"))
