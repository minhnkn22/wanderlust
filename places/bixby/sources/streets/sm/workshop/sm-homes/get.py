# get.py FROM TO FAR: NOAA's photograph of 28 January 2025, 0.125 m, beside the way from metre FROM to TO
import sys,os,json,numpy as np
sys.path.insert(0,os.path.expanduser("~/Wanderlust-native/work/sm-streets")); from common import *
import rasterio,shapely
from rasterio.vrt import WarpedVRT
from rasterio.warp import Resampling
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
w=np.array(json.load(open(R+"tests/streets_route.json"))["at"]).reshape(-1,2)
a,b,far=float(sys.argv[1]),float(sys.argv[2]),float(sys.argv[3]); line=shapely.LineString(w[int(a//5):int(b//5)+1]); out=os.path.expanduser("~/Wanderlust-native/work/sm-homes/photo/")
N="https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC%s.tif"; T=("1182745w340130n","1182830w340130n","1182745w340215n","1182830w340215n","1182700w340130n","1182700w340045n","1182745w340045n")
n=512
def one(t):
    i,j=t; f=out+"%d_%d.webp"%t
    if os.path.exists(f): return 0
    p,q=lonlat(i*64,j*64); r,s=lonlat(i*64+64,j*64+64); tr=rasterio.transform.from_bounds(p,s,r,q,n,n); got=np.zeros((3,n,n),"u1")
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="TRUE",GDAL_HTTP_USERAGENT="generic-client/1.0",GDAL_HTTP_MAX_RETRY=3,GDAL_CACHEMAX=64):
        for u in T:
            try:
                with rasterio.open("/vsicurl/"+N%u) as src, WarpedVRT(src,crs="EPSG:4326",transform=tr,width=n,height=n,resampling=Resampling.cubic) as v: part=v.read([1,2,3])
            except Exception as e: continue
            k=(part.max(0)>8)&(got.max(0)<=8); got[:,k]=part[:,k]
            if (got.max(0)>8).all(): break
    if (got.max(0)>8).mean()<.02: return -1
    Image.fromarray(got.transpose(1,2,0)).save(f,quality=90); return 1
x0,z0,x1,z1=line.buffer(far).bounds
ts=[(i,j) for i in range(int(x0//64),int(x1//64)+1) for j in range(int(z0//64),int(z1//64)+1) if shapely.box(i*64,j*64,i*64+64,j*64+64).distance(line)<far]
with ThreadPoolExecutor(8) as p: print(len(ts),list(p.map(one,ts)))
