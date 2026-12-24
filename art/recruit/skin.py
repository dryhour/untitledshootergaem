"""Paints the Recruit's skin on the man's own skin sheet: fair, clean shaven, brown brows and buzzed brown hair. tex/Skin_Color.png, tex/Skin_Mask.png (red: hair), tex/Recruit_Eye.png"""
import bpy,os,math,numpy as np; H=os.path.dirname(os.path.abspath(__file__)); CT=H+"/../character/textures/PlayerBase_"; EX,EY,EZ=.1062,-.4197,5.8784; K=3.483333
def ss(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def G(d,s): return np.exp(-(d/s)**2)
def mix(c,to,m): m=np.asarray(m)[...,None]; return c*(1-m)+np.array(to)*m
def noise(p,size,seed=0):
    q=p/size+seed*17.3; i=np.floor(q).astype(np.int64); f=q-i; f=f*f*(3-2*f); r=0
    for k in range(8):
        o=np.array([k&1,k>>1&1,k>>2&1]); n=i+o; h=(n[:,0]*73856093)^(n[:,1]*19349663)^(n[:,2]*83492791)^(seed*2654435761); h=(h^(h>>13))*1274126177; h=((h^(h>>16))&0xffff)/65535.; r=r+h*np.prod(np.where(o,f,1-f),axis=1)
    return r*2-1
def load(p): i=bpy.data.images.load(p); w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); bpy.data.images.remove(i); return a.reshape(h,w,4)[...,:3]
def save(p,img):
    h,w=img.shape[:2]; a=np.ones((h,w,4),np.float32); a[...,:3]=np.clip(img,0,1); i=bpy.data.images.new("s",w,h); i.pixels.foreach_set(a.ravel()); i.filepath_raw=p; i.file_format="PNG"; i.save(); bpy.data.images.remove(i)
def paint(objs,W=2048):
    pos=np.zeros((W,W,3)); mk=np.zeros((W,W),bool)
    for o in objs:
        me=o.data; me.calc_loop_triangles(); uv=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,2)*W-.5; co=np.array([v.co[:] for v in me.vertices])
        for t in me.loop_triangles:
            a,b,c=uv[list(t.loops)]; x0,y0=np.maximum(np.floor(np.minimum(np.minimum(a,b),c)).astype(int)-1,0); x1,y1=np.minimum(np.ceil(np.maximum(np.maximum(a,b),c)).astype(int)+1,W-1); d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
            if abs(d)<1e-9: continue
            X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); u=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/d; v=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/d; m=(u>=-.06)&(v>=-.06)&(u+v<=1.06)
            if m.any(): V=co[list(t.vertices)]; r=Y[m],X[m]; pos[r]=V[0]+(V[1]-V[0])*u[m][:,None]+(V[2]-V[0])*v[m][:,None]; mk[r]=True
    P=pos[mk]; x,y,z=P.T; ax=np.abs(x); old=load(CT+"Skin_Color.png"); j,i=np.where(mk); f=W/old.shape[0]; fy=np.clip((j+.5)/f-.5,0,old.shape[0]-1.001); fx=np.clip((i+.5)/f-.5,0,old.shape[1]-1.001); a,b=fy.astype(int),fx.astype(int); u,v=(fy-a)[:,None],(fx-b)[:,None]; O=(old[a,b]*(1-v)+old[a,b+1]*v)*(1-u)+(old[a+1,b]*(1-v)+old[a+1,b+1]*v)*u
    HD=z>4.6; FACE=HD&(y<-.20); O=np.clip(O*np.array((1.135,1.185,1.235)),0,1)
    n1,n2,n3=noise(P,.105,1),noise(P,.032,2),noise(P,.0105,3); n4=noise(P,.0050,4); C=np.tile(np.array((.780,.594,.490)),(len(P),1)); C*=(1+.026*n1+.020*n2+.016*n3+.012*n4)[:,None]; C[:,0]+=.010*n1
    RED=(.80,.47,.41); ear=ss(ax,.268,.292)*(np.abs(z-5.83)<.17)*(y>-.25)
    C=mix(C,RED,FACE*.30*G(np.hypot(ax-.155,(z-5.735)*1.1),.085)*(.8+.4*n2)); C=mix(C,RED,FACE*.30*G(np.sqrt(x**2+((y+.60)*.8)**2+(z-5.735)**2),.052)); C=mix(C,RED,ear*.34); C=mix(C,RED,FACE*.12*G(np.hypot(x,z-5.49),.07)); C=mix(C,(.80,.64,.53),FACE*.25*ss(z,5.96,6.04)); C=mix(C,(.69,.49,.44),FACE*.26*G(np.hypot(ax-EX,(z-EZ+.050)*1.6),.050)); C=mix(C,(.84,.67,.57),FACE*.30*G(np.hypot(x*1.6,(z-5.81)*.5),.030))
    fr=ss(noise(P,.0135,31),.60,.80)*ss(noise(P,.06,32),-.2,.5); C=mix(C,(.63,.42,.32),FACE*fr*.16*G(np.hypot(ax-.12,(z-5.745)*1.4),.12))      # a few faint freckles
    # the man's own mouth, lids and nostrils, on fairer skin
    keep=FACE*np.maximum(np.maximum(1-ss(np.hypot((ax-EX)/.082,(z-EZ-.002)/.043),.70,1.12),1-ss(np.hypot(ax/.110,(z-5.617)/.052),.72,1.02)),1-ss(np.hypot((ax-.030)/.044,(z-5.702)/.024),.5,1.1)); C=C*(1-keep[:,None])+O*keep[:,None]
    lip=FACE*(1-ss(np.hypot(ax/.086,(z-5.617)/np.where(z>5.617,.034*(1-.25*np.exp(-(x/.012)**2)),.041)),.80,1.04)); C=mix(C,(.700,.415,.365),lip*.42)
    C=mix(C,(.56,.36,.29),FACE*.34*G(z-(EZ+.040-9*(ax-EX-.006)**2),.0052)*ss(ax,.052,.075)*(1-ss(ax,.150,.172)))      # the fold over the eye
    # brows, every hair drawn: flatter and heavier than the man's
    rng=np.random.default_rng(11); PX=.00034; BW,BH=700,420; bx,bz=EX-.105,EZ+.010; br=np.zeros((BH,BW)); s0,s1=EX-.066,EX+.088; cen=lambda u:EZ+.0580+.0150*np.sin(np.clip(u,0,1)*2.35)-.0110*u
    for _ in range(560):
        u=rng.random()**.95; w=.0112*(1-.62*u)*(.50+.50*min(u/.22,1)); s=rng.uniform(-1,1); X0=s0+(s1-s0)*u; Z0=cen(u)+s*w; an=math.radians(np.interp(u,[0,.15,.5,1],[74,42,16,-16])-s*15+rng.normal(0,8)); le=rng.uniform(.014,.025)*(1-.32*u)
        for t in np.linspace(0,1,34):
            a2=an-.35*t*np.sign(s+.2); I,J=int((X0+math.cos(a2)*le*(t-.35)-bx)/PX),int((Z0+math.sin(a2)*le*(t-.35)-bz)/PX); r=1.3*(1-.6*t)+.4
            if 2<=J<BH-3 and 2<=I<BW-3: q=np.arange(-2,3); br[J-2:J+3,I-2:I+3]=np.maximum(br[J-2:J+3,I-2:I+3],np.exp(-(q[:,None]**2+q[None]**2)/(r*r))*(.62+.38*(1-t)))
    I=np.clip(((ax-bx)/PX).astype(int),0,BW-1); J=np.clip(((z-bz)/PX).astype(int),0,BH-1); bh=br[J,I]*FACE*(y<-.25); u=np.clip((ax-s0)/(s1-s0),0,1); C=mix(C,(.46,.33,.25),.36*FACE*G(z-cen(u),.0130)*ss(ax,s0-.006,s0+.016)*(1-ss(ax,s1-.022,s1+.003))); C=mix(C,(.250,.170,.118),bh*.80)
    # hair: buzzed, thinnest at the bottom
    yc=-.125; th=np.arctan2(ax,-(y-yc)); hl=np.interp(th,[0,.45,.75,.95,1.10,1.24,1.36,1.52,1.72,1.95,2.3,2.7,3.15],[6.12,6.12,6.09,6.02,5.97,5.90,5.835,5.835,5.95,5.80,5.70,5.655,5.645])
    d=z-hl+.010*n2+.006*n3; earm=ss(ax,.283,.298)*(np.abs(z-5.83)<.125)*(np.abs(y+.02)<.14); on=HD*(1-earm)*(z>5.60)*(1-FACE*ss(-y,.34,.38)); st=noise(np.stack([x,y,z*.35],1),.0062,21)*.6+noise(np.stack([x,y,z*.5],1),.0125,22)*.4; dens=on*ss(d,-.012,.024)*(.42+.50*ss(d,.0,.16)); hair=np.clip(dens*(1+.42*st),0,1)
    C=mix(C,np.array((.240,.172,.126)),hair)
    img=np.zeros((W,W,3)); img[mk]=C; M=np.zeros((W,W,3)); M[mk]=np.stack([np.clip(hair*(.5+.5*st)+bh*.6,0,1),np.clip(dens+bh,0,1),keep],1)
    for _ in range(12):      # past the edges of the sheet's islands
        s=np.zeros_like(img); q=np.zeros_like(img); n=np.zeros((W,W))
        for dy,dx in((0,1),(0,-1),(1,0),(-1,0)): r=np.roll(mk,(dy,dx),(0,1)); s+=np.roll(img,(dy,dx),(0,1))*r[...,None]; q+=np.roll(M,(dy,dx),(0,1))*r[...,None]; n+=r
        g=(~mk)&(n>0); img[g]=s[g]/n[g][:,None]; M[g]=q[g]/n[g][:,None]; mk=mk|g
    save(H+"/tex/Skin_Color.png",img); save(H+"/tex/Skin_Mask.png",M)
def eyes():      # the man's, blue-grey instead of brown
    e=load(CT+"Eye_Color.png"); n=e.shape[0]; X,Y=np.meshgrid((np.arange(n)+.5)/n-.5,(np.arange(n)+.5)/n-.5); r=np.hypot(X,Y); lum=e@np.array((.35,.45,.2)); q=np.clip((r-.112)/(.181-.112),0,1)[...,None]; c=lum[...,None]*(np.array((1.55,1.36,1.02))*(1-q)**2+np.array((1.02,1.22,1.27))*(1-(1-q)**2)); m=(1-ss(r,.176,.190))[...,None]*ss(r,.106,.118)[...,None]; save(H+"/tex/Recruit_Eye.png",e*(1-m)+np.clip(c,0,.8)*m)
