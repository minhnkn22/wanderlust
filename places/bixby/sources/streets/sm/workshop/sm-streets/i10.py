from common import *
import glob,xml.etree.ElementTree as ET
t=ET.parse(R+"sources/streets/sm/map.osm").getroot(); N={n.get("id"):pl.metres(float(n.get("lon")),float(n.get("lat"))) for n in t.iter("node")}
from shapely.geometry import box
near=box(-240,-680,-80,-540)
for w in t.iter("way"):
    g={k.get("k"):k.get("v") for k in w.iter("tag")}
    if "highway" not in g: continue
    p=[N[n.get("ref")] for n in w.iter("nd") if n.get("ref") in N]
    if len(p)>1 and LineString(p).intersects(near) and (g.get("bridge") or g["highway"].startswith("motor") or "Stewart" in g.get("name","")):
        print(w.get("id"),{k:v for k,v in g.items() if k in("highway","bridge","layer","lanes","name","ref","oneway","width")},[(round(a),round(b)) for a,b in p][:14])
