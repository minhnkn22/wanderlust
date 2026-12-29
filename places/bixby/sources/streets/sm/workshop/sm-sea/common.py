import json,sys,os,numpy as np
from shapely.geometry import LineString,box
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/"
E="/Users/nmmacmini/Wanderlust-native/work/dewey-engine"; W="/Users/nmmacmini/Wanderlust-native/work/sm-sea/"
sys.path.insert(0,E)
from tools.streets.town import Plane
LAT,LON=34.020777499999994,-118.461037; pl=Plane(LAT,LON)
END=6060.0
_r=LineString([pl.metres(*p) for p in json.load(open(R+"sources/streets/sm_coast/route.json"))["line"]])
from shapely.ops import substring
WAY=substring(_r,0,END); WAYS=[WAY]
FRAME={"at":[LON,LAT],"is":[0.0,0.0],"metres":[pl.east,pl.north]}
def tiles(far,size=64):
    a,b,c,d=WAY.bounds; out=[]
    for i in range(int((a-far)//size),int((c+far)//size)+1):
        for j in range(int((b-far)//size),int((d+far)//size)+1):
            q=box(i*size,j*size,i*size+size,j*size+size).distance(WAY)
            if q<far: out.append((q,i,j))
    return sorted(out)
def lonlat(x,z): return LON+x/pl.east,LAT-z/pl.north
