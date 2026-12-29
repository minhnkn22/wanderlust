import json,numpy as np,shapely
from pathlib import Path
from shapely.geometry import Polygon
H=Path.home()/"Wanderlust-native/work/sm-homes"
t=json.load(open(H/"told_5.json"))["houses"]
for h in t:
    ps=[Polygon(r) for r in h["outline"]]
    if len(ps)==2 and 3<ps[1].area<4.2 and ps[0].area>400:
        print(ps[0].distance(ps[1]), ps[1].wkt[:700], h["floor"]); c=ps[1]; m=ps[0]; print("in the hull of the main:",m.convex_hull.contains(c), m.contains(c.centroid), Polygon(m.exterior).contains(c))
        for w in h["walls"][-20:]: print(np.round(w,1).tolist())
hs=json.load(open("sources/streets/sm/homes/5/homes.json"))
h=[h for h in hs if h["id"]=="440790198"][0]; b=shapely.get_parts(shapely.unary_union([Polygon(r["shape"][0],r["shape"][1:]).buffer(.01) for r in h["roofs"]])); print([(round(x.area,1),len(x.interiors)) for x in b])
