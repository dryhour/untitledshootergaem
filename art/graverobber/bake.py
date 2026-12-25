"""One map of Graverobber's sheet, painted from the fine model onto the light one:  blender -b work.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os,math,numpy as np
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:][:4]; size=int(size); sc=bpy.context.scene; S=3.483333; CT=H+"../character/textures/PlayerBaseFemale_Skin_"
exec(open(H+"../water/nodes.py").read())
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
#   picture, side, centre (across, height), size, how dark
DEC=[("back","+Y",0,4.62,.62,.36),("chest","-Y",.268,4.80,.225,.064),("leg","-Y",-.385,2.62,.085,.34)]
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); mn=lambda a,b:g.m("MINIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a); bump_=lambda v,c,w:g.ss(ab(sub(v,c)),w,w*.35)
    def pic(k,uv,cs): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(CT+k+".png",check_existing=True); t.image.colorspace_settings.name=cs; g.l(uv,t.inputs[0]); return t.outputs[0]
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,24,3,.5,(1,.5,.05)); scr2=g.noise(P,24,3,.5,(.06,.5,1)); fold=g.noise(P,5.0,4,.55,(1,1,1.8)); blot=g.noise(P,3.1,6,.62)
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.008/S; out=g.n("ShaderNodeOutputMaterial"); CLOTH=("Suit","Tee","Web","Pouch","Glove","Strap","Leather")
    side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side)); weave=A(K(sin(K(U,300.)),.5),K(sin(K(Z,300.)),.5)); rib=sin(K(A(X,K(Y,.6)),240.)); ax=ab(X)
    hair=mid
    if N=="Hair":      # the strands run from the brow back to the knot, and down the tail
        cv=g.n("ShaderNodeCombineXYZ"); down=mx(g.ss(Y,.20,.24),g.ss(Z,5.62,5.56)); t_=g.m("ARCTAN2",sub(Z,5.50),X); g.set(cv.inputs[0],A(K(K(t_,.42),sub(1.,down)),K(A(X,K(Y,.4)),down))); g.set(cv.inputs[1],K(A(K(Y,sub(1.,down)),K(Z,down)),.045)); hair=A(K(g.noise(cv.outputs[0],70,3,.6),.55),K(g.noise(cv.outputs[0],26,2,.5),.45))
    if N=="Skin": u=g.n("ShaderNodeUVMap"); u.uv_map="old"; OLD=u.outputs[0]
    crease=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); ff=lambda v,p:g.m("FRACT",K(v,1/p))
    # seams of the suit: down the sides of the legs and the body, across the back, round the knees; stitches either side
    seam=0.
    if N=="Suit": seam=mx(mx(K(bump_(Z,4.93,.012),g.ss(NY,.2,.5)),K(bump_(Y,.02,.012),K(g.ss(ab(NX),.75,.9),g.ss(ax,.40,.50)))),K(mx(bump_(Z,2.36,.012),bump_(Z,1.62,.012)),g.ss(NY,.05,-.25)))
    bare=0.
    if N=="Glove": a_=g.n("ShaderNodeAttribute",attribute_name="bare"); bare=g.ss(a_.outputs["Fac"],.992,1.006)
    if kind in("Normal","Beauty"):
        h={"Suit":A(A(K(fold,1.3),A(K(fine,.42),K(weave,.05))),A(K(crease,.7),K(seam,-1.4))),"Tee":A(K(fold,1.0),A(K(fine,.35),K(rib,.16))),"Hair":K(hair,1.5),"Glove":g.m("MULTIPLY_ADD",sub(1.,bare),A(A(K(mid,.9),K(fine,.6)),.8),K(mid,.12)),"Boot":A(K(mid,.8),K(fine,.6)),"Leather":A(K(mid,.8),K(fine,.7)),"Web":A(K(fine,.3),K(g.ss(ab(sub(ff(A(U,Z),.03),.5)),.1,.4),.22)),"Pouch":A(K(fold,1.0),K(fine,.5)),"Strap":K(fine,.5),
            "Mask":A(A(K(mid,.30),K(fine,.22)),A(K(g.ss(scr,.66,.72),-.30),K(g.noise(P,17,2,.5),.8))),"Iron":A(K(mid,.8),K(fine,.6)),"Crow":A(K(mid,.5),K(fine,.4)),"Zip":K(g.ss(ab(sub(ff(Z,.032),.5)),.12,.30),1.6),"Skin":None,"Arm":K(fine,.12),"Lace":K(sin(K(A(X,Z),420.)),.3)}.get(N,A(K(mid,.26),K(fine,.24)))
        b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0] if N not in("Suit","Hair","Glove","Arm","Skin") else geo.outputs["Normal"]
        if N=="Skin": q=g.n("ShaderNodeNormalMap"); q.uv_map="old"; g.l(pic("Normal",OLD,"Non-Color"),q.inputs["Color"]); nrm=q.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=1. if N=="Hair" else .7 if N in CLOTH else .45; q.inputs["Distance"].default_value=(.012 if N=="Hair" else .010 if N in("Suit","Zip") else .013 if N in CLOTH+("Mask","Iron") else .008)/S; g.l(h,q.inputs["Height"]); g.l(nrm,q.inputs["Normal"]) if nrm is not geo.outputs["Normal"] else 0; nrm=q.outputs[0]
        if kind=="Normal": g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    pt=g.ss(geo.outputs["Pointiness"],.50,.56); low=g.ss(geo.outputs["Pointiness"],.50,.455)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; ao=mx(ao,A(.58,K(geo.outputs["Backfacing"],.42))) if N=="Suit" else ao; crev=g.ss(ao,.72,.25)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.52,.74)); scratch=mx(g.ss(scr,.665,.70),K(g.ss(scr2,.68,.71),.8)); ro=.5; me=0.; DUST=(.165,.125,.085); GRIME=(.045,.028,.017)
    dust=K(g.ss(A(Z,K(mid,.9)),1.35,.30),g.ss(A(mid,K(fine,.5)),.38,.90)); mul=lambda c,q,f:g.mix(c,g.mix(c,q,1.,"MULTIPLY"),f)
    def marks(c,col,f_):
        for f,s,cx,cz,w,h in DEC:
            u={"+Y":K(X,-1.),"-Y":X}[s]; n=K(NY,1. if s[0]=="+" else -1.); cb=g.n("ShaderNodeCombineXYZ"); g.set(cb.inputs[0],A(K(sub(u,cx),1/w),.5)); g.set(cb.inputs[1],A(K(sub(Z,cz),1/h),.5)); t=g.n("ShaderNodeTexImage",extension="CLIP"); t.image=bpy.data.images.load(H+f"tex/d_{f}.png",check_existing=True); t.image.colorspace_settings.name="Non-Color"; g.l(cb.outputs[0],t.inputs[0]); c=g.mix(c,col,K(K(t.outputs[0],g.ss(n,.35,.5)),f_))
        return c
    if N=="Skin":
        c=pic("Color",OLD,"sRGB"); c=g.mix(c,SKIN,1.,"MULTIPLY"); face=g.ss(NY,.1,-.15)
        c=mul(c,(.80,.72,.70),K(g.ss(mid,.46,.72),.40)); under=K(g.ss(ab(sub(Z,5.822)),.026,.006),g.ss(ab(sub(ax,.110)),.055,.02)); c=mul(c,(.66,.52,.52),K(K(under,face),.55))      # tired eyes
        ex=K(sub(ax,.108),1/.053); ez=K(sub(Z,5.879),1/.028); er=g.m("SQRT",A(K(ex,ex),K(ez,ez))); c=g.mix(c,(.010,.007,.006),K(K(g.ss(er,1.30,1.0),face),K(g.ss(Z,5.872,5.892),.92)))      # lashes
        lx=K(X,1/.082); lz=K(sub(Z,5.632),1/.034); lr=A(K(lx,lx),K(lz,lz)); lips=K(g.ss(lr,1.15,.6),face); c=mul(c,(.96,.80,.80),K(lips,.5)); ro=g.m("MULTIPLY_ADD",lips,-.10,.56)
        c=g.mix(c,GRIME,K(g.ss(A(blot,K(fine,.25)),.62,.86),.62)); c=mul(c,(.55,.45,.38),K(g.ss(Z,5.42,5.28),.5))      # dirt
    elif N=="Arm": c=g.mix(TONE,mul(TONE,(.78,.68,.62),1.),g.ss(mid,.35,.75)); c=mul(c,(.80,.62,.58),K(g.ss(blot,.45,.6),.35)); c=g.mix(c,GRIME,K(g.ss(A(blot,K(fine,.3)),.60,.88),.75)); ro=.58
    elif N=="Suit":
        c=g.mix((.54,.092,.013),(.66,.150,.030),big); c=g.mix(c,(.78,.26,.075),K(g.ss(A(blot,K(fold,.4)),.62,.90),.55))      # orange, washed out in places
        c=g.mix(c,(.82,.34,.13),K(mx(pt,K(edge,.7)),.26)); c=mul(c,(.55,.44,.36),K(low,.55)); c=mul(c,(.55,.44,.36),K(crev,.60)); c=mul(c,(.55,.42,.34),K(seam,.55))
        knee=K(K(g.ss(ab(sub(Z,1.98)),.34,.05),g.ss(NY,.15,-.45)),1.); hem=g.ss(Z,1.30,.82); roll=K(g.ss(ab(sub(Z,3.66)),.16,.02),g.ss(ax,.72,.80)); belly=K(K(g.ss(ab(sub(Z,4.15)),.42,.10),g.ss(NY,.1,-.5)),K(g.ss(ax,.55,.2),.55)); seat=K(K(g.ss(ab(sub(Z,3.35)),.30,.05),g.ss(NY,.1,.5)),.7); neck=K(g.ss(Z,5.10,5.35),.55); pits=K(K(g.ss(ab(sub(Z,4.62)),.28,.06),g.ss(ab(sub(ax,.60)),.16,.05)),.7)
        spot=mx(mx(mx(knee,hem),mx(roll,belly)),mx(seat,neck)); smear=g.ss(A(A(K(blot,.75),K(streak,.30)),K(spot,.42)),.60,.98); c=g.mix(c,mul(c,(.26,.19,.14),1.),K(smear,.84)); c=mul(c,(.70,.58,.50),K(pits,.55)); c=g.mix(c,GRIME,K(g.ss(A(mid,K(spot,.12)),.70,.80),.65)); c=g.mix(c,DUST,K(dust,.55))
        c=marks(c,(.017,.014,.013),A(.66,K(g.ss(A(mid,K(fine,.6)),1.02,.70),.28))); ro=A(.86,K(sub(fine,.5),.10))
    elif N=="Tee": c=g.mix((.34,.32,.28),(.42,.40,.36),big); c=mul(c,(.55,.48,.40),K(g.ss(blot,.45,.7),.7)); c=mul(c,(.5,.5,.5),K(crev,.7)); c=mul(c,(.75,.75,.75),K(g.ss(rib,0,.6),.4)); ro=.9
    elif N=="Hair": c=g.mix(g.mix((.0035,.003,.0035),(.030,.026,.024),g.ss(hair,.40,.64)),(.003,.0025,.0025),K(crev,.8)); ro=A(.44,K(hair,.16))
    elif N=="Tie": c=(.03,.03,.03); ro=.8
    elif N in("Mask","Bar","Rivet"):
        c=g.mix((.205,.208,.215),(.31,.314,.32),g.ss(big,.3,.7)); c=mul(c,(.62,.61,.60),K(g.ss(mid,.45,.72),.6)); c=g.mix(c,(.62,.62,.62),mx(K(wear,.75),K(scratch,.45))); rust=mx(g.ss(A(A(blot,K(mid,.45)),K(crev,.20)),.72,.90),K(crev,K(g.ss(mid,.42,.58),.75))); rc=g.mix((.10,.032,.012),(.20,.075,.025),g.ss(fine,.35,.65)); c=g.mix(c,rc,K(rust,.85)); c=g.mix(c,(.030,.024,.020),K(crev,.50))
        ro=A(A(.52,K(sub(mid,.5),.35)),K(rust,.30)); me=mx(sub(.74,K(rust,.75)),.05)
    elif N=="Iron": rust=g.ss(A(blot,K(mid,.5)),.62,.85); c=g.mix(g.mix((.085,.080,.078),(.17,.165,.16),mid),g.mix((.085,.030,.013),(.17,.065,.024),fine),K(rust,.85)); c=g.mix(c,(.48,.47,.46),K(wear,.8)); c=mul(c,(.4,.38,.36),K(crev,.7)); ro=A(.50,K(rust,.32)); me=sub(.80,K(rust,.65))
    elif N=="Crow": paint_=g.ss(A(A(mid,K(edge,.35)),K(g.ss(ab(sub(Z,3.45)),.35,.50),.16)),.66,.62); c=g.mix(g.mix((.085,.075,.070),(.23,.22,.21),scr),(.115,.012,.010),paint_); c=g.mix(c,(.10,.035,.015),K(g.ss(blot,.56,.68),.5)); c=mul(c,(.5,.45,.42),K(crev,.6)); me=K(sub(1.,paint_),.75); ro=A(.42,K(mid,.25))
    elif N=="Leather": c=g.mix((.060,.026,.012),(.115,.055,.026),mid); c=g.mix(c,(.22,.13,.075),K(edge,.6)); c=mul(c,(.4,.36,.33),K(crev,.75)); ro=A(.52,K(mid,.3))
    elif N=="Glove":
        gl=g.mix((.018,.018,.020),(.036,.035,.036),mid); gl=g.mix(gl,(.10,.095,.09),K(mx(pt,edge),.35)); gl=mul(gl,(.4,.4,.4),K(crev,.7)); gl=g.mix(gl,DUST,K(g.ss(blot,.5,.75),.30)); sk=g.mix(TONE,mul(TONE,(.72,.56,.50),1.),mx(K(pt,.55),K(crev,.6))); sk=g.mix(sk,GRIME,K(g.ss(A(blot,K(fine,.35)),.58,.86),.75)); c=g.mix(gl,sk,bare); c=mul(c,(.25,.2,.18),K(K(g.ss(ab(sub(a_.outputs["Fac"],1.)),.018,.002),bare),.8)); ro=g.m("MULTIPLY_ADD",bare,-.16,A(.72,K(sub(mid,.5),.2)))
    elif N in("Web","Pouch","Strap"): c=g.mix(*{"Web":((.070,.062,.040),(.115,.100,.066)),"Pouch":((.085,.075,.045),(.130,.115,.070)),"Strap":((.016,.016,.017),(.030,.030,.031))}[N],big); c=g.mix(c,(.24,.21,.15),K(edge,.45)); c=mul(c,(.35,.33,.30),K(crev,.75)); c=mul(c,(.55,.48,.40),K(g.ss(blot,.48,.66),.6)); ro=.86
    elif N=="Boot": c=g.mix((.017,.014,.012),(.034,.028,.023),mid); c=g.mix(c,(.115,.090,.068),K(mx(edge,K(pt,.6)),.5)); c=mul(c,(.4,.4,.4),K(crev,.7)); c=g.mix(c,DUST,K(g.ss(A(Z,K(mid,.9)),1.0,.30),.34)); ro=A(.58,K(mid,.25))
    elif N=="Sole": c=g.mix(g.mix((.016,.015,.014),(.030,.028,.026),mid),DUST,K(g.ss(mid,.35,.65),.5)); ro=.88
    elif N=="Lace": c=g.mix((.10,.080,.055),(.05,.04,.03),g.ss(mid,.4,.6)); c=mul(c,(.4,.4,.4),K(crev,.6)); ro=.85
    elif N=="Zip": t_=g.ss(ab(sub(ff(Z,.032),.5)),.12,.30); c=g.mix((.045,.035,.025),(.33,.27,.17),t_); c=g.mix(c,GRIME,K(g.ss(mid,.55,.70),.6)); ro=.45; me=K(t_,.75)
    elif N=="Buckle": c=g.mix((.17,.165,.155),(.30,.29,.27),mid); c=g.mix(c,(.09,.035,.015),K(g.ss(blot,.50,.62),.7)); c=g.mix(c,(.5,.5,.48),K(wear,.8)); c=mul(c,(.4,.4,.4),K(crev,.6)); ro=.45; me=.75
    else: c=(.02,.02,.02); ro=.6
    if N in CLOTH: ro=mn(A(ro,A(K(sub(mid,.5),.20),K(crev,.06))),.97)
    if kind=="Color" and N in("Suit","Mask","Bar","Rivet"): c=g.mix(c,(.80,.76,.82) if N=="Suit" else (.60,.645,.70),1.,"MULTIPLY")      # (the game's own light is brighter and warmer than the portrait's)
    if kind=="Beauty":
        b=g.n("ShaderNodeBsdfPrincipled"); g.set(b.inputs["Base Color"],(*c,1) if isinstance(c,tuple) else c); g.set(b.inputs["Roughness"],ro); g.set(b.inputs["Metallic"],me); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color": k=A(*((.70,K(ao,.30)) if N in("Skin",) else (.62,K(ao,.38)) if N=="Suit" else (.42,K(ao,.58)))); [g.l(k,q) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
TONE=(.50,.300,.190)
def tone():      # what the woman's own skin has to be multiplied by to come out as TONE: measured, not guessed
    o=bpy.data.objects["hi|skin"]; me=o.data; t=bpy.data.images.load(CT+"Color.png",check_existing=True); w,h=t.size; a=np.empty(w*h*4,np.float32); t.pixels.foreach_get(a); a=a.reshape(h,w,4); uv=me.uv_layers["old"].data; L=[]
    for p in list(me.polygons)[::7]:
        if p.center.z*S>5.80 or p.center.z*S<5.45: continue
        for l in p.loop_indices: u=uv[l].uv; L.append(a[int(u.y%1*h)%h,int(u.x%1*w)%w,:3])
    c=np.median(np.array(L),0); lin=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); print("BAKED skin was",np.round(lin,3)); return tuple(float(x) for x in np.minimum(np.array(TONE)/lin,3.))
SKIN=tone()
if __name__=="__main__" and kind!="Beauty":
    EXT=dict(shirt=.038,trousers=.038,boots=.045,hands=.016,skin=.012,mask=.022,hair=.030,tail=.025,locks=.018,straps=.020,collar=.030,tee=.020,rolls=.030,arms=.014,cuffs=.016,irons=.014,belt=.030,pouch=.022,loop=.012,crowbar=.020,buckles=.012)
    import time; t0=time.time(); LO=[o for o in bpy.data.objects if o.name.startswith("lo|")]; HI={o.name[3:]:o for o in bpy.data.objects if o.name.startswith("hi|")}
    for o in bpy.data.objects: o.hide_render=o.name[:3]!="hi|"
    for m in list(bpy.data.materials):
        if any(m.name==q.name for o in HI.values() for q in o.data.materials): build(m)
    im=bpy.data.images.new("b"+kind,size,size,alpha=False,float_buffer=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"; bm_=bpy.data.materials.new("target"); g=G(bm_); g.n("ShaderNodeOutputMaterial"); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t; mask=np.zeros((size,size),bool)
    b=sc.render.bake; b.use_selected_to_active=True
    for o in LO:
        g_=o.name.split("|")[1]; o.data.materials.clear(); o.data.materials.append(bm_); [setattr(p,"material_index",0) for p in o.data.polygons]; o.hide_render=False; bpy.ops.object.select_all(action="DESELECT"); HI[g_].select_set(True); o.select_set(True); bpy.context.view_layer.objects.active=o; u=o.data.uv_layers["UVMap"]; u.active=True; u.active_render=True
        e=EXT.get(g_,.014)/S; b.cage_extrusion=e; b.max_ray_distance=e*2.6
        bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=False,margin=0,use_selected_to_active=True,cage_extrusion=e,max_ray_distance=e*2.6,**(dict(normal_space="TANGENT") if kind=="Normal" else {})); o.hide_render=True
        q=np.empty(len(o.data.loops)*2); u.data.foreach_get("uv",q)
        for t_ in (q.reshape(-1,3,2)*size-.5):      # which texels are this part's own
            lo=np.floor(t_.min(0)).astype(int); hi=np.ceil(t_.max(0)).astype(int)+1; xs=np.arange(max(lo[0],0),min(hi[0],size)); ys=np.arange(max(lo[1],0),min(hi[1],size)); gx,gy=np.meshgrid(xs,ys); f=lambda a,b:(b[0]-a[0])*(gy-a[1])-(b[1]-a[1])*(gx-a[0]); w=np.stack([f(t_[0],t_[1]),f(t_[1],t_[2]),f(t_[2],t_[0])]); ok=(w>=-1e-6).all(0)|(w<=1e-6).all(0); mask[gy[ok],gx[ok]]=True
    a=np.empty(size*size*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(size,size,4)
    if kind in("Color","Normal","Rough"): miss=mask&(a[...,:3].max(2)<.004); print("BAKED missed",int(miss.sum()),"of",int(mask.sum())); mask&=~miss
    for _ in range(max(6,14*size//2048)):      # let the colours run out over the gaps
        s=np.zeros_like(a); n=np.zeros((size,size)); 
        for dx,dy in((1,0),(-1,0),(0,1),(0,-1),(1,1),(-1,-1),(1,-1),(-1,1)): r=np.roll(mask,(dy,dx),(0,1)); s+=np.roll(a,(dy,dx),(0,1))*r[...,None]; n+=r
        new=~mask&(n>0); a[new]=s[new]/n[new][:,None]; mask|=new
    a[~mask]=(.5,.5,1,1) if kind=="Normal" else a[mask].mean(0); a[...,3]=1; im.pixels.foreach_set(a.ravel()); im.filepath_raw=H+f"tex/Graverobber_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind,round(time.time()-t0),"s")
