# bent the ways the game bends her, and cut up: J5.png in $OUT
cd "$(dirname "$0")"; O=${OUT:?set OUT}; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b graverobber.blend --factory-startup -t 1"
$B --python export.py -- look $O 2>&1 | grep -E "EXP|Error|line [0-9]"; $B --python pose.py -- $O 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f'{n}.png').convert('RGB').resize((700,900)) for n in('p_run60','p_run200','p_crouch35','p_crouch150','p_look20','p_up120','p_down60','x_0')];s=Image.new('RGB',(2800,1800));[s.paste(i,(700*(k%4),900*(k//4))) for k,i in enumerate(a)];s.save('J5.png')"
