cd "$(dirname "$0")"; Z=${1:-2048}; N=${2:-16}
bk(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b jumper.blend --factory-startup -t $4 --python bake.py -- $1 $2 $3 $4 2>&1 | grep "BAKED\|Error\|line [0-9]"; }
(bk Color $Z $N 2) & (bk Normal $Z 8 1; ) & (bk Rough $((Z/2)) 6 1; bk Metal $((Z/2)) 4 1) & wait
