import sys;from PIL import Image
O=sys.argv[1]
a=[Image.open(f'{O}/j_{n}.png').convert('RGB') for n in('front','q','side','back')];s=Image.new('RGB',(2400,900));[s.paste(i,(600*k,0)) for k,i in enumerate(a)];s.save(O+'/J1.png')
a=[Image.open(f'{O}/j_{n}.png').convert('RGB') for n in('bust','bustb','face','faces')];s=Image.new('RGB',(1800,1800));[s.paste(i,(900*(k%2),900*(k//2))) for k,i in enumerate(a)];s.save(O+'/J2.png')
