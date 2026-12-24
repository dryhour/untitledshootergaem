cd "$(dirname "$0")"; O=${OUT:-/private/tmp/claude-501/s/557849359642/scratchpad}; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b scanner.blend --factory-startup -t 1 --python shots.py --"
($B $O front q side back; $B $O bust hair face face2) 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f's_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save('J3.png')
a=[Image.open(f's_{n}.png').convert('RGB').resize((1000,900)) for n in('bust','hair','face','face2')];s=Image.new('RGB',(2000,1800));[s.paste(i,(1000*(k%2),900*(k//2))) for k,i in enumerate(a)];s.save('J4.png')"
