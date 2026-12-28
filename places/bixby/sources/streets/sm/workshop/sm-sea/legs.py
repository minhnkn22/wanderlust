# legs.py: the new way in two parts: leg.json, the ids of its houses, their points, and the photograph of each
import sys
from common import *
from points import square
from PIL import Image
import shapely
from shapely.geometry import Point,Polygon
S=W+"src/"; ROUTE=LineString([pl.metres(*p) for p in json.load(open(S+"map.json"))["strip"]["route"][2]])
LEGS={"olympic":dict(way=[380,3010],area=[[-2560,-1344],2304,2304]),"shore":dict(way=[2970,round(ROUTE.length)],area=[[-4736,-576],2560,1472])}
CUT=2990.0
B=json.load(open(W+"town/buildings.json")); old={b["id"] for b in json.load(open(R+"game/data/story/sm/buildings.json"))}
def side(b):
    s=ROUTE.project(Point(b["middle"])); return "olympic" if s<CUT else "shore"
mine={k:[b for b in B if b["id"] not in old and side(b)==k] for k in LEGS}
print({k:len(v) for k,v in mine.items()},"known before",len(old))
for k,L in LEGS.items():
    os.makedirs(S+k,exist_ok=True); (x0,z0),w,d=L["area"]
    json.dump(dict(about="A part of the way from Stewart Street to the sea: metres along the third route of map.json, and the corner, breadth and depth of its rasters",**L),open(S+k+"/leg.json","w"),indent=1)
    json.dump([b["id"] for b in mine[k]],open(S+k+"/houses_only.json","w"))
    out=[b["middle"] for b in mine[k] if not(x0+20<b["middle"][0]<x0+w-20 and z0+20<b["middle"][1]<z0+d-20)]; print(k,"outside the raster:",len(out))
    pts=shapely.union_all([Point(b["middle"]).buffer(34) for b in mine[k]]); shapely.prepare(pts); P=[]
    for i in range(int(x0//128)-1,int((x0+w)//128)+2):
        for j in range(int(z0//128)-1,int((z0+d)//128)+2):
            if not pts.intersects(box(i*128,j*128,i*128+128,j*128+128)): continue
            q=square(i,j)
            if q is None: continue
            p,kind,nth=q; g=((nth==1)|(kind==2))&(np.arange(len(p))%2==0); g[g]=shapely.contains_xy(pts,p[g,0],p[g,1]); P.append((p[g].astype("f4"),kind[g],nth[g]))
    a=np.concatenate([q[0] for q in P]); np.savez(W+f"{k}_houses.npz",names=np.array(["https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23"]),x0=a[:,0].astype("f8"),z0=a[:,1].astype("f8"),y0=a[:,2],kind0=np.concatenate([q[1] for q in P]),nth0=np.concatenate([q[2] for q in P])); print(k,len(a),"points")
    I=Image.new("RGB",(w*2,d*2))
    for f in os.listdir(W+"photo/naip2022"):
        i,j=map(int,f[:-5].split("_")); x,z=i*64-x0,j*64-z0
        if -64<x<w and -64<z<d: I.paste(Image.open(W+"photo/naip2022/"+f).convert("RGB").resize((128,128),3),(int(x*2),int(z*2)))
    I.save(W+f"{k}_aerial.png")
    h=json.load(open(S+"houses.json")); h.update(map="..",points=f"../../{k}_houses.npz",town="../../town",only="houses_only.json",style="../houses_styles.json",between="edges.json"); h["photo"].update(file=f"../../{k}_aerial.png",area={"at":[float(x0),float(z0)]}); json.dump(h,open(S+k+"/houses.json","w"),indent=1)
