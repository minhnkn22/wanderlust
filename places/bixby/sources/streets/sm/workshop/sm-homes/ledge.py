import json,sys,numpy as np,shapely
from pathlib import Path
S=Path.cwd(); sys.path[:0]=[str(S)]; B=S.parents[2]
way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2); p=way[332]; u=way[333]-way[331]; u/=np.hypot(*u); r=np.array([-u[1],u[0]])
ray=shapely.LineString([p,p+(u*np.cos(np.radians(42.6))+r*np.sin(np.radians(42.6)))*30])
f=lambda q:(round(float((np.array(q)-p)@u),1),round(float((np.array(q)-p)@r),1))
for h in json.load(open(B/"game/data/story/sm_plants/hedges.json")):
    l=shapely.LineString(h["line"]) if "line" in h else None
    if l is not None and l.distance(ray)<2: print("hedge",[f(q) for q in (h["line"][0],h["line"][-1])],"wide",np.round([min(h["wide"]),max(h["wide"])],1),"high",np.round([min(h["high"]),max(h["high"])],1) if isinstance(h["high"],list) else h["high"])
hs=json.load(open(S/"homes/drawn.json"))
sys.path.insert(0,str(Path.home()/'Wanderlust-native/work/dewey-engine'))
from tools.streets.town import Plane
t=json.load(open(B/'game/data/story/sm/town.json')); pl=Plane(t['latitude'],t['longitude'])
print(type(hs), list(hs)[:3] if isinstance(hs,dict) else hs[0])
H=[shapely.LineString(h["line"]).buffer(max(h["wide"])/2,cap_style="flat") for h in json.load(open(B/"game/data/story/sm_plants/hedges.json")) if "line" in h]; T=shapely.STRtree(H)
def rings(v):
    if isinstance(v,(list,tuple)) and v and isinstance(v[0],(list,tuple)) and v[0] and isinstance(v[0][0],(int,float)): yield v
    elif isinstance(v,(list,tuple)):
        for q in v: yield from rings(q)
    elif isinstance(v,dict):
        for q in v.values(): yield from rings(q)
print(len(hs["houses"]), str(hs["houses"][0] if isinstance(hs["houses"],list) else list(hs["houses"].items())[0])[:400])
for k in (hs["houses"].items() if isinstance(hs["houses"],dict) else enumerate(hs["houses"])):
    for q in rings(k[1]):
        if len(q)<3: continue
        q=[pl.metres(*x) if abs(x[0])>90 else x for x in q]
        g=shapely.Polygon(q).buffer(0)
        for i in T.query(g,"intersects"):
            a=g.intersection(H[i]).area
            if a>.15: print(k[0] if isinstance(hs["houses"],dict) else k[1].get("id"),"in hedge %.1f m2"%a,"way",int(np.hypot(*(way-np.array(H[i].centroid.coords[0])).T).argmin()*5), f(g.centroid.coords[0]) if g.distance(ray)<20 else "")
