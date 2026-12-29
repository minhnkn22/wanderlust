from common import *
from shapely.geometry import Polygon,LineString
import pickle
o=np.array(pl.metres(-118.45631,34.00969)); H=75
sq=box(o[0]-H,o[1]-H,o[0]+H,o[1]+H)
ch=json.load(open(R+"sources/streets/sm/changes.json")); print("hole",[np.round(np.array(pl.metres(*p))-o,2).tolist() for p in ch["holes"][0]])
rows=json.load(open("roads.json")); out={}
for r in rows:
    L=LineString(r["line"])
    if L.crosses(sq.exterior):
        q=L.intersection(sq.exterior); q=q.geoms[0] if hasattr(q,"geoms") else q
        print(r["id"],r["name"],r["ways"],"half",r["half"],"at",np.round(np.array(q.coords[0])-o,1).tolist(),"len",round(L.length))
        out[r["id"]]=[list(p) for p in L.coords]
json.dump(out,open("edge.json","w"))
