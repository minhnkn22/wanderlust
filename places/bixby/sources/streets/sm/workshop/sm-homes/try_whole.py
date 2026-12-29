import json,sys,numpy as np; from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; H=Path.home()/"Wanderlust-native/work/sm-homes"
sys.argv=["x",str(E),str(H)]; sys.path[:0]=[str(E),"sources/streets/sm"]
import homes as M; from shapely.geometry import Polygon
from tools.houses import planes
for n in "12345":
    for h in json.load(open(f"sources/streets/sm/homes/{n}/homes.json")):
        r=[q for q,k in zip(h["roofs"],planes.standing([Polygon(q["shape"][0],q["shape"][1:]) for q in h["roofs"]])) if k]; w=M.uncrumbed(r)
        if len(w)<len(r): print(n,np.round(h["at"],0).tolist(),"loses",[round(Polygon(q["shape"][0]).area,1) for q in r if q not in w],"of",round(sum(Polygon(q["shape"][0]).area for q in r)))
t,o=M.measured(); print(len(o["houses"]))
