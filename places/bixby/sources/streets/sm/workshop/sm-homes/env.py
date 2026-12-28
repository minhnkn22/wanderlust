"""env.py A [B]: least distance of the car's middle line (4.75 m long) to any real collider, per lane, of rev/A; and beside it that of rev/B by place."""
import sys,json,numpy as np,shapely
from shapely import STRtree
from scipy.spatial import cKDTree
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
from tools.streets.town import heading,BODY,AXLES
H="/Users/nmmacmini/Wanderlust-native/work/sm-homes/rev/"
def load(n):
    w=np.fromfile(H+n+".bin","<f4").reshape(-1,7).astype(float); rows=json.load(open(H+n+".json"))["lanes"]
    for r in rows: r["p"]=np.asarray(r["points"]).reshape(-1,3); r["xz"]=r["p"][:,[0,2]]
    return w[w[:,5]<=w[:,6]+3],rows
def bodies(r,rows):
    e=np.zeros((0,2)); a,b=(rows[r["from"]]["xz"],rows[r["next"][0]]["xz"]) if "from" in r else (e,e)
    w=np.concatenate([a,r["xz"],b]); w=w[np.r_[True,np.hypot(*np.diff(w,axis=0).T)>1e-6]]
    if len(w)<2: return None
    l=shapely.LineString(w); s=shapely.LineString(np.concatenate([a,r["xz"][:1]])).length if len(a) else 0.
    m=np.arange(max(s-BODY,0),min(s+shapely.LineString(r["xz"]).length+BODY,l.length)+.25,.25)
    f,q=heading(w,0),heading(w,-1)
    at=lambda s: shapely.get_coordinates(shapely.line_interpolate_point(l,np.clip(s,0,l.length)))+np.minimum(s,0)[:,None]*f+np.maximum(s-l.length,0)[:,None]*q
    u,v=at(m+AXLES),at(m-AXLES); d=(u-v)/np.maximum(np.hypot(*(u-v).T),1e-6)[:,None]; c=(u+v)/2
    return shapely.linestrings(np.stack([c-d*BODY,c+d*BODY],1))
def room(n):
    w,rows=load(n); t=STRtree(shapely.linestrings(w[:,:4].reshape(-1,2,2))); B=[bodies(r,rows) for r in rows]
    k=np.concatenate([np.full(len(b),i) for i,b in enumerate(B) if b is not None]); b=np.concatenate([b for b in B if b is not None])
    ix,d=t.query_nearest(b,max_distance=3,return_distance=True,all_matches=False)
    out=np.full(len(rows),3.); who=np.full(len(rows),-1)
    for i,j,e in zip(k[ix[0]],ix[1],d):
        if e<out[i]: out[i],who[i]=e,j
    return w,rows,out,who
def key(r):
    p=r["xz"]; d=p[-1]-p[0]; d=d/max(np.hypot(*d),1e-6); m=(p[0]+p[-1])/2; return [*m,3*d[0],3*d[1],50*("from" in r)]
if __name__=="__main__":
    w,rows,a,who=room(sys.argv[1]); print(sys.argv[1],len(rows),"rows,",len(w),"walls; under .975:",int((a<.975).sum()),"of them with swept>=2.2 or 1.95:",sum(x<.975 and r["swept"]>=1.95 for x,r in zip(a,rows)))
    if len(sys.argv)>2:
        W,R,A,Who=room(sys.argv[2]); print(sys.argv[2],"under .975:",int((A<.975).sum()),sum(x<.975 and r["swept"]>=1.95 for x,r in zip(A,R)))
        e,j=cKDTree([key(r) for r in R]).query([key(r) for r in rows]); was=np.where(e<4,A[j],np.nan)
        bad=[i for i in range(len(rows)) if a[i]<1.05 and a[i]<np.nan_to_num(was[i],nan=3.)-.02]
        print("worse and tight:",len(bad),"; without a twin:",int((e>=4).sum()))
        for i in sorted(bad,key=lambda i:a[i]): print(i,rows[i]["name"] or ("turn" if "from" in rows[i] else "-"),round(a[i],3),"was",np.round(was[i],3),"swept",rows[i]["swept"],"by",np.round(w[who[i]][:4],2).tolist())
