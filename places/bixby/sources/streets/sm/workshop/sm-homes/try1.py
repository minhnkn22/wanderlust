import sys,json,time,numpy as np; from homes import *
from tools.houses import homes as M; from tools.houses.scattered import Ground; from pathlib import Path
H=json.load(open("homes1.json")); g=Ground(Path(R)/"game/data/story/sm"); d=M.Drawn(); t=time.time(); n=0
for i,h in enumerate(H):
    if h["tree"]: continue
    h["roofs"]=[{**r,"shape":shapely.Polygon(r["shape"][0],r["shape"][1:])} for r in h["roofs"]]
    b=d.base.triangles(); f=d.fine.triangles()
    try: told=M.draw(d,h,g,dict(seed=i,kind="bungalow"))
    except Exception as e:
        import traceback; traceback.print_exc(limit=-3); print("house",i,h["at"]); continue
    n+=1
    if i%12==0: print(i,round(h["area"]),d.base.triangles()-b,d.fine.triangles()-f,told and len(told["walls"]))
print(n,"houses %.1f s"%(time.time()-t),d.base.triangles(),d.fine.triangles(),"triangles"); pal,pic=M.paints([d]); print(len(pal),d.write("try1.glb.bin",pal,32)/1e6,"MB")
import os; os.makedirs("see1",exist_ok=True)
pts=[]
from tools.kerbside.mesh import write
groups=[]
sq={}
for name,mesh in (("all/base",d.base),("all/fine",d.fine)): sq[name]=[(k,*v,None) for k,v in d.surfaces(mesh,pal,32).items()]
write("see1/homes.glb.bin",sq); json.dump({"version":1,"palette":pic.ravel().tolist()},open("see1/homes.json","w"))
gx=np.arange(80,520,2.); gz=np.arange(870,1310,2.); y=g(*np.meshgrid(gx,gz)); np.r_[len(gx),len(gz),gx[0],gz[0],2.,y.ravel()].astype("f4").tofile("see1/ground.bin")
