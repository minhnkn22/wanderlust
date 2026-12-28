from common import *
import xml.etree.ElementTree as ET,shapely
S=[]
B=[]
for n in ET.parse(R+"sources/streets/sm/map.osm").getroot().iter("node"):
    t={x.get("k"):x.get("v") for x in n.findall("tag")}; x,z=pl.metres(float(n.get("lon")),float(n.get("lat"))); d=WAY.distance(shapely.Point(x,z)); s=WAYS[0].project(shapely.Point(x,z))
    if t.get("highway")=="traffic_signals": S.append((round(s),round(x,1),round(z,1),round(d),{k:v for k,v in t.items() if k!="highway"}))
    if t.get("highway") in("bus_stop","stop","give_way") and d<35: B.append((round(s),t["highway"],round(x),round(z),round(d),{k:v for k,v in t.items() if k in("bench","shelter","direction","bin","stop")}))
for r in sorted(S,key=str): 
    if r[3]<60: print(r)
print(len(B)); [print(b) for b in sorted(B,key=lambda b:b[0])]
