cd "$(dirname "$0")"; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b"
bk(){ $B reinforce.blend --factory-startup -t 1 --python bake_reinforce.py -- "$@" 2>&1 | grep "BAKED\|Error\|line"; }
(bk Color 1024 20 1 Reinforce RePlate ReAngle ReCap; bk Metal 1024 4 1 Reinforce RePlate ReAngle ReCap) &
(bk Normal 1024 10 1 Reinforce RePlate ReAngle ReCap; bk Rough 1024 6 1 Reinforce RePlate ReAngle ReCap) &
(bk Color 512 20 1 ReDriver ReDriver; bk Normal 512 10 1 ReDriver ReDriver; bk Rough 512 6 1 ReDriver ReDriver; bk Metal 512 4 1 ReDriver ReDriver) & wait
