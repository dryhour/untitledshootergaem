# c4.blend -> ../towers/roblox/c4.glb
import os; H=os.path.dirname(os.path.abspath(__file__))+'/'; s=open(H+'export_arms.py').read()
s=s.replace("(('frag.blend',['Frag']),('air.blend',['WaterDrone','Propeller','FlameBall']))","(('defuser.blend',['Defuser']),)").replace("'arms.json'","'defuser.json'").replace('arms.glb','defuser.glb'); exec(s)
