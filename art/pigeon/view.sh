# quick look: gaps round the face, and four painted pictures
cd "$(dirname "$0")"; O=$OUT; mkdir -p $O; rm -f $O/n_*.png $O/s_*.png; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b pigeon.blend --factory-startup"
($B -t 1 --python near.py -- $O & $B -t 2 --python shots.py -- $O front bust face back & wait) 2>&1 | grep -E "Error|line [0-9]"
cd $O; python3 -c "
from PIL import Image
s=Image.new('RGB',(2400,1500))
for k in range(6): s.paste(Image.open(f'n_{k}.png').convert('RGB').resize((400,400)),(400*k,0))
for k,n in enumerate(('front','back')): s.paste(Image.open(f's_{n}.png').convert('RGB').resize((500,750)),(500*k,400))
s.paste(Image.open('s_face.png').convert('RGB').resize((1237,1100)),(1100,400)); s.save('z.png')"
