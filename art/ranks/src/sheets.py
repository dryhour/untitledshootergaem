import re,sys
R=sys.argv[1]
N=[f'{k}{d}' for k in('Copper','Bronze','Silver','Gold','Platinum','Diamond') for d in(3,2,1)]+['Vanguard','SpecialOperator','EliteOperator','Unranked']
def body(n):
    s=open(f'{R}/{n}.svg').read()
    s,c=re.subn(r'<circle id="[^"]*Glow[^"]*"[^>]*/>','',s,count=1); assert c==1,n
    return s
for i,part in enumerate((N[:12],N[12:])):
    h=''
    for n in part:
        s=body(n); s=re.sub(r'width="[\d.]+" height="[\d.]+" viewBox="[^"]*"','width="256" height="341" viewBox="-144 -191 288 383.6"',s,count=1); h+=s
    open(f's{i}.html','w').write(f'<body style="margin:0;background:transparent;width:1024px;font-size:0">{h}</body>')
