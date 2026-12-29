# profile.py: across the way, every 4 m, where the ground steps up by a kerb: from the laser's ground points of 10 m of street
from common import *
from points import square
import shapely
from shapely.geometry import Point
FAR=34
cache={}
def cloud(s0,s1):
    L=substring(WAY,s0,s1); a,b,c,d=L.buffer(FAR+4).bounds; P=[]
    for i in range(int(a//128),int(c//128)+1):
        for j in range(int(b//128),int(d//128)+1):
            if (i,j) not in cache:
                q=square(i,j); cache[i,j]=None if q is None else q[0][q[1]==2]
            q=cache[i,j]
            if q is not None: P.append(q[(q[:,0]>a)&(q[:,0]<c)&(q[:,1]>b)&(q[:,1]<d)])
    return np.concatenate(P)
print(cloud(400,440).shape)
