# painted pictures of the light model: J3.png, J4.png in $OUT
cd "$(dirname "$0")"; O=${OUT:?set OUT}; nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b graverobber.blend --factory-startup -t 1 --python shots.py -- $O front q side back bust backb arm legs face wrist 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f's_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save('J3.png')
a=[Image.open(f's_{n}.png').convert('RGB').resize((900,800)) for n in('bust','backb','face','arm','legs','wrist')];s=Image.new('RGB',(2700,1600));[s.paste(i,(900*(k%3),800*(k//3))) for k,i in enumerate(a)];s.save('J4.png')"
