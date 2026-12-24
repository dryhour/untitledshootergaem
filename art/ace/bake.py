"""One map of Ace's sheet:  blender -b ace.blend --python bake.py -- Color|Normal|Rough|Metal size samples threads"""
import bpy,sys,os
H=os.path.dirname(os.path.abspath(__file__))+"/"; kind,size,smp,thr=sys.argv[sys.argv.index("--")+1:]; size=int(size); sc=bpy.context.scene; S=3.483333
src=open(H+"../towers/truck/bake.py").read(); i=src.index("class G:"); exec(src[i:src.index("im=bpy.data.images.new")])
objs=[o for o in bpy.data.objects if o.type=="MESH" and o.name!="PlayerBase_Glow"]
sc.render.engine="CYCLES"; sc.render.threads_mode="FIXED"; sc.render.threads=int(thr); sc.cycles.samples=int(smp); sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
im=bpy.data.images.new("b"+kind,size,size,alpha=False); im.colorspace_settings.name="sRGB" if kind=="Color" else "Non-Color"
def build(m):
    N=m.name; g=G(m); geo=g.n("ShaderNodeNewGeometry"); sv=g.n("ShaderNodeVectorMath",operation="SCALE"); g.l(geo.outputs["Position"],sv.inputs[0]); sv.inputs["Scale"].default_value=S; P=sv.outputs[0]; q=g.n("ShaderNodeSeparateXYZ"); g.l(P,q.inputs[0]); X,Y,Z=q.outputs
    A=lambda a,b:g.m("ADD",a,b); K=lambda a,b:g.m("MULTIPLY",a,b); sub=lambda a,b:g.m("SUBTRACT",a,b)
    big=g.noise(P,1.7,4); mid=g.noise(P,9,6,.65); fine=g.noise(P,55,4,.7); streak=g.noise(P,11,5,.6,(1,1,.10)); scr=g.noise(P,22,3,.5,(1,.5,.05)); scr2=g.noise(P,26,3,.5,(.08,.6,1))
    bv=g.n("ShaderNodeBevel",samples=6); bv.inputs[0].default_value=.009/S; out=g.n("ShaderNodeOutputMaterial")
    if kind=="Normal":
        h={"Rubber":A(K(mid,.4),K(fine,.4)),"Grip":A(K(g.m("SINE",K(A(X,Z),170.)),.5),K(g.m("SINE",K(sub(X,Z),170.)),.5)),"Glass":None}.get(N,A(K(mid,.20),K(fine,.16))); b=g.n("ShaderNodeBsdfDiffuse"); nrm=bv.outputs[0]
        if h: q=g.n("ShaderNodeBump"); q.inputs["Strength"].default_value=.35 if N!="Grip" else .6; q.inputs["Distance"].default_value=.006/S; g.l(h,q.inputs["Height"]); g.l(nrm,q.inputs["Normal"]); nrm=q.outputs[0]
        g.l(nrm,b.inputs["Normal"]); g.l(b.outputs[0],out.inputs[0]); return g
    dt=g.n("ShaderNodeVectorMath",operation="DOT_PRODUCT"); g.l(bv.outputs[0],dt.inputs[0]); g.l(geo.outputs["Normal"],dt.inputs[1]); edge=g.ss(sub(1.0,dt.outputs["Value"]),.006,.09)
    aon=g.n("ShaderNodeAmbientOcclusion",samples=10); aon.inputs["Distance"].default_value=.20/S; ao=aon.outputs["AO"]; crev=g.ss(ao,.72,.25); low=g.ss(Z,1.7,.0)
    wear=K(edge,g.ss(A(mid,K(fine,.5)),.52,.74)); scratch=g.m("MAXIMUM",g.ss(scr,.655,.70),g.ss(scr2,.665,.71)); chip=g.ss(A(mid,K(fine,.35)),.865,.895); DUST=(.20,.165,.115); ro=.5; me=0.
    def paint(a,b,bare,k,under=(.055,.056,.055)):   # paint over primer over metal: chipped at the edges, scratched, stained in the corners
        c=g.mix(a,b,g.ss(big,.3,.7)); c=g.mix(c,tuple(q*.62 for q in b),K(g.ss(streak,.50,.78),.40)); c=g.mix(c,tuple(q*.42 for q in b),K(crev,.75)); u=g.m("MAXIMUM",K(g.ss(A(edge,K(mid,.6)),.52,.72),k),chip); c=g.mix(c,under,u); w=g.m("MAXIMUM",K(wear,k),K(scratch,.65*k)); c=g.mix(c,bare,w); c=g.mix(c,DUST,K(low,K(mid,.55)))
        return c,A(sub(.50,K(w,.18)),K(g.m("MAXIMUM",crev,streak),.16)),K(w,.85)
    if N=="Armor": c,ro,me=paint((.455,.435,.345),(.375,.360,.280),(.40,.39,.37),1.0)
    elif N=="Frame": c,ro,me=paint((.040,.043,.045),(.056,.058,.060),(.30,.30,.29),.9,(.022,.022,.022)); me=g.m("MAXIMUM",me,.55); ro=sub(ro,.06)
    elif N=="Dark": c,ro,me=paint((.020,.021,.023),(.030,.031,.033),(.24,.24,.235),.85,(.012,.012,.012)); me=g.m("MAXIMUM",me,.30)
    elif N=="Steel": c=g.mix((.34,.335,.32),(.48,.47,.45),mid); c=g.mix(c,(.09,.08,.065),K(crev,.75)); ro=A(.24,K(mid,.24)); me=.92
    elif N=="Rubber": c=g.mix((.011,.011,.012),(.022,.021,.021),mid); c=g.mix(c,(.05,.05,.05),K(edge,.4)); ro=.82
    elif N=="Grip": c=g.mix((.014,.014,.015),(.026,.026,.027),g.ss(A(g.m("SINE",K(A(X,Z),170.)),g.m("SINE",K(sub(X,Z),170.))),-.6,.8)); c=g.mix(c,(.06,.06,.06),K(edge,.4)); ro=.75
    elif N=="Red": c,ro,me=paint((.50,.022,.012),(.40,.015,.010),(.30,.28,.27),.7)
    elif N=="Blue": c,ro,me=paint((.012,.085,.46),(.018,.115,.55),(.34,.34,.35),.6); ro=.42
    elif N=="Emblem": c=g.mix((.018,.018,.019),(.455,.440,.350),g.m("MAXIMUM",K(scratch,.7),g.ss(A(mid,K(fine,.45)),.82,.92))); ro=.55
    else: c=g.mix((.004,.010,.012),(.008,.020,.022),mid); c=g.mix(c,(.06,.07,.07),K(scratch,.25)); ro=A(.07,K(mid,.08)); me=.1
    e=g.n("ShaderNodeEmission"); cc=g.n("ShaderNodeCombineColor")
    if kind=="Color": k=A(.32,K(ao,.68)); [g.l(k,q) for q in cc.inputs[:3]]; g.l(g.mix(c,cc.outputs[0],1.0,"MULTIPLY"),e.inputs[0])
    else: [g.set(q,ro if kind=="Rough" else me) for q in cc.inputs[:3]]; g.l(cc.outputs[0],e.inputs[0])
    g.l(e.outputs[0],out.inputs[0]); return g
for m in bpy.data.materials:
    if m.name!="Glow": g=build(m); t=g.n("ShaderNodeTexImage"); t.image=im; g.t.nodes.active=t
bpy.data.objects["PlayerBase_Glow"].hide_render=True
for o in bpy.context.view_layer.objects: o.select_set(o in objs)
bpy.context.view_layer.objects.active=objs[0]; b=sc.render.bake; b.margin=4*size//1024; b.use_clear=True
# every mesh is baked on its own, so that the sheet is not wiped between them
for k,o in enumerate(objs):
    for q in objs: q.select_set(q==o)
    bpy.context.view_layer.objects.active=o; b.use_clear=k==0
    bpy.ops.object.bake(type="NORMAL" if kind=="Normal" else "EMIT",use_clear=k==0,margin=b.margin,**(dict(normal_space="TANGENT") if kind=="Normal" else {}))
im.filepath_raw=H+f"tex/Ace_{kind}.png"; im.file_format="PNG"; im.save(); print("BAKED",kind)
