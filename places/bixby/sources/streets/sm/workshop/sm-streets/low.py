# low.py: what stands knee to head high and is green, two metres a cell, without hedges: low.npz
from common import *
import shapely
from PIL import Image
from scipy import ndimage
d=np.load("high.npz"); h,A=d["height"],d["at"]; a=np.asarray(Image.open("seen.png"))[...,3]/255.
hedge=shapely.union_all([LineString(g["line"]).buffer(np.mean(g["wide"])/2+.5) for g in json.load(open("hedges.json"))["hedges"]]); shapely.prepare(hedge)
gx,gz=np.meshgrid(A[0]+np.arange(h.shape[1]),A[1]+np.arange(h.shape[0]))
near=WAY.buffer(42); shapely.prepare(near)
ok=(h>.45)&(h<2.6)&(a>.28); j,i=np.nonzero(ok); p=(gx[j,i],gz[j,i]); keep=shapely.contains_xy(near,*p)&~shapely.contains_xy(hedge,*p); ok[j[~keep],i[~keep]]=False
C,R=h.shape; n=ok.reshape(C//2,2,R//2,2).sum((1,3)); s=(h*ok).reshape(C//2,2,R//2,2).sum((1,3)); low=np.where(n>=2,s/np.maximum(n,1),0)
np.savez_compressed("low.npz",height=low.astype("f4"),at=np.array([A[0]+.5,A[1]+.5]),step=2.0); print((low>0).sum(),"cells")
q=json.load(open("sm_trees.json")); q.pop("known",None); q.update(high="low.npz",trees=[],scrub=[{"kind":"garden"}],floor=False); q["from"]=2.6
q["free"]={**q["free"],"residential":5.5,"secondary":8,"primary":8}; q.pop("asphalt",None); json.dump(q,open("sm_low.json","w"))
