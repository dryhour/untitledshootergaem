#!/bin/bash
# compare.sh Name out.png [shots...]: the old agent above, the light one below
cd "$(dirname "$0")"; n=$1; o=$2; shift 2; read d f < <(python3 -c "import agents;print(*agents.A['$n'][:2])"); B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -t 1"
$B ../$d/$f.blend --python shots.py -- $n $o.a.png "$@" 2>&1 | grep -E "Error|line [0-9]"; $B ../$d/${f}_lite.blend --python shots.py -- $n $o.b.png "$@" 2>&1 | grep -E "Error|line [0-9]"
python3 -c "
from PIL import Image
a,b=(Image.open('$o.%s.png'%k).convert('RGB') for k in 'ab'); s=Image.new('RGB',(a.width,a.height*2)); s.paste(a,(0,0)); s.paste(b,(0,a.height)); s.save('$o')"; rm -f $o.a.png $o.b.png
