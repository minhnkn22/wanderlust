"""Retain the established north approach to Willow Creek and blend onto the newer survey."""
from pathlib import Path
import json
import xml.etree.ElementTree as ET
import bisect,math,os,sys

place=Path("sources/stretches/gorda")
peer=Path(sys.argv[1]) if len(sys.argv)>1 and not sys.argv[1].startswith("--") else Path(os.environ.get("WILLOW_PLANS", place.parent/"willow_creek"))
def read(path):return json.loads(path.read_text())
def save(path,data):path.write_text(json.dumps(data,indent=1)+"\n")
f=read(place/"ground.json")["frame"]
lon,lat=f["at"]; east,north=f["metres"]
def z(p):return (lat-p[1])*north
ways=ET.parse(place/"map/map.osm")
ids=set();bridges=set();nodes=set()
for way in ways.iter("way"):
    tags={v.attrib["k"]:v.attrib["v"] for v in way.findall("tag")}
    if tags.get("highway")!="primary":continue
    key="way/"+way.attrib["id"]
    ids.add(key)
    nodes.update("node/"+n.attrib["ref"] for n in way.findall("nd"))
    if tags.get("bridge","no")!="no":bridges.add(key)
# No bridge in the new mapped area. The two primary bridge ways in the overlap
# have the same inventory as the established northern pack.
assert bridges=={"way/122142050","way/347734899"}, "new bridge inventory is needed"
record=read(peer/"map/bridges.json")
assert {row["number"] for row in record}=={"44 0066","44 0245"}
save(place/"map/bridges.json",record)
if "--inventory" in sys.argv:sys.exit(0)

existing=read(peer/"map/changes.json")
fresh=read(place/"map/changes.json")
special="way/495557890"
assert special in ids and ids.issubset(existing["lines"])
for w in sorted(ids-{special}):
    assert max(map(z,existing["lines"][w]))<-800
    fresh["lines"][w]=existing["lines"][w]
# Both curves are monotone in Z in this transition. Coordinate blending is
# restricted to local Z -590 .. -780 m, at least 244 m from the crossing.
z0,z1=-590.,-780.
def blend(at):
    u=max(0.,min(1.,(at-z0)/(z1-z0)))
    return u*u*(3-2*u)
old=existing["lines"][special]
new=fresh["lines"][special]
curve=[p for p in old if -875<z(p)<-520]
lats=[p[1] for p in curve]
abc=[p[1] for p in old if -850<z(p)<-530]
xyz=[p[1] for p in new if -850<z(p)<-530]
for t in [abc,xyz]:
    assert len(t)>6 and t==sorted(t), "transition no longer monotone"
def earlier(p):
    j=bisect.bisect_right(lats,p[1])
    assert 0<j<len(lats)
    a,b=curve[j-1:j+1]
    return a[0]+(b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])
kept=[];changes=[]
for p in new:
    if z(p)<=z1:continue
    if z(p)>=z0:kept.append(p);continue
    d=(earlier(p)-p[0])*blend(z(p))
    changes.append(d*east)
    kept.append([round(p[0]+d,8),p[1]])
continuation=[p for p in old if z(p)<=z1]
if z(kept[-1])-z(continuation[0])<2.0:kept.pop()
assert abs(z(kept[-1])-z(continuation[0]))<50
assert max(map(abs,changes))<10
fresh["lines"][special]=kept+continuation
assert fresh["lines"][special][-1]==fresh["lines"]["way/347734899"][0]
# Each side-road node has the same displacement as its primary.
for node in sorted(nodes & set(existing.get("move",{}))):
    p=existing["move"][node]
    u=blend(z(p))
    if u<=0:continue
    q=fresh.get("move",{}).get(node,p)
    fresh["move"][node]=[round(b+(a-b)*u,8) for a,b in zip(p,q)]
print("Willow Creek overlap. Applied",len(changes),"intermediate corrections. Largest in east/west",round(max(map(abs,changes)),3),"m")
save(place/"map/changes.json",fresh)
