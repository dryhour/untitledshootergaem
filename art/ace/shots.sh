cd "$(dirname "$0")"; O=${1:-/private/tmp/claude-501/s/280969919863/scratchpad}
s(){ nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b ace.blend --factory-startup -t 2 --python shots.py -- $O $@ 2>&1 | grep -E "Error|line [0-9]"; }
s front q side back & s bust arm legs face & wait
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f's_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save('S1.png')
a=[Image.open(f's_{n}.png').convert('RGB') for n in('bust','arm','legs')];s=Image.new('RGB',(2800,900));x=0
for i in a: s.paste(i,(x,0)); x+=i.width
s.save('S2.png')"
