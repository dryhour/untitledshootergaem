"""One map of the Reaper's sheet:  blender -b reaper.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333
# a small helper for node trees, from the truck's bake.py
class G:
    def __init__(s,m): m.use_nodes=True; s.t=m.node_tree; s.t.nodes.clear()
    def n(s,kind_,**k):
        q=s.t.nodes.new(kind_); [setattr(q,a,b) for a,b in k.items()]; return q
    def l(s,a,b): s.t.links.new(a,b)
    def set(s,sock,v):
        if isinstance(v,bpy.types.NodeSocket): s.l(v,sock)
        else: sock.default_value=v
    def m(s,op,a,b=0.,c=0.): q=s.n('ShaderNodeMath',operation=op); s.set(q.inputs[0],a); s.set(q.inputs[1],b); s.set(q.inputs[2],c); return q.outputs[0]
    def ss(s,x,a,b): q=s.n('ShaderNodeMapRange',interpolation_type='SMOOTHSTEP'); s.set(q.inputs[0],x); q.inputs[1].default_value=a; q.inputs[2].default_value=b; return q.outputs[0]
    def mix(s,a,b,f,mode='MIX'):
        q=s.n('ShaderNodeMix',data_type='RGBA',blend_type=mode); s.set(q.inputs[0],f); w=lambda v:(*v,1) if isinstance(v,tuple) and len(v)==3 else v; s.set(q.inputs[6],w(a)); s.set(q.inputs[7],w(b)); return q.outputs[2]
    def noise(s,vec,scale,det=5,rough=.6,stretch=None):
        if stretch: mp=s.n('ShaderNodeMapping'); mp.inputs[3].default_value=stretch; s.l(vec,mp.inputs[0]); vec=mp.outputs[0]
        q=s.n('ShaderNodeTexNoise'); s.l(vec,q.inputs['Vector']); q.inputs['Scale'].default_value=scale; q.inputs['Detail'].default_value=det; q.inputs['Roughness'].default_value=rough; return q.outputs[0]
OWN=lambda o:"Eye" in o.name or "Mouth" in o.name      # these wear pictures of their own
objs=[o for o in bpy.data.objects if o.type=="MESH" and not OWN(o)]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
SKINP="Skin"; WEARP=("Shirt","Trousers","Boot","Sole"); CLOTHP=("Panel","Lining","Mantle","Hood","Wrap")
def build(m):
    if m.name=="Loc" and kind=="Beauty":      # (the locs share pictures, so the portrait takes the baked ones)
        g=G(m); b=g.n("ShaderNodeBsdfPrincipled"); u=g.n("ShaderNodeUVMap"); u.uv_map="UVMap"; T=[]
        for f,cs in(("Color","sRGB"),("Normal","Non-Color")): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(H+f"tex/Reaper_{f}.png",check_existing=True); t.image.colorspace_settings.name=cs; g.l(u.outputs[0],t.inputs[0]); T.append(t.outputs[0])
        q=g.n("ShaderNodeNormalMap"); q.uv_map="UVMap"; q.inputs["Strength"].default_value=1.4; g.l(T[1],q.inputs["Color"]); b.inputs["Roughness"].default_value=.75; b.inputs["Specular IOR Level"].default_value=.25; g.l(T[0],b.inputs["Base Color"]); g.l(q.outputs[0],b.inputs["Normal"]); g.l(b.outputs[0],g.n("ShaderNodeOutputMaterial").inputs[0]); return g
    if m.name=="Mouth":      # (only for the portrait: it wears a picture of its own)
        g=G(m); t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(H+"../agents/Mouth.png",check_existing=True); b=g.n("ShaderNodeBsdfPrincipled"); b.inputs["Roughness"].default_value=.5; g.l(t.outputs[0],b.inputs["Base Color"]); g.l(b.outputs[0],g.n("ShaderNodeOutputMaterial").inputs[0]); return g
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a)
    u=g.n("ShaderNodeUVMap"); u.uv_map="old"; OLD=u.outputs[0]; uq=g.n("ShaderNodeSeparateXYZ"); g.l(OLD,uq.inputs[0]); OU,OV=uq.outputs[:2]
    def pic(f,cs="Non-Color"): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(H+"tex/"+f,check_existing=True); t.image.colorspace_settings.name=cs; g.l(OLD,t.inputs[0]); return t.outputs[0]
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); fold=g.noise(P,5.0,4,.55,(1,1,1.8)); out=g.n("ShaderNodeOutputMaterial")
    GAR=("Shirt","Trousers","Panel","Lining","Mantle","Hood","Wrap"); CLOTH=GAR+("Bag","Strap","Web","Pouch"); HARD=("Steel","Pouch","Strap","Web","Bag")
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side)); weave=A(K(sin(K(U,250.)),.5),K(sin(K(Z,250.)),.5)); slub=g.noise(P,38,3,.6,(.12,.12,1.)); slub2=g.noise(P,38,3,.6,(1.,1.,.10)); thread=A(K(slub,.5),K(slub2,.5))
    pq=None
    if N in WEARP or N in CLOTHP: pq=g.n("ShaderNodeSeparateColor"); g.l(pic("P_wear.png" if N in WEARP else "P_cloth.png"),pq.inputs[0]); PK,ST,PH=pq.outputs[:3]
    if N=="Loc":      # rolled and matted, two strands wound round each other, lumps where it was twisted again
        tw=ab(sin(K(A(A(K(OU,2.),K(OV,12.)),K(sub(g.noise(P,7,3,.6),.5),1.7)),3.14159))); lump=g.noise(P,17,3,.6); fuzz=g.noise(P,85,4,.75); hs=A(A(K(g.m("POWER",tw,.55),.48),K(lump,.66)),K(fuzz,.44))
    if N=="Rope": strand=ab(sin(K(A(K(OU,1.5),K(OV,17.)),3.14159))); fib=g.noise(P,95,3,.7,(1,1,.4)); hs=A(K(g.m("POWER",strand,.6),.85),K(fib,.30))
    if kind in("Normal","Beauty"):
        nrm=None
        if N==SKINP or N in WEARP or N in CLOTHP:
            q=g.n("ShaderNodeNormalMap",space="OBJECT"); g.l(pic({SKINP:"N_skin.exr"}.get(N,"N_wear.exr" if N in WEARP else "N_cloth.exr")),q.inputs["Color"]); nrm=q.outputs[0]
            if N=="Lining": nrm=None
        elif N in HARD: nrm=bv.outputs[0]
        cr=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); cloth=A(A(K(fold,1.9),A(K(fine,.30),K(thread,1.1))),A(K(weave,.05),K(cr,.9)))
        if pq and N in GAR: cloth=A(A(cloth,K(PH,.95)),K(ST,.45))
        if N=="Skin": mk=g.n("ShaderNodeSeparateColor"); g.l(pic("Skin_Mask.png"),mk.inputs[0]); h=A(K(mk.outputs[0],.80),A(K(g.noise(P,120,3,.7),.22),K(fine,.20)))
        elif N in("Loc","Rope"): h=hs
        elif N in("Boot","Sole"): h=A(K(mid,.8),A(K(fine,.35),K(g.ss(g.noise(P,20,3,.5,(1,1,1.6)),.47,.60),.35)))
        elif N in CLOTH: h=cloth
        else: h=A(K(mid,.26),K(fine,.24))
        q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value={"Skin":.55,"Loc":1.,"Rope":1.}.get(N,.75 if N in CLOTH else .5); q.inputs["Distance"].default_value={"Skin":.0045,"Loc":.022,"Rope":.013}.get(N,.0185 if N in CLOTH else .012)/S; g.l(h,q.inputs["Height"]); 
        if nrm: g.l(nrm,q.inputs["Normal"])
        nrm=q.outputs[0]
        if kind=="Normal": b=g.n("ShaderNodeBsdfDiffuse"); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    if N in HARD: dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    else: edge=g.ss(geo.outputs["Pointiness"],.52,.60)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25); ro=.5; me=0.
    mul=lambda c,q,f:g.mix(c,g.mix(c,q,1.,"MULTIPLY"),f)
    MUD=(.105,.074,.044); DUST=(.235,.185,.125)
    def fabric(a,k=1.,mud=0.,var=.75):
        c=g.mix(a,tuple(q*var for q in a),g.ss(big,.40,.62)); c=mul(c,(.55,.55,.57),K(g.ss(fold,.52,.32),.8)); c=mul(c,(.60,.58,.56),K(g.ss(thread,.52,.40),.55)); c=g.mix(c,tuple(min(q*1.55+.02,1) for q in a),K(g.ss(thread,.52,.64),.38))
        c=g.mix(c,tuple(q*1.35+.035 for q in a),K(g.ss(A(mid,K(fold,.6)),.84,1.02),.55*k)); c=mul(c,(.42,.38,.34),K(g.ss(A(g.noise(P,2.6,5,.65),K(mid,.35)),.72,.86),.60*k)); c=mul(c,(.40,.38,.36),K(crev,.75)); c=g.mix(c,DUST,K(K(g.ss(NZ,.35,.95),g.ss(mid,.40,.62)),.30*k))      # stains, wear, dust on what faces up
        if mud: c=g.mix(c,MUD,K(g.ss(A(Z,K(sub(mid,.5),.9)),mud,mud-.75),K(g.ss(A(fine,K(mid,.8)),.70,1.02),.85)))
        return c
    def patched(c,base):
        """the patches: other cloth, dirty all the same; thread round them"""
        for lo,hi,col in((.2,.5,(.082,.088,.092)),(.5,.8,(.175,.125,.072)),(.8,1.1,(.088,.046,.032))): on=K(g.ss(PK,lo,lo+.02),g.ss(PK,hi,hi-.02)); c=g.mix(c,fabric(col,1.),on)
        c=mul(c,(.35,.33,.31),K(g.ss(PH,.99,.60),g.ss(PK,.1,.2))); c=mul(c,(.22,.2,.18),K(g.ss(PH,.05,.02),g.ss(PH,.005,.012))); return g.mix(c,(.30,.245,.165),K(ST,.80))
    ro=A(.90,K(sub(fine,.5),.10))
    if N=="Skin":
        c=pic("Skin_Color.png","sRGB"); mk=g.n("ShaderNodeSeparateColor"); g.l(pic("Skin_Mask.png"),mk.inputs[0]); m_=mk.outputs[1]; ro=A(A(.655,K(sub(fine,.5),.14)),K(m_,.16)); ro=A(ro,K(K(g.ss(Z,5.69,5.72),K(g.ss(Z,5.80,5.75),g.ss(Y,-.50,-.54))),-.06))
    elif N=="Loc": c=g.mix((.0050,.0042,.0038),(.0185,.0140,.0112),g.ss(hs,.55,1.15)); c=g.mix(c,(.042,.027,.018),K(g.ss(OV,.62,1.),K(g.ss(hs,.7,1.2),.65))); c=g.mix(c,(.07,.058,.045),K(g.ss(A(mid,K(fuzz,.5)),.92,1.05),.15)); ro=A(.80,K(sub(fuzz,.5),.20))
    elif N=="Panel": c=patched(fabric((.112,.080,.053),1.,3.0),0)
    elif N=="Lining": c=fabric((.060,.047,.035),.5,2.9)
    elif N=="Mantle": c=patched(fabric((.094,.074,.056),1.),0)
    elif N=="Hood": c=patched(fabric((.083,.064,.048),1.),0)
    elif N=="Wrap": c=fabric((.255,.205,.142),1.2,1.75); c=mul(c,(.45,.38,.30),K(g.ss(A(mid,K(streak,.4)),.70,.90),.7))
    elif N=="Shirt":
        c=patched(fabric((.200,.172,.128),1.,0),0); line_=mx(g.ss(ab(sub(X,.012)),.0065,.0035),0.); c=mul(c,(.35,.33,.30),K(line_,K(g.ss(Z,4.25,4.27),g.ss(NY,-.2,-.5))))      # buttoned half way
        r=g.m("SQRT",A(K(X,X),K(A(Y,.02),A(Y,.02)))); und=K(g.ss(sub(Z,A(5.03,K(ab(X),1.0))),.0,.012),g.ss(NY,.25,.0)); c=g.mix(c,fabric((.075,.030,.022),.6),und)      # another shirt under it
    elif N=="Trousers": c=patched(fabric((.074,.066,.055),1.2,2.1),0)
    elif N=="Bag": c=fabric((.150,.104,.060),1.1)
    elif N=="Strap": c=g.mix(g.mix((.050,.028,.015),(.080,.048,.026),mid),(.15,.105,.065),K(edge,.6)); ro=.68
    elif N=="Web": c=fabric((.075,.072,.040),.9); ro=.86
    elif N=="Pouch": c=fabric((.068,.068,.038),1.); ro=.86
    elif N=="Rope": c=g.mix((.085,.056,.028),(.300,.220,.125),g.ss(hs,.35,1.0)); c=mul(c,(.55,.48,.40),K(g.ss(mid,.48,.64),.6)); ro=.92
    elif N=="Boot": c=g.mix(g.mix((.040,.024,.014),(.068,.042,.025),mid),(.155,.110,.072),K(g.ss(A(mid,K(fine,.6)),.74,.96),.55)); c=g.mix(c,MUD,K(g.ss(A(Z,K(sub(mid,.5),.6)),.42,.05),.75)); c=mul(c,(.3,.27,.25),K(crev,.8)); lace=K(K(g.ss(ab(X),.24,.25),g.ss(ab(sub(ab(X),.365)),.085,.078)),K(g.ss(Z,.44,.46),g.ss(NY,-.35,-.55))); row=ab(sub(g.m("FRACT",K(A(Z,K(ab(sub(ab(X),.365)),.55)),1/.095)),.5)); c=g.mix(c,(.20,.155,.095),K(lace,g.ss(row,.13,.08))); ro=A(.62,K(mid,.25))
    elif N=="Sole": c=g.mix(g.mix((.018,.016,.014),(.035,.030,.025),mid),MUD,K(g.ss(mid,.42,.6),.6)); ro=.92
    else: c=g.mix((.155,.120,.066),(.24,.19,.11),mid); c=g.mix(c,(.085,.036,.014),g.ss(A(mid,K(fine,.4)),.62,.80)); ro=A(.45,K(mid,.3)); me=.75      # old brass, going to rust
    if N in CLOTH: ro=g.m("MINIMUM",A(A(ro,K(sub(mid,.5),.18)),A(K(edge,-.06),K(crev,.05))),.98)
    if kind=="Beauty":
        b=g.n("ShaderNodeBsdfPrincipled"); g.set(b.inputs["Base Color"],(*c,1) if isinstance(c,tuple) else c); g.set(b.inputs["Roughness"],ro); g.set(b.inputs["Metallic"],me); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color":
        k=A(.40,K(ao,.60)) if N not in("Loc",) else 1.
        [g.set(q,k) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
import numpy as np
if __name__=="__main__" and kind!="Beauty":
    for m in bpy.data.materials:
        if m.name not in("Eye","Mouth") and m.users>(1 if m.use_fake_user else 0): g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
    for o in bpy.context.view_layer.objects: o.select_set(o in objs)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); b=sc.render.bake; u=bpy.context.object.data.uv_layers; u.active=u["UVMap"]; u["UVMap"].active_render=True
    bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=True,margin=6*size//1024,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
    im.filepath_raw=H+f"tex/Reaper_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
