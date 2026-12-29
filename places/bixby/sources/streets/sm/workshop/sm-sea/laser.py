# laser.py FAR: points within FAR metres of the way, 128 m squares, thinned to centimetres, laser/I_J.npz: x z y (int, cm from the square's corner; y absolute), kind, nth
from common import *
import time
from concurrent.futures import ThreadPoolExecutor
from tools.measuring import lidar
far=float(sys.argv[1]); out=W+"laser/"; os.makedirs(out,exist_ok=True); t0=time.time()
S="https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23"
def one(t):
    d,i,j=t; f=out+"%d_%d.npz"%(i,j)
    if os.path.exists(f) or time.time()-t0>float(os.environ.get("MOST","1500")): return 0
    bs=[]
    for a in(0,1):
        for b in(0,1):
            x,z=i*128+a*64,j*128+b*64
            if box(x,z,x+64,z+64).distance(WAY)<far: w,no=lonlat(x,z); e,so=lonlat(x+64,z+64); bs.append((w,so,e,no))
    got=lidar.fetch(S,bs); x=(got["lon"]-LON)*pl.east-i*128; z=(LAT-got["lat"])*pl.north-j*128
    np.savez_compressed(f[:-4]+"_.npz",x=np.round(x*100).astype("i2"),z=np.round(z*100).astype("i2"),y=np.round(got["z"]*100).astype("i2"),kind=got["kind"].astype("u1"),nth=got["nth"].astype("u1")); os.rename(f[:-4]+"_.npz",f); return 1
ts=tiles(far,128)
with ThreadPoolExecutor(2) as p: n=sum(p.map(one,ts))
print("new",n,"have",len(os.listdir(out)),"of",len(ts),"%.0f s"%(time.time()-t0))
