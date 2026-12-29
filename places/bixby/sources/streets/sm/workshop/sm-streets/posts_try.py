from common import *
import glob,json,numpy as np,shapely,xml.etree.ElementTree as ET,collections
from scipy.spatial import cKDTree
from tools.measuring import canopy
P=[]
for f in glob.glob("laser/*.npz"):
    a,b=map(int,os.path.basename(f)[:-4].split("_"))
    if shapely.box(a*128,b*128,a*128+128,b*128+128).distance(WAY)>30: continue
    d=np.load(f); x,z,y,k=(d[q] for q in ("x","z","y","kind")); g=k==2; at=(a*128-4,b*128-4)
    gr=canopy.surface(*(v[g].astype("f8") for v in (x,z,y)),at,1.0,(137,137)); i,j=((v-o).round().astype(int).clip(0,136) for v,o in ((x,at[0]),(z,at[1])))
    h=y-gr[j,i]; m=(k==1)&(h>.6)&(h<30); P.append(np.c_[x,z,h][m])
P=np.concatenate(P); P=P[shapely.dwithin(shapely.points(P[:,:2]),WAY,30)]; print("points",len(P))
np.save("pw/up.npy",P.astype("f4"))
