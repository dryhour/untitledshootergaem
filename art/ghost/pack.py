"""What Studio gets:  blender -b ghost_lite.blend --python pack.py -- Ghost [triangles for the pieces]      -> out/Ghost_Lite.fbx, out/Ghost_LitePieces.fbx
(../agents/export_lite.py, told about Ghost by light.py)"""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H,H+"/../agents"]; import light
p=H+"/../agents/export_lite.py"; exec(compile(open(p).read(),p,"exec"),{"__file__":os.path.abspath(p),"__name__":"x"})
