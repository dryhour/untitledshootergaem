cd "$(dirname "$0")"; Z=${1:-2048}; N=${2:-16}      # bake.sh size samples: the four maps, one after the other, on one thread
bk(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b sailor.blend --factory-startup -t ${T:-1} --python bake.py -- $1 $2 $3 ${T:-1} 2>&1 | grep "BAKED\|Error\|line [0-9]"; }
[ "$3" = normal ] && { bk Normal $Z 8; exit; }
bk Color $Z $N; bk Normal $Z 8; bk Rough $((Z/2)) 6; bk Metal $((Z/2)) 4
