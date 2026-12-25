"""Ghost's face, muscles, tank top, trousers and gear, in studs, over the man of ../recruit/base.py and the arms of skinbase.py. Left side only
where mirrored. The tools are the Ghost's, Jumper's and Ace's."""
import sys,os,math,json,importlib.util as iu; H=os.path.dirname(os.path.abspath(__file__)); AR=os.path.dirname(H)
s_=iu.spec_from_file_location("rshape",AR+"/recruit/shape.py"); R_=iu.module_from_spec(s_); s_.loader.exec_module(R_); J=R_.J; ribbon=R_.ribbon
from kit import *; import kit; import bpy,bmesh,numpy as np; from mathutils.bvhtree import BVHTree
MForm,outward,smooth,ring,pouch,pts_of,let_out,crease,ss,nss=J.MForm,J.outward,J.smooth,J.ring,J.pouch,J.pts_of,J.let_out,J.crease,J.ss,J.nss
X=True; EYE=(.1062,-.4197,5.8784)
def moved(o,f): c=np.array([v.co[:] for v in o.data.vertices]); c+=f(c); o.data.vertices.foreach_set("co",c.ravel()); o.data.update()
# =================================================================================================================== the face: young, broad cheekbones, a strong chin
def face(o):
    def f(c):
        ax=np.abs(c[:,0]); sg=np.sign(c[:,0]); d=np.zeros_like(c); keep=nss(np.sqrt((ax-EYE[0])**2+(c[:,1]-EYE[1])**2+(c[:,2]-EYE[2])**2),.060,.095)
        w=lambda p,s:np.exp(-(((ax-p[0])/s[0])**2+((c[:,1]-p[1])/s[1])**2+((c[:,2]-p[2])/s[2])**2))
        d[:,1]+=.006*w((0,-.49,5.875),(.030,.12,.045)); k=w((.050,-.52,5.725),(.040,.08,.036)); d[:,0]+=sg*.014*k; d[:,1]-=.004*w((0,-.56,5.735),(.05,.06,.035)); d[:,2]+=.004*w((0,-.55,5.735),(.05,.06,.04))      # the nose
        k=w((0,-.50,5.617),(.11,.09,.050)); d[:,2]+=(c[:,2]-5.617)*.20*k; d[:,1]-=.012*w((0,-.50,5.617),(.080,.09,.040))      # lips
        d[:,0]+=sg*.010*w((.225,-.34,5.790),(.055,.12,.045)); d[:,0]-=sg*.007*w((.215,-.36,5.650),(.055,.12,.060))      # cheekbones; lean, not hollow
        d[:,1]-=.014*w((0,-.47,5.495),(.070,.10,.045)); d[:,0]+=sg*.013*w((.215,-.15,5.52),(.07,.12,.06)); d[:,0]-=sg*.006*w((.13,-.40,5.47),(.07,.12,.05))      # chin, jaw
        d[:,1]-=.007*w((0,-.45,6.02),(.16,.09,.06))      # a round forehead
        k=nss(ax,.285,.33)*(np.abs(c[:,2]-5.83)<.17); d[:,0]-=sg*np.maximum(ax-.29,0)*.30*k; return d*keep[:,None]
    moved(o,f)
HL=([0,.45,.66,.74,.80,.90,1.02,1.12,1.22,1.36,1.52,1.72,1.95,2.3,2.7,3.15],[6.088,6.090,6.092,6.085,6.030,5.985,5.955,5.900,5.800,5.795,5.835,5.895,5.79,5.68,5.645,5.640])      # where his hair starts, by the angle round the head: straight at the front, square at the temples
def hairline(th): return np.interp(th,*HL)
def hair(o):
    """close curls stand off the skull: most on top, nothing at the bottom of the fade"""
    n=np.array([v.normal[:] for v in o.data.vertices])
    def f(c):
        th=np.arctan2(np.abs(c[:,0]),-(c[:,1]+.125)); d=c[:,2]-hairline(th); ear=(np.abs(c[:,0])>.283)*(np.abs(c[:,2]-5.83)<.14); top=nss(c[:,2],5.96,6.10); h=nss(d,-.004,.022)*(.004+.034*top)*(1-ear)*(c[:,2]>5.6); return n*h[:,None]
    moved(o,f)
# =================================================================================================================== arms: an athlete's
def muscles(o,B):
    n=np.array([v.normal[:] for v in o.data.vertices])
    def f(c):
        s=np.sign(c[:,0]); p=c.copy(); p[:,0]*=s; h=np.zeros(len(c)); g=lambda q,r:np.exp(-(((p-np.array(q))/np.array(r))**2).sum(1)); q=n.copy(); q[:,0]*=s; fr,ou,bk=np.clip(-q[:,1],0,1),np.clip(q[:,0],0,1),np.clip(q[:,1],0,1)
        h+=.030*g((.86,.02,4.86),(.16,.22,.17)); h-=.012*g((.93,.00,4.62),(.09,.16,.045))*ou      # shoulder, and the notch under it
        h+=.030*g((.86,-.14,4.40),(.14,.14,.17))*fr; h+=.026*g((.88,.19,4.47),(.16,.14,.19))*bk; h-=.010*g((.98,.02,4.36),(.06,.05,.16))*ou      # biceps, triceps, the line between
        h+=.020*g((1.05,-.03,3.86),(.12,.15,.17)); h+=.014*g((.90,-.05,3.80),(.09,.13,.17)); h-=.004*g((1.0,0,3.42),(.2,.2,.12))      # forearm
        h+=.010*g((.32,-.14,5.13),(.16,.05,.030)); h-=.010*g((.28,-.12,5.20),(.10,.05,.025)); h-=.012*g((.0,-.24,5.12),(.035,.05,.05))      # collarbones
        h+=.016*g((.30,-.34,4.82),(.20,.10,.13)); h+=.012*g((.34,.10,5.24),(.14,.10,.06))      # chest, neck muscles
        seam=(p[:,0]<.45)*(p[:,2]>5.10)*nss(-np.abs(p[:,2]-5.26),-.16,-.03); return n*(h*(1-seam)*nss(p[:,2],3.32,3.50))[:,None]
    moved(o,f)
# =================================================================================================================== the tank top: cut out of what he is
def cloth(p):
    """>0 where the tank top is, in studs from its hems"""
    x,y,z=abs(p[0]),p[1],p[2]; t=ss(y,-.10,.10); dz=lerp(.50,.31,t); w=.262; neck=(math.hypot(x/w,(min(z,5.36)-5.36)/dz)-1)*.25; xa=float(np.interp(z,[3,4.36,4.44,4.52,4.62,4.74,4.90,5.08,5.30],[.70,.70,.605,.560,.510,.468,.442,.440,.440])); return min(neck,xa-x)
def split(bm,f,at=0.):
    """cuts the faces along f=at"""
    v0={v:f(v.co)-at for v in bm.verts}
    for v in v0:
        if abs(v0[v])<.004: v0[v]=0
    new=set()
    for e in list(bm.edges):
        a,b=e.verts
        if v0[a]*v0[b]<0:
            t=v0[a]/(v0[a]-v0[b]); lo,hi=0,1; A,B_=a.co.copy(),b.co.copy(); sa=v0[a]>0
            for _ in range(12):
                m=(lo+hi)/2
                if (f(A.lerp(B_,m))-at>0)==sa: lo=m
                else: hi=m
            _,n=bmesh.utils.edge_split(e,a,(lo+hi)/2); v0[n]=0; new.add(n)
    for q in list(bm.faces):
        z=[v for v in q.verts if v0.get(v)==0]
        if len(z)==2 and not any(set(z)==set(e.verts) for e in q.edges) and any(v0[v]>0 for v in q.verts) and any(v0[v]<0 for v in q.verts): bmesh.utils.face_split(q,z[0],z[1])
    return {q for q in bm.faces if sum(v0.get(v,0) for v in q.verts)>0}
def tank(body,head):
    """-> (skin, top): the bare part, going on a little under the cloth, and the cloth"""
    top=body.copy(); top.data=body.data.copy(); bpy.context.scene.collection.objects.link(top); top.name="Tank"
    bm=bmesh.new(); bm.from_mesh(body.data); g=split(bm,cloth,.075); bmesh.ops.delete(bm,geom=list(g),context="FACES"); bm.normal_update()
    for v in bm.verts:
        if not(v.co.z>5.1 and abs(v.co.x)<.5): v.co-=v.normal*.022*ss(cloth(v.co),.004,.05)
    bm.to_mesh(body.data); bm.free()
    h=head.copy(); h.data=head.data.copy(); bpy.context.scene.collection.objects.link(h); bm=bmesh.new(); bm.from_mesh(h.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z>5.45],context="FACES"); bm.to_mesh(h.data); bm.free()      # the straps reach over what belongs to the head's mesh
    bpy.ops.object.select_all(action="DESELECT"); h.select_set(True); top.select_set(True); bpy.context.view_layer.objects.active=top; bpy.ops.object.join(); bm=bmesh.new(); bm.from_mesh(top.data); bmesh.ops.remove_doubles(bm,verts=[v for v in bm.verts if v.is_boundary],dist=.004); bm.to_mesh(top.data); bm.free()
    m=top.modifiers.new("s","SUBSURF"); m.levels=1; m.subdivision_type="SIMPLE"; bpy.context.view_layer.objects.active=top; bpy.ops.object.modifier_apply(modifier="s")
    bm=bmesh.new(); bm.from_mesh(top.data); g=split(bm,cloth); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f not in g],context="FACES"); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z<3.67],context="FACES"); bm.normal_update(); bm.to_mesh(top.data); bm.free()
    me=top.data; c0=np.array([v.co[:] for v in me.vertices]); hem=np.array([cloth(p) for p in c0]); me.attributes.new("hem","FLOAT","POINT").data.foreach_set("value",hem.astype(np.float32))
    def off(p): z=p[2]; return .004+.014*ss(z,3.70,3.80)+.020*ss(z,3.76,3.88)*(1-ss(z,4.0,4.35))+.006*math.exp(-((z-4.35)/.3)**2)
    def amp(p):
        x,y,z=p; r=math.atan2(x,-(y+.045)); wa=math.exp(-((z-3.86)/.16)**2); e=wa*.013+.0035*(1-ss(z,4.3,4.9)); v=e*(math.sin(7*r+1.7*math.sin(2*r)+8*(z-3.8))+.6*math.sin(12*r-15*(z-3.7)+1.2*math.sin(3*r+1)))
        k=math.exp(-((abs(x)-.50)/.10)**2-((z-4.30)/.22)**2); return (v+.007*k*math.sin(40*(z-.55*abs(x))))*ss(z,3.66,3.78)*ss(cloth(p),.01,.06)
    let_out(top,off,7,amp)
    bm=bmesh.new(); bm.from_mesh(me); L=bm.verts.layers.float["hem"]; bm.normal_update(); nr={v:v.normal.copy() for v in bm.verts}; nb={v:[e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in bm.verts if v.is_boundary and v.co.z>3.75}      # an even hem
    for _ in range(6):
        q={v:v.co*.5+(n[0].co+n[1].co)*.25 for v,n in nb.items() if len(n)==2}; m={v:(nr[v]*2+nr[n[0]]+nr[n[1]]).normalized() for v,n in nb.items() if len(n)==2}
        for v,c in q.items(): v.co=c; nr[v]=m[v]
    bm.normal_update()      # the hem turns in to the skin
    E=[e for e in bm.edges if e.is_boundary and all(v.co.z>3.75 for v in e.verts)]; r=bmesh.ops.extrude_edge_only(bm,edges=E)["geom"]; old={v for e in E for v in e.verts}
    for v in [q for q in r if isinstance(q,bmesh.types.BMVert)]: b=min((e.other_vert(v) for e in v.link_edges if e.other_vert(v) in old),key=lambda q:(q.co-v.co).length); v.co-=nr[b]*.030; v[L]=-.01
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    gi={g.name:g.index for g in top.vertex_groups}      # what is under the belt sits still with it
    for v in me.vertices:
        k=1-ss(v.co.z,3.74,3.98)
        if k>0:
            for g in v.groups: g.weight*=1-k
            top.vertex_groups[gi["pelvis"]].add([v.index],k,"ADD")
    return body,top
def clothes(OB):
    def tamp(p):
        x,y,z=p; th=math.atan2(y,abs(x)-.345); return (.016*math.exp(-((z-1.62)/.16)**2)+.015*math.exp(-((z-1.26)/.18)**2)+.010*math.exp(-((z-3.05)/.18)**2)+.009*math.exp(-((z-2.45)/.18)**2)+.004)*crease(z,th,.23,1 if x>0 else 2.6)*(1-ss(z,3.2,3.45))
    o=OB["Trousers"]; me=o.data; c=np.array([v.co[:] for v in me.vertices]); w=nss(c[:,2],2.72,3.05)*(1-nss(c[:,2],3.58,3.70)); nb=[[] for _ in c]      # loose over the hips and the seat
    for e in me.edges: a,b=e.vertices; nb[a].append(b); nb[b].append(a)
    for _ in range(26): c=c+(np.array([c[k].mean(0) for k in nb])-c)*.5*w[:,None]
    me.vertices.foreach_set("co",c.ravel()); me.update()
    let_out(o,lambda p:-.045*(1-ss(p[2],1.44,1.60))+.028*ss(p[2],3.62,3.45)+.030*ss(p[2],2.7,3.0)*(1-ss(p[2],3.40,3.62)),2,tamp)
# =================================================================================================================== gear
def gear(OB,B,skin,top):
    def sel(o,names,lo=.5):
        gi={o.vertex_groups[n].index for n in names if n in o.vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in o.data.vertices]); c=np.array([v.co[:] for v in o.data.vertices]); e=np.array([e.vertices[:] for e in o.data.edges]); m=w>lo; e=e[m[e[:,0]]&m[e[:,1]]]
        return np.concatenate([c[e[:,0]]*(1-t)+c[e[:,1]]*t for t in(0,.25,.5,.75)])
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b]))
    bs=bmesh.new(); bs.from_mesh(skin.data); bs.from_mesh(OB["Head"].data); bmesh.ops.delete(bs,geom=[f for f in bs.faces if cloth(f.calc_center_median())>0],context="FACES"); bs.from_mesh(top.data); BV=BVHTree.FromBMesh(bs)
    TR=OB["Trousers"]; HIP=np.concatenate([pts_of(TR,lambda p:p[2]>2.9),pts_of(top,lambda p:p[2]<4.0)]); BT=MForm(HIP,lambda z:(0,-.045),3.20,3.86,10,3)
    LEG=MForm(sel(TR,["thigh_l","calf_l"],.6),lambda z:(.345,.0),1.55,2.60,12,2); SHN=MForm(np.concatenate([sel(TR,["calf_l"],.6),sel(OB["Boots"],["calf_l"],.8)]),lambda z:(.36,.035),.80,1.70,12,2)
    FA=MForm(np.concatenate([sel(skin,["lowerarm_l","lowerarm_twist_01_l"],.6),sel(OB["Hands"],["lowerarm_l","lowerarm_twist_01_l","hand_l"],.6)]),line("lowerarm_l"),3.16,3.62,8,1,dz=.06)
    # ------------------------------------------------------------------------------------------------------- dog tags: a ball chain that lies on him, two tags
    CR=20; P=[]
    for i in range(CR):
        a=2*math.pi*i/CR; q=abs((a+math.pi)%(2*math.pi)-math.pi)/math.pi; sg=1 if a<math.pi else -1      # q: 0 at the tags, 1 at the back of the neck
        if q<.62: t=q/.62; x=sg*.238*t**.95; h=BV.ray_cast(V((x,-2,lerp(4.735,5.330,t**1.12))),V((0,1,0)))
        else: t=(q-.62)/.38; f=t*math.pi/2; h=BV.find_nearest(V((sg*.232*math.cos(f),lerp(-.06,.24,math.sin(f)),lerp(5.39,5.43,t))))
        P.append(h[0]+h[1]*.010)
    for k in range(3): P=[P[0]]+[(P[i]*2+P[i-1]+P[(i+1)%CR])/4 for i in range(1,CR)]; P=[(lambda h,p:p if (p-h[0]).dot(h[1])>.010 else h[0]+h[1]*.010)(BV.find_nearest(p),p) for p in P]
    S=[]
    for i,p in enumerate(P):
        d=(P[(i+1)%CR]-P[(i-1)%CR]).normalized(); n=BV.find_nearest(p)[1]; n=(n-d*n.dot(d)).normalized(); s=d.cross(n); S.append([p+(n*math.cos(2*math.pi*j/3)+s*math.sin(2*math.pi*j/3))*.0085 for j in range(3)])
    S.append(S[0]); loft(S,"top","Steel",caps=(0,0)); p0=P[0]
    for x,turn,o_ in((-.018,8,.012),(.022,-13,.026)):
        h=BV.ray_cast(V((x,-2,p0.z-.080)),V((0,1,0))); n=h[1]; dn=(V((math.sin(math.radians(turn)),0,-1))); dn=(dn-n*dn.dot(n)).normalized(); s=n.cross(dn); c=h[0]+n*o_; w,l,t=.040,.072,.005; ol=[(-1,-.55),(-.6,-1),(.6,-1),(1,-.55),(1,.55),(.6,1),(-.6,1),(-1,.55)]
        loft([[c+s*w*a+dn*l*b+n*e for a,b in ol] for e in(-t,t)],"top","Tag")
    # ------------------------------------------------------------------------------------------------------- belt, buckle, what hangs on it
    L="pelvis"; N_=20; loft([[BT.P(360*i/N_,z,-.012) for i in range(N_)] for z in(3.62,3.765)],L,"Web")
    ring(BT,3.640,3.765,L,"Web",.006,.024,n=28); y=BT.P(0,3.70,.032).y; box((0,y,3.702),(.170,.020,.118),L,"Dark",ch=.007); box((0,y-.012,3.702),(.105,.012,.070),L,"Steel",ch=.005); [box((s*.150,y+.006,3.702),(.030,.030,.140),L,"Web",ch=.005) for s in(1,-1)]
    pouch(BT,52,3.620,(.215,.095,.255),L,off=.028,flap=.40,clip=False)      # with the small flag
    a=52; r=math.radians(a); n=V((math.sin(r),-math.cos(r),0)); s=V((math.cos(r),math.sin(r),0)); c=BT.P(a,3.620,.028)+n*(.095*.98+.012)+V((0,0,-.048)); box(c,(.135,.010,.088),L,"Patch",rot=(0,0,a),ch=0); json.dump({"c":c[:],"s":s[:],"w":.135},open(H+"/tex/patch.json","w"))
    for a in(-38,-60): pouch(BT,a,3.610,(.125,.075,.265),L,off=.028,flap=.34)
    pouch(BT,150,3.640,(.225,.080,.190),L,off=.028,flap=.45,clip=False)
    for a in(24,90,-14,-84,118,180,-125):      # belt loops
        p,q=at(BT,a,3.70,.026); box(p,(.036,.016,.170),L,"Trousers",rot=(0,0,a),ch=.004)
    # ------------------------------------------------------------------------------------------------------- knee pads: a hard cap on a padded back, two straps
    for z0,z1 in((2.275,2.325),(1.735,1.785)): loft([[LEG.P(360*i/14,z,o) for i in range(14)] for z,o in((z0,-.02),(z0,.012),(z1,.012),(z1,-.02))],"legs","Web",X,caps=(0,0))
    drape(LEG,[(-52,1.80),(-34,1.69),(34,1.69),(52,1.80),(52,2.26),(36,2.37),(-36,2.37),(-52,2.26)],"legs","Cloth",.004,.030,mir=X,cu=26,cv=[1.88,2.03,2.18],ch=.012,down=.04)
    drape(LEG,[(-38,1.86),(-22,1.76),(22,1.76),(38,1.86),(40,2.12),(24,2.29),(-24,2.29),(-40,2.12)],"legs","Poly",.032,.036,mir=X,cu=20,cv=[1.93,2.03,2.13],ch=.018,down=.010)
    drape(LEG,[(-24,1.90),(24,1.90),(20,2.10),(-20,2.10)],"legs","Poly",.066,.012,mir=X,cu=24,cv=[2.0],ch=.010,down=.004)
    # ------------------------------------------------------------------------------------------------------- glove cuffs over the wrist, a watch on the left
    W_="lowerarm_l"; ring(FA,3.245,3.345,W_,"Glove",.002,.014,mir=X,n=14); p,q=at(FA,250,3.295,.016); box(p,(.060,.016,.074),W_,"Dark",X,rot=(0,0,250),ch=.004)
    ring(FA,3.435,3.485,W_,"Rubber",.001,.010,n=14); p,q=at(FA,95,3.460,.006); t=q; cyl(p,p+q*.034,.058,W_,"Dark",n=14,prof=[(0,.050),(.25,.060),(.85,.060),(1,.050)]); cyl(p+q*.033,p+q*.036,.047,W_,"Glass",n=12)
    # ------------------------------------------------------------------------------------------------------- trousers gathered over the boots
    GN=20; rows=[(1.49,-.040),(1.41,-.004),(1.35,.016),(1.26,.036),(1.17,.052),(1.08,.056),(1.015,.040),(.985,.018),(1.00,-.004)]
    bm=loft([[SHN.P(360*i/GN,z+.012*math.sin(2*2*math.pi*i/GN+1),o+(.010*math.sin(6*2*math.pi*i/GN+z*11)+.006*math.sin(3*2*math.pi*i/GN) if 1.0<z<1.33 else 0)) for i in range(GN)] for z,o in rows],"calf_l","Trousers",X,caps=(0,0)); outward(bm); smooth(bm,1.2)
# =================================================================================================================== gloves without fingers: painted by skin.py, a little thicker than the hand
def bare(c,B):
    """how far past the glove's edge a point of a finger is, in studs (graverobber/build.py's)"""
    d=np.full(len(c),-1.)
    for s in("l","r"):
        for f in("thumb","index","middle","ring","pinky"):
            k=.45 if f=="thumb" else .70; q0="02" if f=="thumb" else "01"; a,b=(np.array(p) for p in B[f"{f}_{q0}_{s}"]); L=np.linalg.norm(b-a); u=(b-a)/L; end=np.array(B[f"{f}_03_{s}"][1]); q=(c-a)@u; t=q-L*k; mid=a+u*q[:,None]; tip=(end-b)/np.linalg.norm(end-b); w=(c-b)@tip; r=np.where(q<L,np.linalg.norm(c-mid,axis=1),np.linalg.norm(c-(b+tip*w[:,None]),axis=1)); near=r<(.075 if f!="thumb" else .085); d=np.where(near,np.maximum(d,t),d)
    return d
def gloves(o,B):
    c=np.array([v.co[:] for v in o.data.vertices]); b=bare(c,B); o.data.attributes.new("bare","FLOAT","POINT").data.foreach_set("value",b.astype(np.float32)); n=np.array([v.normal[:] for v in o.data.vertices]); moved(o,lambda c:n*(.009*np.clip(.5-b/.012,0,1)*(c[:,2]<3.295))[:,None])
