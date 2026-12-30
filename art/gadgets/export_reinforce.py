# reinforce.blend -> ../towers/roblox/reinforce.glb
import os; H=os.path.dirname(os.path.abspath(__file__))+'/'; s=open(H+'export_arms.py').read()
s=s.replace("(('frag.blend',['Frag']),('air.blend',['WaterDrone','Propeller','FlameBall']))","(('reinforce.blend',['RePlate','ReAngle','ReCap','ReDriver']),)").replace("'arms.json'","'reinforce.json'").replace('arms.glb','reinforce.glb'); exec(s)
