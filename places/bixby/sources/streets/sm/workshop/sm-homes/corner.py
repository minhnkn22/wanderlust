import json,sys,math,numpy as np,shapely; from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; H=Path.home()/"Wanderlust-native/work/sm-homes"
sys.argv=["x",str(E),str(H)]; sys.path[:0]=[str(E),"sources/streets/sm"]
import homes as M; from shapely.geometry import Polygon; from tools.houses import planes
town,old=M.measured(); drawn={i for n in "12345" for i in json.load(open(H/f"told_{n}.json"))["ids"]}
c=M.corners([h for h in old["houses"] if h["id"].split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop") not in drawn])
for n in "123456":
    for h in json.load(open(f"sources/streets/sm/homes/{n}/homes.json")):
        if h["id"]: continue
        rs=[Polygon(r["shape"][0],r["shape"][1:]) for r in h["roofs"]]; rs=[r for r,k in zip(rs,planes.standing(rs)) if k]
        s=shapely.unary_union([r.buffer(.01) for r in rs]); h.update(area=s.area,use=None,seen=1.0,firm=s.buffer(-1.2).area/s.area)
        if c(h,s): print(n,np.round(h["at"],0).tolist(),"%.0f m2"%s.area,"drawn until now" if M.fits(h) else "not drawn anyway")
