# levels.py N: roofs of the plain houses' outlines along stretch N that no home covers: shares of heights out of the laser, to see which have two
import sys,json,numpy as np; from pathlib import Path
N=sys.argv[1]; A=Path.home()/"Wanderlust-native/work/dewey-engine"; W=Path.home()/"Wanderlust-native/work/sm-homes"
R=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm")
sys.argv=["x",str(A),str(W)]; sys.path.insert(0,str(R))
import homes as H,shapely; from blocks import USES,LARGE,name,level
from tools.streets.town import Map,buildings; from tools.streets.build import merged
town=Map(R/"map.osm",json.loads((R/"changes.json").read_text())); src=json.loads((R/"map.json").read_text()); town.place(src["box"],src.get("strip"))
B={name(b["id"]):b["shape"] for b in buildings(town,merged(json.loads((A/"tools/streets/rules.json").read_text()),json.loads((R/"rules.json").read_text())))}
way=H.along(); all_=[h for f in "123456" for h in json.loads((R/"homes"/f/"homes.json").read_text())]
D=H.points(N); g=H.bare(D); over=D["y"]-g(D["x"],D["z"]); use=H.uses(); a,b=H.STRETCHES[N]
for h in json.loads((W/"houses_left.json").read_text())["houses"]:
    d=np.hypot(*(way-np.array(h["at"])).T); m=d.argmin()*5
    s=B.get(name(h["id"]))
    if s is None or not a<=m<b or d.min()>75 or not (h.get("use") in USES or s.area>380): continue
    k=shapely.contains_xy(s.buffer(-.6),D["x"],D["z"])&(D["nth"]==1); v=over[k]; e=np.histogram(v,np.arange(-.5,18,1))[0]/max(k.sum(),1)
    print(m,round(d.min()),h.get("use"),h["id"],"block" if "ring" in h else "plain",round(s.area),{i:round(float(q),2) for i,q in enumerate(e) if q>.06})
