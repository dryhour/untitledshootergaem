"""One map of the Recruit's sheet:  blender -b recruit.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333; CT=H+"../character/textures/PlayerBase_Skin_"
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
objs=[o for o in bpy.data.objects if o.type=="MESH" and "Eye" not in o.name]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
DEC=[("name","-Y",-.2155,4.845,.232,.060),("side","-Y",.2155,4.845,.232,.060),("arm","+X",0,4.535,.135,.175)]
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    nq=g.n("ShaderNodeSeparateXYZ"); g.l(geo.outputs["Normal"],nq.inputs[0]); NX,NY,NZ=nq.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b); mx=lambda a,b:g.m("MAXIMUM",a,b); sin=lambda a:g.m("SINE",a); ab=lambda a:g.m("ABSOLUTE",a)
    def at(o): q=g.n("ShaderNodeVectorMath",operation="ADD"); g.l(P,q.inputs[0]); q.inputs[1].default_value=o; return q.outputs[0]
    def pic(k,uv,cs): t=g.n("ShaderNodeTexImage"); t.image=bpy.data.images.load(CT+k+".png" if k=="Normal" else H+f"tex/Skin_{k}.png",check_existing=True); t.image.colorspace_settings.name=cs; g.l(uv,t.inputs[0]); return t.outputs[0]
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); fold=g.noise(P,5.0,4,.55,(1,1,1.8)); hair=g.noise(P,60,3,.6,(1,1,.22)); tuft=g.noise(P,16,4,.6)
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; out=g.n("ShaderNodeOutputMaterial")
    side=g.ss(ab(NX),.68,.74); U=A(K(X,sub(1.,side)),K(Y,side)); SOFT=("Jacket","Collar","Trousers","Cap"); CLOTH=SOFT+("Cloth","Web","Patch")
    row=ab(sub(g.m("FRACT",K(Z,1/.082)),.5)); tape=g.ss(row,.31,.26); sew=K(tape,g.ss(ab(sub(g.m("FRACT",A(K(U,1/.118),.5)),.5)),.045,.02)); weave=A(K(sin(K(U,330.)),.5),K(sin(K(Z,330.)),.5)); rib=sin(K(A(X,K(Y,.6)),260.)); quilt=g.ss(ab(sub(g.m("FRACT",K(Z,1/.21)),.5)),.47,.495)
    if N=="Skin": u=g.n("ShaderNodeUVMap"); u.uv_map="old"; OLD=u.outputs[0]
    crease=g.m("POWER",sub(1.,ab(sub(K(g.noise(P,3.6,3,.5,(1,1,2.3)),2.),1.))),5.); grid=mx(g.ss(ab(sub(g.m("FRACT",K(U,1/.066)),.5)),.36,.47),g.ss(ab(sub(g.m("FRACT",K(Z,1/.066)),.5)),.36,.47))      # deeper cloth (2026-12-23): creases and ripstop squares big enough for the sheet to show
    if kind in("Normal","Beauty"):
        cloth=A(A(K(fold,3.0),A(K(fine,.42),K(weave,.03))),A(K(crease,1.1),K(grid,.10))); h={"Glass":None,"Skin":K(pic("Mask",OLD,"Non-Color"),.55) if N=="Skin" else None,"Web":A(K(fine,.3),K(g.ss(ab(sub(g.m("FRACT",K(A(U,Z),1/.022)),.5)),.1,.4),.10)),"Boot":A(K(mid,.5),A(K(fine,.35),K(g.ss(g.noise(P,34,2,.5),.45,.62),.25))),"Patch":A(K(fine,.3),K(weave,.05)),"Cap":A(K(fold,1.0),A(K(fine,.36),K(weave,.04)))}.get(N,cloth if N in CLOTH else A(K(mid,.26),K(fine,.24)))
        b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0]
        if N=="Skin": q=g.n("ShaderNodeNormalMap"); q.uv_map="old"; g.l(pic("Normal",OLD,"Non-Color"),q.inputs["Color"]); nrm=q.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=.75 if N in CLOTH else .40; q.inputs["Distance"].default_value=(.004 if N=="Skin" else .0075)/S*(1. if N in("Skin","Hair","Fur") else 2.6 if N in CLOTH else 1.8); g.l(h,q.inputs["Height"]); g.l(nrm,q.inputs["Normal"]); nrm=q.outputs[0]
        if kind=="Normal": g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.55,.76)); scratch=g.ss(scr,.675,.71); ro=.5; me=0.;
    def cold(c,k=1.): return c      # (nothing on him but his clothes: he is new here)
    def marks(c,col):
        for f,s,cx,cz,w,h in DEC:
            u={"-Y":X,"+X":Y,"-X":K(Y,-1.)}[s]; n=K({"X":NX,"Y":NY}[s[1]],1. if s[0]=="+" else -1.); cb=g.n("ShaderNodeCombineXYZ"); g.set(cb.inputs[0],A(K(sub(u,cx),1/w),.5)); g.set(cb.inputs[1],A(K(sub(Z,cz),1/h),.5)); t=g.n("ShaderNodeTexImage",extension="CLIP"); t.image=bpy.data.images.load(H+f"tex/d_{f}.png",check_existing=True); t.image.colorspace_settings.name="Non-Color"; g.l(cb.outputs[0],t.inputs[0]); c=g.mix(c,col,K(t.outputs[0],g.ss(n,.45,.6)))
        return c
    def camo(f,k=1.):      # woodland: green, with earth brown, a paler green and black branches laid over it, hard edged. f: how small
        z=(1,1,1.55); a=g.noise(P,f,2.5,.5,z); b=g.noise(at((7.3,2.1,4.7)),f*1.05,2.5,.5,z); d=g.noise(at((3.1,9.2,1.3)),f*1.45,3,.55,(1.15,1.15,1.))
        c=g.mix((.066,.104,.036),(.185,.178,.082),g.ss(a,.548,.556)); c=g.mix(c,(.066,.041,.020),g.ss(b,.538,.546)); return g.mix(c,(.0125,.0130,.0115),g.ss(d,.572,.580))
    def paint(c,bare,k,under=(.040,.041,.043)):
        c=g.mix(c,g.mix(c,(.32,.33,.34),1.,"MULTIPLY"),K(crev,.75)); c=g.mix(c,under,K(g.ss(A(edge,K(mid,.6)),.66,.82),k)); w=mx(K(wear,.7*k),K(scratch,.30*k)); return cold(g.mix(c,bare,w),.8),sub(A(.62,K(sub(fine,.5),.25)),K(w,.22)),K(w,.8)
    def fabric(a,k=1.):
        mul=lambda c,q,f:g.mix(c,g.mix(c,q,1.,"MULTIPLY"),f); a=a if not isinstance(a,tuple) else g.mix(a,tuple(q*.88 for q in a),big)
        c=mul(a,(.66,.68,.71),g.ss(fold,.52,.34)); c=g.mix(c,g.mix(c,(.34,.35,.24),.5),K(mx(K(edge,.8),g.ss(fold,.56,.74)),.16*k)); c=mul(c,(.82,.82,.83),K(g.ss(weave,-.1,.6),.10)); c=mul(c,(.40,.41,.43),K(crev,.80)); c=mul(c,(.62,.62,.61),K(g.ss(A(mid,K(streak,.5)),.90,1.05),.45)); return cold(c,.25 if N in("Boot","Glove") else 1.)
    if N=="Skin": c=pic("Color",OLD,"sRGB"); m=pic("Mask",OLD,"Non-Color"); ro=A(A(.68,K(sub(fine,.5),.16)),K(m,.14))
    elif N in SOFT:
        c=fabric(camo({"Jacket":2.6,"Collar":2.6,"Trousers":2.6,"Cap":3.6}[N])); ro=A(.86,K(sub(fine,.5),.10))
        if N=="Jacket":      # the brown undershirt shows where the collar is open, and inside it
            r=g.m("SQRT",A(K(X,X),K(A(Y,.03),A(Y,.03)))); tee=mx(K(g.ss(sub(Z,A(5.015,K(ab(X),1.15))),.0,.010),g.ss(NY,.25,.0)),g.ss(r,.268,.262)); tee=K(K(tee,g.ss(Z,5.0,5.01)),mx(g.ss(r,.268,.262),g.ss(ab(X),.20,.19))); c=g.mix(c,fabric((.105,.078,.050),.5),tee)
    elif N in CLOTH:
        c=fabric({"Cloth":(.080,.092,.042),"Web":(.066,.075,.036),"Patch":(.092,.105,.052)}[N],.6); ro=A(.82,K(sub(fine,.5),.12))
        if N=="Patch": c=marks(c,(.010,.010,.009))
    elif N=="Boot": c=g.mix(g.mix((.0135,.0132,.0130),(.021,.0205,.020),mid),(.060,.056,.050),K(K(edge,.5),mid)); c=g.mix(c,(.045,.038,.028),K(g.ss(Z,.28,.06),K(g.ss(A(mid,K(fine,.3)),.55,.85),.5))); c=g.mix(c,(.005,.005,.005),K(crev,.7)); ro=A(.34,K(mid,.24))
    elif N=="Sole": c=g.mix((.010,.010,.010),(.020,.019,.018),mid); ro=.85
    elif N in("Dark","Poly"): c,ro,me=paint(g.mix((.016,.0165,.017),(.024,.0245,.025),mid) if N=="Dark" else g.mix((.040,.047,.024),(.052,.060,.031),mid),(.16,.16,.155) if N=="Dark" else (.085,.095,.055),.45); me=mx(me,.65) if N=="Dark" else 0.
    elif N=="Steel": c=g.mix((.150,.125,.070),(.24,.20,.115),mid); c=g.mix(c,(.05,.04,.025),K(crev,.6)); ro=A(.34,K(mid,.25)); me=.85      # dull brass
    else: c=g.mix((.12,.125,.13),(.20,.205,.21),mid); ro=.10; me=.1
    if N in CLOTH: ro=g.m("MINIMUM",A(A(ro,A(K(sub(mid,.5),.34),K(sub(fold,.5),-.22))),A(K(edge,-.16),K(crev,.08))),.97)
    elif N not in("Skin","Glass","Lens","Screen","Eye","Hair","Fur"): ro=mx(A(A(ro,K(sub(fine,.5),.26)),K(wear,-.12)),.05)
    if kind=="Beauty":
        b=g.n("ShaderNodeBsdfPrincipled"); g.set(b.inputs["Base Color"],(*c,1) if isinstance(c,tuple) else c); g.set(b.inputs["Roughness"],ro); g.set(b.inputs["Metallic"],me); g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color": k=A(.36,K(ao,.64)); [g.l(k,q) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
import numpy as np
if __name__=="__main__" and kind!="Beauty":
    for m in bpy.data.materials:
        if m.name!="Eye" and m.name in bpy.data.materials and m.users>(1 if m.use_fake_user else 0): g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
    for o in bpy.context.view_layer.objects: o.select_set(o in objs)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); b=sc.render.bake; u=bpy.context.object.data.uv_layers; u.active=u["UVMap"]; u["UVMap"].active_render=True
    bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=True,margin=6*size//1024,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
    im.filepath_raw=H+f"tex/Recruit_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
