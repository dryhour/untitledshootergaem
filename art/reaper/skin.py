"""Paints the Reaper's skin on the man's own skin sheet: very dark brown, a short moustache and beard, the partings between his locs.
tex/Skin_Color.png, tex/Skin_Mask.png (red: how high hair stands, green: hair), tex/Reaper_Eye.png. Also raster(): where on the body, and
facing which way, every dot of a sheet lies (used to keep the fine mesh's shape in a picture)."""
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
def paint(objs,W,hairline,RT,HC):
    pos,nor,mk=raster(objs,W); save(H+"/tex/N_skin.exr",spread([nor*.5+.5],mk)[0],True)
    P=pos[mk]; x,y,z=P.T; ax=np.abs(x); old=load(CT+"Skin_Color.png"); j,i=np.where(mk); f=W/old.shape[0]; fy=np.clip((j+.5)/f-.5,0,old.shape[0]-1.001); fx=np.clip((i+.5)/f-.5,0,old.shape[1]-1.001); a,b=fy.astype(int),fx.astype(int); u,v=(fy-a)[:,None],(fx-b)[:,None]; O=(old[a,b]*(1-v)+old[a,b+1]*v)*(1-u)+(old[a+1,b]*(1-v)+old[a+1,b+1]*v)*u
    HD=z>4.6; FACE=HD&(y<-.20); n1,n2,n3,n4=noise(P,.105,1),noise(P,.032,2),noise(P,.0105,3),noise(P,.0050,4)
    C=np.tile(np.array((.284,.196,.150)),(len(P),1)); C*=(1+.050*n1+.035*n2+.030*n3+.022*n4)[:,None]; C[:,0]+=.008*n1
    WARM=(.355,.245,.182); DEEP=(.188,.128,.104); RED=(.315,.190,.152)
    C=mix(C,WARM,FACE*.55*G(np.hypot(ax-.175,(z-5.775)*1.5),.075)); C=mix(C,WARM,FACE*.50*G(np.hypot(x*1.7,(z-5.80)*.55),.036)); C=mix(C,WARM,FACE*.38*ss(z,5.965,6.03)*G(ax,.17)); C=mix(C,WARM,FACE*.25*G(np.hypot(x,z-5.50),.05))      # where light always falls
    C=mix(C,RED,FACE*.18*G(np.hypot(ax-.155,(z-5.735)*1.1),.085)); C=mix(C,DEEP,FACE*.65*G(np.hypot((ax-EX)*.9,(z-EZ+.044)*1.7),.046)); C=mix(C,DEEP,FACE*.50*G(np.hypot((ax-EX)*.8,(z-EZ-.045)*1.8),.045)); C=mix(C,DEEP,FACE*.35*G(np.hypot(ax-.20,z-5.66),.06)); C=mix(C,DEEP,HD*.25*(z<5.45))      # tired: dark round the eyes, thin cheeks
    line=lambda d,s,m,k: mix(C,(.17,.10,.075),FACE*k*G(d,s)*m)
    C=line(z-(EZ-.060+.8*(ax-.100)**2*4-.10*(ax-.07)),.0040,ss(ax,.055,.075)*(1-ss(ax,.135,.165)),.55); C=line((ax-.098)-(5.735-z)*.42,.0050,ss(z,5.640,5.665)*(1-ss(z,5.715,5.745)),.42); C=line(ax-.022-.06*(z-5.94)*1,.0032,ss(z,5.915,5.930)*(1-ss(z,5.955,5.975)),.40); 
    for k,zz in enumerate((5.995,6.028)): C=line(z-zz-.006*np.sin(ax*22+k),.0032,1-ss(ax,.10,.16),.26)
    for q in range(3): C=line(z-(EZ+.004+(ax-.185)*(.35*(q-1)))-(q-1)*.010,.0024,ss(ax,.178,.186)*(1-ss(ax,.200,.215)),.30)      # crow's feet
    # the man's own mouth, lids and nostrils: only how light and dark they are
    keep=FACE*np.maximum(np.maximum(1-ss(np.hypot((ax-EX)/.082,(z-EZ-.002)/.043),.70,1.12),1-ss(np.hypot(ax/.110,(z-5.617)/.052),.72,1.02)),1-ss(np.hypot((ax-.040)/.050,(z-5.702)/.024),.5,1.1)); lum=np.clip(O@np.array((.35,.45,.2))/.56,0,1.25)[:,None]; C=C*(1-keep[:,None])+C*lum**1.1*keep[:,None]
    mouth=np.hypot(ax/.092,(z-5.617)/np.where(z>5.617,.040*(1-.25*np.exp(-(x/.012)**2)),.047)); lip=FACE*(1-ss(mouth,.80,1.04)); C=mix(C,np.array((.255,.142,.120)),lip*.80*(z>=5.617)); C=mix(C,np.array((.355,.205,.178)),lip*.72*(z<5.617)); C=mix(C,(.07,.035,.03),FACE*G(z-5.617,.0035)*(1-ss(ax,.080,.095))*.9)
    C=mix(C,(.045,.028,.022),FACE*.85*ss(1-np.hypot((ax-EX)/.056,(z-EZ-.001)/.030),-.04,.05)*0)
    # brows, every hair drawn: heavy, low and flat
    rng=np.random.default_rng(11); PX=.00034; BW,BH=700,420; bx,bz=EX-.105,EZ+.005; br=np.zeros((BH,BW)); s0,s1=EX-.070,EX+.090; cen=lambda u:EZ+.0545+.0120*np.sin(np.clip(u,0,1)*2.2)-.0120*u
    for _ in range(700):
        u=rng.random()**.95; w=.0125*(1-.60*u)*(.50+.50*min(u/.22,1)); s=rng.uniform(-1,1); X0=s0+(s1-s0)*u; Z0=cen(u)+s*w; an=math.radians(np.interp(u,[0,.15,.5,1],[74,42,14,-20])-s*15+rng.normal(0,10)); le=rng.uniform(.012,.021)*(1-.30*u)
        for t in np.linspace(0,1,30):
            a2=an-.35*t*np.sign(s+.2); I,J=int((X0+math.cos(a2)*le*(t-.35)-bx)/PX),int((Z0+math.sin(a2)*le*(t-.35)-bz)/PX); r=1.4*(1-.6*t)+.4
            if 2<=J<BH-3 and 2<=I<BW-3: q=np.arange(-2,3); br[J-2:J+3,I-2:I+3]=np.maximum(br[J-2:J+3,I-2:I+3],np.exp(-(q[:,None]**2+q[None]**2)/(r*r))*(.62+.38*(1-t)))
    I=np.clip(((ax-bx)/PX).astype(int),0,BW-1); J=np.clip(((z-bz)/PX).astype(int),0,BH-1); bh=br[J,I]*FACE*(y<-.25); INK=np.array((.052,.038,.032)); C=mix(C,INK,bh*.88)
    # moustache and beard: short and tight
    r=np.degrees(np.arctan2(ax,-(y+.12))); st=noise(P,.0062,21)*.6+noise(P,.0032,22)*.5; nz=.006*n3+.008*n2
    top=np.interp(r,[0,10,16,24,34,46,58,66,72,80,90],[5.665,5.668,5.655,5.625,5.615,5.625,5.655,5.710,5.80,5.95,6.0]); low=np.interp(-y,[.10,.20,.26,.32,.38,.44],[5.56,5.515,5.480,5.430,5.375,5.330]); bm=ss(top-z+nz,-.012,.016)*ss(z-low+nz,-.020,.030)*ss(-y,.10,.15)
    gap=ss(np.hypot(ax/.100,(z-5.617)/np.where(z>5.617,.047,.054))+nz*2,.98,1.10); soul=1-.62*ss(ax,.010,.040)*(1-ss(ax,.050,.092))*ss(z,5.505,5.550)*(1-ss(z,5.560,5.590)); phil=1-.45*G(ax,.010)*(z>5.64); sparse=.78+.22*G(np.hypot(ax*.6,z-5.50),.09); bd=HD*(y<-.09)*bm*gap*soul*phil*sparse; beard=np.clip(bd*(1.02+.75*st),0,1); C=mix(C,INK,beard*.90)
    # the scalp: each loc's own square of hair, combed to its root, and the bare lines between them
    az=np.arctan2(ax,-(y+.125)); d=z-hairline(az)+.007*n2+.004*n3; earm=ss(ax,.275,.290)*(np.abs(z-5.83)<.125)*(np.abs(y+.02)<.14); on=HD*(1-earm)*(z>5.60); hair=on*ss(d,-.006,.014)
    R=np.array([q[0][:] for q in RT]); D=np.linalg.norm(P[:,None]-R[None],axis=2); o_=np.argsort(D,axis=1)[:,:2]; d1,d2=np.take_along_axis(D,o_,1).T; way=np.linalg.norm(R[o_[:,0]]-R[o_[:,1]],axis=1); e=(d2**2-d1**2)/(2*np.maximum(way,1e-6)); part=1-ss(e+.0030*n3,.0045,.0095)
    vec=P-R[o_[:,0]]; k=np.arctan2(vec@np.array((.6,.2,.77)),vec@np.array((.77,-.1,-.63))); comb=np.sin(k*46+n2*3)*.5+noise(P,.006,31)*.6; sc=hair*(1-part*.92); edgef=1-ss(d,.0,.05); C=mix(C,INK*1.05,np.clip(sc*(.93-.10*edgef+.16*comb),0,1)); fade=on*(1-hair)*ss(d,-.075,.0)*(ax>.12); C=mix(C,INK*1.5,np.clip(fade*(.42+.5*st),0,.8))
    # hands: lighter palms, dark knuckles, dust in the lines
    HA=~HD; img=np.zeros((W,W,3)); N=nor[mk]
    if HA.any(): s=np.sign(x); palm=ss(-(N[:,0]*s),.25,.75)*HA; C=mix(C,(.46,.310,.232),palm*.62*(1+.2*n2)); C=mix(C,(.33,.25,.19),HA*.22*ss(n1*.6+n2,.1,.9)); C=mix(C,DEEP,HA*.35*ss(n2+n3*.6,.25,.9))
    dust=FACE*.12*ss(n1+n2*.7,.35,1.1)*(1-beard); C=mix(C,(.42,.33,.25),dust); img[mk]=C; M=np.zeros((W,W,3)); M[mk]=np.stack([np.clip(beard*.55*(.6+.6*st)+bh*.5+sc*(.55+.35*comb),0,1),np.clip(np.maximum(np.maximum(bd,sc),bh),0,1),keep],1)
    spread([img,M],mk); save(H+"/tex/Skin_Color.png",img); save(H+"/tex/Skin_Mask.png",M)
def eyes():      # the man's brown, darker; tired whites
    e=load(CT+"Eye_Color.png"); n=e.shape[0]; X,Y=np.meshgrid((np.arange(n)+.5)/n-.5,(np.arange(n)+.5)/n-.5); r=np.hypot(X,Y); lum=(e@np.array((.35,.45,.2)))[...,None]; m=(1-ss(r,.176,.190))[...,None]; iris=np.clip(lum*np.array((.62,.36,.22))*1.15,0,1); white=e*np.array((.80,.735,.655)); save(H+"/tex/Reaper_Eye.png",white*(1-m)+iris*m)
