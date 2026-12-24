"""One map of Sailor's sheet:  blender -b sailor.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os,json
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333; CT=H+"../character/textures/PlayerBase_Skin_"
sys.path.insert(0,H); from nodes import *
objs=[o for o in bpy.data.objects if o.type=="MESH"]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
DEC=[]      # where the patches ended up (build.py wrote it down): picture, facing, middle, size
for lo,hi in json.load(open(H+"tex/marks.json")):
    c=[(a+b)/2 for a,b in zip(lo,hi)]; w=[b-a for a,b in zip(lo,hi)]
    if abs(c[0])>.8: DEC.append(("arm","+X" if c[0]>0 else "-X",c[1],c[2],w[1],w[2]))
    else: DEC.append(("cap" if c[2]>6 else "back" if c[1]>0 else "name","+Y" if c[1]>0 else "-Y",c[0],c[2],w[0],w[2]))
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a)
    def at(o): q=g.n("ShaderNodeVectorMath",operation="ADD"); g.l(P,q.inputs[0]); q.inputs[1].default_value=o; return q.outputs[0]
    def pic(k,uv,cs,f=CT): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(f+k+".png",check_existing=True); t.image.colorspace_settings.name=cs; g.l(uv,t.inputs[0]); return t.outputs[0]
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); fold=g.noise(P,5.0,4,.55,(1,1,1.8)); hair=g.noise(P,60,3,.6,(1,1,.22)); tuft=g.noise(P,16,4,.6)
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; out=g.n("ShaderNodeOutputMaterial")
    side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side)); SOFT=("Uniform","Trousers","Knee","Tee","Cap","Brim"); CLOTH=SOFT+("Foam","Shell","Pouch","Web","Glove","Patch","Rope")
    weave=A(K(sin(K(U,330.)),.5),K(sin(K(Z,330.)),.5)); rip=g.m("MAXIMUM",g.ss(ab(sub(g.m("FRACT",K(U,1/.030)),.5)),.44,.48),g.ss(ab(sub(g.m("FRACT",K(Z,1/.030)),.5)),.44,.48)); lay=sin(K(A(A(X,Y),K(Z,1.7)),115.))
    hs=g.noise(P,105,3,.6,(1,1,.10)); hs2=g.noise(P,42,3,.55,(1,1,.16)); att=lambda n:(lambda q:(setattr(q,"attribute_name",n),q.outputs["Fac"])[1])(g.n("ShaderNodeAttribute"))
    th=g.m("ARCTAN2",X,K(A(Y,.122),-1.)); panel=g.ss(ab(sub(g.m("FRACT",K(th,6/6.2832)),.5)),.4935,.4975); row=ab(sub(g.m("FRACT",K(sub(Z,K(K(X,X),-.9)),1/.030)),.5))
    line=lambda a,w:g.ss(ab(a),w,w*.55); outer=g.ss(ab(NX),.55,.75); seam=mx(K(line(sub(Y,.03),.0050),outer),0.) if N in("Uniform","Trousers") else K(panel,g.ss(Z,6.33,6.31)) if N=="Cap" else 0.; stitch=K(mx(line(sub(Y,.045),.0030),line(sub(Y,.015),.0030)),outer) if N in("Uniform","Trousers") else 0.
    bf=hf=0.
    if N=="Skin": BE,HA=att("beard"),att("hair"); bf=g.ss(A(BE,K(sub(hs,.5),1.5)),.40,.60); hf=g.ss(A(HA,K(sub(hs,.5),1.3)),.45,.66)
    if N in("Skin","Eye"): u=g.n("ShaderNodeUVMap"); u.uv_map="old"; OLD=u.outputs[0]
    crease=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); grid=mx(g.ss(ab(sub(g.m("FRACT",K(U,1/.066)),.5)),.36,.47),g.ss(ab(sub(g.m("FRACT",K(Z,1/.066)),.5)),.36,.47))      # deeper cloth (2026-12-23): creases and ripstop squares big enough for the sheet to show
    if kind in("Normal","Beauty"):
        cloth=A(A(A(K(fold,2.7),A(K(fine,.40),K(rip,.07))),K(seam,-.75)),A(K(crease,1.1),K(grid,.10))); h={"Rubber":A(K(mid,.4),K(fine,.4)),"Lens":None,"Eye":None,"Frame":None,"Reflect":None,"Strobe":None,"Skin":A(K(bf,A(K(hs,2.2),K(hs2,2.6))),K(hf,A(.3,K(hs,1.3)))),"Web":A(K(fine,.3),K(g.ss(ab(sub(g.m("FRACT",K(A(U,Z),1/.03)),.5)),.1,.4),.08)),"Foam":A(K(fold,1.8),A(K(fine,.40),K(rip,.05))),"Shell":A(K(fold,1.3),K(fine,.4)),"Glove":A(K(mid,.9),K(fine,.6)),"Boot":A(K(mid,.8),K(fine,.6)),"Patch":K(fine,.5),"Rope":K(lay,.9),"Cap":A(K(fold,1.5),A(K(fine,.42),K(seam,-1.1))),"Brim":A(K(fine,.42),K(g.ss(row,.10,.02),-.35))}.get(N,cloth if N in CLOTH else A(K(mid,.26),K(fine,.24)))
        b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0]
        if N=="Skin": q=g.n("ShaderNodeNormalMap"); q.uv_map="old"; g.l(pic("Normal",OLD,"Non-Color"),q.inputs["Color"]); nrm=q.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=.85 if N=="Skin" else .75 if N in CLOTH else .40; q.inputs["Distance"].default_value=(.0055 if N=="Skin" else .0075)/S*(1. if N in("Skin","Hair","Fur") else 2.6 if N in CLOTH else 1.8); g.l(h,q.inputs["Height"]); g.l(nrm,q.inputs["Normal"]); nrm=q.outputs[0]
        if kind=="Normal": g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.55,.76)); scratch=g.ss(scr,.675,.71); ro=.5; me=0.; SALT=(.42,.45,.48)
    salt=K(g.ss(ab(sub(A(Z,K(big,.5)),1.62)),.055,.0),g.ss(A(mid,K(fine,.4)),.62,.82)); wet=g.ss(A(Z,K(mid,.8)),1.75,1.25)      # sea water up to the knees, and the salt it left
    def cold(c,k=1.): return g.mix(g.mix(c,g.mix(c,(.50,.52,.55),1.,"MULTIPLY"),K(wet,.60*k)),SALT,K(salt,.28*k))
    def marks(c,col):
        for f,s,cx,cz,w,h in DEC:
            u={"-Y":X,"+Y":K(X,-1.),"+X":Y,"-X":K(Y,-1.)}[s]; n=K({"X":NX,"Y":NY}[s[1]],1. if s[0]=="+" else -1.); cb=g.n("ShaderNodeCombineXYZ"); g.set(cb.inputs[0],A(K(sub(u,cx),1/w),.5)); g.set(cb.inputs[1],A(K(sub(Z,cz),1/h),.5)); t=g.n("ShaderNodeTexImage",extension="CLIP"); t.image=bpy.data.images.load(H+f"tex/d_{f}.png",check_existing=True); t.image.colorspace_settings.name="Non-Color"; g.l(cb.outputs[0],t.inputs[0]); c=g.mix(c,col,K(t.outputs[0],g.ss(n,.45,.6)))
        return c
    def paint(c,bare,k,under=(.040,.041,.043)):
        c=g.mix(c,g.mix(c,(.32,.33,.34),1.,"MULTIPLY"),K(crev,.75)); c=g.mix(c,under,K(g.ss(A(edge,K(mid,.6)),.66,.82),k)); w=mx(K(wear,.7*k),K(scratch,.30*k)); return cold(g.mix(c,bare,w),.8),sub(A(.62,K(sub(fine,.5),.25)),K(w,.22)),K(w,.8)
    def fabric(a,k=1.):
        mul=lambda c,q,f:g.mix(c,g.mix(c,q,1.,"MULTIPLY"),f); a=a if not isinstance(a,tuple) else g.mix(a,tuple(q*.88 for q in a),big)
        c=mul(a,(.66,.68,.71),g.ss(fold,.52,.34)); c=g.mix(c,g.mix(c,(1.55,1.50,1.42),1.,"MULTIPLY"),K(mx(K(edge,.8),g.ss(fold,.50,.74)),.55*k)); c=mul(c,(.82,.82,.83),K(g.ss(weave,-.1,.6),.10)); c=mul(c,(.40,.41,.43),K(crev,.80)); c=mul(c,(.62,.62,.61),K(g.ss(A(mid,K(streak,.5)),.90,1.05),.45)); return cold(c,.25 if N in("Boot","Glove") else 1.)
    if N=="Skin":
        c=pic("Color",OLD,"sRGB"); c=g.mix(c,SKIN,1.,"MULTIPLY"); fx=ab(X); arch=A(5.958,K(g.m("POWER",ab(sub(fx,.115)),2.),-3.2)); lo=.017
        brow=K(K(g.ss(ab(sub(Z,A(arch,K(sub(fx,.1),.05)))),.017,.006),K(g.ss(fx,.030,.055),g.ss(fx,.195,.155))),K(g.ss(NY,-.05,-.3),A(.70,K(g.ss(g.noise(P,120,2,.5,(.30,1,1)),.36,.56),.30)))); c=g.mix(c,(.014,.010,.008),K(brow,.94))
        le=g.m("SQRT",A(g.m("POWER",K(X,1/.088),2.),g.m("POWER",K(sub(Z,5.584),1/.030),2.))); c=g.mix(c,g.mix(c,(.92,.66,.60),1.,"MULTIPLY"),K(K(g.ss(le,1.05,.75),g.ss(Y,-.35,-.42)),.75))
        warm=g.ss(g.m("SQRT",A(g.m("POWER",sub(fx,.17),2.),g.m("POWER",sub(Z,5.745),2.))),.11,.02); c=g.mix(c,g.mix(c,(1.10,.93,.86),1.,"MULTIPLY"),K(K(warm,g.ss(NY,0.,-.4)),.55)); c=g.mix(c,g.mix(c,(.86,.87,.90),1.,"MULTIPLY"),K(g.ss(mid,.44,.62),.30)); ro=A(.50,K(sub(mid,.5),.25))      # sun on the cheeks, uneven skin
        dark=g.mix(g.mix((.0085,.0062,.0048),(.036,.024,.016),g.ss(hs,.40,.68)),(.0055,.0042,.0036),g.ss(hs2,.50,.36)); c=g.mix(c,g.mix(c,(.50,.46,.45),1.,"MULTIPLY"),K(mx(g.ss(BE,.05,.6),g.ss(HA,.05,.6)),.85)); c=g.mix(c,dark,K(mx(bf,K(hf,.94)),.97)); ro=A(ro,K(mx(bf,hf),.16))
    elif N=="Eye": c=pic("Color",OLD,"sRGB",H+"../character/textures/PlayerBase_Eye_"); ro=.15
    elif N in CLOTH:
        c=fabric({"Uniform":(.026,.052,.128),"Trousers":(.024,.048,.118),"Knee":(.018,.036,.090),"Tee":(.010,.012,.020),"Cap":(.018,.036,.095),"Brim":(.018,.036,.095),"Foam":(.031,.095,.255),"Shell":(.017,.038,.098),"Pouch":(.020,.034,.070),"Web":(.014,.017,.024),"Glove":(.0135,.0145,.017),"Patch":(.012,.024,.070),"Rope":(.50,.49,.44)}[N],.5 if N in("Glove","Patch","Rope") else 1.); ro=A(.84,K(sub(fine,.5),.12)) if N not in("Glove","Foam") else A(.62,K(mid,.2))
        if N in("Uniform","Trousers","Knee"): c=g.mix(c,g.mix(c,(.80,.82,.86),1.,"MULTIPLY"),K(rip,.45))
        if N in("Uniform","Trousers","Cap"): c=g.mix(c,g.mix(c,(.38,.38,.42),1.,"MULTIPLY"),K(seam,.9))
        if N in("Uniform","Trousers"): c=g.mix(c,g.mix(c,(1.7,1.6,1.45),1.,"MULTIPLY"),K(K(stitch,g.ss(ab(sub(g.m("FRACT",K(Z,1/.024)),.5)),.22,.30)),.6))
        if N=="Brim": c=g.mix(c,g.mix(c,(.55,.55,.60),1.,"MULTIPLY"),K(g.ss(row,.09,.03),.55))
        if N=="Rope": c=g.mix(g.mix(c,(.50,.49,.47),1.,"MULTIPLY"),c,g.ss(lay,-.7,.1)); c=g.mix(c,(.03,.12,.38),K(g.ss(sin(K(A(A(X,Y),K(Z,1.7)),57.5)),.80,.92),.9))
        if N=="Patch": c=marks(c,(.62,.70,.78))
    elif N=="Boot": c=g.mix(fabric((.0135,.0140,.0155),.4),(.055,.055,.058),K(edge,.5)); ro=A(.40,K(mid,.28))
    elif N in("Sole","Rubber"): c=g.mix((.012,.012,.013),(.024,.024,.025),mid); c=cold(g.mix(c,(.05,.05,.052),K(edge,.4)),.6); ro=.84
    elif N in("Dark","Poly"): c,ro,me=paint(g.mix((.017,.0175,.0185),(.026,.0265,.0275),g.ss(big,.3,.7)),(.20,.20,.20) if N=="Dark" else (.07,.07,.07),.75,(.011,.011,.011)); me=mx(me,.65) if N=="Dark" else 0.; ro=sub(ro,.08)
    elif N=="Frame": c=g.mix((.010,.010,.011),(.030,.030,.032),K(edge,.6)); ro=.34
    elif N=="Canister": c,ro,me=paint(g.mix((.075,.165,.300),(.095,.200,.350),mid),(.33,.33,.33),.8); c=g.mix(c,(.62,.65,.66),K(g.ss(ab(sub(Z,3.735)),.013,.010),.9))
    elif N=="Orange": c,ro,me=paint(g.mix((.52,.105,.016),(.60,.130,.022),mid),(.60,.24,.10),.35); me=0.
    elif N=="Reflect": c=g.mix((.50,.52,.54),(.64,.66,.68),g.ss(sin(K(A(X,Z),260.)),-.2,.6)); ro=.32
    elif N=="Strobe": c=g.mix((.55,.60,.63),(.80,.84,.86),mid); ro=.14
    elif N=="Steel": c=g.mix((.27,.27,.275),(.42,.42,.42),mid); c=cold(g.mix(c,(.07,.065,.06),K(mx(crev,g.ss(streak,.58,.78)),.55)),.6); ro=A(.28,K(mid,.30)); me=.92
    else: c=g.mix((.012,.020,.034),(.034,.058,.092),g.ss(Z,5.93,5.82)) if N=="Lens" else (.1,.1,.1); ro=.07; me=.55      # dark glass, a little lighter to the bottom
    if N in CLOTH: ro=g.m("MINIMUM",A(A(ro,A(K(sub(mid,.5),.34),K(sub(fold,.5),-.22))),A(K(edge,-.16),K(crev,.08))),.97)
    elif N not in("Skin","Glass","Lens","Screen","Eye","Hair","Fur"): ro=mx(A(A(ro,K(sub(fine,.5),.26)),K(wear,-.12)),.05)
    if kind=="Beauty":
        b=g.n("ShaderNodeBsdfPrincipled"); g.set(b.inputs["Base Color"],(*c,1) if isinstance(c,tuple) else c); g.set(b.inputs["Roughness"],ro); g.set(b.inputs["Metallic"],me); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color": k=A(.36,K(ao,.64)); [g.l(k,q) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
import numpy as np
def tone():      # what the man's own skin has to be multiplied by to come out tan: measured round the eyes, not guessed
    o=bpy.data.objects["PlayerBase_Head"]; me=o.data; t=bpy.data.images.load(CT+"Color.png",check_existing=True); w,h=t.size; a=np.empty(w*h*4,np.float32); t.pixels.foreach_get(a); a=a.reshape(h,w,4); uv=me.uv_layers["old"].data; L=[]
    for p in me.polygons:
        if me.materials[p.material_index].name!="Skin" or p.center.z*S>6.05: continue
        for l in p.loop_indices: u=uv[l].uv; L.append(a[int(u.y%1*h)%h,int(u.x%1*w)%w,:3])
    c=np.median(np.array(L),0); lin=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); want=np.array((.315,.166,.092)); print("BAKED skin was",np.round(lin,3)); return tuple(float(x) for x in np.minimum(want/lin,3.))
SKIN=tone()
if __name__=="__main__" and kind!="Beauty":
    for m in bpy.data.materials:
        if m.name in bpy.data.materials and m.users>(1 if m.use_fake_user else 0): g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
    for o in bpy.context.view_layer.objects: o.select_set(o in objs)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); b=sc.render.bake; u=bpy.context.object.data.uv_layers; u.active=u["UVMap"]; u["UVMap"].active_render=True
    bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=True,margin=6*size//1024,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
    im.filepath_raw=H+f"tex/Sailor_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
