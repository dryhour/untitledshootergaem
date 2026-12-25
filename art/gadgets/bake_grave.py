# bakes one map of a sheet: blender -b X.blend --python bake_grave.py -- Color|Normal|Rough|Metal size samples threads outname obj...   Pieces with a dense twin (name_hi) take their map from it
import os; H=os.path.dirname(os.path.abspath(__file__))+'/'; s=open(H+'bake.py').read()
s=s.replace("kind,size,smp,thr,*sheet=","kind,size,smp,thr,OUT,*sheet=").replace("g.noise(P,2.4,4)","g.noise(P,2.4 if m.name not in('Soil','Wood') else 1.1,4)").replace("ao=aon.outputs['AO']","aon.only_local=True; ao=aon.outputs['AO']")
s=s.replace("'Glass':None,","'Glass':None,'RScreen':None,'White':None,'Eye':None,'Soil':A(K(mid,.9),K(fine,.7)),'Wood':A(K(g.noise(P,9,5,.65,(6,6,.35)),1.2),K(fine,.2)),'Bone':A(K(mid,.5),K(fine,.25)),'Root':A(K(mid,.8),K(fine,.4)),'Fuse':g.m('SINE',A(K(Z,260.),K(g.m('ARCTAN2',Y,X),1.))),'Pit':None,'Paper':A(K(mid,.10),K(fine,.18)),")
s=s.replace("q.inputs['Distance'].default_value=.006","q.inputs['Distance'].default_value={'Soil':.05,'Wood':.025,'Bone':.012,'Root':.02}.get(N,.006); q.inputs['Strength'].default_value={'Soil':.6,'Wood':.6}.get(N,.35)")
NEW='''    elif N=='Soil':
        at=g.n('ShaderNodeAttribute',attribute_name='stone'); st=g.ss(at.outputs['Fac'],.35,.65); vo=g.n('ShaderNodeTexVoronoi'); g.l(P,vo.inputs[0]); vo.inputs['Scale'].default_value=7.; peb=K(lt(vo.outputs['Distance'],.17),g.ss(mid,.52,.60))
        c=g.mix((.040,.0265,.0165),(.105,.070,.043),g.ss(A(big,K(mid,.5)),.45,1.0)); c=g.mix(c,(.165,.115,.072),K(edge,.55)); c=g.mix(c,(.018,.012,.008),K(g.ss(fine,.55,.75),.55)); c=g.mix(c,(.17,.15,.125),K(peb,.8)); c=g.mix(c,(.030,.034,.014),K(K(up,g.ss(big,.5,.65)),.5))
        s2=g.mix((.13,.120,.105),(.235,.215,.185),mid); s2=g.mix(s2,(.05,.034,.022),K(g.ss(A(big,K(fine,.4)),.55,.85),.65)); c=g.mix(c,s2,st); c=g.mix(c,(.010,.007,.005),K(crev,.55)); ro=.95
    elif N=='Wood':
        gr=g.noise(P,9,5,.65,(6,6,.35)); fi=g.noise(P,26,4,.7,(5,5,.18)); c=g.mix((.070,.040,.021),(.190,.120,.068),g.ss(A(gr,K(fi,.4)),.45,.95)); c=g.mix(c,(.21,.18,.140),K(g.ss(big,.45,.65),.45)); c=g.mix(c,(.014,.009,.006),K(g.ss(gr,.40,.30),.9)); c=g.mix(c,(.28,.20,.125),K(edge,.5)); d=g.m('MAXIMUM',K(crev,.8),K(g.ss(A(big,K(mid,.5)),.78,.98),.75)); c=g.mix(c,(.040,.0265,.0165),d); ro=.86
    elif N=='Bone':
        c=g.mix((.40,.32,.205),(.62,.54,.40),g.ss(A(big,K(mid,.6)),.5,1.05)); c=g.mix(c,(.72,.65,.52),K(edge,.5)); d=g.m('MAXIMUM',crev,K(g.ss(A(mid,K(big,.5)),.70,.95),.85)); c=g.mix(c,(.060,.038,.023),K(d,.88)); c=g.mix(c,(.17,.115,.066),K(g.ss(ao,.95,.6),.45)); ro=.78
    elif N=='Root': c=g.mix((.060,.036,.020),(.150,.098,.056),mid); c=g.mix(c,(.02,.013,.008),K(crev,.6)); ro=.92
    elif N=='Rust': c=g.mix((.040,.034,.030),(.115,.052,.026),g.ss(A(mid,K(big,.4)),.5,.95)); c=g.mix(c,(.19,.085,.036),K(g.ss(fine,.5,.7),.5)); c=g.mix(c,(.16,.15,.14),K(edge,.4)); c=g.mix(c,(.02,.013,.009),K(crev,.7)); ro=.82; me=.25
    elif N=='Pit': c=(.006,.0045,.0035); ro=1.
    elif N=='White': c=g.mix((.80,.85,.90),(.90,.94,.97),big); c=g.mix(c,(.55,.64,.74),K(g.ss(ao,.95,.45),.55)); at=g.n('ShaderNodeAttribute',attribute_name='eye'); c=g.mix(c,(.008,.010,.016),at.outputs['Fac']); ro=.55
    elif N=='Eye': c=(.008,.010,.016); ro=.7
    elif N=='Paper': c=g.mix((.42,.012,.010),(.56,.022,.016),mid); c=g.mix(c,(.70,.16,.10),K(g.m('MAXIMUM',edge,K(scratch,.7)),.45)); c=g.mix(c,(.06,.010,.008),K(crev,.6)); ro=.62
    elif N=='Gold': c=g.mix((.58,.36,.075),(.74,.50,.13),mid); c=g.mix(c,(.10,.05,.02),K(crev,.6)); ro=.38; me=.6
    elif N=='Fuse': tw=g.ss(g.m('SINE',A(K(Z,260.),K(g.m('ARCTAN2',Y,X),1.))),-.4,.5); c=g.mix((.075,.065,.050),(.36,.33,.26),tw); ro=.95
    elif N=='Tape': c=g.mix((.014,.014,.015),(.034,.034,.035),mid); c=g.mix(c,(.10,.10,.10),K(edge,.5)); ro=.5
    elif N=='Clay': c=g.mix((.30,.27,.23),(.42,.385,.33),mid); c=g.mix(c,(.05,.04,.03),K(crev,.7)); ro=.95
    elif N=='RScreen':      # a dark map with a grid, streets and the target ring on it (seen from +Y)
        u,v=X,sub(Z,RZ0); r=g.m('SQRT',A(K(u,u),K(v,v))); ln=lambda a,w:lt(g.m('ABSOLUTE',a),w); mx=lambda a,b:g.m('MAXIMUM',a,b); gd=mx(gt(g.m('FRACT',A(K(u,22.),.5)),.94),gt(g.m('FRACT',A(K(v,22.),.5)),.94)); st=mx(ln(sub(A(u,K(v,.35)),.055),.011),mx(ln(sub(v,A(K(u,.22),.045)),.010),ln(sub(v,A(K(u,-.3),-.075)),.009)))
        c=g.mix((.004,.016,.012),(.010,.045,.032),g.ss(mid,.3,.7)); c=g.mix(c,(.03,.16,.11),K(gd,.6)); c=g.mix(c,(.10,.34,.25),K(st,.8)); t=mx(ln(sub(r,.075),.0052),mx(ln(sub(r,.035),.004),mx(K(ln(u,.0032),K(lt(r,.115),gt(r,.02))),K(ln(v,.0032),K(lt(r,.115),gt(r,.02)))))); c=g.mix(c,(1.0,.16,.03),t); ro=.12
'''.replace('RZ0','-.005')
s=s.replace("    else: c=(.010,.010,.010)",NEW+"    else: c=(.010,.010,.010)").replace("N not in('Ember',","N not in('White','RScreen','Ember',").replace("K(ao,.08)","K(ao,.08)")
s=s[:s.index("for o in bpy.context.view_layer.objects: o.select_set(o in objs)")]
s=s.replace("o.location=(k*8,0,50)","o.location=(k*12,0,50); q=bpy.data.objects.get(o.name+'_hi'); q and setattr(q,'location',o.location)")
s+='''
bk=sc.render.bake; bk.margin=4; bk.use_clear=False; ty='NORMAL' if kind=='Normal' else 'EMIT'; kw=dict(normal_space='TANGENT') if kind=='Normal' else {}
bpy.ops.object.select_all(action='DESELECT'); solo=[o for o in objs if not bpy.data.objects.get(o.name+'_hi')]
for o in objs:
    q=bpy.data.objects.get(o.name+'_hi'); o.hide_render=False
    if q: q.hide_render=True
for o in objs:
    q=bpy.data.objects.get(o.name+'_hi'); bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    if q: q.hide_render=False; q.select_set(True); e=CAGE.get(o.name,.05); bpy.ops.object.bake(type=ty,use_selected_to_active=True,cage_extrusion=e,max_ray_distance=e*2.6,**kw); q.hide_render=True
    else: bpy.ops.object.bake(type=ty,use_selected_to_active=False,**kw)
im.filepath_raw=H+f'tex/{OUT}_{kind}.png'; im.file_format='PNG'; im.save(); print('BAKED',kind)
'''
CAGE={'CoffinWall':.13,'CoffinChunkA':.10,'CoffinChunkB':.10,'CoffinChunkC':.10,'Skull':.03,'Bone':.025,'GhostOrb':.03}
exec(s)
