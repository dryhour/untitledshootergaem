"""One map of Ace's sheet:  blender -b ace.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333
src=open(H+"../towers/truck/bake.py").read(); i=src.index("class G:"); exec(src[i:src.index("im=bpy.data.images.new")])
objs=[o for o in bpy.data.objects if o.type=="MESH" and o.name!="PlayerBase_Glow"]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
DEC=[("patch","-Y",-.03,4.835,.200,.095,("Patch",),(.022,.022,.020)),("arm","+X",.01,4.940,.150,.094,("Patch",),(.022,.022,.020)),("arm","-X",.01,4.940,.150,.094,("Patch",),(.022,.022,.020)),
 ("num","+X",.01,4.655,.190,.095,("Armor",),(.36,.33,.24)),("num","-X",.01,4.655,.190,.095,("Armor",),(.36,.33,.24)),("name","+Y",0,5.80,.27,.09,("Helmet",),(.36,.33,.24)),
 ("name","-Y",.385,2.78,.26,.087,("Armor",),(.36,.33,.24)),("warn","-Y",-.345,1.325,.20,.125,("Armor",),(.40,.36,.25)),("warn","+X",.02,3.585,.18,.112,("Armor",),(.40,.36,.25)),("warn","-X",.02,3.585,.18,.112,("Armor",),(.40,.36,.25))]
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a)
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); scr2=g.noise(P,26,3,.5,(.08,.6,1)); fold=g.noise(P,5.5,4,.55,(1,1,1.9))
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; out=g.n("ShaderNodeOutputMaterial")
    side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side))                       # along the cloth, whichever way it faces
    CLOTH=("Cloth","Molle","Web","Scarf","Blue","Patch")
    # webbing: rows of tape, sewn down every so often
    row=ab(sub(g.m("FRACT",K(Z,1/.082)),.5)); tape=g.ss(row,.31,.26); sew=K(tape,g.ss(ab(sub(g.m("FRACT",A(K(U,1/.118),.5)),.5)),.045,.02)); weave=A(K(sin(K(U,330.)),.5),K(sin(K(Z,330.)),.5))
    crease=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); grid=mx(g.ss(ab(sub(g.m("FRACT",K(U,1/.066)),.5)),.36,.47),g.ss(ab(sub(g.m("FRACT",K(Z,1/.066)),.5)),.36,.47))      # deeper cloth (2026-12-23): creases and ripstop squares big enough for the sheet to show
    if kind in("Normal","Beauty"):
        cloth=A(A(K(fold,2.6),A(K(fine,.45),K(weave,.03))),A(K(crease,1.1),K(grid,.10))); h=dict(Rubber=A(K(mid,.4),K(fine,.4)),Glass=None,Cloth=cloth,Scarf=cloth,Blue=cloth,Patch=K(fine,.5),Web=A(K(fine,.3),K(g.ss(ab(sub(g.m("FRACT",K(A(U,Z),1/.03)),.5)),.1,.4),.08)),Molle=A(A(K(fold,1.3),K(fine,.35)),A(K(tape,.8),K(sew,-.15)))).get(N,A(K(mid,.26),K(fine,.24)))
        b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=.75 if N in CLOTH else .40; q.inputs["Distance"].default_value=.0075/S*(1. if N in("Skin","Hair","Fur") else 2.6 if N in CLOTH else 1.8); g.l(h,q.inputs["Height"]); g.l(nrm,q.inputs["Normal"]); nrm=q.outputs[0]
        if kind=="Normal": g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.55,.76)); scratch=mx(g.ss(scr,.675,.71),g.ss(scr2,.685,.72)); chip=g.ss(A(mid,K(fine,.35)),.885,.91); DUST=(.215,.175,.120); MUD=(.085,.062,.040); ro=.5; me=0.
    dust=K(g.ss(NZ,.15,.95),g.ss(A(mid,K(big,.5)),.55,.95)); mud=K(g.ss(A(Z,K(mid,1.1)),1.05,.42),g.ss(A(mid,K(fine,.3)),.42,.72))
    def dirt(c,k=1.): c=g.mix(c,DUST,K(mx(dust,K(g.ss(Z,3.2,.0),K(mid,.55))),.50*k)); return g.mix(c,MUD,K(mud,.85))
    def marks(c):
        for f,s,cx,cz,w,h,on,col in DEC:
            if N not in on: continue
            u={"-Y":X,"+Y":K(X,-1.),"+X":Y,"-X":K(Y,-1.)}[s]; cu=cx if s in("-Y","+X") else -cx; n=K({"X":NX,"Y":NY}[s[1]],1. if s[0]=="+" else -1.)
            cb=g.n("ShaderNodeCombineXYZ"); g.set(cb.inputs[0],A(K(sub(u,cu),1/w),.5)); g.set(cb.inputs[1],A(K(sub(Z,cz),1/h),.5)); t=g.n("ShaderNodeTexImage",extension="CLIP"); t.image=bpy.data.images.load(H+f"tex/d_{f}.png",check_existing=True); t.image.colorspace_settings.name="Non-Color"; g.l(cb.outputs[0],t.inputs[0])
            near=K(g.ss(n,.30,.45),1.); k=K(K(t.outputs[0],near),A(.45,K(g.ss(A(mid,K(fine,.5)),.88,.62),.5)))
            if s[1]=="X" and N=="Armor": k=K(k,g.m("GREATER_THAN",ab(X),.72))
            c=g.mix(c,col,k)
        return c
    def camo(a,tan,dark):   # sprayed on by hand: soft edges, sun faded
        w1=g.noise(P,2.3,3,.5,(1,1,1.5)); q=g.n("ShaderNodeVectorMath",operation="ADD"); g.l(P,q.inputs[0]); q.inputs[1].default_value=(7.3,2.1,4.7); w2=g.noise(q.outputs[0],2.6,3,.5,(1,1,1.7))
        c=g.mix(a,dark,K(g.ss(w1,.505,.555),.92)); c=g.mix(c,tan,K(g.ss(w2,.56,.61),.82)); return g.mix(c,tuple(min(q*1.35+.02,1) for q in a),K(g.ss(big,.35,.75),.28))
    def paint(c,bare,k,under=(.040,.041,.038)):   # paint over primer over metal: chipped at the edges, scratched, stained in the corners
        c=g.mix(c,g.mix(c,(.35,.33,.30),1.,"MULTIPLY"),K(g.ss(streak,.52,.80),.45)); c=g.mix(c,g.mix(c,(.30,.28,.25),1.,"MULTIPLY"),K(crev,.80)); u=mx(K(g.ss(A(edge,K(mid,.6)),.62,.80),k),K(chip,k)); c=g.mix(c,under,u); w=mx(K(wear,.85*k),K(scratch,.40*k)); c=dirt(g.mix(c,bare,w))
        return c,A(sub(A(.66,K(sub(fine,.5),.25)),K(w,.26)),K(mx(mx(crev,streak),dust),.16)),K(w,.85)
    def fabric(a,k=1.):
        c=g.mix(a,tuple(q*.62 for q in a),g.ss(fold,.52,.34)); c=g.mix(c,tuple(min(q*1.45+.012,1) for q in a),K(mx(K(edge,.8),g.ss(fold,.55,.72)),.45*k)); c=g.mix(c,tuple(q*.80 for q in a),K(g.ss(weave,-.1,.6),.07)); c=g.mix(c,tuple(q*.42 for q in a),K(mx(crev,K(g.ss(big,.55,.75),.35)),.8)); c=g.mix(c,tuple(q*.5 for q in a),K(g.ss(A(mid,K(streak,.5)),.88,1.02),.5))
        return dirt(c,.8)
    OD=((.088,.092,.050),(.200,.166,.102),(.030,.037,.023)); STEEL=(.33,.32,.30)
    if N in("Armor","Helmet","Cup"): c=camo(*OD) if N!="Cup" else g.mix(OD[0],OD[2],.45); c,ro,me=paint(marks(c),STEEL,{"Armor":1.,"Helmet":.7,"Cup":.5}[N])
    elif N=="Frame": c,ro,me=paint(g.mix((.028,.029,.031),(.040,.041,.043),g.ss(big,.3,.7)),(.27,.27,.26),.8,(.016,.016,.016)); me=mx(me,.75); ro=sub(ro,.14)
    elif N in("Dark","Poly"): c,ro,me=paint(g.mix((.017,.0175,.018),(.026,.0265,.027),g.ss(big,.3,.7)),(.20,.20,.195) if N=="Dark" else (.07,.07,.07),.75,(.011,.011,.011)); me=mx(me,.65) if N=="Dark" else 0.; ro=sub(ro,.08)
    elif N=="Canister": c,ro,me=paint(g.mix((.10,.115,.080),(.13,.145,.105),mid),STEEL,.8); ro=sub(ro,.12)
    elif N=="Steel": c=g.mix((.26,.255,.245),(.40,.39,.375),mid); c=g.mix(c,(.075,.062,.045),K(mx(crev,g.ss(streak,.55,.75)),.70)); c=dirt(c,.6); ro=A(.30,K(mid,.30)); me=.92
    elif N=="Rubber": c=g.mix((.011,.011,.012),(.022,.021,.021),mid); c=dirt(g.mix(c,(.045,.045,.045),K(edge,.4))); ro=.84
    elif N=="Grip": c=(.018,.018,.018); ro=.8
    elif N=="Red": c,ro,me=paint(g.mix((.20,.014,.010),(.15,.012,.009),mid),STEEL,.5)
    elif N in CLOTH:
        c=fabric({"Cloth":(.150,.118,.074),"Molle":(.122,.098,.063),"Web":(.076,.062,.042),"Scarf":(.215,.180,.118),"Blue":(.016,.060,.205),"Patch":(.175,.135,.082)}[N]); ro=A(.86,K(sub(fine,.5),.12))
        if N=="Molle": c=g.mix(g.mix(c,(.74,.73,.72),1.,"MULTIPLY"),c,tape); c=g.mix(c,g.mix(c,(.50,.49,.47),1.,"MULTIPLY"),mx(K(sew,.14),K(g.m("MULTIPLY",g.ss(ab(sub(row,.305)),.035,.01),g.m("GREATER_THAN",.5,g.m("FRACT",K(Z,1/.082)))),.85)))
        if N=="Scarf": c=g.mix(c,g.mix(c,(.62,.60,.56),1.,"MULTIPLY"),K(g.ss(g.noise(P,38,2,.5,(1,1,.25)),.50,.60),.35))
        if N=="Patch": c=marks(c)
    else: c=g.mix((.004,.012,.013),(.009,.026,.026),mid); c=g.mix(c,(.06,.07,.07),K(scratch,.20)); ro=A(.06,K(mid,.08)); me=.1
    if N in CLOTH: ro=g.m("MINIMUM",A(A(ro,A(K(sub(mid,.5),.34),K(sub(fold,.5),-.22))),A(K(edge,-.16),K(crev,.08))),.97)
    elif N not in("Skin","Glass","Lens","Screen","Eye","Hair","Fur"): ro=mx(A(A(ro,K(sub(fine,.5),.26)),K(wear,-.12)),.05)
    if kind=="Beauty":     # the same paint, straight on the model (portrait.py)
        b=g.n("ShaderNodeBsdfPrincipled"); g.set(b.inputs["Base Color"],(*c,1) if isinstance(c,tuple) else c); g.set(b.inputs["Roughness"],ro); g.set(b.inputs["Metallic"],me); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color": k=A(.30,K(ao,.70)); [g.l(k,q) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
for m in bpy.data.materials:
    if m.name!="Glow": g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
bpy.data.objects["PlayerBase_Glow"].hide_render=True
# all in one go, or one mesh's margin would run over the edges of the next one's islands
for o in bpy.context.view_layer.objects: o.select_set(o in objs)
bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); b=sc.render.bake
bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=True,margin=6*size//1024,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
im.filepath_raw=H+f"tex/Ace_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
