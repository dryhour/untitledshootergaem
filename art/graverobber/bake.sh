# all four maps, one after another:  bake.sh [size of colour] [size of the others] [samples]
cd "$(dirname "$0")"
bk(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b work.blend --factory-startup -t 1 --python bake.py -- $1 $2 $3 1 2>&1 | grep -E "BAKED|Error|error|line [0-9]"; }
bk Color ${1:-2048} ${3:-8}; bk Normal ${2:-1024} ${3:-8}; bk Rough ${2:-1024} 4; bk Metal ${2:-1024} 4
python3 unflip.py      # dots baked inside out, turned back
