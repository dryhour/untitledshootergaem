cd "$(dirname "$0")"; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -t ${T:-1}"; O=${OUT:?set OUT to a folder for the pictures}
$B --python build.py -- $1 2>&1 | grep -E "WAT|FIT|Error|error|line [0-9]"
$B sailor.blend --python ../jumper/look.py -- $O ${LOOK:-front q side back bust bustb face faces arm legs} 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f'j_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save('J1.png')
a=[Image.open(f'j_{n}.png').convert('RGB') for n in('bust','bustb','face','faces','arm','legs')];s=Image.new('RGB',(2700,1800));[s.paste(i,(900*(k%3),900*(k//3))) for k,i in enumerate(a)];s.resize((1800,1200)).save('J2.png')"
