"""The four-gun picture sheets: python3 four_sheet.py, after shot.py has put left/right pictures into S."""
from PIL import Image,ImageDraw,ImageFont
S='/private/tmp/claude-501/s/262896639972/scratchpad/pic/'; F=lambda n:ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc',n); G=[('kalash','Kalash-200',5899),('mp5','MP-5',5494),('e22','E22',5146),('awper','AWPer with its scope',5928)]
def fit(k,side,kind):
    p=f'data/photos/{k}_{side}.jpg' if kind=='old' else f'{S}{k}/{side}'+('_wrap' if kind=='wrap' else '')+'.png'; im=Image.open(p).convert('RGB'); im=im.resize((900,int(im.height*900/im.width))); h=im.height; H=430
    c=Image.new('RGB',(900,H),im.getpixel((3,3))); c.paste(im,(0,(H-h)//2)); return c
for name,kinds in (('four_old_new',('old','new')),('four_wrap_test',('wrap',))):
    o=Image.new('RGB',(1800,(430*len(kinds)+44)*4),(236,238,240)); d=ImageDraw.Draw(o); y=0
    for k,n,t in G:
        d.text((20,y+7),n+(': old above, new below' if len(kinds)>1 else '')+f'  ({t:,} triangles)',fill=(20,24,30),font=F(27)); y+=44
        for q in kinds:
            for c,side in enumerate(('left','right')): o.paste(fit(k,side,q),(c*900,y))
            y+=430
    o.save(f'previews/{name}.jpg',quality=86)
