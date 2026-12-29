from cover import *
from scipy.spatial import cKDTree
rows=np.array([[r[0],r[1],r[2],(r[3] or r[2]*2*s[b["kinds"][int(r[4])]]["reach"]/s[b["kinds"][int(r[4])]]["height"]),r[3]==0] for r in t]); rows=rows[rows[:,2]>1.5]
known=np.array([k[1:3] for k in json.load(open(R+"sources/streets/sm/trees_known.json"))["trees"]])
isk=cKDTree(known).query(rows[:,:2])[0]<3.0
m=shapely.contains_xy(WAY.buffer(40),gx.ravel(),gz.ravel()).reshape(h.shape)&~sq
lost=m&(h>3)&~drawn; P=np.c_[gx[lost],gz[lost]]; dd,n=cKDTree(rows[:,:2]).query(P)
print("crown m2",(m&(h>3)).sum(),"lost",lost.sum(),"over nothing drawn",(drawn&m&~(h>3)).sum())
rel=dd/(rows[n,3]/2); hh=h[lost]
for name,q in(("known",isk[n]),("garden",~isk[n])):
    print(name,q.sum(),"share of lost; by distance/r <1.2,1.5,2,3,more:",np.histogram(rel[q],[0,1.2,1.5,2,3,99])[0]," metres:",np.histogram(dd[q],[0,2,3,4,6,99])[0],"bare-made",rows[n[q],4].mean().round(2))
g=(WAY and shapely.distance(shapely.points(P),WAY)); print("lost by distance from way",np.histogram(g,[0,3,6,9,12,16,20,30,40])[0])
gg=shapely.distance(shapely.points(np.c_[gx[m&(h>3)],gz[m&(h>3)]]),WAY); print("crown by distance      ",np.histogram(gg,[0,3,6,9,12,16,20,30,40])[0])
print("height of lost",np.percentile(hh,[10,50,90]),"median w/tall known",np.median(rows[isk,3]/rows[isk,2]),"garden",np.median(rows[~isk,3]/rows[~isk,2]), "count",isk.sum(),(~isk).sum())
