import json,sys,numpy as np,shapely
from pathlib import Path
from shapely.geometry import Polygon
E=Path.home()/"Wanderlust-native/work/dewey-engine"; H=Path.home()/"Wanderlust-native/work/sm-homes"
sys.argv=["x",str(E),str(H)]; sys.path[:0]=[str(E),"sources/streets/sm"]
import homes as M
from kerb import outlines as parts_of
left=json.load(open(H/"houses_left.json"))["houses"]
plain=[(h["id"],Polygon(r)) for h in left if "ring" not in h for _,r in parts_of(h)]+[(h["id"],Polygon(h["ring"])) for h in left if "ring" in h]
T=shapely.STRtree([p for _,p in plain])
for n in "12345":
    for t in json.load(open(H/f"told_{n}.json"))["houses"]:
        ps=[Polygon(r) for r in t["outline"]]; a=[p.area for p in ps]; u=shapely.unary_union(ps)
        if len(ps)>1 and min(a)<8: print(n,"crumb",np.round(sorted(a),1).tolist(),np.round(ps[0].centroid.coords[0],0).tolist())
        for k in T.query(u,predicate="intersects"):
            o=plain[k][1].intersection(u).area
            if o>1: print(n,"in a plain one",plain[k][0],"%.1f of %.0f and %.0f"%(o,u.area,plain[k][1].area),np.round(u.centroid.coords[0],0).tolist())
