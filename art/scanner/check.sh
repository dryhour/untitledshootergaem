cd "$(dirname "$0")"; O=${OUT:-/private/tmp/claude-501/s/557849359642/scratchpad}; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b scanner.blend --factory-startup -t 1"
($B --python export.py -- look $O 2>&1 | grep -E "EXP|Error|line [0-9]"; $B --python near.py -- $O 2>&1 | grep -E "Error|line [0-9]") & $B --python pose.py -- $O 2>&1 | grep -E "Error|line [0-9]"; wait
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f'{n}.png').convert('RGB').resize((700,900)) for n in('p_run60','p_crouch35','p_crouch150','p_look20','p_up60','x_0','x_1')];s=Image.new('RGB',(2800,1800));[s.paste(i,(700*(k%4),900*(k//4))) for k,i in enumerate(a)];s.resize((2000,1286)).save('J5.png')
s=Image.new('RGB',(2100,1400));[s.paste(Image.open(f'n_{i}.png').convert('RGB'),(700*(i%3),700*(i//3))) for i in range(6)];s.resize((1500,1000)).save('J6.png')"
