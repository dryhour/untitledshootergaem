"""The Oilrig in its storm for the operator pictures: rig(), sky(), its lamps, rain and drops on the deck. As scope.py has them. `from opkit import *` first; oil.py's X(), Y() turn a place on the plan into the map."""
from opkit import *
import oil,json
from oil import X,Y
def rig():
    [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type in("LIGHT","CAMERA")]; oil.build(); up(); MAP.extend(o for o in bpy.data.objects if o.type=="MESH")
def sky(k=.62):
    w=bpy.data.worlds.new("Storm"); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes["Background"]; tc=t.nodes.new("ShaderNodeTexCoord"); mp=t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(1.5,1.5,4.2); t.links.new(tc.outputs["Generated"],mp.inputs[0]); n=t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value=2.1; n.inputs["Detail"].default_value=10; n.inputs["Roughness"].default_value=.6; n.inputs["Distortion"].default_value=.5; t.links.new(mp.outputs[0],n.inputs[0]); r=t.nodes.new("ShaderNodeValToRGB"); el=r.color_ramp.elements; el[0].position=.32; el[0].color=(.035,.055,.085,1); el[1].position=.70; el[1].color=(.42,.52,.62,1); e_=el.new(.5); e_.color=(.13,.18,.245,1); t.links.new(n.outputs[0],r.inputs[0])
    sx=t.nodes.new("ShaderNodeSeparateXYZ"); t.links.new(tc.outputs["Generated"],sx.inputs[0]); hz=t.nodes.new("ShaderNodeMapRange"); hz.inputs[1].default_value=.0; hz.inputs[2].default_value=.30; hz.inputs[3].default_value=.75; hz.inputs[4].default_value=0; t.links.new(sx.outputs[2],hz.inputs[0]); mh=t.nodes.new("ShaderNodeMix"); mh.data_type="RGBA"; t.links.new(hz.outputs[0],mh.inputs[0]); t.links.new(r.outputs[0],mh.inputs[6]); mh.inputs[7].default_value=(.40,.50,.58,1); t.links.new(mh.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=.62
    bg.inputs[1].default_value=k; return w
def lamps(c,reach=110,k=1.0):
    """the rig's own lamps near a place"""
    for x,y,z,nx,ny,nz,pw,_,warm in json.load(open(H+"../oilrig/look/lamps.json")):
        at=V((x,-z,y))
        if (at-c).length<reach: lamp("POINT",at+V((nx,-nz,ny))*1.0,900*pw*k,(1,.62,.30) if warm else (1,.1,.05),.5).visible_glossy=False
def soft(name,col,k):
    """light that fades by the mesh's own "keep" values"""
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); c_=t.nodes.new("ShaderNodeAttribute"); c_.attribute_name="keep"; e=t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k; tr=t.nodes.new("ShaderNodeBsdfTransparent"); mx=t.nodes.new("ShaderNodeMixShader"); t.links.new(c_.outputs["Fac"],mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(e.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],t.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m
def strips(name,rows,m,EYE,c_=5):
    """soft streaks that face the eye; rows of (A, B, width at A, at B, strength at A, at B)"""
    vs=[];ks=[];fs=[]; N=8
    for A,B,wa,wb,ka,kb in rows:
        x_=(B-A).cross(EYE-(A+B)/2).normalized(); b0=len(vs)
        for i in range(N+1):
            k=i/N; P=A+(B-A)*k; w_=wa+(wb-wa)*k; a_=(ka+(kb-ka)*k)*min(1,k*6,(1-k)*9)
            for j in range(c_): u=j/(c_-1)*2-1; vs.append(tuple(P+x_*w_*u/2)); ks.append(a_*(1-u*u))
        fs+=[(b0+i*c_+j,b0+i*c_+j+1,b0+(i+1)*c_+j+1,b0+(i+1)*c_+j) for i in range(N) for j in range(c_-1)]
    me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.attributes.new("keep","FLOAT","POINT").data.foreach_set("value",ks); me.materials.append(m); o=bpy.data.objects.new(name,me); link(o); o.visible_shadow=False; o.visible_diffuse=False; o.visible_glossy=False; return o
def rain(eye,right,upv,look,fan,near=2.2,k=.42,wind=None):
    """slanting rain, thin near us, dense far off"""
    w=(wind or (right*.20+V((0,0,-1)))).normalized()
    for n,d0,d1,ln,wd,q in((130,near,6,.85,.0075,k),(700,6,24,1.5,.018,k),(1500,24,95,2.6,.05,k*.7)):
        R=[]
        for _ in range(n): d=d0+(d1-d0)*rnd(0,1)**.7; P=eye+look*d+right*rnd(-1,1)*d*fan*1.05+upv*rnd(-.8,.9)*d*fan*.62; l=ln*rnd(.6,1.4); R.append((P,P+w*l,wd*rnd(.6,1.3),wd*rnd(.6,1.3),q*rnd(.4,1),q*rnd(.5,1)))
        strips("rain",R,soft("rain",(.72,.82,.92),.95),eye)
def drops(places,eye):
    """rings of spray where rain hits"""
    R=[]
    for P in places:
        for _ in range(4): d=(V((rnd(-1,1),rnd(-1,1),rnd(.8,2.6)))).normalized(); R.append((P+d*.03,P+d*rnd(.05,.16),.014,.006,.42,.2))
    strips("splash",R,soft("splash",(.80,.88,.95),.9),eye,3)
