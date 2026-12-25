"""The six agents that art/agents makes light: where each comes from and what matters on it. Weights: how much the shape of a thing counts when triangles are handed out (its error is squared, so 4 means twice as exact)."""
import os; ART=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A={ # name: folder, .blend, the start of its pictures' names, materials that lie on the jaw and move with it, materials whose parts are never dropped whole
"Jumper":("jumper","jumper","Jumper",("Mask",),("Patch","Glow")),
"Pigeon":("pigeon","pigeon","Pigeon",("Web","Dark"),("Patch","Label","Eye")),
"Zemlya":("scanner","scanner","Zemlya",(),("Patch","Eye","Hair","Tie","Amber")),
"Recruit":("recruit","recruit","Recruit",(),("Patch","Eye","Glass")),
"Sailor":("water","sailor","Sailor",(),("Patch","Lens","Eye","Reflect","Strobe","Orange","Plug")),
"Robot":("ace","ace","Ace",(),("Patch","Glow","Glass","Red","Plug")),
}
FEMALE={"Pigeon","Zemlya"}
def weight(m,o,c,b):
    """material, mesh, centre in studs (x,y,z: -y is the front), bones"""
    if "Eye_" in o: return 60
    if "Mouth" in o or "Glow" in o: return 200
    if "Hands" in o: return 3
    if m=="Skin":
        x,y,z=c; front=y<-.24
        if front and 5.52<z<5.99:
            if 5.840<z<5.920 and .035<abs(x)<.185: return 3000      # lids
            if abs(z-5.62)<.045 and abs(x)<.11: return 700              # lips
            return 220 if abs(x)<.2 else 70
        return 40 if front else 14 if abs(x)>.24 else 6                # (the ears)
    if "Head" in o: return 14 if m in("Mask","Hair","Helmet","Cap","Lens","Frame","Brim","Cup") else 22      # (thin things: straps, cables)
    if "Shirt" in o and c[2]>4.95 and c[1]<.1 and abs(c[0])<.42: return 5      # the collar, right under the face
    if m in("Rubber","Cable","Rope","Cord") and "Shirt" in o: return 4      # (thin tubes)
    if m in("Under","Tee"): return 3
    if m in("Shell","Pad") and "Shirt" in o: return 3
    if m in("Uniform","Jacket","Parka","Trousers","Hood","Collar"): return .8
    return .8
