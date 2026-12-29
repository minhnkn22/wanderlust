# the six from above, with heights over the ground out of the laser, and the outlines
import sys,json,numpy as np
sys.argv=["x",str(__import__("pathlib").Path.home()/"Wanderlust-native/work/dewey-engine"),str(__import__("pathlib").Path.home()/"Wanderlust-native/work/sm-homes")]
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm"
sys.path.insert(0,R)
import homes as H, shapely
from shapely.geometry import Polygon
from PIL import Image, ImageDraw
from tools.streets.town import Map, buildings
from tools.streets.build import merged
from pathlib import Path
town=Map(Path(R)/"map.osm",json.loads((Path(R)/"changes.json").read_text())); src=json.loads((Path(R)/"map.json").read_text()); town.place(src["box"],src.get("strip"))
B={b["id"]:b["shape"] for b in buildings(town,merged(json.loads((H.ATUM/"tools/streets/rules.json").read_text()),json.loads((Path(R)/"rules.json").read_text())))}
d=H.points("4"); g=H.bare(d); over=d["y"]-g(d["x"],d["z"])
for i in ["relation/6181701","relation/6562617","way/1106419302","way/440810259","way/440810444","way/440811071","way/440810504","way/440810357","way/440810469"]:
    s=B.get(i) or next((v for k,v in B.items() if k.startswith(i)),None)
    if s is None: print(i,"no outline"); continue
    m=shapely.contains_xy(s.buffer(-.5),d["x"],d["z"]); v=over[m]
    print(i,"area",round(s.area),"holes",sum(len(p.interiors) for p in getattr(s,"geoms",[s])),"corners",sum(len(p.exterior.coords) for p in getattr(s,"geoms",[s])),"points",m.sum())
    if m.sum(): h,e=np.histogram(v,np.arange(-.5,16,.5)); print("   ",{float(round(e[k]+.25,2)):round(h[k]/m.sum(),2) for k in range(len(h)) if h[k]>.03*m.sum()})
