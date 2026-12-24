# Lit pictures of him, painted, on two sheets:  sheet.sh outdir
cd "$(dirname "$0")"; ./one.sh recruit.blend shots.py $1; cd $1; python3 -c "
from PIL import Image
a=[Image.open(f's_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save('J3.png')
a=[Image.open(f's_{n}.png').convert('RGB').resize((1000,900)) for n in('bust','face','side2','legs')];s=Image.new('RGB',(2000,1800));[s.paste(i,(1000*(k%2),900*(k//2))) for k,i in enumerate(a)];s.save('J4.png')"
