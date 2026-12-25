# clay pictures: view.sh hi|lo
cd "$(dirname "$0")"; O=${OUT:?set OUT}; nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b work.blend --factory-startup -t 2 --python look.py -- $O $1 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
o=lambda n:Image.open(f'j_{n}.png').convert('RGB')
s=Image.new('RGB',(2400,1700)); [s.paste(o(n),(600*k,0)) for k,n in enumerate(('front','q','side','back'))]; [s.paste(o(n).resize((800,800)),(800*k,900)) for k,n in enumerate(('bust','legs','arm'))]; s.save('V1.png')
s=Image.new('RGB',(1800,1800)); [s.paste(o(n),(900*(k%2),900*(k//2))) for k,n in enumerate(('face','faces','head','wrist'))]; s.save('V2.png')"
