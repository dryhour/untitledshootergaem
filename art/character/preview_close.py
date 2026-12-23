import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
src=open(H+"/preview_game.py").read().split("pose({}); vis(1,0,1)")[0]; exec(src)
Z=np.load(H+f"/work/rest_pose{cfg.T}.npz"); pr=0
A=np.vstack([Z[k] for k in Z.files]); lo=np.array([[*(rb(v[:3])-Vector((v[3],v[5],v[4]))/S/2)] for v in R["parts"].values()]); hi=np.array([[*(rb(v[:3])+Vector((v[3],v[5],v[4]))/S/2)] for v in R["parts"].values()])
d=np.maximum(np.maximum(lo[None]-A[:,None],A[:,None]-hi[None]),0); d=np.sqrt((d**2).sum(2)).min(1)*S
print("OUTSIDE the hit parts: points inside %.0f%%, median %.3f, 95%% %.3f, most %.3f studs"%((d<1e-6).mean()*100,np.median(d),np.percentile(d,95),d.max()))
for k in Z.files:
    a=Z[k]; q=np.maximum(np.maximum(lo[None]-a[:,None],a[:,None]-hi[None]),0); q=np.sqrt((q**2).sum(2)).min(1)*S; print("  ",k,"most %.3f"%q.max())
look.scene((640,640)).display.shading.color_type="TEXTURE"
vis(1); pose(AIM,1); shot("c_sh_f",15,8,1.4,.95); shot("c_sh_b",150,12,1.4,.95); b=ao.pose.bones["hand_r"].head; 
def at(n,az,el,p,o): f=W+n+".png"; look.shot(f,p,az,el,ortho=o); P.append(f)
at("c_hr",-60,10,ao.pose.bones["middle_01_r"].head,.35); at("c_hr2",60,10,ao.pose.bones["middle_01_r"].head,.35)
pose({}); at("c_arm",30,2,Vector((.2,0,1.3)),.6)
vis(0,1); at("c_parm",30,2,Vector((.2,0,1.3)),.6); at("c_phip",10,2,Vector((0,0,.9)),.6); at("c_neck",-35,18,Vector((0,0,1.5)),.6)
at("c_pback",200,2,Vector((0,0,1.3)),.8)
for o in pcs: o.location=(Vector(sum((Vector(c) for c in o.bound_box),Vector())/8)-Vector((0,0,1)))*.35
at("c_ap",25,4,Vector((0,0,1.35)),1.0)
P[:]=[p for p in P if any(k in p for k in("parm","phip","pback","neck","c_ap"))]
look.sheet(P,H+f"/work/close{cfg.T}.png",5)
