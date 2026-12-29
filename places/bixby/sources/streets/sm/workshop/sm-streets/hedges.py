# hedges.py: hedges and garden walls along the way, out of the points in laser/, by tools/houses/bounds.py: hedges.json
from common import *
import shapely
import time
from tools.houses import bounds
from tools.measuring import canopy
B=R; t0=time.time()
houses=[]
for one in json.load(open(B+"sources/streets/sm/houses_measured.json"))["houses"]:
    c,s=np.cos(one["yaw"]),np.sin(one["yaw"])
    for p in one["parts"]:
        a,b,e,g=p["box"]; houses.append([(one["at"][0]+u*c+v*s,one["at"][1]-u*s+v*c) for u,v in((a,b),(e,b),(e,g),(a,g))])
from shapely.geometry import Polygon
H=[Polygon(h) for h in houses]; tree=shapely.STRtree(H)
def points(line):
    X=[]; 
    for n in os.listdir(W+"laser"):
        a,b=map(int,n[:-4].split("_"))
        if box(a*128,b*128,a*128+128,b*128+128).distance(line)>22: continue
        d=np.load(W+"laser/"+n); q=[d[k] for k in("x","z","y","kind","nth")]
        at=(a*128-4,b*128-4); g=canopy.surface(q[0][q[3]==2].astype("f8"),q[1][q[3]==2].astype("f8"),q[2][q[3]==2].astype("f8"),at,1.0,(137,137))
        i=(q[0]-at[0]).round().astype(int).clip(0,136); j=(q[1]-at[1]).round().astype(int).clip(0,136)
        ok=~np.isin(q[3],(7,18)); X.append((q[0][ok],q[1][ok],(q[2]-g[j,i])[ok],q[4][ok]>1))
    return [np.concatenate(v) for v in zip(*X)]
said={"within":[7.0,20.0],"high":[0.6,5.0],"colour":"seen.png","area":{"at":[-660,-1424]},"pixel":1,"green":0.3,"asphalt":0.12}
from pathlib import Path
E,G=[],[]
lines=[WAYS[0]]; rest=WAYS[1].difference(WAYS[0].buffer(22)); lines+=[g for g in getattr(rest,"geoms",[rest]) if g.length>40]
print([round(l.length) for l in lines])
for l in lines:
    x,z,h,later=points(l); near=[houses[i] for i in tree.query(l.buffer(25))]
    e,g=bounds.bounds(said,list(l.coords),near,x.astype("f8"),z.astype("f8"),h.astype("f8"),later,Path(W)); E+=e; G+=g; print(round(l.length),len(e),len(g),round(time.time()-t0))
json.dump({"edges":E,"hedges":G},open(W+"hedges.json","w"),separators=(",",":"))
ln=lambda g:sum(np.hypot(*np.diff(np.array(g["line"]),axis=0).T))
print("walls",len(E),round(sum(np.hypot(*np.subtract(e["to"],e["from"])) for e in E)),"m; hedges",len(G),round(sum(ln(g) for g in G)),"m, high",np.percentile([np.median(g["high"]) for g in G],[10,50,90]),"wide",np.percentile([np.median(g["wide"]) for g in G],[10,50,90]))
