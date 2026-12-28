import sys,json,math,numpy as np,shapely
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
exec(open("lanecheck.py").read().split("houses=b.redrawn")[0])
from shapely.geometry import LineString
line=LineString(np.array(json.load(open(S/"../../../tests/streets_route.json"))["at"]).reshape(-1,2)[:513])
old={h["id"]:h["shape"] for h in mapped}; left=json.load(open("houses_left.json"))["houses"]; off=[]
import re
src=open(S/"plants.py").read(); i=src.index("def outlines("); print(src[i:i+900])
def body(one):
    c,s_=math.cos(one["yaw"]),math.sin(one["yaw"]); out=[]
    for p in one["parts"]:
        x0,z0,x1,z1=p["box"]; out.append(Polygon([(one["at"][0]+x*c+z*s_,one["at"][1]-x*s_+z*c) for x,z in((x0,z0),(x1,z0),(x1,z1),(x0,z1))]).buffer(0))
    return shapely.unary_union(out)
for h in left:
    o=old.get(h["id"]) 
    if o is None or o.distance(line)>200: continue
    g=body(h); best=max((shapely.affinity.translate(o,x,z).intersection(g).area,-abs(x)-abs(z),x,z) for x in np.arange(-2,2.1,.25) for z in np.arange(-2,2.1,.25))
    off.append((best[2],best[3],o.intersection(g).area/o.union(g).area))
off=np.array(off); print(len(off),"plain houses: outline to body, median",np.median(off,0).round(2),np.percentile(off,[20,80],0).round(2).tolist())
