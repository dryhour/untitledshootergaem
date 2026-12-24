"""After build.py, once: tucks her neck in below the top of the collar, where it came through at the back"""
import bpy
S=3.483333; o=bpy.data.objects["PlayerBase_Head"]; me=o.data; k=[m.name for m in me.materials].index("Skin"); n=0; done="tucked" in o
if not done:
    for i in {i for p in me.polygons if p.material_index==k for i in p.vertices}:
        v=me.vertices[i].co; z=v.z*S; f=.24*min(max((5.485-z)/.05,0),1)
        if f and z<5.485 and v.y*S>-.36: v.x*=1-f; v.y+=(-.06/S-v.y)*f; n+=1
    o["tucked"]=True; me.update(); bpy.ops.wm.save_mainfile(compress=True)
print("TIDY",n)
# and lays the holster's strap against her hip, up to the belt (it hung beside it)
o=bpy.data.objects["PlayerBase_Trousers"]; me=o.data
if "strapped" not in o:
    adj={}; [adj.setdefault(a,[]).append(b) for e in me.edges for a,b in((e.vertices[0],e.vertices[1]),(e.vertices[1],e.vertices[0]))]; left=set(range(len(me.vertices))); hit=[]
    while left:
        st=[left.pop()]; c=st[:]
        while st:
            for j in adj.get(st.pop(),()):
                if j in left: left.discard(j); st.append(j); c.append(j)
        P=[me.vertices[i].co*S for i in c]; z=[p.z for p in P]; x=[p.x for p in P]; y=[p.y for p in P]
        if len(c)<30 and .55<max(z)-min(z)<.70 and max(x)<-.6 and max(y)-min(y)<.12: hit.append(c); print("STRAP",len(c),min(x),max(x),min(z),max(z))
    hip=lambda z:min(me.vertices[i].co.x*S for i in range(len(me.vertices)) if abs(me.vertices[i].co.z*S-z)<.05 and abs(me.vertices[i].co.y*S+.03)<.10 and i not in set(sum(hit,[])))
    assert len(hit)==1; c=hit[0]; zs=[me.vertices[i].co.z*S for i in c]; mid=(min(zs)+max(zs))/2; print("HIP",[round(hip(z),3) for z in(2.95,3.1,3.3,3.5,3.66)])
    for up in(0,1):
        q=[i for i in c if (me.vertices[i].co.z*S>mid)==bool(up)]; m=max(me.vertices[i].co.x for i in q); want=(hip(3.5) if up else hip(3.1))/S+.004/S
        for i in q: me.vertices[i].co.x+=want-m; me.vertices[i].co.z+=(.09/S if up else 0)
    o["strapped"]=True; me.update(); bpy.ops.wm.save_mainfile(compress=True)
