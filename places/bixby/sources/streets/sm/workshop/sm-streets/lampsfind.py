from common import *
import numpy as np,shapely
from scipy import ndimage
from scipy.spatial import cKDTree
P=np.load("pw/up.npy").astype("f8"); Q=P[P[:,2]>4.4]; t=cKDTree(Q[:,:2]); L=np.load("pw/lanes.npz"); road=L["road"]; at=L["at"]
edge=np.where(road,ndimage.distance_transform_edt(road),-ndimage.distance_transform_edt(~road))
def e(p): return edge[int(np.clip(round(p[1]-at[1]),0,road.shape[0]-1)),int(np.clip(round(p[0]-at[0]),0,road.shape[1]-1))]
# lumps of echoes 7 to 13 m up that are few, near a kerb
H=Q[(Q[:,2]>6.8)&(Q[:,2]<13.5)]
c=.4; g=np.floor((H[:,:2]-H[:,:2].min(0))/c).astype(int); G=np.zeros(g.max(0)+1,bool); G[g[:,0],g[:,1]]=1
lb,n=ndimage.label(G,np.ones((3,3))); lab=lb[g[:,0],g[:,1]]-1; cnt=np.bincount(lab); out=[]; order=np.argsort(lab,kind="stable"); first=np.r_[0,np.cumsum(cnt)]
near=shapely.buffer(WAY,26); shapely.prepare(near)
M=np.array([(-74.4,580.1),(-87.8,595.1),(-57.3,599.5),(-68.3,611.7),(29.7,538.1),(-.5,533.1),(222.2,380.7),(250.4,390.9),(474,198.5),(459.8,212.3),(496.8,216.9),(475.7,235.6),(42.5,-401.1),(28.6,-386.6),(69.1,-387.6),(52,-371.5),(-370.3,-947.5),(-386.9,-916.1),(-422.3,-993.4),(-396.4,-1014.2),(-373.9,-983.4),(-399.2,-962.7)])
for k in np.flatnonzero((cnt>=4)&(cnt<=90)):
    v=H[order[first[k]:first[k+1]]]; m=v.mean(0)
    x=v[:,:2]-m[:2]; u=np.linalg.svd(x,full_matrices=False)[2][0]; a=x@u; w=abs(x@[-u[1],u[0]]); l=np.ptp(a)
    if l<.5 or l>5.5 or np.percentile(w,85)>.45: continue
    I=t.query_ball_point(m[:2],3.2); around=Q[I]; own=len(v); F=Q[I]; F=F[~((F[:,2]>6.8)&(np.hypot(F[:,0]-m[0],F[:,1]-m[1])<l/2+.2))]
    p,q=m[:2]+u*a.min(),m[:2]+u*a.max()
    if e(p)>e(q): p,q=q,p
    foreign=int((np.minimum(np.hypot(*(F[:,:2]-p).T),np.hypot(*(F[:,:2]-m[:2]).T)*9)>.7).sum())
    if not(-4.5<e(p)<3.5 and e(q)>-1.5): continue
    if not near.contains(shapely.Point(m[:2])): continue
    # the arm points across the road
    out.append([*p,*q,np.median(v[a>np.percentile(a,60)][:,2] if (q-m[:2])@u>0 else v[a<np.percentile(a,40)][:,2]),np.ptp(v[:,2]),l,own,foreign,e(p),e(q),np.hypot(*(M-m[:2]).T).min(),WAYS[0].project(shapely.Point(m[:2]))])
o=np.array(out); o=o[np.argsort(o[:,12])]; good=(o[:,8]<=1.2*o[:,7])&(o[:,11]>7)&(o[:,4]>8.4)&(o[:,4]<11.6)&(o[:,6]<4)&(o[:,5]<2.2); print(len(o),good.sum())
np.save("pw/lamps.npy",o[good])
for r in o[good]: print("s%4d  h %.1f long %.1f n%d/%d edge %.1f>%.1f  at %.0f %.0f"%(r[12],r[4],r[6],r[7],r[8],r[9],r[10],r[2],r[3]))
