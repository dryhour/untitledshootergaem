"""The enemy's M4, by the measures of the game's Klobb M4-A1 TACTICAL. Metres, muzzle to -Y, up Z, 0 at the front of the grip."""
import bpy,bmesh,math
from mathutils import Vector as V,Matrix
def build(scale=1.0):
    sc=bpy.context.scene; root=bpy.data.objects.new("M4",None); sc.collection.objects.link(root); root.scale=(scale,)*3
    def mat(n,c,r,m): x=bpy.data.materials.new(n); x.use_nodes=True; b=x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=r; b.inputs["Metallic"].default_value=m; b.inputs["Coat Weight"].default_value=.5; b.inputs["Coat Roughness"].default_value=.12; return x
    steel,poly=mat("M4 steel",(.035,.038,.045),.36,.7),mat("M4 polymer",(.030,.032,.036),.55,0); glass=mat("M4 lens",(.25,.02,.02),.05,.3)
    def add(bm,m,bev=.002):
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new("m4"); bm.to_mesh(me); bm.free(); me.materials.append(m); o=bpy.data.objects.new("m4",me); sc.collection.objects.link(o); o.parent=root
        if bev: q=o.modifiers.new("b","BEVEL"); q.width=bev; q.segments=2; q.limit_method="ANGLE"
        return o
    def box(y0,y1,z0,z1,w,m,x=0,rot=0,bev=.002):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=(w,y1-y0,z1-z0),verts=bm.verts); bmesh.ops.rotate(bm,matrix=Matrix.Rotation(math.radians(rot),3,"X"),verts=bm.verts); bmesh.ops.translate(bm,vec=(x,(y0+y1)/2,(z0+z1)/2),verts=bm.verts); return add(bm,m,bev)
    def rod(y0,y1,r,z,m,n=20,r1=None):
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r1 or r,radius2=r,depth=y1-y0,matrix=Matrix.Translation((0,(y0+y1)/2,z))@Matrix.Rotation(math.pi/2,4,"X")); o=add(bm,m,0); [setattr(f,"use_smooth",len(f.vertices)==4) for f in o.data.polygons]; return o
    def plate(pts,w,m):
        bm=bmesh.new(); a=[bm.verts.new((-w/2,y,z)) for y,z in pts]; b=[bm.verts.new((w/2,y,z)) for y,z in pts]; bm.faces.new(a); bm.faces.new(b[::-1]); n=len(pts); [bm.faces.new((a[i],b[i],b[(i+1)%n],a[(i+1)%n])) for i in range(n)]; return add(bm,m)
    z=.042; rod(-.60,-.36,.0085,z,steel); rod(-.66,-.60,.0130,z,steel,16); rod(-.665,-.655,.009,z,steel,16)
    rod(-.40,-.12,.0300,z,poly,8); [box(-.39+.034*i,-.372+.034*i,z-.034,z+.034,.050,poly) for i in range(8)]; box(-.40,.10,z+.028,z+.037,.021,steel,bev=.001)
    plate([(-.45,.030),(-.41,.030),(-.422,.105),(-.436,.105)],.010,steel)
    plate([(-.12,.075),(.10,.075),(.115,.060),(.115,.015),(-.12,.010)],.042,steel); plate([(-.115,.012),(.105,.012),(.105,-.012),(.03,-.030),(-.115,-.034)],.038,steel)
    plate([(-.108,-.02),(-.045,-.02),(-.050,-.10),(-.068,-.19),(-.128,-.175),(-.113,-.10)],.026,steel)      # magazine
    plate([(.035,-.02),(.082,-.02),(.112,-.125),(.072,-.135),(.052,-.07)],.030,poly); plate([(-.04,-.03),(.036,-.03),(.036,-.052),(-.04,-.052)],.008,steel)
    rod(.10,.27,.0150,.042,steel); plate([(.17,.066),(.335,.066),(.340,-.075),(.312,-.080),(.285,-.012),(.17,.010)],.036,poly)
    box(-.045,.035,.080,.092,.030,steel); rod(-.045,.035,.0230,.115,steel,24); rod(-.047,-.040,.0195,.115,glass,24)
    muzzle=V((0,-.67,z)); return root,muzzle
