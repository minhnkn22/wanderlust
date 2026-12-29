# writes traced.json, and into changes.json: traced, moves of the streets round the square, widths read off the photograph
from common import *
import subprocess, xml.etree.ElementTree as ET
S=R+"sources/streets/sm/"
if not os.path.exists(S+"traced.json"):
    d={k:[[round(v,7) for v in lonlat(*p)] for p in q] for k,q in json.load(open("refs.json")).items()}; json.dump(d,open("lines.json","w"))
    print(subprocess.run([sys.executable,S+"trace.py","lines.json"],capture_output=True,text=True))
else: print(subprocess.run([sys.executable,S+"trace.py"],capture_output=True,text=True).stdout)
c=json.load(open(S+"changes.json")); c["traced"]="traced.json"
root=ET.parse(S+"map.osm").getroot(); N={n.get("id"):(float(n.get("lon")),float(n.get("lat"))) for n in root.iter("node")}; V={"way/"+w.get("id"):[n.get("ref") for n in w.iter("nd")] for w in root.iter("way")}
ASIDE={"way/1321735989":(.66,-.44),"way/165838924":(.66,-.44),"way/13341649":(.48,.77),"way/1392537812":(.32,.51),"way/160538133":(.32,.51),"way/1321736563":(.64,1.02),"way/940208412":(.64,1.02)}
WIDE={"way/1321735989":12.8,"way/165838924":12.8,"way/13341649":10.0,"way/1392537812":8.7,"way/160538133":8.7,"way/1321736563":8.0,"way/940208412":8.0,"way/405282361":11.4,"way/1533547276":11.4,"way/781696581":7.6,"way/1111954337":7.6,"way/121945247":10.4,"way/1167175582":12.0,"way/508830353":17.0}
seen=set()
for w,(x,z) in ASIDE.items():
    for n in V.get(w,[]):
        if n in N and n not in seen:
            seen.add(n); p=pl.metres(*N[n]); c["move"]["node/"+n]=[round(v,8) for v in lonlat(p[0]+x,p[1]+z)]
for w,v in WIDE.items():
    if w in V: c["tags"].setdefault(w,{})["width"]=str(v)
    else: print("no",w)
json.dump(c,open(S+"changes.json","w"),indent=1,ensure_ascii=False)
r=json.load(open(S+"rules.json")); r.setdefault("widths",{}).update(residential=4.6,service=2.7); json.dump(r,open(S+"rules.json","w")); open(S+"rules.json","a").write("\n")
