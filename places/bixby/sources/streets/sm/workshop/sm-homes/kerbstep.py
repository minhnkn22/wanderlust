# kerbstep.py sN A B STEP: where the laser's ground steps up on the right of the way, against the traced kerb and the green
import json,sys,numpy as np,shapely
from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); S=B/"sources/streets/sm"; sys.path[:0]=[str(E),str(S)]
from kerb import Cycling; from tools.streets.town import Plane; from tools.streets.traced import Along
q=np.load(sys.argv[1]+"/homes_points.npz"); m=np.isin(q["kind"],(2,11)); X=np.stack([q["x"][m],q["z"][m]],1); Y=q["y"][m]
t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"]); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
c=Cycling(json.load(open(S/"traced.json")),pl,Along)
for a in range(int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4])):
    b=a+int(sys.argv[4]); p0=way[a//5]; u=way[b//5]-p0; L=np.hypot(*u); u/=L; r=np.array([-u[1],u[0]]); d=X-p0; s,o=d@u,d@r
    for side in (1,-1):
        w=(s>0)&(s<L)&(o*side>0)&(o*side<12); o1,y1=o[w]*side,Y[w]-np.interp(s[w],[0,L],[np.median(Y[(abs(s-e)<2)&(abs(o)<1)]) for e in (0,L)])
        g=np.arange(2.,11.,.1); h=np.array([np.median(y1[abs(o1-v)<.15]) if (abs(o1-v)<.15).sum()>4 else np.nan for v in g])
        rise=np.array([np.nanmedian(h[(g>v+.05)&(g<v+.7)])-np.nanmedian(h[(g<v-.05)&(g>v-.7)]) for v in g]); k=np.nanargmax(rise)
        ray=shapely.LineString([p0+u*L/2,p0+u*L/2+r*side*12]); kb=ray.intersection(c.kerbs); gr=ray.intersection(c.green)
        print(a,"right" if side>0 else "left","step %.2f m at %.1f"%(rise[k],g[k]),"traced kerb",[round(shapely.Point(p0+u*L/2).distance(x),2) for x in shapely.get_parts(kb)],"green",np.round([shapely.Point(ray.coords[0]).distance(shapely.Point(e)) for x in shapely.get_parts(gr) for e in x.coords],2).tolist())
