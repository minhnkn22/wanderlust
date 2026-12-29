import sys,json,numpy as np,shapely
from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; sys.path.insert(0,str(E)); S=Path.cwd(); sys.path.insert(0,str(S)); B=S.parents[2]
from kerb import Cycling; from tools.streets.town import Plane; from tools.streets.traced import Along
t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"]); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
c=Cycling(json.load(open(S/"traced.json")),pl,Along); n=0
for r in json.load(open(S/"street.json"))["cars"]:
    L,W=json.load(open(B/"game/assets/cars"/r["car"]/"sheet.json"))["size"][:2]; a=np.array(r["at"])
    def on(p):
        o,w=np.array([np.cos(r["yaw"]),-np.sin(r["yaw"])]),np.array([-np.sin(r["yaw"]),-np.cos(r["yaw"])])
        return shapely.Polygon([p+o*W/2*i+w*L/2*j for i,j in((-1,-1),(1,-1),(1,1),(-1,1))]).intersection(c.green).area
    if on(a)<.05: continue
    q=c.off(a,r["yaw"],W,L); n+=1; print(np.hypot(*(way-a).T).argmin()*5,r["car"],"%.1f -> %.1f m2, %.2f m"%(on(a),on(q),np.hypot(*(q-a))))
print(n)
