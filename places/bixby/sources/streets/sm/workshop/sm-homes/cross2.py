from shapely.geometry import LineString
exec(open("lanecheck.py").read().split("was=network(")[0])
from tools.streets import envelope as e
raw=b.merged({}, {k:v for k,v in ch.items() if k not in("frame","roads")}); u=Map(S/"map.osm",raw); u.place(src["box"],src.get("strip")); m2=cut(buildings(u,rules,None)); r2=network(u,lanes(u,rules),rules,f(m2))
tw=e.twins(e.marks(rows),e.marks(r2)); print("no twin",int((tw<0).sum()))
def x(l,hs): g=LineString(l["points"]); return {h["id"]:round(h["shape"].intersection(g).length,2) for h in hs if h["shape"].intersects(g) and h["shape"].intersection(g).length>.05}
hn=[h for h in houses if h["shape"].intersects(near)]; hr=[h for h in m2 if h["shape"].intersects(near)]
import shapely; T1=shapely.STRtree([h["shape"] for h in hn]); T2=shapely.STRtree([h["shape"] for h in hr])
for k,l in enumerate(rows):
    q=lambda T,hs,r: x(r,[hs[i] for i in T.query(LineString(r["points"]))])
    n=q(T1,hn,l)
    if n: print(k,l["name"],"now",n,"map",q(T2,hr,r2[tw[k]]) if tw[k]>=0 else None)
old=json.load(open("rev/main.json"))["lanes"]; t=e.twins(e.marks(rows),e.marks(old)); print("against main without twin:",int((t<0).sum()))
i=[k for k in range(len(rows)) if t[k]==1957 or k==1957]; print([(k,rows[k]["clear"],rows[k]["swept"],old[t[k]]["clear"],old[t[k]]["swept"]) for k in i])
for k in (1840,1843): print(k,made["roads"][rows[k]["road"]].ways,[w in ch["roads"] for w in made["roads"][rows[k]["road"]].ways],np.round(rows[k]["points"],1).tolist(),np.round(r2[tw[k]]["points"],1).tolist())
w,kk,kn=e.read(S/"solid.npz"); print(*e.sentences(rows,w,kk,e.blocked(rows,w,kn)),sep="\n")
