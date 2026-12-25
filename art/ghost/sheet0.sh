cd $1; python3 -c "
from PIL import Image
s=Image.new('RGB',(2400,900));[s.paste(Image.open(f'j_{n}.png').convert('RGB'),(600*k,0)) for k,n in enumerate(('front','q','side','back'))];s.save('J1.png')
s=Image.new('RGB',(2100,1400));[s.paste(Image.open(f'j_{n}.png').convert('RGB').resize((700,700)),(700*(k%3),700*(k//3))) for k,n in enumerate(('bust','bustb','face','faces','arm','legs'))];s.save('J2.png')"
