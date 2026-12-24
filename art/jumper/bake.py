"""One map of Jumper's sheet:  blender -b jumper.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333; CT=H+"../character/textures/PlayerBase_Skin_"
src=open(H+"../towers/truck/bake.py").read(); i=src.index("class G:"); exec(src[i:src.index("im=bpy.data.images.new")])
objs=[o for o in bpy.data.objects if o.type=="MESH" and o.name!="PlayerBase_Glow"]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
DEC=[("name","-Y",-.03,4.748,.225,.088),("cap","-Y",0,6.079,.13,.055),("arm","+X",0,4.46,.185,.145),("arm","-X",0,4.46,.185,.145)]
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a)
    def at(o): q=g.n("ShaderNodeVectorMath",operation="ADD"); g.l(P,q.inputs[0]); q.inputs[1].default_value=o; return q.outputs[0]
    def pic(k,uv,cs): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(CT+k+".png",check_existing=True); t.image.colorspace_settings.name=cs; g.l(uv,t.inputs[0]); return t.outputs[0]
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); fold=g.noise(P,5.0,4,.55,(1,1,1.8)); hair=g.noise(P,60,3,.6,(1,1,.22)); tuft=g.noise(P,16,4,.6)
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; out=g.n("ShaderNodeOutputMaterial")
    side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side)); SOFT=("Parka","Trousers","Cap","Mask","Hood","Pack","Gaiter"); CLOTH=SOFT+("Cloth","Molle","Web","Mat","Glove","Patch")
    row=ab(sub(g.m("FRACT",K(Z,1/.082)),.5)); tape=g.ss(row,.31,.26); sew=K(tape,g.ss(ab(sub(g.m("FRACT",A(K(U,1/.118),.5)),.5)),.045,.02)); weave=A(K(sin(K(U,330.)),.5),K(sin(K(Z,330.)),.5)); rib=sin(K(A(X,K(Y,.6)),260.)); quilt=g.ss(ab(sub(g.m("FRACT",K(Z,1/.21)),.5)),.47,.495)
    if N=="Skin": u=g.n("ShaderNodeUVMap"); u.uv_map="old"; OLD=u.outputs[0]
    crease=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); grid=mx(g.ss(ab(sub(g.m("FRACT",K(U,1/.066)),.5)),.36,.47),g.ss(ab(sub(g.m("FRACT",K(Z,1/.066)),.5)),.36,.47))      # deeper cloth (2026-12-23): creases and ripstop squares big enough for the sheet to show
    if kind in("Normal","Beauty"):
        cloth=A(A(K(fold,3.0),A(K(fine,.42),K(weave,.03))),A(K(crease,1.1),K(grid,.10))); h={"Rubber":A(K(mid,.4),K(fine,.4)),"Glass":None,"Skin":None,"Web":A(K(fine,.3),K(g.ss(ab(sub(g.m("FRACT",K(A(U,Z),1/.03)),.5)),.1,.4),.08)),"Molle":A(A(K(fold,1.3),K(fine,.35)),A(K(tape,.8),K(sew,-.15))),"Mask":A(K(fold,1.2),A(K(fine,.35),K(rib,.10))),"Fur":A(K(tuft,3.4),K(hair,2.6)),"Glove":A(K(mid,.9),K(fine,.6)),"Boot":A(K(mid,.8),K(fine,.6)),"Patch":K(fine,.5),"Mat":A(K(mid,.6),K(fine,.5)),"Cap":A(K(fold,1.8),A(K(fine,.42),K(weave,.03))),"Gaiter":A(K(fold,2.2),K(fine,.4))}.get(N,cloth if N in CLOTH else A(K(mid,.26),K(fine,.24)))
        b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0]
        if N=="Skin": q=g.n("ShaderNodeNormalMap"); q.uv_map="old"; g.l(pic("Normal",OLD,"Non-Color"),q.inputs["Color"]); nrm=q.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=1. if N=="Fur" else .75 if N in CLOTH else .40; q.inputs["Distance"].default_value=(.012 if N=="Fur" else .0075)/S*(1. if N in("Skin","Hair","Fur") else 2.6 if N in CLOTH else 1.8); g.l(h,q.inputs["Height"]); g.l(nrm,q.inputs["Normal"]); nrm=q.outputs[0]
        if kind=="Normal": g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.55,.76)); scratch=g.ss(scr,.675,.71); ro=.5; me=0.; SNOW=(.72,.76,.80); SLUSH=(.20,.205,.205)
    snow=K(g.ss(A(NZ,K(sub(mid,.5),.9)),.70,1.05),g.ss(A(mid,K(fine,.45)),.62,.86)); slush=K(g.ss(A(Z,K(mid,.9)),1.05,.40),g.ss(A(mid,K(fine,.3)),.45,.75))
    def cold(c,k=1.): return g.mix(g.mix(c,SLUSH,K(slush,.55)),SNOW,K(snow,.75*k))
    def marks(c,col):
        for f,s,cx,cz,w,h in DEC:
            u={"-Y":X,"+X":Y,"-X":K(Y,-1.)}[s]; n=K({"X":NX,"Y":NY}[s[1]],1. if s[0]=="+" else -1.); cb=g.n("ShaderNodeCombineXYZ"); g.set(cb.inputs[0],A(K(sub(u,cx),1/w),.5)); g.set(cb.inputs[1],A(K(sub(Z,cz),1/h),.5)); t=g.n("ShaderNodeTexImage",extension="CLIP"); t.image=bpy.data.images.load(H+f"tex/d_{f}.png",check_existing=True); t.image.colorspace_settings.name="Non-Color"; g.l(cb.outputs[0],t.inputs[0]); c=g.mix(c,col,K(t.outputs[0],g.ss(n,.45,.6)))
        return c
    def camo(f,k,d_=0):      # snow camouflage: white, two greys and a few dark flecks, hard edged. f: how small, k: how strong
        z=(1,1,1.7); a=g.noise(P,f,3,.55,z); b=g.noise(at((7.3,2.1,4.7)),f*1.25,3,.55,z); d=g.noise(at((3.1,9.2,1.3)),f*1.6,3,.55,z)
        c=g.mix((.66,.68,.70),(.33,.36,.39),K(g.ss(a,.530-d_,.542-d_),k)); c=g.mix(c,(.155,.180,.205),K(g.ss(b,.578-d_,.590-d_),k)); return g.mix(c,(.040,.048,.058),K(g.ss(d,.640-d_*.8,.652-d_*.8),k))
    def paint(c,bare,k,under=(.040,.041,.043)):
        c=g.mix(c,g.mix(c,(.32,.33,.34),1.,"MULTIPLY"),K(crev,.75)); c=g.mix(c,under,K(g.ss(A(edge,K(mid,.6)),.66,.82),k)); w=mx(K(wear,.7*k),K(scratch,.30*k)); return cold(g.mix(c,bare,w),.8),sub(A(.62,K(sub(fine,.5),.25)),K(w,.22)),K(w,.8)
    def fabric(a,k=1.):
        mul=lambda c,q,f:g.mix(c,g.mix(c,q,1.,"MULTIPLY"),f); a=a if not isinstance(a,tuple) else g.mix(a,tuple(q*.88 for q in a),big)
        c=mul(a,(.66,.68,.71),g.ss(fold,.52,.34)); c=g.mix(c,g.mix(c,(.85,.86,.88),.5),K(mx(K(edge,.7),g.ss(fold,.56,.72)),.30*k)); c=mul(c,(.82,.82,.83),K(g.ss(weave,-.1,.6),.10)); c=mul(c,(.40,.41,.43),K(crev,.80)); c=mul(c,(.62,.62,.61),K(g.ss(A(mid,K(streak,.5)),.90,1.05),.45)); return cold(c,.25 if N in("Boot","Glove") else 1.)
    if N=="Skin":
        c=pic("Color",OLD,"sRGB"); c=g.mix(c,SKIN,1.,"MULTIPLY"); fx=ab(X); arch=A(5.972,K(g.m("POWER",ab(sub(fx,.115)),2.),-3.2)); lo=.017
        brow=K(K(g.ss(ab(sub(Z,A(arch,K(sub(fx,.1),.05)))),.023,.007),K(g.ss(fx,.026,.050),g.ss(fx,.200,.165))),K(g.ss(NY,-.05,-.3),A(.72,K(g.ss(g.noise(P,120,2,.5,(.30,1,1)),.36,.56),.28)))); c=g.mix(c,(.018,.012,.009),K(brow,.94))
        ex=K(sub(fx,.110),1/.052); ez=K(sub(Z,5.877),1/.029); er=g.m("SQRT",A(K(ex,ex),K(ez,ez))); c=g.mix(c,(.020,.013,.010),K(K(g.ss(er,1.34,1.02),g.ss(NY,.1,-.1)),K(g.ss(Z,5.868,5.892),.85))); c=g.mix(c,g.mix(c,(.55,.45,.42),1.,"MULTIPLY"),K(g.ss(er,2.4,1.1),.30))      # lashes, and tired round the eyes
        c=g.mix(c,(.05,.032,.024),K(K(g.ss(ab(Y),.34,.18),g.ss(fx,.20,.24)),.70)); ro=.56       # short hair at the temples, under the flaps
    elif N in SOFT: c=fabric(camo(*{"Parka":(3.0,.95),"Trousers":(3.0,.95),"Cap":(5.0,1.,.040),"Mask":(6.0,1.,.040),"Hood":(3.6,.85),"Pack":(3.6,.95),"Gaiter":(3.2,.75)}[N])); ro=A(.84,K(sub(fine,.5),.12)); c=c if N!="Mask" else g.mix(c,g.mix(c,(.78,.78,.79),1.,"MULTIPLY"),K(g.ss(rib,0,.6),.35))
    elif N=="Fur": c=g.mix(g.mix((.34,.32,.29),(.74,.72,.68),g.ss(A(tuft,K(sub(hair,.5),.9)),.34,.62)),(.13,.12,.11),K(crev,.6)); ro=.95
    elif N in CLOTH:
        c=fabric({"Cloth":(.205,.222,.240),"Molle":(.130,.143,.158),"Web":(.062,.068,.076),"Mat":(.060,.080,.100),"Glove":(.022,.0235,.026),"Patch":(.030,.038,.050)}[N],.5 if N in("Glove","Patch") else 1.); ro=A(.84,K(sub(fine,.5),.12)) if N!="Glove" else A(.60,K(mid,.2))
        if N=="Molle": c=g.mix(g.mix(c,(.72,.73,.74),1.,"MULTIPLY"),c,tape); c=g.mix(c,g.mix(c,(.48,.48,.49),1.,"MULTIPLY"),mx(K(sew,.14),K(g.m("MULTIPLY",g.ss(ab(sub(row,.305)),.035,.01),g.m("GREATER_THAN",.5,g.m("FRACT",K(Z,1/.082)))),.85)))
        if N=="Patch": c=marks(c,(.62,.70,.78))
    elif N=="Pad": c=(.013,.013,.014); ro=.75
    elif N=="Boot": c=g.mix(fabric((.060,.066,.073),.4),(.13,.14,.15),K(edge,.5)); ro=A(.50,K(mid,.25))
    elif N in("Sole","Rubber"): c=g.mix((.012,.012,.013),(.024,.024,.025),mid); c=cold(g.mix(c,(.05,.05,.052),K(edge,.4)),.6); ro=.84
    elif N=="Shell": c,ro,me=paint(g.mix((.34,.36,.38),(.42,.44,.46),mid),(.10,.10,.11),.8)
    elif N in("Dark","Poly"): c,ro,me=paint(g.mix((.017,.0175,.0185),(.026,.0265,.0275),g.ss(big,.3,.7)),(.20,.20,.20) if N=="Dark" else (.07,.07,.07),.75,(.011,.011,.011)); me=mx(me,.65) if N=="Dark" else 0.; ro=sub(ro,.08)
    elif N=="Canister": c,ro,me=paint(g.mix((.46,.48,.49),(.54,.56,.57),mid),(.33,.33,.33),.8); c=g.mix(c,(.03,.10,.16),K(g.ss(ab(sub(Z,4.655)),.016,.013),.9))
    elif N=="Steel": c=g.mix((.27,.27,.275),(.42,.42,.42),mid); c=cold(g.mix(c,(.07,.065,.06),K(mx(crev,g.ss(streak,.58,.78)),.55)),.6); ro=A(.28,K(mid,.30)); me=.92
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
def tone():      # what the man's own skin has to be multiplied by to come out olive: measured round the eyes, not guessed
    o=bpy.data.objects["PlayerBase_Head"]; me=o.data; t=bpy.data.images.load(CT+"Color.png",check_existing=True); w,h=t.size; a=np.empty(w*h*4,np.float32); t.pixels.foreach_get(a); a=a.reshape(h,w,4); uv=me.uv_layers["old"].data; L=[]
    for p in me.polygons:
        if me.materials[p.material_index].name!="Skin" or p.center.z*S>6.05: continue
        for l in p.loop_indices: u=uv[l].uv; L.append(a[int(u.y%1*h)%h,int(u.x%1*w)%w,:3])
    c=np.median(np.array(L),0); lin=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); want=np.array((.325,.178,.100)); print("BAKED skin was",np.round(lin,3)); return tuple(float(x) for x in np.minimum(want/lin,3.))
SKIN=tone()
if __name__=="__main__" and kind!="Beauty":
    for m in bpy.data.materials:
        if m.name!="Glow" and m.name in bpy.data.materials and m.users>(1 if m.use_fake_user else 0): g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
    bpy.data.objects["PlayerBase_Glow"].hide_render=True
    for o in bpy.context.view_layer.objects: o.select_set(o in objs)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); b=sc.render.bake; u=bpy.context.object.data.uv_layers; u.active=u["UVMap"]; u["UVMap"].active_render=True
    bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=True,margin=6*size//1024,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
    im.filepath_raw=H+f"tex/Jumper_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
