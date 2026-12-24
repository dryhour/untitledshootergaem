# The two files for Roblox, and pictures of him pulled apart, bent every way and seen from close by:  check.sh outdir
cd "$(dirname "$0")"; O=$1; ./one.sh recruit.blend export.py look $O; ./one.sh recruit.blend pose.py $O; ./one.sh recruit.blend near.py $O
cd $O; python3 -c "
from PIL import Image
a=[Image.open(f'{n}.png').convert('RGB').resize((700,900)) for n in('p_run60','p_crouch35','p_crouch150','p_look20','p_up60','x_0','x_1')];s=Image.new('RGB',(2800,1800));[s.paste(i,(700*(k%4),900*(k//4))) for k,i in enumerate(a)];s.resize((2000,1286)).save('J5.png')
a=[Image.open(f'n_{n}.png').convert('RGB') for n in range(6)];s=Image.new('RGB',(2100,1400));[s.paste(i,(700*(k%3),700*(k//3))) for k,i in enumerate(a)];s.save('J6.png')"
