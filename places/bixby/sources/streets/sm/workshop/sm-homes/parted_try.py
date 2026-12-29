import sys,json; from pathlib import Path
A=Path.home()/"Wanderlust-native/work/dewey-engine"; W=Path.home()/"Wanderlust-native/work/sm-homes"
R=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm")
sys.argv=["x",str(A),str(W)]; sys.path.insert(0,str(R))
import homes as H, numpy as np; from blocks import blocks
from tools.streets.town import Map,buildings; from tools.streets.build import merged
town=Map(R/"map.osm",json.loads((R/"changes.json").read_text())); src=json.loads((R/"map.json").read_text()); town.place(src["box"],src.get("strip"))
B={b["id"]:b["shape"] for b in buildings(town,merged(json.loads((A/"tools/streets/rules.json").read_text()),json.loads((R/"rules.json").read_text())))}
d=json.loads((W/"houses_left.json").read_text()); H._begin(); old=[h for h in d["houses"] if "ring" not in h]; way=H.along()
new=blocks(old,B,H.osm()[1],H._ground)
for h in new:
    if "ring" in h: e=np.hypot(*(way-np.array(h["at"])).T); print(h["id"],h["use"],"high",h["high"],"area",round(H.Polygon(h["ring"]).area),"corners",len(h["ring"]),"fronts",len(h["fronts"]),"soil",max(h["soil"]),"way",e.argmin()*5,round(e.min()))
