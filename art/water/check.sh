cd "$(dirname "$0")"; O=${OUT:?set OUT to a folder for the pictures}; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b sailor.blend --factory-startup -t ${T:-1}"
$B --python export.py -- look $O 2>&1 | grep -E "EXP|Error|line [0-9]"; $B --python pose.py -- $O 2>&1 | grep -E "Error|line [0-9]"; $B --python near.py -- $O 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f'{n}.png').convert('RGB').resize((700,900)) for n in('p_run60','p_crouch35','p_crouch150','p_look20','p_up60','x_0','x_1')];s=Image.new('RGB',(2800,1800));[s.paste(i,(700*(k%4),900*(k//4))) for k,i in enumerate(a)];s.resize((2000,1286)).save('J5.png')
s=Image.new('RGB',(2400,1200));[s.paste(Image.open(f'm_{i}.png').convert('RGB'),(600*(i%4),600*(i//4))) for i in range(8)];s.resize((1800,900)).save('J6.png')"
