"""Stage 2c: paint the textures (face and hands, eyes, uniform) straight onto the finished meshes. dressed.blend -> dressed.blend + textures/*.png"""
import sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, bmesh, numpy as np, cfg
from mathutils import Vector
from mathutils.bvhtree import BVHTree
F_=cfg.F; rng=np.random.default_rng(7 if F_ else 3); TX=H+"/textures"; os.makedirs(TX,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=H+f"/work/dressed{cfg.T}.blend"); [setattr(m,"name","old") for m in bpy.data.materials]; O={o.name[11:]:o for o in bpy.data.objects if o.type=="MESH"}; ao=bpy.data.objects["Armature"]
D=np.load(H+f"/work/mesh{cfg.T}.npz"); EX,EY,EZ=D["eye"][:3]; FP=D["FP"]; lid=FP[D["lid"]]; lip=FP[D["lip"]]
def ss(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def G(d,s): return np.exp(-(d/s)**2)
def mix(c,to,m): m=np.asarray(m)[...,None]; return c*(1-m)+np.array(to)*m
def noise(p,size,seed=0):
    q=p/size+seed*17.3; i=np.floor(q).astype(np.int64); f=q-i; f=f*f*(3-2*f); r=0
    for k in range(8):
        o=np.array([k&1,k>>1&1,k>>2&1]); n=i+o; h=(n[:,0]*73856093)^(n[:,1]*19349663)^(n[:,2]*83492791)^(seed*2654435761); h=(h^(h>>13))*1274126177; h=((h^(h>>16))&0xffff)/65535.
        r=r+h*np.prod(np.where(o,f,1-f),axis=1)
    return r*2-1
# ------------------------------------------------------------ shade under collar, nose, pockets
dg=bpy.context.evaluated_depsgraph_get(); vs=[];ts=[]
for n,o in O.items():
    if n.startswith("Eye"): continue
    b=len(vs); vs+=[v.co.copy() for v in o.data.vertices]; ts+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]
BV=BVHTree.FromPolygons(vs,ts); k=np.arange(28)+.5; ph=np.arccos(1-k/28*.97); th=math.pi*(1+5**.5)*k; RAY=[Vector((math.cos(t)*math.sin(p),math.sin(t)*math.sin(p),math.cos(p))) for p,t in zip(ph,th)]
def occl(o,R=.16):
    a=np.empty(len(o.data.vertices)); nb=[[] for _ in a]
    for e in o.data.edges: x,y=e.vertices; nb[x].append(y); nb[y].append(x)
    for i,v in enumerate(o.data.vertices):
        q=Vector((0,0,1)).rotation_difference(v.normal); s=0
        for r in RAY:
            h=BV.ray_cast(v.co+v.normal*.0012,q@r,R)
            s+=(1-h[3]/R)*r.z if h[0] else 0
        a[i]=s
    a/=sum(r.z for r in RAY); return .6*a+.4*np.array([a[n].mean() if n else a[i] for i,n in enumerate(nb)])
def raster(o,W,ch):
    """per-pixel position, per-vertex channels, material and metres per pixel for one UV layout"""
    me=o.data; me.calc_loop_triangles(); uv=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,2)*W-.5; co=np.array([v.co[:] for v in me.vertices]); A=np.hstack([co,ch])
    out=np.zeros((W,W,A.shape[1])); mk=np.zeros((W,W),bool); mt=np.zeros((W,W),int); px=np.ones((W,W))
    for t in me.loop_triangles:
        a,b,c=uv[list(t.loops)]; x0,y0=np.floor(np.minimum(np.minimum(a,b),c)).astype(int)-1; x1,y1=np.ceil(np.maximum(np.maximum(a,b),c)).astype(int)+1; x0=max(x0,0);y0=max(y0,0);x1=min(x1,W-1);y1=min(y1,W-1)
        d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(d)<1e-9: continue
        X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); u=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/d; v=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/d
        e=.02; m=(u>=-e)&(v>=-e)&(u+v<=1+e)
        if not m.any(): continue
        V=A[list(t.vertices)]; q=V[0]+(V[1]-V[0])*u[m][:,None]+(V[2]-V[0])*v[m][:,None]; r=Y[m],X[m]; out[r]=q; mk[r]=True; mt[r]=t.material_index; px[r]=math.sqrt(max(t.area*2,1e-12)/abs(d))
    return out,mk,mt,px
def bleed(img,mk,it=10):
    img=img.copy(); mk=mk.copy()
    for _ in range(it):
        s=np.zeros_like(img); n=np.zeros(mk.shape)
        for dy,dx in((0,1),(0,-1),(1,0),(-1,0),(1,1),(-1,-1),(1,-1),(-1,1)): r=np.roll(mk,(dy,dx),(0,1)); s+=np.roll(img,(dy,dx),(0,1))*r[...,None]; n+=r
        g=(~mk)&(n>0); img[g]=s[g]/n[g][:,None]; mk|=g
    return img
def save(name,img):
    h,w=img.shape[:2]; a=np.ones((h,w,4),np.float32); a[...,:3]=np.clip(img,0,1); i=bpy.data.images.new(name,w,h); i.pixels.foreach_set(a.ravel()); p=f"{TX}/{cfg.OUT}_{name}.png"; i.filepath_raw=p; i.file_format="PNG"; i.save(); bpy.data.images.remove(i); return p
def material(name,col,nrm=None,rgh=None,r=.6):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value=r
    def tex(p,nc): t=nt.nodes.new("ShaderNodeTexImage"); t.image=bpy.data.images.load(p); t.image.pack(); t.image.colorspace_settings.name="Non-Color" if nc else "sRGB"; return t
    nt.links.new(tex(col,False).outputs[0],b.inputs["Base Color"])
    if nrm: n=nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tex(nrm,True).outputs[0],n.inputs["Color"]); nt.links.new(n.outputs[0],b.inputs["Normal"])
    if rgh: nt.links.new(tex(rgh,True).outputs[0],b.inputs["Roughness"])
    return m
def one(o,m):
    o.data.materials.clear(); o.data.materials.append(m); o.data.polygons.foreach_set("material_index",[0]*len(o.data.polygons))
# ------------------------------------------------------------ skin
hh=O["HeadHands"]; me=hh.data
bpy.context.view_layer.objects.active=hh; bpy.ops.object.select_all(action="DESELECT"); hh.select_set(True)
if not me.get("face_bigger"):                             # the face gets most of the picture
    uv=me.uv_layers[0].data
    for p in me.polygons:
        k=1.75 if p.center.z>1.4 else 1.
        for l in p.loop_indices: uv[l].uv=uv[l].uv*k
    hl_=[l for p in me.polygons if p.center.z>1.4 for l in p.loop_indices]; fc=[l for l in hl_ if (me.vertices[me.loops[l].vertex_index].co-Vector((0,EY-.012,EZ-.022))).length<.03]
    c_=sum((uv[l].uv for l in fc),Vector((0,0)))/len(fc); R_=max((uv[l].uv-c_).length for l in hl_); K_=.45
    for l in hl_: q=uv[l].uv-c_; r=q.length/R_; uv[l].uv=c_+q*((1+K_)/(r+K_))      # magnify the middle of the face
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.004,rotate=False); bpy.ops.object.mode_set(mode="OBJECT"); me["face_bigger"]=1
FF=D["FF"]; VE=[set() for _ in FP]
for f in FF:
    for k in range(4): a,b=int(f[k]),int(f[(k+1)%4]); VE[a].add(b); VE[b].add(a)
lev=np.full(len(FP),12.); fr=[int(i) for i in D["lip"]]; lev[fr]=0
for k in range(1,12):
    nx=[]
    for a in fr:
        for b in VE[a]:
            if lev[b]>k: lev[b]=k; nx.append(b)
    fr=nx
from mathutils.kdtree import KDTree
KD=KDTree(len(FP)); [KD.insert(p,i) for i,p in enumerate(FP)]; KD.balance()
gi={g.name:g.index for g in hh.vertex_groups}; hw=np.zeros(len(me.vertices)); ll=np.empty(len(me.vertices)); B=ao.data.bones; nail=np.zeros((len(me.vertices),3))+9
for i,v in enumerate(me.vertices):
    q=KD.find_n(v.co,3); w=np.array([1/(d+1e-6) for _,_,d in q]); ll[i]=(w*lev[[j for _,j,_ in q]]).sum()/w.sum()
    hw[i]=1 if v.co.z>1.4 else 0
W=1024; R,mk,_,px=raster(hh,W,np.stack([occl(hh),ll,hw],1)); Q=R[mk]; P=Q[:,:3]; AO,LV,HD=Q[:,3],Q[:,4],Q[:,5]>.5; pm=px[mk]; x,y,z=P.T; ax=np.abs(x)
base_=(.735,.555,.455) if F_ else (.700,.520,.420); C=np.tile(np.array(base_),(len(P),1)); hgt=np.zeros(len(P)); rough=np.full(len(P),.56)
n1,n2,n3=noise(P,.030,1),noise(P,.009,2),noise(P,.0030,3); n4=noise(P,.0013,4); C*=(1+.030*n1+.022*n2+.018*n3)[:,None]; C[:,0]+=.012*n1; C[:,2]-=.010*n2
RED=(.72,.40,.33); FACE=HD&(y<EY+.055); mz=lip[:,2].mean(); my=lip[:,1].min(); mw=np.abs(lip[:,0]).max(); nt=FP[(np.abs(FP[:,0])<.004)&(FP[:,2]<EZ)&(FP[:,2]>mz+.012)]; nt=nt[nt[:,1].argmin()]
C=mix(C,RED,FACE*(.26 if F_ else .20)*G(np.hypot(ax-EX-.012,(z-EZ+.034)*1.1),.024)); C=mix(C,RED,FACE*.24*G(np.linalg.norm(P-nt,axis=1),.015)); C=mix(C,RED,HD*.30*ss(ax,.074,.086)*(np.abs(z-EZ+.01)<.05))
C=mix(C,(.74,.60,.45),FACE*.18*ss(z,EZ+.025,EZ+.05)); C=mix(C,(.60,.41,.36),FACE*.20*G(np.hypot(ax-EX,(z-EZ+.013)*1.5),.015))      # brow tone, under the eyes
# lips
SL=np.concatenate([lip+(np.roll(lip,-1,0)-lip)*k/6 for k in range(6)]); SD=np.full(len(P),1.); I=np.where(FACE&(LV<6))[0]
for c in np.array_split(I,max(1,len(I)//4000)): SD[c]=np.sqrt(((P[c][:,None]-SL[None])**2).sum(2).min(1))
ln=ax/mw; lm=FACE*(1-ss(LV,4.5,5.7)); lc=np.array((.63,.365,.335) if F_ else (.585,.375,.325)); C=mix(C,lc*(1+.05*n2.mean()),lm*(.72 if F_ else .55)); wr=noise(np.stack([x*1.,y*.12,z*.12],1),.0011,9); C*=(1-.055*lm*np.abs(wr))[:,None]; hgt+=lm*wr*.00012; C=mix(C,(.20,.085,.075),FACE*G(SD,.0009)*.85); rough-=.16*lm
# lids, lashes and the wet rim
def pd(L,n=8):
    A=np.concatenate([L+(np.roll(L,-1,0)-L)*k/n for k in range(n)]); return A
LL=pd(lid); LL=LL[LL[:,0]>0] if lid[:,0].mean()>0 else LL*[-1,1,1]; Pm=np.stack([ax,y,z],1); near=FACE&(np.hypot(ax-EX,z-EZ)<.032); d=np.full(len(P),1.); up=np.zeros(len(P)); I=np.where(near)[0]
in_,ou=LL[LL[:,0].argmin()],LL[LL[:,0].argmax()]
for c in np.array_split(I,max(1,len(I)//4000)): t=((Pm[c][:,None]-LL[None])**2).sum(2); j=t.argmin(1); d[c]=np.sqrt(t[np.arange(len(c)),j]); q=LL[j]; up[c]=ss(q[:,2]-(in_[2]+(ou[2]-in_[2])*(q[:,0]-in_[0])/(ou[0]-in_[0])),-.0006,.0012)
C=mix(C,(.50,.33,.27),(FACE*.42*G(d,.0065)*up)); C=mix(C,(.70,.42,.37),FACE*.55*G(d,.0014)*(1-up)); C=mix(C,(.66,.33,.29),FACE*.7*G(np.linalg.norm(Pm-in_,axis=1),.0032))
lash=noise(np.stack([ax,y*.1,z*.25],1),.0009,12); C=mix(C,(.075,.050,.040),np.clip(up*G(d,.0019 if F_ else .0015)*(1.0+.25*lash),0,1)*.95*FACE*ss(np.linalg.norm(Pm-in_,axis=1),.001,.005)); C=mix(C,(.15,.09,.07),(1-up)*G(np.abs(d-.0014),.0008)*.30*FACE*(.6+.4*lash))
# eyebrows: every hair drawn
PX=.00010; BW,BH=620,360; bx0,bz0=EX-.030,EZ+.004; br=np.zeros((BH,BW)); s0,s1=EX-.0175,EX+.0245
def cen(u): return EZ+((.0172+.0088*np.sin(np.clip(u,0,1)*2.05)-.0040*u) if F_ else (.0168+.0066*np.sin(np.clip(u,0,1)*1.95)-.0030*u))
for k in range(430 if F_ else 520):
    u=rng.random()**.92; hw_=(.0024 if F_ else .0036)*(1-.72*u)*(.55+.45*min(u/.12,1)); s=rng.uniform(-1,1); X0=s0+(s1-s0)*u; Z0=cen(u)+s*hw_; an=math.radians(np.interp(u,[0,.15,.5,1],[78,48,20,-14])-s*16+rng.normal(0,8)); le=rng.uniform(.0040,.0072)*(1-.35*u)
    for t in np.linspace(0,1,34):
        a2=an-.35*t*np.sign(s+.2); X1=X0+math.cos(a2)*le*(t-.35); Z1=Z0+math.sin(a2)*le*(t-.35); i,j=int((X1-bx0)/PX),int((Z1-bz0)/PX); r=1.15*(1-.6*t)+.35
        for q in range(-2,3):
            for w in range(-2,3):
                if 0<=j+q<BH and 0<=i+w<BW: br[j+q,i+w]=max(br[j+q,i+w],math.exp(-(q*q+w*w)/(r*r))*(.62+.38*(1-t)))
def samp(M,X,Z):
    i=(X-bx0)/PX; j=(Z-bz0)/PX; m=(i>=0)&(j>=0)&(i<BW-1)&(j<BH-1); o=np.zeros(len(X)); a=i[m].astype(int); b=j[m].astype(int); f=i[m]-a; g=j[m]-b; o[m]=(M[b,a]*(1-f)+M[b,a+1]*f)*(1-g)+(M[b+1,a]*(1-f)+M[b+1,a+1]*f)*g; return o
bh=samp(br,ax,z)*FACE; u=np.clip((ax-s0)/(s1-s0),0,1); bs=FACE*G((z-cen(u)),.0034 if F_ else .0044)*ss(ax,s0-.002,s0+.004)*(1-ss(ax,s1-.006,s1+.001)); C=mix(C,(.27,.18,.135),bs*.36); C=mix(C,(.125,.085,.062),bh*.82); hgt+=bh*.00018; rough+=.12*bh
# hair: shaved scalp and beard shadow, or close-cropped hair
yc=FP[FP[:,2]>EZ+.03][:,1]; yc=(yc.min()+yc.max())/2; th=np.arctan2(ax,-(y-yc)); hl=EZ+np.interp(th,[0,.45,.75,.95,1.12,1.30,1.45,1.75,2.1,2.6,3.15],[.069,.071,.064,.040,.034,-.004,-.012,.020,-.018,-.050,-.056])
ear=ss(ax,.0765,.081)*(np.abs(z-EZ+.008)<.045); sc=HD*ss(z-hl+.0016*n2+.0016*n3,-.0055,.0060)*(1-ear)*(LV>8); fol=noise(P,.0010,21)*.6+noise(P,.0019,22)*.4
C=mix(C,(.150,.105,.080) if F_ else (.36,.29,.26),sc*((.84+.16*fol) if F_ else (.30+.13*fol))); hgt+=sc*fol*(.00022 if F_ else .00004); rough+=sc*(.20 if F_ else -.04)
if not F_:
    jaw=HD*(z<EZ-.020)*(z>EZ-.128)*ss(EZ-.030-np.clip(1-ax/.062,0,1)*.028-z+.003*n2,-.012,.014)*ss(z,EZ-.128,EZ-.100)*(1-ss(y,yc+.005,yc+.030)); jaw=jaw*(1-.65*FACE*G(np.hypot(ax-.034,(z-mz-.004)),.013)); C=mix(C,(.37,.31,.29),jaw*(1-lm)*np.clip(.22+.16*fol,0,1)); hgt+=jaw*(1-lm)*fol*.00004
# hands: nails, knuckles, paler palms
for s,sg in(("_l",1),("_r",-1)):
    h=(~HD)&(x*sg>0); N=np.array(B["hand"+s].matrix_local.col[0].to_3d()); 
    for f in("thumb","index","middle","ring","pinky"):
        b=B[f+"_03"+s]; a=np.array(b.head_local); t=np.array(b.tail_local); Lb=np.linalg.norm(t-a); Y=(t-a)/Lb; Xb=np.array(b.matrix_local.col[0].to_3d()); Zb=np.array(b.matrix_local.col[2].to_3d()); r=P-a; v=r@Y; c1=r@Xb; c2=r@Zb
        w=.0058 if f!="pinky" else .0046; w*=1.25 if f=="thumb" else 1; k=(((c1)/w)**4+((v-Lb*.80)/(Lb*.30))**4); m=h*(1-ss(k,.75,1.15))
        nail_=m; md=np.median(c2[h&(np.abs(v-Lb*.7)<.006)&(np.abs(c1)<.006)]) if (h&(np.abs(v-Lb*.7)<.006)&(np.abs(c1)<.006)).any() else 0
        dorsal=ss(-(c2-md),.0015,.0035); m=m*dorsal; C=mix(C,(.80,.61,.54),m*.75); C=mix(C,(.50,.32,.26),h*dorsal*.35*G(k-1.05,.18)); C=mix(C,(.88,.80,.72),m*ss(v,Lb*1.02,Lb*1.07)*.7); rough-=.22*m
        for q in("_01","_02","_03"): c=np.array(B[f+q+s].head_local); C=mix(C,RED,h*.20*G(np.linalg.norm(P-c,axis=1),.011))
hgt+=(n4*.00005+n3*.00005)*(1-.8*lm)*(1-sc*.5); rough+=.05*n2+.04*n4; rough-=FACE*.08*(G(np.linalg.norm(P-nt,axis=1),.016)+G(np.hypot(ax,z-EZ-.045),.03))
C*=(1-.62*np.clip(AO*1.05-.05,0,1)[:,None]*np.array([.80,1.0,1.06])); C*=1.03
img=np.zeros((W,W,3)); img[mk]=C; save_c=save("Skin_Color",bleed(img,mk))
hm=np.zeros((W,W,1)); hm[mk]=hgt[:,None]; hm=bleed(hm,mk,6)[...,0]; gx=(np.roll(hm,-1,1)-np.roll(hm,1,1))/2; gy=(np.roll(hm,-1,0)-np.roll(hm,1,0))/2; gx/=px; gy/=px; gx[~mk]=0; gy[~mk]=0; n=np.stack([-gx,-gy,np.ones_like(gx)],2); n/=np.linalg.norm(n,axis=2,keepdims=True); save_n=save("Skin_Normal",n*.5+.5)
ri=np.full((W,W,3),.55); ri[mk]=np.clip(rough,.2,.95)[:,None]; save_r=save("Skin_Roughness",bleed(ri,mk)); one(hh,material("M_Skin",save_c,save_n,save_r))
# ------------------------------------------------------------ eyes
E=512; X,Y=np.meshgrid((np.arange(E)+.5)/E-.5,(np.arange(E)+.5)/E-.5); r=np.hypot(X,Y); a=np.arctan2(Y,X); t=np.clip(np.pi*(r/.49)**2,0,np.pi); co=np.array([v.co[:] for v in O["Eye_L"].data.vertices]); RE=np.ptp(co[:,2])/2; IA=.0062/RE; PA=.0024/RE
p=np.stack([np.cos(a)*3,np.sin(a)*3,t*2],2).reshape(-1,3); fib=(noise(np.stack([np.cos(a)*9,np.sin(a)*9,t*3],2).reshape(-1,3),.42,5)*.6+noise(np.stack([np.cos(a)*9,np.sin(a)*9,t*3],2).reshape(-1,3),.2,6)*.4).reshape(E,E)
e=np.tile(np.array((.885,.865,.835)),(E,E,1)); e=mix(e,(.80,.60,.55),.55*ss(t,.75,1.5)); vein=1-np.abs(noise(np.stack([np.cos(a)*4+t,np.sin(a)*4,t*2],2).reshape(-1,3),.33,8)).reshape(E,E); e=mix(e,(.70,.33,.29),ss(vein,.965,.995)*.30*ss(t,IA+.18,1.2))
ir=np.array((.33,.37,.26) if F_ else (.36,.235,.14)); inn=np.array((.47,.36,.20) if F_ else (.50,.33,.17)); q=np.clip((t-PA)/(IA-PA),0,1); c=ir*(1-(1-q[...,None])**1.6)+inn*((1-q[...,None])**1.6); c=c*(1+.38*fib)[...,None]; c*=(1-.72*ss(q,.72,1.0))[...,None]
e=e*(ss(t,IA-.02,IA+.035))[...,None]+c*(1-ss(t,IA-.02,IA+.035))[...,None]; e=mix(e,(.012,.010,.010),1-ss(t,PA-.012,PA+.014)); e*=(1-.16*ss(Y,.0,.22)*(t<1.2))[...,None]*1.0
em=material("M_Eye",save("Eye_Color",e),r=.12); one(O["Eye_L"],em); one(O["Eye_R"],em)
# ------------------------------------------------------------ uniform: one picture shared by all four pieces
SH,TR=np.array((.345,.345,.262)),np.array((.405,.375,.300)); LE,SO,ME=np.array((.195,.160,.135)),np.array((.095,.093,.090)),np.array((.36,.355,.34)); U=1024; img=np.zeros((U,U,3)); rg=np.full((U,U,3),.85); mm=np.zeros((U,U),bool)
QD={"Shirt":(0,.5),"Trousers":(.5,.5),"Boots":(0,0),"Belt":(.5,0)}; CL={"Shirt":[SH],"Trousers":[TR],"Boots":[LE,SO],"Belt":[LE*1.05,ME]}; RG={"Shirt":[.92],"Trousers":[.92],"Boots":[.50,.85],"Belt":[.55,.38]}
for n,(qx,qy) in QD.items():
    o=O[n]; uv=o.data.uv_layers[0].data
    if not o.data.get("atlas"):
        for l in uv: l.uv=(l.uv[0]*.492+qx+.004,l.uv[1]*.492+qy+.004)
        o.data["atlas"]=1
    lap=np.zeros(len(o.data.vertices)); nb=[[] for _ in lap]
    for ed in o.data.edges: a_,b_=ed.vertices; nb[a_].append(b_); nb[b_].append(a_)
    for i,v in enumerate(o.data.vertices): m=sum((o.data.vertices[j].co for j in nb[i]),Vector())/len(nb[i])-v.co; lap[i]=m.dot(v.normal)/max(np.mean([(o.data.vertices[j].co-v.co).length for j in nb[i]]),1e-5)
    R,mk,mt,_=raster(o,U,np.stack([occl(o),lap],1)); Q=R[mk]; P=Q[:,:3]; ma=mt[mk]; c=np.array(CL[n])[ma]; cloth=n in("Shirt","Trousers"); r=np.array(RG[n])[ma]
    v=(.050*noise(P,.060,31)+.035*noise(P,.018,32)+.030*noise(P,.005,33)) if cloth else (.05*noise(P,.02,34)+.05*noise(P,.004,35)); c=c*(1+v)[:,None]
    if cloth: th_=noise(P*np.array([1,1,.06]),.0026,36)*.5+noise(P*np.array([.06,.06,1]),.0026,37)*.5; c=c*(1+.07*th_)[:,None]
    c=c*(1-.55*np.clip(Q[:,3],0,1))[:,None]*(1-np.clip(Q[:,4]*(.9 if cloth else .5),-.10,.22))[:,None]
    if n=="Boots": c=mix(c,(.36,.32,.26),.38*(1-ss(P[:,2],.0,.075))*(.6+.6*noise(P,.012,38)).clip(0,1)); r=r+.12*noise(P,.01,39)
    if n=="Trousers": c=mix(c,(.36,.33,.27),.16*(1-ss(P[:,2],.24,.50)))
    if n=="Belt" : c=c*(1-.25*G(np.minimum(np.abs(P[:,2]-1.028),np.abs(P[:,2]-1.056)),.0010)*(ma==0))[:,None]
    a=np.zeros((U,U,3)); a[mk]=c; b=np.zeros((U,U,3)); b[mk]=np.clip(r,.2,1)[:,None]; img[mk]=a[mk]; rg[mk]=b[mk]; mm|=mk
um=material("M_Uniform",save("Uniform_Color",bleed(img,mm)),None,save("Uniform_Roughness",bleed(rg,mm))); [one(O[n],um) for n in QD]
for m in list(bpy.data.materials):
    if m.users==0: bpy.data.materials.remove(m)
bpy.ops.wm.save_as_mainfile(filepath=H+f"/work/dressed{cfg.T}.blend"); print("painted",cfg.OUT,sorted(m.name for m in bpy.data.materials))
