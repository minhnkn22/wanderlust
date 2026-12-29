# roads.py X Z: writes `roads` into changes.json: every alley within 120 m of the first 2.56 km goes X m east and Z m south
WIDE=370; SLIDE=("way/884958202","way/884958203"); ALSO=("way/905662519","way/911068065","way/884958201","way/721633175")
import sys,json,re,numpy as np
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
from pathlib import Path
from shapely.geometry import LineString
from tools.streets.town import Map
S=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm")
raw=(S/"changes.json").read_text(); ch=json.loads(raw); ch.pop("roads",None); ch.pop("frame",None); t=Map(S/"map.osm",ch); s=json.load(open(S/"map.json")); t.place(s["box"],s.get("strip"))
line=LineString(np.array(json.load(open(S/"../../../tests/streets_route.json"))["at"]).reshape(-1,2)[:513]); by=[float(v) for v in sys.argv[1:3]]
area=LineString(line.coords[:461]).buffer(WIDE,cap_style="flat").simplify(8)   # to 2,300 m: Bubuey's and its neighbours have places of their own
deg=lambda p:[round(t.plane.lon+p[0]/t.plane.east,6),round(t.plane.lat-p[1]/t.plane.north,6)]
traced={w for one in t.traced for w in one.get("instead",{})}
ch["roads"]={w:by for w,n in sorted(t.ways.items()) if t.tags.get(w,{}).get("highway")=="service" and (t.tags[w].get("service")=="alley" or w in ALSO) and w not in traced and LineString([t.at[k] for k in n if k in t.at]).intersection(area).length>(w not in ALSO)*min(100,.3*LineString([t.at[k] for k in n if k in t.at]).length)}
ch['roads']['way/43964732']=[1.6,-.1]   # 27th Court: the photograph shows its asphalt 0.9 m further north-east of the building
# A way through a yard or a car park goes with the houses beside it: where all within 5 m of it move, it lies between them as the map has it, and with the alley that it leaves.
from tools.streets.town import buildings; from tools.streets import build as b_; import shapely
H=[h["shape"] for h in buildings(t,b_.merged(json.load(open(b_.HERE/"rules.json")),json.load(open(S/"rules.json"))),None)]; T_=shapely.STRtree(H)
inside=lambda k: shapely.contains_xy(area,*H[k].exterior.coords[0]) if H[k].geom_type=="Polygon" else area.contains(H[k].centroid)
more=0
for w,n in sorted(t.ways.items()):
    tags=t.tags.get(w,{}); pts=[t.at[k] for k in n if k in t.at]
    if tags.get("highway")!="service" or w in ch["roads"] or w in traced or len(pts)<2: continue
    near=T_.query(LineString(pts),predicate="dwithin",distance=5.0)
    if len(near) and all(inside(k) for k in near): ch["roads"][w]=by if w in SLIDE else [*by,0]; more+=1
print(more,"ways through yards go along"); ch["roads"]=dict(sorted(ch["roads"].items()))
frame=[{"ring":[deg(p) for p in area.exterior.coords[:-1]],"by":by}]
print(len(ch["roads"]),"alleys, a ring of",len(frame[0]["ring"]),"corners")
raw=re.sub(r',?\s*"(frame|roads)": .*','',raw).rstrip().rstrip("}").rstrip()
(S/"changes.json").write_text(raw+',\n "frame": '+json.dumps(frame)+',\n "roads": '+json.dumps(ch["roads"])+"\n}\n"); json.loads((S/"changes.json").read_text())
