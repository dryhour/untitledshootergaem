# grave.blend and hand.blend -> ../towers/roblox/grave.glb, hand.glb; sizes and middles -> grave.json
import os,json; H=os.path.dirname(os.path.abspath(__file__))+'/'; S=open(H+'export_arms.py').read(); al={}
for f,ns in(('grave',['CoffinWall','CoffinChunkA','CoffinChunkB','CoffinChunkC']),('hand',['Skull','Bone','CoffinPlank','StrikeRadio','FireCrackers','GhostOrb'])):
    exec(S.replace("(('frag.blend',['Frag']),('air.blend',['WaterDrone','Propeller','FlameBall']))",repr(((f+'.blend',ns),))).replace("json.dump(info,open(H+'arms.json','w'))","al.update(info)").replace('arms.glb',f+'.glb'))
json.dump(al,open(H+'grave.json','w'))
