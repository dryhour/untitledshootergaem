cd "$(dirname "$0")"; bk(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b defuser.blend --factory-startup -t $4 --python bake.py -- $1 $2 $3 $4 Defuser 2>&1 | grep "BAKED\|Error\|line"; }
(bk Color 1024 24 2) & (bk Normal 1024 10 1; bk Rough 512 6 1; bk Metal 512 4 1) & wait
sed "s/'c4.blend',\['C4','Detonator'\]/'defuser.blend',['Defuser']/; s/'c4.json'/'defuser.json'/; s/'c4.glb'/'defuser.glb'/" export_c4.py > export_defuser.py
nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -t 1 --python export_defuser.py 2>&1 | grep "EXP\|Error"
