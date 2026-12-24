cd "$(dirname "$0")"; O=${OUT:?set OUT to a folder for the pictures}
nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b sailor.blend --factory-startup -t ${T:-1} --python shots.py -- $O front q side back bust arm legs face 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f's_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save('J3.png')
a=[Image.open(f's_{n}.png').convert('RGB').resize((1000,900)) for n in('bust','arm','legs','face')];s=Image.new('RGB',(2000,1800));[s.paste(i,(1000*(k%2),900*(k//2))) for k,i in enumerate(a)];s.save('J4.png')"
