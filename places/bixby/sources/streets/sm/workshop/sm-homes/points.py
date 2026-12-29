# points.py FROM TO FAR OUT: the laser beside the way, with its brightness, in one file; NAIP 2020, 2022, 2024 with infrared for the same box
import sys,os,json,numpy as np
sys.path.insert(0,os.path.expanduser("~/Wanderlust-native/work/sm-streets")); from common import *
import shapely; from tools.measuring import lidar
w=np.array(json.load(open(R+"tests/streets_route.json"))["at"]).reshape(-1,2)
a,b,far,out=float(sys.argv[1]),float(sys.argv[2]),float(sys.argv[3]),sys.argv[4]; line=shapely.LineString(w[int(a//5):int(b//5)+1]); zone=line.buffer(far)
x0,z0,x1,z1=zone.bounds; bs=[]
for i in range(int(x0//64),int(x1//64)+1):
    for j in range(int(z0//64),int(z1//64)+1):
        if shapely.box(i*64,j*64,i*64+64,j*64+64).intersects(zone): p,q=lonlat(i*64,j*64); r,s=lonlat(i*64+64,j*64+64); bs.append((p,s,r,q))
g=lidar.fetch("https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23",bs)
x=((g["lon"]-T["longitude"])*pl.east).astype("f4"); z=((T["latitude"]-g["lat"])*pl.north).astype("f4"); k=shapely.contains_xy(zone,x,z)
np.savez_compressed(out,x=x[k],z=z[k],y=g["z"][k].astype("f4"),kind=g["kind"][k].astype("u1"),nth=g["nth"][k].astype("u1"),light=g["light"][k].astype("u2")); print(k.sum(),"points",np.percentile(g["light"],[5,50,95]))
