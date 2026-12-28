from common import *
import numpy as np,json,shapely,xml.etree.ElementTree as ET
from scipy.spatial import cKDTree
P=np.load("pw/up.npy").astype("f8"); t2=cKDTree(P[:,:2])
hm=json.load(open(R+"sources/streets/sm/houses_measured.json"))["houses"]
def outl(one,more=0):
    c,s=np.cos(one["yaw"]),np.sin(one["yaw"])
    for p in one["parts"]:
        a,b,e,g=np.array(p["box"])+(-more,-more,more,more); yield shapely.Polygon([(one["at"][0]+u*c+v*s,one["at"][1]-u*s+v*c) for u,v in ((a,b),(e,b),(e,g),(a,g))])
H=shapely.union_all([q for o in hm for q in outl(o,.4)]); shapely.prepare(H)
# seeds: cells of half a metre whose echoes fill many heights
q=np.floor(P[:,:2]/.5).astype(int); key,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel()
bins=np.zeros((len(key),30),bool); k=P[:,2].clip(0,29.9).astype(int); bins[inv,k]=True
fill=bins[:,2:12].sum(1); cand=np.flatnonzero(fill>=4); C=(key[cand]+.5)*.5
C=C[~shapely.contains_xy(H,C[:,0],C[:,1])]; print("cells",len(C))
out=[]
for c in C:
    I=np.array(t2.query_ball_point(c,.55)); v=P[I]; mid=np.median(v[v[:,2]>1.5][:,:2],0) if (v[:,2]>1.5).any() else c
    I=np.array(t2.query_ball_point(mid,3.2)); v=P[I]; d=np.hypot(*(v[:,:2]-mid).T)
    near=v[d<.4]; hb=np.zeros(60,bool); hb[(near[:,2]*2).clip(0,59).astype(int)]=True
    # top of the unbroken column, holes up to 1.5 m
    top=0;gap=0
    for n in range(2,60):
        if hb[n]: top=n;gap=0
        else:
            gap+=1
            if gap>3: break
    top=top/2+.5
    if top<4.5: continue
    cov=hb[2:int(top*2)].mean(); ring=(d>.75)&(d<2.2)
    low=(v[:,2]>1.8)&(v[:,2]<top-2.2); col=((d<.4)&low).sum(); rn=(ring&low).sum()
    pure=col/(col+rn*(.4**2/(2.2**2-.75**2))*1.0+1e-9); share=col/max(col+rn,1)
    head=(v[:,2]>top-2)&(d>.6); arm=v[head]; 
    out.append([*mid,top,cov,col,rn,share,head.sum()])
o=np.array(out); 
# best of each neighbourhood
order=np.argsort(-o[:,6]*np.minimum(o[:,4],15)); keep=[]
for i in order:
    if all(np.hypot(*(o[i,:2]-o[j,:2]))>1.6 for j in keep): keep.append(i)
o=o[keep]; np.save("pw/posts.npy",o); print("posts",len(o)," share>.5:",(o[:,6]>.5).sum()," >.35",(o[:,6]>.35).sum())
K=[]
for n in ET.parse(R+"sources/streets/sm/map.osm").getroot().iter("node"):
    t={x.get("k"):x.get("v") for x in n.findall("tag")}; w=t.get("highway")
    if w in("street_lamp",): 
        x,z=pl.metres(float(n.get("lon")),float(n.get("lat"))); dd=np.hypot(*(o[:,:2]-(x,z)).T); i=dd.argmin(); print(w,round(x),round(z),"way %.0f"%WAY.distance(shapely.Point(x,z)),"nearest %.1f"%dd[i],o[i,2:].round(2))
g=o[(o[:,6]>.4)&(o[:,4]>=4)]; r=shapely.distance(shapely.points(g[:,:2]),WAY); print(len(g)); print("tops",np.histogram(g[:,2],[4,5,6,7,8,9,10,11,12,14,16,20,30])); print("off way",np.histogram(r,[0,4,6,8,10,12,15,20,30]))
