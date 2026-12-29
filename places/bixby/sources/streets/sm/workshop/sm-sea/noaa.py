# the January 2025 photograph at 14 cm, tile by tile, each file held open by its own threads
import sys,time,threading
from common import *
import rasterio
from scipy import ndimage
from rasterio.enums import Resampling
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
N="https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC%s.tif"
far=float(sys.argv[1]); most=float(sys.argv[2]); out=W+"photo/noaa/"; n=456; t0=time.time(); hold=threading.local(); K=0
files={}
for a in ("1183044w","1183000w","1182915w","1182830w","1182745w"):
    for b in ("340130n","340215n"): files[a+b]=None
def dms(s): return int(s[:-5])+int(s[-5:-3])/60+int(s[-3:-1])/3600
for k in files:
    w,nn=k[:8],k[8:]; files[k]=(-dms(w),dms(nn))
def job(t):
    global K
    d,i,j=t; name=out+"%d_%d.webp"%(i,j)
    if os.path.exists(name) or time.time()-t0>most: return 0
    a,b=lonlat(i*64,j*64); c,e=lonlat(i*64+64,j*64+64); got=np.zeros((3,n,n),"u1"); tr=rasterio.transform.from_bounds(a,e,c,b,n,n)
    if not hasattr(hold,"f"): hold.f={}
    for k,(x,y) in files.items():
        if c<x-.0004 or a>x+.0131 or b<y-.0131 or e>y+.0004: continue
        if k not in hold.f: hold.f[k]=rasterio.open("/vsicurl/"+N%k,OVERVIEW_LEVEL=0)
        f=hold.f[k]; T=f.transform; c0,r0,c1,r1=(a-T.c)/T.a,(b-T.f)/T.e,(c-T.c)/T.a,(e-T.f)/T.e
        C0,R0,C1,R1=max(int(c0),0),max(int(r0),0),min(int(c1)+2,f.width),min(int(r1)+2,f.height)
        if C1-C0<4 or R1-R0<4: continue
        q=f.read([1,2,3],window=((R0,R1),(C0,C1))).astype("f4"); yy=(np.arange(n)+.5)/n*(r1-r0)+r0-R0-.5; xx=(np.arange(n)+.5)/n*(c1-c0)+c0-C0-.5; Y,X=np.meshgrid(yy,xx,indexing="ij")
        p=np.stack([ndimage.map_coordinates(b_,[Y,X],order=1,mode="constant") for b_ in q]).clip(0,255).astype("u1")
        m=(p.max(0)>8)&(got.max(0)<=8); got[:,m]=p[:,m]
        if (got.max(0)>8).mean()>.999: break
    if (got.max(0)>8).mean()<.02: return 0
    Image.fromarray(got.transpose(1,2,0)).save(name,quality=88); K+=1; return 1
ts=sorted(tiles(far),key=lambda t:(t[1]//3,t[2]))
with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="TRUE",GDAL_HTTP_USERAGENT="generic-client/1.0",CPL_VSIL_CURL_CHUNK_SIZE=1048576,CPL_VSIL_CURL_CACHE_SIZE=268435456,GDAL_CACHEMAX=200,GDAL_HTTP_MAX_RETRY=3):
    with ThreadPoolExecutor(6) as p: list(p.map(job,ts))
print("got",K,"have",len(os.listdir(out)),"of",len(ts),"%.0f s"%(time.time()-t0))
