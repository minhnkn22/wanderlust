import sys,json; from pathlib import Path
A=Path.home()/"Wanderlust-native/work/dewey-engine"; W=Path.home()/"Wanderlust-native/work/sm-homes"
R=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm")
sys.argv=["x",str(A),str(W)]; sys.path.insert(0,str(R))
import homes as H; from blocks import blocks,level
from tools.streets.town import Map,buildings; from tools.streets.build import merged
town=Map(R/"map.osm",json.loads((R/"changes.json").read_text())); src=json.loads((R/"map.json").read_text()); town.place(src["box"],src.get("strip"))
B={b["id"]:b["shape"] for b in buildings(town,merged(json.loads((A/"tools/streets/rules.json").read_text()),json.loads((R/"rules.json").read_text())))}
f=W/"houses_left.json"; d=json.loads(f.read_text()); H._begin()
new=blocks(d["houses"],B,H.osm()[1],H._ground)
print(sum("ring" in h for h in new),"blocks")
for h,o in zip(new,d["houses"]):
    if "ring" in h and h["id"] in ("relation/6181701","relation/6562617","way/1106419302","way/440810259","way/440810444","way/440811071","way/440810504","way/440810357","way/440810469"): print(h["id"],h.get("use"),h["base"],h["deep"],h["high"],len(h["ring"]),"fronts",len(h["fronts"]),"soil",max(h["soil"]),"was",o["base"],level(o))
    elif o.get("use") in ("commercial","retail","industrial","office"): 
        if "ring" not in h: print("stays",o["id"],o["use"],level(o))
d["houses"]=new; (W/"houses_blocks.json").write_text(json.dumps(d,separators=(",",":")))
