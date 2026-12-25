"""../agents/shots.py for Ghost:  blender -b ghost_lite.blend --python view.py -- Ghost out.png [shots]"""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H,H+"/../agents"]; import light
p=os.path.abspath(H+"/../agents/shots.py"); exec(compile(open(p).read(),p,"exec"),{"__file__":p,"__name__":"x"})
