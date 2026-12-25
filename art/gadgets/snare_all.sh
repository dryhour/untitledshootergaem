# the bear trap and the fog canister: build, bake, export (one Blender at a time, one thread)
cd "$(dirname "$0")"; BL(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender "$@" 2>&1; }
bk(){ BL -b snare.blend --factory-startup -t 1 --python bake.py -- $1 $2 $3 1 TrapBase TrapJaw FogCanister | grep "BAKED\|Error\|line"; }
BL -b --factory-startup -t 1 --python build_snare.py | grep "TRIS\|Error\|line"
bk Color 1024 16; bk Normal 1024 6; bk Rough 512 4; bk Metal 512 3
sed "s/'c4.blend',\['C4','Detonator'\]/'snare.blend',['TrapBase','TrapJaw','FogCanister','BearTrap']/; s/'c4.json'/'snare.json'/; s/'c4.glb'/'snare.glb'/" export_c4.py > export_snare.py
BL -b --factory-startup -t 1 --python export_snare.py | grep "EXP\|Error"
