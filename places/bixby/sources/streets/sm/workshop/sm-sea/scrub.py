import sys; from common import *; from points import around
S=R+"sources/streets/sm/"; b=json.load(open(S+"bluff.json"))
from shapely.geometry import Polygon
import shapely
rings=[Polygon(r) for r in b["outline"]]; d=np.load(S+"shore/high.npz"); print(d["height"].shape,d["at"],d["unit"],{k:d[k].shape for k in d.files})
h=d["height"]*float(d["unit"]); at=d["at"]; bl=np.load(S+"bluff.npz"); print(bl["height"].shape,bl["at"])
gx,gz=np.meshgrid(at[0]+np.arange(h.shape[1]),at[1]+np.arange(h.shape[0]))
for g in rings:
    m=shapely.contains_xy(g,gx,gz); v=h[m]; print(round(g.area),m.sum(),"share over .4:",(v>.4).mean().round(2),"  .4-2.6",((v>.4)&(v<2.6)).mean().round(2)," >2.6",(v>2.6).mean().round(2),"nan",np.isnan(v).mean(), "within 42/75 m of the way", *(shapely.contains_xy(WAY.buffer(q),gx[m],gz[m]).mean().round(2) for q in(42,75)))
P,K=around(-4300,-80,-4200,60); print({int(k):int((K==k).sum()) for k in np.unique(K)}); 
# non-ground returns over the ground surface in the upper ring
H=bl["height"]*.01; c=bl["at"]; i=np.rint(P[:,0]-c[0]).astype(int); j=np.rint(P[:,1]-c[1]).astype(int); u=P[:,2]-H[j,i]
m=shapely.contains_xy(rings[0],P[:,0],P[:,1]); print("points in ring",m.sum()); 
for k in np.unique(K): q=m&(K==k); print(int(k),int(q.sum()),np.percentile(u[q],[5,25,50,75,95]).round(2) if q.sum() else "")
