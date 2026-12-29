from common import *
from tools.streets.town import Map,lanes
from tools.streets.build import merged,HERE
def get():
    F=R+"sources/streets/sm/"; ch=json.load(open(F+"changes.json")); src=json.load(open(F+"map.json"))
    m=Map(__import__("pathlib").Path(F+"map.osm"),ch); m.place(src["box"],src.get("strip"))
    made=lanes(m,merged(json.loads((HERE/"rules.json").read_text()),json.load(open(F+"rules.json"))))
    return m,made
if __name__=="__main__":
    m,made=get(); import pickle
    rows=[]
    near=WAY.buffer(9)
    for k,r in made["roads"].items():
        L=r.line
        if L.length<4: continue
        on=L.intersection(near).length/L.length
        rows.append(dict(id=k,name=r.name,half=float(r.half),known=bool(r.known),ways=list(r.ways),line=[list(p) for p in L.coords],on=on,s=min(w.project(L.interpolate(.5,True)) for w in WAYS[:1]),d=WAYS[0].distance(L.interpolate(.5,True)),d1=WAYS[1].distance(L.interpolate(.5,True))))
    json.dump(rows,open("roads.json","w"))
    for r in sorted([r for r in rows if r["on"]>.7],key=lambda r:r["s"]): print(r["id"],r["name"],"%.0f"%r["s"],"len %.0f"%LineString(r["line"]).length,"half %.1f"%r["half"],r["known"],r["ways"],"d %.0f %.0f"%(r["d"],r["d1"]))
