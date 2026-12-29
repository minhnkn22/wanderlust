import json,sys,os,numpy as np
from shapely.geometry import LineString,box
from shapely.ops import unary_union
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/"
E="/Users/nmmacmini/Wanderlust-native/work/dewey-engine"; W="/Users/nmmacmini/Wanderlust-native/work/sm-streets/"
sys.path.insert(0,E)
from tools.streets.town import Plane
T=json.load(open(R+"game/data/story/sm/town.json")); pl=Plane(T["latitude"],T["longitude"])
WAYS=[LineString([pl.metres(*p) for p in r]) for r in json.load(open(R+"sources/streets/sm/map.json"))["strip"]["route"]]
WAY=unary_union(WAYS)
FRAME={"at":[T["longitude"],T["latitude"]],"is":[0.0,0.0],"metres":[pl.east,pl.north]}
def tiles(far):
    out=[]
    for i in range(-12,12):
        for j in range(-24,24):
            d=box(i*64,j*64,i*64+64,j*64+64).distance(WAY)
            if d<far: out.append((d,i,j))
    return sorted(out)
def lonlat(x,z): return T["longitude"]+x/pl.east,T["latitude"]-z/pl.north
