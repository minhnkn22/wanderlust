# white.py: how much light the asphalt throws back beside white paint, in the 7 cm photograph: per channel (road-dark)/(paint-dark), and in what the town has now
from common import *
from pathlib import Path
from PIL import Image,ImageDraw
from scipy import ndimage
from tools.streets.coloured import sheet
lin=lambda v: np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
T_=R+"game/data/story/sm/"; plan=json.load(open(T_+"town.json")); names=plan["sheet"]; print(names)
rows=[]
for f in sorted(Path(W+"photo/noaa").glob("*.webp")):
    i,j=map(int,f.stem.split("_")); p=Path(T_+"s_%d_%d.glb.bin"%(i,j))
    if not p.exists(): continue
    im=lin(np.asarray(Image.open(f).convert("RGB"),"f4")/255); n=im.shape[0]; tri,kind=sheet(p)
    def mask(which,grow):
        m=Image.new("1",(n,n)); q=ImageDraw.Draw(m)
        for t,k in zip(tri,kind):
            if names[k] in which: q.polygon([((x-i*64)*n/64,(z-j*64)*n/64) for x,z in t],fill=1)
        m=np.asarray(m); return ndimage.binary_erosion(m,iterations=grow) if grow>0 else ndimage.binary_dilation(m,iterations=-grow)
    road=mask(("road","zebra","line_stop","line_lane","line_white","line_edge"),4); lum=im.mean(-1)
    if road.sum()<20000: continue
    # white and as wide as a bar of a crossing, not as a car: gone when opened with 0.8 m, still there with 0.2 m
    soft=np.where(road,lum,0); hat=ndimage.grey_opening(soft,3)-ndimage.grey_opening(soft,13); sat=(im.max(-1)-im.min(-1))/np.maximum(im.max(-1),1e-3)
    paint=(hat>.18)&(sat<.16)&road
    if paint.sum()<150: continue
    near=ndimage.binary_dilation(paint,iterations=25)&~ndimage.binary_dilation(paint,iterations=5)&road
    w=np.median(im[paint&(lum>np.percentile(lum[paint],60))],0); r=np.percentile(im[near],50,axis=0); d=np.percentile(im.reshape(-1,3),.3,axis=0)
    rows.append((f.stem,int(paint.sum()),*np.round((r-d)/(w-d),3),*np.round(w,2),*np.round(r,3),*np.round(d,3))); print(*rows[-1])
a=np.array([r[2:5] for r in rows]); print(len(a),"places: road/paint",np.median(a,0).round(3),"times 0.7:",(np.median(a,0)*.7).round(3), np.percentile(a.mean(1),[10,90]).round(2))
# what the town has: colours of its sheet times light, by place along the way
from tools.streets import coloured
