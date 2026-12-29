import json,sys,numpy as np,shapely
from pathlib import Path
sys.path.insert(0,str(Path.home()/"Wanderlust-native/work/dewey-engine"))
from tools.streets.town import Plane; from tools.streets.traced import Along
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"])
for k in("olympic","lincoln"):
    one=[o for o in json.load(open(B/"sources/streets/sm/traced.json"))["streets"] if o["key"]==k][0]; al=Along([pl.metres(*q) if abs(q[0])>90 else q for q in one["line"]])
    for px in((262,498),(328,590),(410,230),(260,395)):
        p=shapely.Point(-2345+px[0]/667*48-24,613+px[1]/667*48-24); s=al.line.project(p); a=np.array(al.at(s,0)); w=np.array(al.at(s,1))-a; print(k,px,round(s,1),round(float((np.array(p.coords[0])-a)@w),1),"of",round(al.line.length,1))
