import sys,os,json,numpy as np,shapely
W=os.path.expanduser("~/Wanderlust-native/work/")
sys.argv=["homes.py",W+"dewey-engine",W+"sm-homes","none"]; sys.path.insert(0,os.getcwd())
exec(open("homes.py").read().split('if __name__ == "__main__"')[0].replace("__file__","'"+os.getcwd()+"/homes.py'"))
hs,st,al=osm()
left=np.array([h["home"] for h in json.load(open(W+"sm-homes/houses_left.json"))["houses"]])
old=np.array([h["home"] for h in json.load(open("houses_measured.json"))["houses"]])
new=np.array([h["at"] for h in json.load(open("homes.json"))])
from shapely.geometry import Point
c=np.array([np.mean(r,0) for _,r,_ in hs]); m=(c[:,0]>100)&(c[:,0]<430)&(c[:,1]>900)&(c[:,1]<1280)
c=c[m]; print("map",len(c))
d=lambda a:np.min(np.hypot(c[:,None,0]-a[None,:,0],c[:,None,1]-a[None,:,1]),1)<7
print("left",d(left).sum(),"new",d(new).sum(),"neither",(~d(left)&~d(new)).sum(), "in old and now gone",(d(old)&~d(left)&~d(new)).sum())
g=c[~d(left)&~d(new)]; print(np.round(g).astype(int).tolist()[:60])
print("map z>1050 x<230:",((c[:,0]<230)&(c[:,1]>1050)).sum())
H=json.load(open("homes.json"))
S=[(h,shapely.union_all([shapely.Polygon(r["shape"][0],r["shape"][1:]).buffer(0.01) for r in h["roofs"]])) for h in H]
P=[]
for h,s in S:
    co,si=np.cos(h["yaw"]),np.sin(h["yaw"]); P.append(shapely.affinity.affine_transform(s,[co,-si,si,co,*h["at"]]))
for q in g:
    ring=[r for _,r,_ in hs if np.hypot(*(np.mean(r,0)-q))<.1][0]; ring=shapely.Polygon(ring).buffer(0); i=[r for r,rr,_ in hs if np.hypot(*(np.mean(rr,0)-q))<.1][0]
    ov=sum(p.buffer(0).intersection(ring).area for p in P); near=min(p.distance(shapely.Point(q)) for p in P)
    print(np.round(q),i,"area %.0f covered %.0f, nearest %.1f"%(ring.area,ov,near), any(h["id"] and i in h["id"] for h in H))
