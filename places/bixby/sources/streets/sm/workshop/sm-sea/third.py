import sys; from common import *; from points import around
import xml.etree.ElementTree as ET
S=R+"sources/streets/sm/"; r=ET.parse(S+"map.osm").getroot(); n={x.get("id"):pl.metres(float(x.get("lon")),float(x.get("lat"))) for x in r.iter("node")}
for w in r.iter("way"):
    t={k.get("k"):k.get("v") for k in w.iter("tag")}; q=[n[k.get("ref")] for k in w.iter("nd") if k.get("ref") in n]
    if "highway" in t and t["highway"] in("footway","steps","path","cycleway","pedestrian") and len(q)>1:
        L=LineString(q)
        if L.distance(LineString([(-4170,60),(-4060,160)]))<45: print(w.get("id"),{k:t[k] for k in t if k in("highway","bridge","layer","footway","incline","name")},[(round(a),round(b)) for a,b in q])
