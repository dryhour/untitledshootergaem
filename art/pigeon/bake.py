"""One map of Pigeon's sheet:  blender -b pigeon.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333; CT=H+"../character/textures/PlayerBaseFemale_Skin_"
src=open(H+"../towers/truck/bake.py").read(); i=src.index("class G:"); exec(src[i:src.index("im=bpy.data.images.new")])
objs=[o for o in bpy.data.objects if o.type=="MESH" and "Eye" not in o.name]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
DEC=[("name","-Y",-.05,4.765,.230,.084),("name","+Y",0,6.086,.115,.044),("arm","+X",0,4.665,.170,.165),("arm","-X",0,4.665,.170,.165),("swat","+Y",0,4.825,.50,.165),("label","+Y",-.125,4.33,.124,.080),("label","+Y",.125,4.33,.124,.080)]
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a)
    def at(o): q=g.n("ShaderNodeVectorMath",operation="ADD"); g.l(P,q.inputs[0]); q.inputs[1].default_value=o; return q.outputs[0]
    def pic(k,uv,cs): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(CT+k+".png",check_existing=True); t.image.colorspace_settings.name=cs; g.l(uv,t.inputs[0]); return t.outputs[0]
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); fold=g.noise(P,5.0,4,.55,(1,1,1.8)); hair=g.noise(P,60,3,.6,(1,1,.22)); tuft=g.noise(P,16,4,.6)
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; out=g.n("ShaderNodeOutputMaterial")
    side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side)); SOFT=("Uniform","Under","Pack"); CLOTH=SOFT+("Vest","Cloth","Molle","Web","Glove","Patch")
    row=ab(sub(g.m("FRACT",K(Z,1/.082)),.5)); tape=g.ss(row,.31,.26); sew=K(tape,g.ss(ab(sub(g.m("FRACT",A(K(U,1/.118),.5)),.5)),.045,.02)); weave=A(K(sin(K(U,330.)),.5),K(sin(K(Z,330.)),.5)); rib=sin(K(A(X,K(Y,.6)),260.)); quilt=g.ss(ab(sub(g.m("FRACT",K(Z,1/.21)),.5)),.47,.495)
    if N=="Skin": u=g.n("ShaderNodeUVMap"); u.uv_map="old"; OLD=u.outputs[0]
    crease=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); grid=mx(g.ss(ab(sub(g.m("FRACT",K(U,1/.066)),.5)),.36,.47),g.ss(ab(sub(g.m("FRACT",K(Z,1/.066)),.5)),.36,.47))      # deeper cloth (2026-12-23): creases and ripstop squares big enough for the sheet to show
    if kind in("Normal","Beauty"):
        cloth=A(A(K(fold,3.0),A(K(fine,.42),K(weave,.03))),A(K(crease,1.1),K(grid,.10))); h={"Rubber":A(K(mid,.4),K(fine,.4)),"Glass":None,"Skin":None,"Web":A(K(fine,.3),K(g.ss(ab(sub(g.m("FRACT",K(A(U,Z),1/.03)),.5)),.1,.4),.08)),"Molle":A(A(K(fold,1.3),K(fine,.35)),A(K(tape,.8),K(sew,-.15))),"Under":A(K(fold,1.0),A(K(fine,.3),K(rib,.10))),"Hair":A(K(hair,2.2),K(fine,.5)),"Glove":A(K(mid,.9),K(fine,.6)),"Boot":A(K(mid,.8),K(fine,.6)),"Patch":K(fine,.5),"Vest":A(K(fold,1.4),A(K(fine,.40),K(weave,.05))),"Brick":K(fold,1.0)}.get(N,cloth if N in CLOTH else A(K(mid,.26),K(fine,.24)))
        b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0]
        if N=="Skin": q=g.n("ShaderNodeNormalMap"); q.uv_map="old"; g.l(pic("Normal",OLD,"Non-Color"),q.inputs["Color"]); nrm=q.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=1. if N=="Hair" else .75 if N in CLOTH else .40; q.inputs["Distance"].default_value=(.012 if N=="Hair" else .0075)/S*(1. if N in("Skin","Hair","Fur") else 2.6 if N in CLOTH else 1.8); g.l(h,q.inputs["Height"]); g.l(nrm,q.inputs["Normal"]); nrm=q.outputs[0]
        if kind=="Normal": g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.55,.76)); scratch=g.ss(scr,.675,.71); ro=.5; me=0.; DUST=(.150,.132,.108)
    dust=K(g.ss(A(Z,K(mid,.7)),1.05,.30),g.ss(A(mid,K(fine,.5)),.40,.95))
    def cold(c,k=1.): return g.mix(c,DUST,K(dust,.22*k))
    def marks(c,col):
        for f,s,cx,cz,w,h in DEC:
            u={"+Y":K(X,-1.),"-Y":X,"+X":Y,"-X":K(Y,-1.)}[s]; n=K({"X":NX,"Y":NY}[s[1]],1. if s[0]=="+" else -1.); cb=g.n("ShaderNodeCombineXYZ"); g.set(cb.inputs[0],A(K(sub(u,cx),1/w),.5)); g.set(cb.inputs[1],A(K(sub(Z,cz),1/h),.5)); t=g.n("ShaderNodeTexImage",extension="CLIP"); t.image=bpy.data.images.load(H+f"tex/d_{f}.png",check_existing=True); t.image.colorspace_settings.name="Non-Color"; g.l(cb.outputs[0],t.inputs[0]); c=g.mix(c,col,K(t.outputs[0],g.ss(n,.45,.6)))
        return c
    def paint(c,bare,k,under=(.040,.041,.043)):
        c=g.mix(c,g.mix(c,(.32,.33,.34),1.,"MULTIPLY"),K(crev,.75)); c=g.mix(c,under,K(g.ss(A(edge,K(mid,.6)),.66,.82),k)); w=mx(K(wear,.7*k),K(scratch,.30*k)); return cold(g.mix(c,bare,w),.8),sub(A(.62,K(sub(fine,.5),.25)),K(w,.22)),K(w,.8)
    def fabric(a,k=1.):
        mul=lambda c,q,f:g.mix(c,g.mix(c,q,1.,"MULTIPLY"),f); a=a if not isinstance(a,tuple) else g.mix(a,tuple(q*.88 for q in a),big)
        c=mul(a,(.66,.68,.71),g.ss(fold,.52,.34)); c=g.mix(c,g.mix(c,(1.55,1.55,1.60),1.,"MULTIPLY"),K(mx(K(edge,.7),g.ss(fold,.56,.72)),.30*k)); c=mul(c,(.82,.82,.83),K(g.ss(weave,-.1,.6),.10)); c=mul(c,(.40,.41,.43),K(crev,.80)); c=mul(c,(.62,.62,.61),K(g.ss(A(mid,K(streak,.5)),.90,1.05),.45)); return cold(c,.25 if N in("Boot","Glove") else 1.)
    if N=="Skin":
        c=pic("Color",OLD,"sRGB"); c=g.mix(c,SKIN,1.,"MULTIPLY"); fx=ab(X); face=g.ss(NY,.1,-.15); own=g.mix((.185,.080,.043),(.205,.092,.051),mid); c=g.mix(c,own,K(K(K(g.ss(Z,5.915,5.935),g.ss(Z,6.13,6.10)),K(g.ss(fx,.015,.035),g.ss(fx,.25,.22))),face))      # (without the brows the picture has)
        
        c=g.mix(c,g.mix(c,(1.30,1.16,1.08),1.,"MULTIPLY"),K(K(g.ss(ab(sub(fx,.165)),.09,.0),g.ss(ab(sub(Z,5.775)),.07,.0)),K(face,.55)))      # light on the cheekbones
        c=g.mix(c,g.mix(c,(.80,.76,.76),1.,"MULTIPLY"),K(g.ss(mid,.45,.75),.35)); arch=A(5.984,K(g.m("POWER",ab(sub(fx,.140)),2.),-4.6)); half=g.m("MULTIPLY_ADD",g.ss(fx,.10,.20),-.0075,.0160)
        brow=K(K(g.ss(g.m("DIVIDE",ab(sub(Z,arch)),half),1.,.35),K(g.ss(fx,.036,.062),g.ss(fx,.206,.180))),K(face,A(.74,K(g.ss(g.noise(P,120,2,.5,(.30,1,1)),.36,.56),.26)))); c=g.mix(c,(.009,.0065,.0055),K(brow,.94))
        ex=K(sub(fx,.110),1/.053); ez=K(sub(Z,5.879),1/.030); er=g.m("SQRT",A(K(ex,ex),K(ez,ez))); c=g.mix(c,g.mix(c,(.50,.40,.42),1.,"MULTIPLY"),K(K(g.ss(er,2.1,1.1),g.ss(Z,5.870,5.895)),.55)); c=g.mix(c,(.006,.005,.005),K(K(g.ss(er,1.36,1.05),face),K(g.ss(Z,5.868,5.890),.95)))      # shadow on the lids, lashes
        lx=K(X,1/.088); lz=K(sub(Z,5.598),1/.036); lr=A(K(lx,lx),K(lz,lz)); c=g.mix(c,g.mix(c,(.98,.70,.76),1.,"MULTIPLY"),K(K(g.ss(lr,1.15,.65),face),.65)); ro=g.m("MULTIPLY_ADD",K(g.ss(lr,1.1,.6),face),-.16,.52); hl=A(6.040,K(g.m("POWER",fx,2.),-1.1)); c=g.mix(c,(.010,.0075,.0065),K(g.ss(sub(A(Z,K(sub(fine,.5),.05)),hl),0.,.035),.95))
        c=g.mix(c,(.010,.0075,.0065),K(K(g.ss(A(Y,K(sub(fine,.5),.05)),-.215,-.185),g.ss(Z,5.90,5.94)),.93)); c=g.mix(c,(.010,.0075,.0065),K(K(g.ss(A(Y,K(sub(fine,.5),.05)),.015,.045),g.ss(Z,5.545,5.585)),.93))      # her hair, pulled back tight
    elif N=="Uniform": c=fabric((.0165,.0225,.040)); ro=A(.84,K(sub(fine,.5),.12))
    elif N=="Under": c=fabric((.022,.023,.026)); c=g.mix(c,g.mix(c,(.70,.70,.71),1.,"MULTIPLY"),K(g.ss(rib,0,.6),.4)); ro=.86
    elif N=="Hair": c=g.mix(g.mix((.0065,.0055,.005),(.028,.022,.018),g.ss(hair,.42,.68)),(.003,.0025,.0025),K(crev,.8)); ro=A(.40,K(fine,.2))
    elif N in CLOTH:
        c=fabric({"Vest":(.030,.0315,.035),"Pack":(.042,.044,.049),"Cloth":(.046,.048,.053),"Molle":(.036,.0375,.042),"Web":(.018,.0187,.021),"Glove":(.022,.0235,.026),"Patch":(.013,.016,.024)}[N],.5 if N in("Glove","Patch") else 1.); ro=A(.84,K(sub(fine,.5),.12)) if N!="Glove" else A(.60,K(mid,.2))
        if N=="Molle": c=g.mix(g.mix(c,(.66,.67,.69),1.,"MULTIPLY"),c,tape); c=g.mix(c,g.mix(c,(.48,.48,.49),1.,"MULTIPLY"),mx(K(sew,.14),K(g.m("MULTIPLY",g.ss(ab(sub(row,.305)),.035,.01),g.m("GREATER_THAN",.5,g.m("FRACT",K(Z,1/.082)))),.85)))
        if N=="Patch": c=marks(c,(.70,.72,.74))
    elif N=="Pad": c=(.013,.013,.014); ro=.75
    elif N=="Boot": c=g.mix(fabric((.020,.0205,.022),.5),(.07,.07,.072),K(edge,.5)); ro=A(.46,K(mid,.25))
    elif N in("Sole","Rubber"): c=g.mix((.012,.012,.013),(.024,.024,.025),mid); c=cold(g.mix(c,(.05,.05,.052),K(edge,.4)),.8 if N=="Sole" else .3); ro=.80
    elif N=="Helmet": c,ro,me=paint(g.mix((.027,.029,.033),(.036,.038,.043),mid),(.085,.085,.087),.55); ro=A(ro,.10); me=0.
    elif N=="Shell": c,ro,me=paint(g.mix((.040,.042,.047),(.052,.054,.060),mid),(.12,.12,.12),.8); me=0.
    elif N in("Dark","Poly"): c,ro,me=paint(g.mix((.017,.0175,.0185),(.026,.0265,.0275),g.ss(big,.3,.7)),(.20,.20,.20) if N=="Dark" else (.07,.07,.07),.75,(.011,.011,.011)); me=mx(me,.65) if N=="Dark" else 0.; ro=sub(ro,.08)
    elif N=="Canister": c,ro,me=paint(g.mix((.13,.135,.14),(.17,.175,.18),mid),(.33,.33,.33),.8); c=g.mix(c,(.45,.30,.03),K(g.ss(ab(sub(Z,4.395)),.016,.013),.9))
    elif N=="Steel": c=g.mix((.27,.27,.275),(.42,.42,.42),mid); c=g.mix(c,(.07,.065,.06),K(mx(crev,g.ss(streak,.58,.78)),.55)); ro=A(.28,K(mid,.30)); me=.92
    elif N=="Gold": c=g.mix((.62,.38,.10),(.80,.54,.18),mid); ro=.28; me=1.
    elif N=="Brick": c=fabric((.40,.32,.18),.6); ro=A(.40,K(mid,.2))
    elif N=="Label": c=marks(g.mix((.52,.50,.41),(.60,.58,.48),mid),(.03,.03,.03)); ro=.7
    elif N in("Red","Cable","Cord","Lume"): c=g.mix({"Red":(.46,.022,.015),"Cable":(.020,.07,.36),"Cord":(.55,.155,.018),"Lume":(.13,.52,.17)}[N],(.03,.03,.03),K(crev,.5)); ro=.45
    elif N=="Lens": c=g.mix((.018,.021,.026),(.040,.046,.054),g.ss(NZ,-.2,.6)); ro=A(.09,K(mid,.08)); me=.35
    else: c=g.mix((.004,.010,.014),(.009,.022,.030),mid); ro=A(.06,K(mid,.08)); me=.1
    if N in CLOTH: ro=g.m("MINIMUM",A(A(ro,A(K(sub(mid,.5),.34),K(sub(fold,.5),-.22))),A(K(edge,-.16),K(crev,.08))),.97)
    elif N not in("Skin","Glass","Lens","Screen","Eye","Hair","Fur"): ro=mx(A(A(ro,K(sub(fine,.5),.26)),K(wear,-.12)),.05)
    if kind=="Beauty":
        b=g.n("ShaderNodeBsdfPrincipled"); g.set(b.inputs["Base Color"],(*c,1) if isinstance(c,tuple) else c); g.set(b.inputs["Roughness"],ro); g.set(b.inputs["Metallic"],me); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color": k=A(.36,K(ao,.64)); [g.l(k,q) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
import numpy as np
def tone():      # what the woman's own skin has to be multiplied by to come out deep brown: measured round the eyes, not guessed
    o=bpy.data.objects["PlayerBase_Head"]; me=o.data; t=bpy.data.images.load(CT+"Color.png",check_existing=True); w,h=t.size; a=np.empty(w*h*4,np.float32); t.pixels.foreach_get(a); a=a.reshape(h,w,4); uv=me.uv_layers["old"].data; L=[]
    for p in me.polygons:
        if me.materials[p.material_index].name!="Skin" or p.center.z*S>6.05: continue
        for l in p.loop_indices: u=uv[l].uv; L.append(a[int(u.y%1*h)%h,int(u.x%1*w)%w,:3])
    c=np.median(np.array(L),0); lin=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); want=np.array((.195,.086,.047)); print("BAKED skin was",np.round(lin,3)); return tuple(float(x) for x in np.minimum(want/lin,3.))
SKIN=tone()
if __name__=="__main__" and kind!="Beauty":
    for m in bpy.data.materials:
        if m.name!="Eye" and m.name in bpy.data.materials and m.users>(1 if m.use_fake_user else 0): g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
    for o in bpy.context.view_layer.objects: o.select_set(o in objs)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); b=sc.render.bake; u=bpy.context.object.data.uv_layers; u.active=u["UVMap"]; u["UVMap"].active_render=True
    bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=True,margin=6*size//1024,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
    im.filepath_raw=H+f"tex/Pigeon_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
