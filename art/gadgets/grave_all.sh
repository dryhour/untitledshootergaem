# Graverobber's Coffin wall and its clods: build, bake, export (one Blender at a time, two threads)
cd "$(dirname "$0")"; BL(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender "$@" 2>&1; }
bk(){ BL -b grave.blend --factory-startup -t 2 --python bake_grave.py -- $1 $2 $3 2 Grave CoffinWall CoffinChunkA CoffinChunkB CoffinChunkC | grep "BAKED\|Error\|line"; }
[ "$1" = bake ] || BL -b --factory-startup -t 2 --python build_grave.py | grep "TRIS\|Error\|line\|rest"
bk Color 1024 16; bk Normal 1024 6; bk Rough 512 4; bk Metal 512 3
