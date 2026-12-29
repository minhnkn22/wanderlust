import json,re,sys,numpy as np,shapely
from pathlib import Path
S=Path.cwd(); B=S.parents[2]; src=(S/"plants.py").read_text(); exec(re.search(r"def beside_homes.*?(?=\ndef place)",src,re.S)[0])
sys.path.insert(0,str(Path.home()/'Wanderlust-native/work/dewey-engine')); from tools.streets.town import Plane
t=json.load(open(B/'game/data/story/sm/town.json')); plane=Plane(t['latitude'],t['longitude'])
homes=shapely.STRtree([shapely.Polygon([plane.metres(*q) for q in r]) for h in json.load(open(S/"homes/drawn.json"))["houses"] for r in h["rings"]])
H=json.load(open(B/"game/data/story/sm_plants/hedges.json")); n=0; way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
for h in H:
    q=beside_homes(h,homes)
    if q!=[h]: n+=1; L=lambda g:sum(shapely.LineString(x["line"]).length for x in g); print(int(np.hypot(*(way-np.array(h["line"][0])).T).argmin()*5),"%.1f -> %.1f m"%(L([h]),L(q)),h["wide"][:6],"->",q[0]["wide"][:6] if q else None)
print(n,"of",len(H))
