"""Sailor: between the foam plates of his vest one could look right through him (the shirt under them was left out): a dark barrel inside his chest."""
import numpy as np
from lite import plug
def mouthed(ao,agents):
    import bpy
    plug(bpy.data.objects["PlayerBase_Shirt"],"Uniform",[[(.50*np.sin(a),-.05-.40*np.cos(a),z) for a in np.linspace(0,2*np.pi,13)] for z in(4.10,4.95)],"spine_03")
