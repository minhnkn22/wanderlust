# laser.py FAR: points of the public survey within FAR metres of the route, 128 m by 128 m, kept in laser/ one file each
from common import *
import time
from tools.measuring import lidar
far=float(sys.argv[1]); out=W+"laser/"; os.makedirs(out,exist_ok=True); t0=time.time()
S="https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23"
todo=[]
for i in range(-6,6):
    for j in range(-12,12):
        big=[box(i*128+a*64,j*128+b*64,i*128+a*64+64,j*128+b*64+64) for a in(0,1) for b in(0,1)]
        cells=[c for c in big if c.distance(WAY)<far]
        if cells: todo.append((min(c.distance(WAY) for c in cells),i,j,cells))
n=0
for d,i,j,cells in sorted(todo,key=lambda t:t[:3]):
    f=out+"%d_%d.npz"%(i,j)
    if os.path.exists(f): continue
    if time.time()-t0>float(os.environ.get("MOST","95")): break
    bs=[]
    for c in cells:
        a,b,e,g=c.bounds; w,no=lonlat(a,b); ea,so=lonlat(e,g); bs.append((w,so,ea,no))
    got=lidar.fetch(S,bs); x=(got["lon"]-T["longitude"])*pl.east; z=(T["latitude"]-got["lat"])*pl.north
    np.savez(f,x=x.astype("f4"),z=z.astype("f4"),y=got["z"].astype("f4"),kind=got["kind"].astype("u1"),nth=got["nth"].astype("u1")); n+=1
have=len(os.listdir(out)); print("cells",have,"of",len(todo),"%.0f s"%(time.time()-t0))
