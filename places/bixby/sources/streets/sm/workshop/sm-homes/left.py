# left.py BIXBY STRETCH...: the ground of kind HOUSE near the new walls that is not below one of them: below a house that sm_houses still draws, or nobody's
import sys,json,zlib,math,re,numpy as np,shapely
from scipy import ndimage
B=sys.argv[1].rstrip("/")+"/"; S=B+"sources/streets/sm/"; G=B+"game/data/story/"; T=G+"sm"; N=sys.argv[2:]
P=shapely.Polygon
plan=json.load(open(T+"/town.json")); raw=open(T+"/levels.bin","rb").read(); size,cell=plan["section"],plan["cell"]; n=round(size/cell); C=.5; k=round(C/cell)
walls=np.array([w for f in N for h in json.load(open(__import__("os").path.expanduser(f"~/Wanderlust-native/work/sm-homes/told_{f}.json")))["houses"] for w in h["walls"]])
# what homes.py draws: the outlines it told the town, back in metres
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
from tools.streets.town import Plane
pl=Plane(plan["latitude"],plan["longitude"]); drawn=json.load(open(S+"homes/drawn.json"))
mine=shapely.unary_union([P([pl.metres(*p) for p in r]).buffer(0) for h in drawn["houses"] for r in h["rings"]])
def place(a,yaw,at): c,s=math.cos(yaw),math.sin(yaw); return shapely.affinity.affine_transform(a,[c,s,-s,c,*at])
roofs=[place(P(r["shape"][0],r["shape"][1:]).buffer(.01),-h["yaw"],h["at"]) for f in "123456" for h in json.load(open(S+f"homes/{f}/homes.json")) for r in h["roofs"]]
roofs=[r for r in roofs if r.representative_point().within(mine)]; mine=shapely.unary_union([mine,*roofs])
gone={i.split("/")[-1] for i in drawn["gone"]}; bare=lambda i:i.split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop")
rest=[]
for leg in ("","olympic/","shore/"):
    for h in json.load(open(S+leg+"houses_measured.json"))["houses"]:
        if bare(h["id"]) in gone or mine.contains(shapely.Point(h["home"])): continue
        rest+=[place(shapely.box(*q["box"]),h["yaw"],h["at"]) for q in h["parts"]]
rest=shapely.unary_union(rest)
x0,z0=np.floor(walls[:,[0,1]].min(0)/64)*64-64; x1,z1=np.ceil(walls[:,[0,1]].max(0)/64)*64+64
W,H=int((x1-x0)/C),int((z1-z0)/C); house=np.zeros((H,W),bool)
for r in plan["sections"]:
    i,j=int((r["at"][0]-x0)/C),int((r["at"][1]-z0)/C); m=round(size/C)
    if i<0 or j<0 or i+m>W or j+m>H: continue
    house[j:j+m,i:i+m]=np.frombuffer(zlib.decompress(raw[r["levels"][0]:sum(r["levels"])]),"u1").reshape(n,n)[k//2::k,k//2::k]==3
gx,gz=np.meshgrid(x0+(np.arange(W)+.5)*C,z0+(np.arange(H)+.5)*C)
def dist(s): shapely.prepare(s); q=shapely.contains_xy(s,gx,gz); return q,ndimage.distance_transform_edt(~q)*C
inside,d=dist(mine); its,e=dist(rest)
near=np.zeros((H,W),bool)
for a in walls:
    p=np.linspace(a[:2],a[2:4],max(2,int(np.hypot(*(a[2:4]-a[:2]))/C)+1)); near[((p[:,1]-z0)/C).astype(int),((p[:,0]-x0)/C).astype(int)]=True
m=house&(ndimage.distance_transform_edt(~near)*C<6)&~inside; f=C*C
print("stretch",*N); print("%-12s %18s %12s"%("out by","a neighbour's","nobody's"))
for a,b in ((0,.5),(.5,1),(1,2),(2,4),(4,99)):
    q=m&(d>a)&(d<=b); print("%-12s %15.0f m2 %9.0f m2"%(f"{a} to {b} m" if b<99 else "over 4 m",(q&(e<=.5)).sum()*f,(q&(e>.5)).sum()*f))
lab,c=ndimage.label(m&(d>1)&(e>.5)); rows=[(float((lab==i).sum()*f),float(gx[lab==i].mean()),float(gz[lab==i].mean())) for i in range(1,c+1)]
print("spots of nobody's over 3 m2, more than 1 m out:",[tuple(round(v,1) for v in r) for r in sorted(rows,reverse=True) if r[0]>3][:12])
