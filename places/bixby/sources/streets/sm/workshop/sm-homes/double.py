import json,sys; from pathlib import Path; from shapely.geometry import LineString
sys.path.insert(0,str(Path.home()/"Wanderlust-native/work/dewey-engine"))
from tools.streets.town import Plane; from tools.streets.traced import Along
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"]); Z=[]
for one in json.load(open(B/"sources/streets/sm/traced.json"))["streets"]:
    al=Along([pl.metres(*q) if abs(q[0])>90 else q for q in one["line"]])
    for p in one["paint"]:
        if "bars" in p and p.get("long",0)>2: Z.append((one["key"],p["bars"],LineString([al.at(*q) for q in p["bars"]]).buffer(p["long"]/2,cap_style="flat")))
for i,a in enumerate(Z):
    for b in Z[:i]:
        s=a[2].intersection(b[2]).area
        if s>.15*min(a[2].area,b[2].area): print(a[0],a[1],b[0],b[1],round(s/min(a[2].area,b[2].area),2),[round(v) for v in a[2].centroid.coords[0]])
print(len(Z))
