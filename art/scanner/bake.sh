cd "$(dirname "$0")"; Z=${1:-2048}; N=${2:-16}
bk(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b scanner.blend --factory-startup -t 1 --python bake.py -- $1 $2 $3 1 2>&1 | grep "BAKED\|Error\|line [0-9]"; }
(bk Color $Z $N) & (bk Normal $Z 8; bk Rough $((Z/2)) 4; bk Metal $((Z/2)) 2) & wait
