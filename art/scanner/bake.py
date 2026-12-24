"""One map of Zemlya's sheet:  blender -b scanner.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os,json
import numpy as np
H=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,H); from nodes import G
kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333; CT=H+"../character/textures/PlayerBaseFemale_Skin_"
objs=[o for o in bpy.data.objects if o.type=="MESH" and "Eye" not in o.name]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
DEC=json.load(open(H+"decals.json")); PALE=(.665,.445,.355); BLOND=((.30,.185,.085),(.60,.43,.24),(.86,.70,.47))
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a)
    def at(o,p=None): q=g.n("ShaderNodeVectorMath",operation="ADD"); g.l(p or P,q.inputs[0]); q.inputs[1].default_value=o; return q.outputs[0]
    def snap(c): q=g.n("ShaderNodeVectorMath",operation="SNAP"); g.l(P,q.inputs[0]); q.inputs[1].default_value=(c,c,c); return q.outputs[0]
    def pic(k,uv,cs): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(CT+k+".png",check_existing=True); t.image.colorspace_settings.name=cs; g.l(uv,t.inputs[0]); return t.outputs[0]
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); fold=g.noise(P,5.0,4,.55,(1,1,1.8))
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; out=g.n("ShaderNodeOutputMaterial")
    side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side)); SOFT=("Uniform","Under","Pack"); CLOTH=SOFT+("Cloth","Molle","Web","Glove","Patch","Tie")
    row=ab(sub(g.m("FRACT",K(Z,1/.082)),.5)); tape=g.ss(row,.31,.26); sew=K(tape,g.ss(ab(sub(g.m("FRACT",A(K(U,1/.118),.5)),.5)),.045,.02)); weave=A(K(sin(K(U,330.)),.5),K(sin(K(Z,330.)),.5)); rib=sin(K(A(X,K(Y,.6)),260.)); rip=mx(g.ss(ab(sub(g.m("FRACT",K(U,1/.045)),.5)),.42,.49),g.ss(ab(sub(g.m("FRACT",K(Z,1/.045)),.5)),.42,.49))
    if N in("Skin","Hair"): u=g.n("ShaderNodeUVMap"); u.uv_map="old"; OLD=u.outputs[0]
    hs=hw=hb=mid
    if N=="Hair":      # hairs run along v; u is studs across them
        hs=g.noise(OLD,40,2,.7,(1,.010,1)); hw=g.noise(OLD,24,3,.6,(1,.018,1)); hb=g.noise(OLD,9,2,.5,(1,.07,1))
    if N=="Skin":
        at_=g.n("ShaderNodeAttribute",attribute_name="root"); root=at_.outputs["Fac"]
    crease=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); grid=mx(g.ss(ab(sub(g.m("FRACT",K(U,1/.066)),.5)),.36,.47),g.ss(ab(sub(g.m("FRACT",K(Z,1/.066)),.5)),.36,.47))      # deeper cloth (2026-12-23): creases and ripstop squares big enough for the sheet to show
    if kind in("Normal","Beauty"):
        cloth=A(A(K(fold,2.6),A(K(fine,.34),A(K(weave,.03),K(rip,.10)))),A(K(crease,1.1),K(grid,.10))); h={"Rubber":A(K(mid,.4),K(fine,.4)),"Glass":None,"Screen":None,"Skin":None,"Hair":A(K(hs,2.2),A(K(hw,3.0),K(hb,1.6))),"Web":A(K(fine,.3),K(g.ss(ab(sub(g.m("FRACT",K(A(U,Z),1/.03)),.5)),.1,.4),.08)),"Molle":A(A(K(fold,1.3),K(fine,.35)),A(K(tape,.8),K(sew,-.15))),"Under":A(K(fold,1.4),A(K(fine,.35),K(rib,.12))),"Glove":A(K(mid,.9),K(fine,.6)),"Boot":A(K(mid,.8),K(fine,.6)),"Patch":K(fine,.5)}.get(N,cloth if N in CLOTH else A(K(mid,.26),K(fine,.24)))
        b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0]
        if N=="Skin": q=g.n("ShaderNodeNormalMap"); q.uv_map="old"; g.l(pic("Normal",OLD,"Non-Color"),q.inputs["Color"]); q.inputs["Strength"].default_value=.7; nrm=q.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=.70 if N=="Hair" else .75 if N in CLOTH else .40; q.inputs["Distance"].default_value=(.0065 if N=="Hair" else .0075)/S*(1. if N in("Skin","Hair","Fur") else 2.6 if N in CLOTH else 1.8); g.l(h,q.inputs["Height"]); g.l(nrm if N!="Hair" else geo.outputs["Normal"],q.inputs["Normal"]); nrm=q.outputs[0]
        if kind=="Normal": g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=(.045 if N=="Skin" else .20)/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.55,.76)); scratch=g.ss(scr,.675,.71); ro=.5; me=0.; EARTH=(.150,.110,.068)
    mud=K(g.ss(A(Z,K(mid,.9)),1.00,.25),g.ss(A(mid,K(fine,.3)),.45,.75)); knee=K(K(g.ss(ab(sub(Z,1.95)),.32,.08),g.ss(NY,0,-.5)),g.ss(A(mid,K(fine,.4)),.55,.85))
    def dirty(c,k=1.): return g.mix(c,EARTH,K(A(K(mud,.42),K(knee,.18)),k))
    def marks(c,col,f_):
        for f,s,cx,cz,w,h in DEC:
            if f!="map" and N!="Patch" or f=="map" and N!="Screen": continue
            u={"-Y":X,"+Y":K(X,-1.),"+X":Y,"-X":K(Y,-1.)}[s]; cx=-cx if s in("+Y","-X") else cx; n=K({"X":NX,"Y":NY}[s[1]],1. if s[0]=="+" else -1.); cb=g.n("ShaderNodeCombineXYZ"); g.set(cb.inputs[0],A(K(sub(u,cx),1/w),.5)); g.set(cb.inputs[1],A(K(sub(Z,cz),1/h),.5)); t=g.n("ShaderNodeTexImage",extension="EXTEND" if f=="map" else "CLIP"); t.image=bpy.data.images.load(H+f"tex/d_{f}.png",check_existing=True); t.image.colorspace_settings.name="sRGB" if f=="map" else "Non-Color"; g.l(cb.outputs[0],t.inputs[0]); on=g.ss(n,.45,.6)
            c=g.mix(c,t.outputs[0],on) if f=="map" else g.mix(c,col,K(t.outputs[0],on))
        return c
    def flora(k=1.):      # green digital camouflage: small squares, four colors
        p,p2=snap(.030),snap(.015); z=(1,1,.72); w=K(sub(g.noise(p2,30,1,.5),.5),.10); a=A(g.noise(p,5.2,3,.62,z),w); b=A(g.noise(at((7.3,2.1,4.7),p),5.8,3,.62,z),w); d=A(g.noise(at((3.1,9.2,1.3),p),7.0,3,.62,z),w)
        c=g.mix((.190,.212,.108),(.078,.104,.044),g.m("GREATER_THAN",a,.485)); c=g.mix(c,(.066,.050,.032),g.m("GREATER_THAN",b,.565)); return g.mix(c,(.018,.021,.016),g.m("GREATER_THAN",d,.605))
    def paint(c,bare,k,under=(.040,.041,.043)):
        c=g.mix(c,g.mix(c,(.32,.33,.34),1.,"MULTIPLY"),K(crev,.75)); c=g.mix(c,under,K(g.ss(A(edge,K(mid,.6)),.66,.82),k)); w=mx(K(wear,.7*k),K(scratch,.30*k)); return dirty(g.mix(c,bare,w),.8),sub(A(.62,K(sub(fine,.5),.25)),K(w,.22)),K(w,.8)
    def fabric(a,k=1.):
        mul=lambda c,q,f:g.mix(c,g.mix(c,q,1.,"MULTIPLY"),f); a=a if not isinstance(a,tuple) else g.mix(a,tuple(q*.86 for q in a),big)
        c=mul(a,(.66,.66,.64),g.ss(fold,.52,.34)); c=g.mix(c,g.mix(c,(.42,.44,.32),.35),K(mx(K(edge,.7),g.ss(fold,.56,.72)),.26*k)); c=mul(c,(.82,.82,.81),K(g.ss(weave,-.1,.6),.10)); c=mul(c,(.36,.36,.35),K(crev,.80)); c=mul(c,(.66,.63,.58),K(g.ss(A(mid,K(streak,.5)),.90,1.05),.45)); return dirty(c,.4 if N=="Glove" else 1.)
    if N=="Skin":
        raw=pic("Color",OLD,"sRGB"); bw=g.n("ShaderNodeRGBToBW"); g.l(raw,bw.inputs[0]); dark=g.ss(bw.outputs[0],.155,.060); c=g.mix(raw,SKIN,1.,"MULTIPLY"); c=g.mix(c,PALE,.22); fx=ab(X)
        brow=K(K(g.ss(ab(sub(Z,5.985)),.062,.045),K(g.ss(fx,.020,.035),g.ss(fx,.225,.205))),g.ss(NY,0.,-.3))
        c=g.mix(c,PALE,K(dark,K(g.ss(Z,5.93,5.95),sub(1.,brow)))); c=g.mix(c,g.mix((.20,.115,.055),(.42,.28,.15),g.ss(g.noise(P,130,2,.6,(.35,1,1)),.40,.60)),K(K(dark,brow),.80))
        ex=K(sub(fx,.108),1/.053); ez=K(sub(Z,5.879),1/.0285); er=g.m("SQRT",A(K(ex,ex),K(ez,ez))); front=g.ss(NY,.1,-.1)
        c=g.mix(c,(.050,.030,.022),K(K(K(g.ss(er,1.26,1.08),front),g.ss(Z,5.878,5.894)),.80)); c=g.mix(c,(.36,.17,.13),K(K(K(g.ss(er,1.22,1.05),front),g.ss(Z,5.874,5.860)),.35)); c=g.mix(c,g.mix(c,(.74,.60,.57),1.,"MULTIPLY"),K(g.ss(er,2.3,1.2),.22))      # lashes, and the shade round the eyes
        lips=K(K(g.ss(fx,.092,.070),g.ss(ab(sub(Z,5.638)),.036,.026)),front); c=g.mix(c,g.mix(c,(.86,.62,.62),1.,"MULTIPLY"),K(lips,.45))
        seam=K(K(g.ss(ab(sub(Z,5.6405)),.0075,.0030),g.ss(fx,.088,.076)),front); c=g.mix(c,(.10,.030,.028),K(seam,.80))
        flush=K(K(g.ss(ab(sub(fx,.165)),.085,.0),g.ss(ab(sub(Z,5.755)),.075,.0)),front); c=g.mix(c,g.mix(c,(1.,.80,.78),1.,"MULTIPLY"),K(flush,.55)); nose=K(g.ss(fx,.045,.01),g.ss(ab(sub(Z,5.75)),.05,.01)); c=g.mix(c,g.mix(c,(1.,.88,.86),1.,"MULTIPLY"),K(nose,.6))
        hh=g.noise(P,85,3,.7,(1,1,.35)); c=g.mix(c,g.mix((.44,.29,.155),BLOND[1],g.ss(hh,.35,.60)),K(g.ss(A(root,K(sub(hh,.5),.085)),.034,-.004),.95)); ro=A(.50,K(sub(fine,.5),.12))      # the roots of her hair
    elif N=="Hair":
        c=g.mix(BLOND[0],BLOND[1],g.ss(A(K(hs,.65),K(hw,.35)),.36,.54)); c=g.mix(c,BLOND[2],K(g.ss(A(K(hs,.6),K(hb,.4)),.50,.66),.80)); c=g.mix(c,g.mix(c,(.42,.33,.24),1.,"MULTIPLY"),K(crev,.60)); c=g.mix(c,g.mix(c,(.70,.62,.52),1.,"MULTIPLY"),K(g.ss(hb,.48,.36),.45)); ro=A(.40,K(sub(hs,.5),.30))
    elif N in("Uniform","Pack"): c=fabric(flora()); ro=A(.86,K(sub(fine,.5),.12))
    elif N in CLOTH:
        c=fabric({"Under":(.052,.066,.032),"Cloth":(.092,.108,.050),"Molle":(.078,.092,.043),"Web":(.045,.052,.028),"Glove":(.026,.029,.021),"Patch":(.040,.047,.026),"Tie":(.030,.038,.022)}[N],.5 if N in("Glove","Patch","Tie") else 1.); ro=A(.84,K(sub(fine,.5),.12)) if N!="Glove" else A(.62,K(mid,.2))
        if N=="Molle": c=g.mix(g.mix(c,(.72,.73,.74),1.,"MULTIPLY"),c,tape); c=g.mix(c,g.mix(c,(.48,.48,.49),1.,"MULTIPLY"),mx(K(sew,.14),K(g.m("MULTIPLY",g.ss(ab(sub(row,.305)),.035,.01),g.m("GREATER_THAN",.5,g.m("FRACT",K(Z,1/.082)))),.85)))
        if N=="Under": c=g.mix(c,g.mix(c,(.72,.72,.72),1.,"MULTIPLY"),K(g.ss(rib,0,.6),.4))
        if N=="Patch": c=marks(c,(.50,.52,.36),0)
    elif N=="Pad": c=(.016,.017,.014); ro=.75
    elif N=="Boot": c=g.mix((.016,.0155,.015),(.030,.028,.026),mid); c=dirty(g.mix(g.mix(c,(.006,.006,.006),K(crev,.7)),(.075,.066,.056),K(wear,.7)),.9); ro=A(.40,K(mid,.30))
    elif N in("Sole","Rubber"): c=g.mix((.012,.012,.013),(.024,.024,.025),mid); c=dirty(g.mix(c,(.05,.05,.052),K(edge,.4)),.9); ro=.84
    elif N=="Shell": c,ro,me=paint(g.mix((.070,.085,.040),(.088,.104,.050),mid),(.10,.10,.09),.7)
    elif N=="Amber": c,ro,me=paint((.55,.22,.020),(.3,.2,.1),.4)
    elif N in("Dark","Poly"): c,ro,me=paint(g.mix((.017,.0175,.0185),(.026,.0265,.0275),g.ss(big,.3,.7)),(.20,.20,.20) if N=="Dark" else (.07,.07,.07),.75,(.011,.011,.011)); me=mx(me,.65) if N=="Dark" else 0.; ro=sub(ro,.08)
    elif N=="Steel": c=g.mix((.27,.27,.275),(.42,.42,.42),mid); c=dirty(g.mix(c,(.07,.065,.06),K(mx(crev,g.ss(streak,.58,.78)),.55)),.6); ro=A(.28,K(mid,.30)); me=.92
    elif N=="Screen": c=marks((.004,.010,.008),None,1); ro=.12
    else: c=g.mix((.004,.010,.014),(.009,.022,.030),mid); ro=A(.06,K(mid,.08)); me=.1
    if N in CLOTH: ro=g.m("MINIMUM",A(A(ro,A(K(sub(mid,.5),.34),K(sub(fold,.5),-.22))),A(K(edge,-.16),K(crev,.08))),.97)
    elif N not in("Skin","Glass","Lens","Screen","Eye","Hair","Fur"): ro=mx(A(A(ro,K(sub(fine,.5),.26)),K(wear,-.12)),.05)
    if kind=="Beauty":
        b=g.n("ShaderNodeBsdfPrincipled"); g.set(b.inputs["Base Color"],(*c,1) if isinstance(c,tuple) else c); g.set(b.inputs["Roughness"],ro); g.set(b.inputs["Metallic"],me); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color": k=A(.52,K(ao,.48)) if N=="Skin" else 1. if N=="Screen" else A(.36,K(ao,.64)); [g.set(q,k) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
def tone():      # what the shared skin has to be multiplied by to come out pale: measured on her face, not guessed
    o=bpy.data.objects["PlayerBase_Head"]; me=o.data; t=bpy.data.images.load(CT+"Color.png",check_existing=True); w,h=t.size; a=np.empty(w*h*4,np.float32); t.pixels.foreach_get(a); a=a.reshape(h,w,4); uv=me.uv_layers["old"].data; L=[]
    for p in me.polygons:
        if me.materials[p.material_index].name!="Skin" or p.center.z*S>6.05: continue
        for l in p.loop_indices: u=uv[l].uv; L.append(a[int(u.y%1*h)%h,int(u.x%1*w)%w,:3])
    c=np.median(np.array(L),0); lin=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); print("BAKED skin was",np.round(lin,3)); return tuple(float(x) for x in np.minimum(np.array(PALE)/lin,4.))
SKIN=tone()
if __name__=="__main__" and kind!="Beauty":
    for m in bpy.data.materials:
        if m.name!="Eye" and m.users>(1 if m.use_fake_user else 0): g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
    for o in bpy.data.objects:
        if "Eye" in o.name: o.hide_render=True
    for o in bpy.context.view_layer.objects: o.select_set(o in objs)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); b=sc.render.bake; u=bpy.context.object.data.uv_layers; u.active=u["UVMap"]; u["UVMap"].active_render=True
    bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=True,margin=6*size//1024,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
    im.filepath_raw=H+f"tex/Zemlya_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
