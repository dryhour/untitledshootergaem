"""The "shaders" of the thumbnail: contact shadows, haze, light beams, bloom and colour, put on the raw render.
   nice -n 19 blender -b --factory-startup -t 4 --python grade.py -- raw.exr out.png      (seconds; scene.py calls it too)"""
import bpy,sys
import OpenImageIO as oiio
def grade(exr,out,at=(.345,.73),day=False,clear=False,fire=True,punch=False,vivid=False):
    """`at`: where the shot flashes in the picture (from the left, from the bottom); clear: no haze over the sky; fire: beams out of the fire at the bottom; punch: deep blacks and a curve that takes bright fire from orange to yellow and white instead of pink; vivid (with punch): brighter, crisper, blacks kept"""
    sc=bpy.data.scenes.new("Grade"); bpy.context.window.scene=sc if bpy.context.window else sc; im=bpy.data.images.load(exr); sc.use_nodes=True; t=sc.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new
    s=N("CompositorNodeImage"); s.image=im; q=oiio.ImageInput.open(exr).spec(); W,H_=q.width,q.height; o=s.outputs
    sc.render.resolution_x,sc.render.resolution_y,sc.render.resolution_percentage=W,H_,100; sc.view_settings.view_transform="AgX"; sc.view_settings.look="AgX - Medium High Contrast" if day else "AgX - High Contrast"; sc.view_settings.exposure=.35 if day else .22; k=W/1920
    if punch: sc.view_settings.view_transform="Filmic"; sc.view_settings.look="Very High Contrast"; sc.view_settings.exposure=.55 if vivid else .30
    def mix(kind,a,b,f=1):
        m=N("CompositorNodeMixRGB"); m.blend_type=kind
        for i,v in((0,f),(1,a),(2,b)):
            if hasattr(v,"links"): L(v,m.inputs[i])
            else: m.inputs[i].default_value=v if i==0 else (*v,1)
        return m.outputs[0]
    def blur(a,px):
        b=N("CompositorNodeBlur"); b.filter_type="FAST_GAUSS"; b.size_x=b.size_y=max(1,int(px*k)); L(a,b.inputs[0]); return b.outputs[0]
    def remap(a,x0,x1,y0,y1):
        r=N("CompositorNodeMapRange"); r.use_clamp=True; L(a,r.inputs[0])
        for i,v in enumerate((x0,x1,y0,y1)): r.inputs[i+1].default_value=v
        return r.outputs[0]
    def spot(x,y,w,h,soft):
        e=N("CompositorNodeEllipseMask"); e.x,e.y,e.mask_width,e.mask_height=x,y,w,h; return blur(e.outputs[0],soft)
    c=o["Combined"]
    if day:      # the street behind goes soft and a little darker, with nothing of the near things smeared into it
        far=remap(o["Mist"],.0002,.0016,0,1)
        for px in(5,-5): e=N("CompositorNodeDilateErode"); e.mode="STEP"; e.distance=int(px*k+(.5 if px>0 else -.5)); L(far,e.inputs[0]); far=e.outputs[0]      # railings and leaves are see-through and leave holes
        far=blur(far,1.5); eps=mix("ADD",far,(1e-4,)*3); soft=mix("DIVIDE",blur(mix("MULTIPLY",c,eps),13),blur(eps,13)); c=mix("MIX",c,mix("MULTIPLY",soft,(.86,.87,.90)),far)
    # deeper shade where things meet
    c=mix("MULTIPLY",c,mix("MIX",(.50,.52,.62),(1,1,1),mix("LIGHTEN",remap(o["AO"],.15,.95,0,1),far) if day else remap(o["AO"],.15,.95,0,1)),.55)
    # air in the street: blue by the lightning, orange by the fire, thicker with distance
    if day or not at: at=None
    air=(.62,.78,1.0) if day else mix("MIX",(.10,.20,.52),(.50,.24,.10),remap(blur(spot(.80,.25,.75,.9,260),1),.15,.85,0,1)); haze=remap(o["Mist"],.10 if day else .14,1,0,0 if clear else .20 if day else .07 if punch else .17)
    if day: m_=N("CompositorNodeMath"); m_.operation="MULTIPLY"; L(blur(haze,13),m_.inputs[0]); L(far,m_.inputs[1]); haze=m_.outputs[0]
    c=mix("SCREEN",c,air,haze)
    # light beams out of the flash and out of the fire
    hot=mix("SUBTRACT",c,(1.5,1.5,1.5)); hot=mix("LIGHTEN",hot,(0,0,0))
    def beams(x,y,mask,length,tint,f):
        b=N("CompositorNodeSunBeams"); b.source=(x,y); b.ray_length=length; L(mix("MULTIPLY",hot,mask),b.inputs[0]); return mix("MULTIPLY",b.outputs[0],tint),f
    for x,y,mask,ln,tint,f in() if day or not at else((*at,spot(at[0],at[1],.26,.42,60),.40,(.62,.82,1.15),.20),(.62,.06,spot(.72,.22,.62,.55,60),.40,(1.1,.62,.16),.22))[:2 if fire else 1]:
        b,f=beams(x,y,mask,ln,tint,f*.45 if punch else f); c=mix("ADD",c,b,f)
    # bloom: a tight one and a wide one
    for size,thr,m in((6,4.5,-.90),(8,3.2,-.965)) if vivid and at else ((6,2.4,-.74),(8,1.6,-.92)) if (clear and at) or not punch else((6,4,-.90),(8,3,-.97)) if at else((6,2.8,-.83),(8,2.2,-.95)):
        g=N("CompositorNodeGlare"); g.glare_type="BLOOM"; g.quality="HIGH"; g.threshold=thr; g.size=size; g.mix=m; L(c,g.inputs[0]); c=g.outputs[0]
    if punch:      # the fire lights the air round it
        m_=mix("SUBTRACT",c,(.9,.35,.05)); m_=mix("LIGHTEN",m_,(0,0,0)); m_=mix("DARKEN",m_,(3,1.6,.25))
        for px,f in((22,.16),(90,.20)): c=mix("ADD",c,blur(m_,px),f*(.35 if vivid else 1))
    if vivid:      # crisp in the middle tones: what is lighter than its surroundings gets lighter, never round the glare
        lo=mix("DARKEN",c,(.8,.8,.8)); calm=remap(blur(mix("LIGHTEN",mix("SUBTRACT",c,(.8,.8,.8)),(0,0,0)),9),0,.10,1,0)
        for px,f in((30,.34),(3,.30)): dt=mix("MULTIPLY",mix("SUBTRACT",lo,blur(lo,px)),calm); c=mix("LIGHTEN",mix("ADD",c,dt,f),(0,0,0))
    # colour: cool shadows, warm lights, richer
    b=N("CompositorNodeColorBalance"); b.correction_method="LIFT_GAMMA_GAIN"; b.lift=(.985,.995,1.025) if not day else (1,1,1.01); b.gamma=(1.0,1.0,1.0); b.gain=(1.025,1.0,.985); L(c,b.inputs[1]); c=b.outputs[0]
    h=N("CompositorNodeHueSat"); h.inputs["Saturation"].default_value=1.16 if day else 1.07; L(c,h.inputs["Image"]); c=h.outputs[0]
    f=N("CompositorNodeFilter"); f.filter_type="SHARPEN_DIAMOND"; f.inputs[0].default_value=0 if vivid else .10; L(c,f.inputs[1]); c=f.outputs[0]
    c=mix("MULTIPLY",c,remap(spot(.5,.5,1.0,1.0,380),0,1,.80,1) if day else remap(spot(.54,.58,.86,.84,380),0,1,.74 if vivid else .55,1))
    d=N("CompositorNodeLensdist"); d.inputs["Dispersion"].default_value=.006; L(c,d.inputs[0]); L(d.outputs[0],N("CompositorNodeComposite").inputs[0])
    sc.camera=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(sc.camera); sc.render.image_settings.file_format="PNG"; sc.render.image_settings.color_mode="RGB"; sc.render.filepath=out; bpy.ops.render.render(write_still=True,scene=sc.name)
if __name__=="__main__": a=sys.argv[sys.argv.index("--")+1:]; grade(*a[:2],day="day" in a,clear="clear" in a,at=(.345,.73) if "nobeam" not in a else None,fire="nofire" not in a,punch="punch" in a,vivid="vivid" in a)
