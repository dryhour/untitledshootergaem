#!/bin/bash
# one.sh Name out.png [shots]: makes the light agent and compares it with the old
cd "$(dirname "$0")"; n=$1; read d f < <(python3 -c "import agents;print(*agents.A['$n'][:2])")
nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b ../$d/$f.blend --factory-startup -t 1 --python make.py -- $n 2>&1 | grep -E "MOUTH|LITE|MADE|FIX|Error|line [0-9]"; [ -n "$2" ] && ./compare.sh "$@"
