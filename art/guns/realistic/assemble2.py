"""python3 assemble2.py key... : prints the call for assemble2.luau's _G.USGUN2 (run that file once first), off guns.json."""
import json,sys
G=json.load(open("guns.json")); q=lambda s:json.dumps(s,ensure_ascii=False)
def n(k,i,x): b=G[k].get("borrowed",{}); return f"[{q(i)}]={q((b[x]+chr(47) if x in b else str())+x)}"
print("return _G.USGUN2{"+",".join(f"{{{q(k)},{q(G[k]['gun'])},{{"+",".join(n(k,i,x) for i,x in G[k]["parts"].items())+"}}" for k in sys.argv[1:])+"}")
