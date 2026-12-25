# c4.blend -> ../towers/roblox/c4.glb
import os; H=os.path.dirname(os.path.abspath(__file__))+'/'; s=open(H+'export_arms.py').read()
s=s.replace("(('frag.blend',['Frag']),('air.blend',['WaterDrone','Propeller','FlameBall']))","(('snare.blend',['TrapBase','TrapJaw','FogCanister','BearTrap']),)").replace("'arms.json'","'snare.json'").replace('arms.glb','snare.glb'); exec(s)
