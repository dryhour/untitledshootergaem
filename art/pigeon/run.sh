cd "$(dirname "$0")"; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup"; O=${OUT:-/private/tmp/claude-501/s/280969919863/scratchpad}
$B -t 3 --python build.py -- $1 2>&1 | grep -E "JUM|FIT|Error|error|line [0-9]"  # then, before bake.sh or export.py: tidy.py, once
($B pigeon.blend -t 2 --python look.py -- $O front q side back & $B pigeon.blend -t 2 --python look.py -- $O bust bustb face faces arm legs & wait) 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f'j_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save('J1.png')
a=[Image.open(f'j_{n}.png').convert('RGB') for n in('bust','bustb','face','faces','arm','legs')];s=Image.new('RGB',(2700,1800));[s.paste(i,(900*(k%3),900*(k//3))) for k,i in enumerate(a)];s.resize((1800,1200)).save('J2.png')"
