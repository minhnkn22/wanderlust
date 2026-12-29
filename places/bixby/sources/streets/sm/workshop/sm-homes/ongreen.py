import json,sys,math,numpy as np,shapely
from pathlib import Path; from shapely.geometry import LineString,Polygon
E=Path.home()/"Wanderlust-native/work/dewey-engine"; sys.path.insert(0,str(E))
from tools.streets.town import Plane; from tools.streets.traced import Along
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); S=B/"sources/streets/sm"
t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"]); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
G=[]; K=[]
for one in json.load(open(S/"traced.json"))["streets"]:
    al=Along([pl.metres(*q) if abs(q[0])>90 else q for q in one["line"]])
    for p in one["paint"]:
        if "green" in p.get("finish","") and "ring" in p: G.append(al.ring(p["ring"]))
    for side in("left","right"): K.append(LineString(al.run(one["kerbs"][side])))
G=shapely.unary_union(G); K=shapely.unary_union(K)
n=0
for c in json.load(open(S/"street.json"))["cars"]:
    L,W=json.load(open(B/"game/assets/cars"/c["car"]/"sheet.json"))["size"][:2]; y=c["yaw"]; u=np.array([math.sin(y),math.cos(y)]); v=np.array([u[1],-u[0]]); a=np.array(c["at"])
    q=Polygon([a+u*L/2*i+v*W/2*j for i,j in((1,1),(1,-1),(-1,-1),(-1,1))]); d=np.hypot(*(way-a).T)
    if q.intersection(G).area>.3:
        n+=1; print(d.argmin()*5,c["car"],"on green %.1f m2"%q.intersection(G).area,"broad %.2f"%W,"to kerb %.2f"%(q.distance(K)),"over kerb" if q.intersects(K) else "")
print(n,"of",len(json.load(open(S/"street.json"))["cars"]))
