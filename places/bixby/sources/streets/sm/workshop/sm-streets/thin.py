from common import *
import numpy as np,shapely,collections
from scipy.spatial import cKDTree
from scipy.sparse.csgraph import connected_components
exec(open("posts_find.py").read().split("# seeds")[0].split("t2=")[0]); 
hm=json.load(open(R+"sources/streets/sm/houses_measured.json"))["houses"]
def outl(one,more=0):
    c,s=np.cos(one["yaw"]),np.sin(one["yaw"])
    for p in one["parts"]:
        a,b,e,g=np.array(p["box"])+(-more,-more,more,more); yield shapely.Polygon([(one["at"][0]+u*c+v*s,one["at"][1]-u*s+v*c) for u,v in ((a,b),(e,b),(e,g),(a,g))])
HO=shapely.union_all([q for o in hm for q in outl(o,1.0)]); shapely.prepare(HO)
Q=P[P[:,2]>4.6]; Q=Q[~shapely.contains_xy(HO,Q[:,0],Q[:,1])]
t=cKDTree(Q)
# straight and thin where it stands: neighbours within 1.6 m lie on a line
nb=t.query_ball_point(Q,1.5); ok=np.zeros(len(Q),bool); 
for i,n in enumerate(nb):
    if len(n)<3 or len(n)>70: continue
    v=Q[n]-Q[n].mean(0); w=np.linalg.svd(v,compute_uv=False)/np.sqrt(len(n)); ok[i]=w[1]<.2 and w[0]>.35
L=Q[ok]; g=cKDTree(L).sparse_distance_matrix(cKDTree(L),1.7); n,lab=connected_components(g,directed=False)
rows=[]
for c in range(n):
    v=L[lab==c]
    if len(v)<5: continue
    m=v.mean(0); u,s,vt=np.linalg.svd(v-m,full_matrices=False); a=(v-m)@vt[0]; w=np.sqrt(((v-m)**2).sum(1)-a**2)
    p,q=m+vt[0]*a.min(),m+vt[0]*a.max()
    rows.append([*p,*q,a.max()-a.min(),np.percentile(w,90),len(v),WAY.distance(shapely.LineString([p[:2],q[:2]]))])
rows=np.array(rows); np.save("pw/thin.npy",rows); l,w=rows[:,6],rows[:,7]; hh=(rows[:,2]+rows[:,5])/2; tilt=abs(rows[:,2]-rows[:,5])/l
print(len(rows)); lamp=(l>1)&(l<5.5)&(w<.35)&(tilt<.6)&(hh>6); arm=(l>=5.5)&(l<24)&(w<.5)&(hh<8.3)&(tilt<.4); wire=(l>=6)&(hh>=8.3)&(w<.7)
print("lamp",lamp.sum(),"arm",arm.sum(),"wire",wire.sum(),"steep",(tilt>.8).sum())
for r in rows[arm]: print("arm",r.round(1))
print("lamp heights",np.histogram(hh[lamp],range(5,20))); print("len",np.histogram(l[lamp],np.arange(1,6,.5)))
