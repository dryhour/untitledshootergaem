"""Paints Ghost's skin: warm dark brown, clean shaven, close curls with a sharp hairline and a fade. The head and hands on the man's own skin sheet
(tex/Skin_*.png), the bare arms on one of their own (tex/Arm_*.png), by the same rule for every point, so that they meet unseen.
*_Mask.png: red how high it stands, green hair, blue glove. tex/Ghost_Eye.png. The helpers are the Reaper's."""
import bpy,os,math,numpy as np; H=os.path.dirname(os.path.abspath(__file__)); CT=H+"/../character/textures/PlayerBase_"; EX,EY,EZ=.1062,-.4197,5.8784
def ss(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def G(d,s): return np.exp(-(d/s)**2)
def mix(c,to,m): m=np.asarray(m)[...,None]; return c*(1-m)+np.array(to)*m
def noise(p,size,seed=0):
    q=p/size+seed*17.3; i=np.floor(q).astype(np.int64); f=q-i; f=f*f*(3-2*f); r=0
    for k in range(8):
        o=np.array([k&1,k>>1&1,k>>2&1]); n=i+o; h=(n[:,0]*73856093)^(n[:,1]*19349663)^(n[:,2]*83492791)^(seed*2654435761); h=(h^(h>>13))*1274126177; h=((h^(h>>16))&0xffff)/65535.; r=r+h*np.prod(np.where(o,f,1-f),axis=1)
    return r*2-1
def load(p): i=bpy.data.images.load(p); w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); bpy.data.images.remove(i); return a.reshape(h,w,4)[...,:3]
def save(p,img,deep=False):
    h,w=img.shape[:2]; a=np.ones((h,w,4),np.float32); a[...,:3]=np.clip(img,0,1); i=bpy.data.images.new("s",w,h,float_buffer=deep); 
    if deep: i.colorspace_settings.name="Non-Color"
    i.pixels.foreach_set(a.ravel()); i.filepath_raw=p; i.file_format="OPEN_EXR" if deep else "PNG"; i.save(); bpy.data.images.remove(i)
def raster(objs,W,layer=0):
    """-> where (W,W,3), which way it faces (W,W,3), which dots are covered"""
    pos=np.zeros((W,W,3)); nor=np.zeros((W,W,3)); mk=np.zeros((W,W),bool)
    for o in objs:
        me=o.data; me.calc_loop_triangles(); uv=np.empty(len(me.loops)*2); me.uv_layers[layer].data.foreach_get("uv",uv); uv=uv.reshape(-1,2)*W-.5; co=np.array([v.co[:] for v in me.vertices]); vn=np.array([v.normal[:] for v in me.vertices])
        for t in me.loop_triangles:
            a,b,c=uv[list(t.loops)]; x0,y0=np.maximum(np.floor(np.minimum(np.minimum(a,b),c)).astype(int)-1,0); x1,y1=np.minimum(np.ceil(np.maximum(np.maximum(a,b),c)).astype(int)+1,W-1); d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
            if abs(d)<1e-9 or x1<x0 or y1<y0: continue
            X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); u=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/d; v=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/d; m=(u>=-.06)&(v>=-.06)&(u+v<=1.06)
            if m.any(): I=list(t.vertices); r=Y[m],X[m]; w=np.stack([1-u[m]-v[m],u[m],v[m]],1); pos[r]=w@co[I]; nor[r]=w@vn[I]; mk[r]=True
    nor/=np.maximum(np.linalg.norm(nor,axis=2,keepdims=True),1e-9); return pos,nor,mk
def spread(L,mk,n=14):
    """past the edges of the sheet's islands"""
    for _ in range(n):
        S=[np.zeros_like(i) for i in L]; k=np.zeros(mk.shape)
        for dy,dx in((0,1),(0,-1),(1,0),(-1,0)):
            r=np.roll(mk,(dy,dx),(0,1)); k+=r
            for s,i in zip(S,L): s+=np.roll(i,(dy,dx),(0,1))*r[...,None]
        g=(~mk)&(k>0)
        for s,i in zip(S,L): i[g]=s[g]/k[g][:,None]
        mk=mk|g
    return L
def cells(P,size,seed=0):
    """-> distance to the nearest of scattered points (0..1), and a number of its own for each"""
    q=P/size; i=np.floor(q).astype(np.int64); best=np.full(len(P),9.); ident=np.zeros(len(P))
    for dx in(-1,0,1):
        for dy in(-1,0,1):
            for dz in(-1,0,1):
                n=i+np.array([dx,dy,dz]); h=(n[:,0]*73856093)^(n[:,1]*19349663)^(n[:,2]*83492791)^(seed*2654435761); r=[]
                for k in range(3): h=(h^(h>>13))*1274126177; h=h^(h>>16); r.append((h&0xffff)/65535.)
                d=np.linalg.norm(q-(n+np.stack(r,1)),axis=1); m=d<best; best[m]=d[m]; ident[m]=r[0][m]
    return best,ident
def paint(objs,out,hairline,W=2048):
    pos,nor,mk=raster(objs,W); P=pos[mk]; N=nor[mk]; x,y,z=P.T; ax=np.abs(x); HEADS=out=="Skin"
    if HEADS: old=load(CT+"Skin_Color.png"); j,i=np.where(mk); f=W/old.shape[0]; fy=np.clip((j+.5)/f-.5,0,old.shape[0]-1.001); fx=np.clip((i+.5)/f-.5,0,old.shape[1]-1.001); a,b=fy.astype(int),fx.astype(int); u,v=(fy-a)[:,None],(fx-b)[:,None]; O=(old[a,b]*(1-v)+old[a,b+1]*v)*(1-u)+(old[a+1,b]*(1-v)+old[a+1,b+1]*v)*u
    HD=(z>4.6)*(ax<.45)*HEADS>0; FACE=HD&(y<-.20)&(z>5.40); n1,n2,n3,n4=noise(P,.105,1),noise(P,.032,2),noise(P,.0105,3),noise(P,.0050,4)
    C=np.tile(np.array((.392,.264,.194)),(len(P),1)); C*=(1+.034*n1+.022*n2+.020*n3+.016*n4)[:,None]; C[:,0]+=.007*n1
    WARM=(.468,.322,.238); DEEP=(.268,.176,.134); RED=(.415,.244,.190)
    # the body: darker in the folds and at the elbows, warmer where the light falls
    s=np.sign(x); el=G(np.sqrt((ax-1.0)**2+(y-.13)**2+(z-4.03)**2),.10)*(~HD); C=mix(C,DEEP,el*.45); C=mix(C,WARM,(~HD)*.22*np.clip(N[:,2],0,1)); C=mix(C,WARM,(~HD)*(z<4.0)*.28*ss(-(N[:,0]*s),.2,.8))
    C=mix(C,WARM,FACE*.55*G(np.hypot(ax-.175,(z-5.775)*1.5),.075)); C=mix(C,WARM,FACE*.50*G(np.hypot(x*1.7,(z-5.80)*.55),.036)); C=mix(C,WARM,FACE*.40*ss(z,5.955,6.02)*G(ax,.17)); C=mix(C,WARM,FACE*.25*G(np.hypot(x,z-5.50),.05))
    C=mix(C,RED,FACE*.20*G(np.hypot(ax-.155,(z-5.735)*1.1),.085)); C=mix(C,DEEP,FACE*.34*G(np.hypot((ax-EX)*.9,(z-EZ+.046)*1.8),.042)); C=mix(C,DEEP,FACE*.34*G(np.hypot((ax-EX)*.8,(z-EZ-.045)*1.8),.045)); C=mix(C,DEEP,HD*.22*(z<5.45)*(y<-.05)*ss(z,5.28,5.38))
    beard=np.zeros(len(P)); bh=np.zeros(len(P)); M=np.zeros((len(P),3))
    if HEADS:
        shade=FACE*(ss(-y,.18,.30))*(G(np.hypot(ax*.55,z-5.50),.075)*.8+G(np.hypot(ax*.6,(z-5.668)*1.4),.030)*.6)*(1-ss(z,5.70,5.75)); C=mix(C,(.27,.190,.150),shade*.22*(1+.5*n4))      # shaven, not bald
        keep=FACE*np.maximum(np.maximum(1-ss(np.hypot((ax-EX)/.082,(z-EZ-.002)/.043),.70,1.12),1-ss(np.hypot(ax/.110,(z-5.617)/.052),.72,1.02)),1-ss(np.hypot((ax-.036)/.048,(z-5.702)/.024),.5,1.1)); lum=np.clip(O@np.array((.35,.45,.2))/.56,0,1.25)[:,None]; C=C*(1-keep[:,None])+C*lum*keep[:,None]
        mouth=np.hypot(ax/.090,(z-5.617)/np.where(z>5.617,.038*(1-.25*np.exp(-(x/.012)**2)),.045)); lip=FACE*(1-ss(mouth,.80,1.04)); C=mix(C,np.array((.330,.190,.163)),lip*.80*(z>=5.617)); C=mix(C,np.array((.450,.275,.243)),lip*.75*(z<5.617)); C=mix(C,(.10,.05,.045),FACE*G(z-5.617,.0032)*(1-ss(ax,.075,.092))*.85)
        rng=np.random.default_rng(23); PX=.00034; BW,BH=700,420; bx,bz=EX-.105,EZ+.005; br=np.zeros((BH,BW)); s0,s1=EX-.062,EX+.088; cen=lambda u:EZ+.0560+.0165*np.sin(np.clip(u,0,1)*2.3)-.0110*u      # brows
        for _ in range(620):
            u=rng.random()**.95; w=.0100*(1-.62*u)*(.50+.50*min(u/.22,1)); q=rng.uniform(-1,1); X0=s0+(s1-s0)*u; Z0=cen(u)+q*w; an=math.radians(np.interp(u,[0,.15,.5,1],[74,42,16,-18])-q*15+rng.normal(0,8)); le=rng.uniform(.011,.019)*(1-.30*u)
            for t in np.linspace(0,1,30):
                a2=an-.35*t*np.sign(q+.2); I,J=int((X0+math.cos(a2)*le*(t-.35)-bx)/PX),int((Z0+math.sin(a2)*le*(t-.35)-bz)/PX); r=1.4*(1-.6*t)+.4
                if 2<=J<BH-3 and 2<=I<BW-3: e=np.arange(-2,3); br[J-2:J+3,I-2:I+3]=np.maximum(br[J-2:J+3,I-2:I+3],np.exp(-(e[:,None]**2+e[None]**2)/(r*r))*(.62+.38*(1-t)))
        I=np.clip(((ax-bx)/PX).astype(int),0,BW-1); J=np.clip(((z-bz)/PX).astype(int),0,BH-1); bh=br[J,I]*FACE*(y<-.25); INK=np.array((.060,.046,.040)); C=mix(C,INK,bh*.86)
        # hair: curls on top, thinning to skin above the ears and the nape
        th=np.arctan2(ax,-(y+.125)); d=z-hairline(th)+.0035*n2+.002*n3; ear=ss(ax,.275,.290)*(np.abs(z-5.83)<.125)*(np.abs(y+.02)<.14); on=HD*(1-ear)*(z>5.60); front=1-ss(th,.70,.86); fade=np.maximum(front*ss(z,5.98,6.05),ss(z+.010*n2,5.655,5.965)**1.1)
        d1,idn=cells(P*np.array((1,1,1.)),.040,5); d2,_=cells(P,.0145,9); curl=np.clip(1-d1*1.15,0,1); fine=np.clip(1-d2,0,1); topz=ss(z,5.93,6.05); body_=topz*(.70*curl+.30*fine)+(1-topz)*(.25*curl+.75*fine)
        edge=ss(d,-.003,.007); cover=np.clip(fade*1.5*(.55+.75*fine*(1-topz)+.55*topz),0,1); hair=on*edge*cover; tone=INK*(.42+2.1*body_**1.5*(.70+.6*idn))[:,None]; C=C*(1-hair[:,None]*.96)+tone*hair[:,None]*.96
        M[:,0]=np.clip(hair*(.25+.75*body_)*(.35+.65*topz)+bh*.35,0,1); M[:,1]=np.clip(np.maximum(hair,bh),0,1)
        HA=z<3.6; palm=ss(-(N[:,0]*s),.25,.75)*HA; C=mix(C,(.55,.385,.295),palm*.60*(1+.2*n2)); C=mix(C,DEEP,HA*.25*ss(n2+n3*.6,.25,.9))
    img=np.zeros((W,W,3)); img[mk]=C; m_=np.zeros((W,W,3)); m_[mk]=M
    spread([img,m_],mk); save(H+f"/tex/{out}_Color.png",img); save(H+f"/tex/{out}_Mask.png",m_)
def eyes():      # brown, clear whites
    e=load(CT+"Eye_Color.png"); n=e.shape[0]; X,Y=np.meshgrid((np.arange(n)+.5)/n-.5,(np.arange(n)+.5)/n-.5); r=np.hypot(X,Y); lum=(e@np.array((.35,.45,.2)))[...,None]; m=(1-ss(r,.176,.190))[...,None]; iris=np.clip(lum*np.array((.72,.40,.22))*1.2,0,1); white=e*np.array((.88,.835,.775)); save(H+"/tex/Ghost_Eye.png",white*(1-m)+iris*m)
