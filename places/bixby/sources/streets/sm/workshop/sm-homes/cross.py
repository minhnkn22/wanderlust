# cross.py: lanes whose middle runs through a building of the town (drawn or of the map), now against origin/main, with the way they are from
import json,sys,numpy as np,shapely
sys.path.insert(0,"."); from env import load,key,H
from scipy.spatial import cKDTree
def cross(n):
    w,rows=load(n); w=w[w[:,5]<-1e30] if n!="x" else w
    town=np.fromfile(json.load(open("cross_paths.json"))[n],"<f4").reshape(-1,5)[:,:4].reshape(-1,2,2).astype(float)
    big=[g for g in shapely.get_parts(shapely.polygonize(shapely.linestrings(town)))]; t=shapely.STRtree(big)
    out=[]
    for r in rows:
        l=shapely.LineString(r["xz"]); out.append(sum(big[k].intersection(l).length for k in t.query(l,predicate="intersects")))
    return rows,np.array(out)
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game"
json.dump({"new":R+"/data/story/sm/walls.bin","main":"rev/d00dd777/data/story/sm/walls.bin"},open("cross_paths.json","w"))
if __name__=="__main__":
    a,x=cross("new"); b,y=cross("main"); e,j=cKDTree([key(r) for r in b]).query([key(r) for r in a])
    print("lanes through houses now",(x>.05).sum(),"main",(y>.05).sum())
    for i in np.flatnonzero(x>y[j]+.1): print(i,a[i]["name"],"turn %s>%s"%(a[i]["from"],a[i]["next"]) if "from" in a[i] else "road %s"%a[i]["road"],round(x[i],2),"was",round(y[j[i]],2),"swept",b[j[i]]["swept"],"->",a[i]["swept"],a[i]["xz"][[0,-1]].round(1).tolist())
