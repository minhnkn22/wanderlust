# feet.py LEVELS_FOLDER: ground of kind HOUSE within 6 m of the new walls against the outlines of the roofs that homes.py draws
import sys,json,zlib,math,numpy as np,shapely,os
from scipy import ndimage
S="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm/"; G=S+"../../../game/data/story/"
T=sys.argv[1] if len(sys.argv)>1 and sys.argv[1] else G+"sm"; N=sys.argv[2:] or ["1"]
plan=json.load(open(T+"/town.json")); raw=open(T+"/levels.bin","rb").read(); size,cell=plan["section"],plan["cell"]; n=round(size/cell); C=.5; k=round(C/cell)
walls=np.array([w for f in N for h in json.load(open(os.path.expanduser(f"~/Wanderlust-native/work/sm-homes/told_{f}.json")))["houses"] for w in h["walls"]])
hs=[h for f in N for h in json.load(open(S+f"homes/{f}/homes.json"))]
Q=(363.4,1154.2,513.4,1304.2); hs=[h for h in hs if not(Q[0]<h["at"][0]<Q[2] and Q[1]<h["at"][1]<Q[3])]
own=[]
for h in hs:
    c,s=math.cos(h["yaw"]),math.sin(h["yaw"]); own.append(shapely.unary_union([shapely.affinity.affine_transform(shapely.Polygon(r["shape"][0],r["shape"][1:]).buffer(.01),[c,-s,s,c,*h["at"]]) for r in h["roofs"]]))
x0,z0=np.floor(walls[:,[0,1]].min(0)/64)*64-64; x1,z1=np.ceil(walls[:,[0,1]].max(0)/64)*64+64
W,H=int((x1-x0)/C),int((z1-z0)/C); house=np.zeros((H,W),bool); raised=np.zeros((H,W),bool)
for r in plan["sections"]:
    i,j=int((r["at"][0]-x0)/C),int((r["at"][1]-z0)/C); m=round(size/C)
    if i<0 or j<0 or i+m>W or j+m>H: continue
    g=np.frombuffer(zlib.decompress(raw[r["levels"][0]:sum(r["levels"])]),"u1").reshape(n,n)[k//2::k,k//2::k]; house[j:j+m,i:i+m]=g==3
gx,gz=np.meshgrid(x0+(np.arange(W)+.5)*C,z0+(np.arange(H)+.5)*C)
u=shapely.unary_union(own); shapely.prepare(u); inside=shapely.contains_xy(u,gx,gz); d=ndimage.distance_transform_edt(~inside)*C
near=np.zeros((H,W),bool)
for a in walls:
    p=np.linspace(a[:2],a[2:4],max(2,int(np.hypot(*(a[2:4]-a[:2]))/C)+1)); near[((p[:,1]-z0)/C).astype(int),((p[:,0]-x0)/C).astype(int)]=True
near=ndimage.distance_transform_edt(~near)*C<6; m=house&near; f=C*C
rows=[("inside",m&inside)]+[(f"out {a}-{b}",m&~inside&(d>a)&(d<=b)) for a,b in ((0,.5),(.5,1),(1,2),(2,4),(4,99))]
print(len(hs),"houses |"," | ".join(f"{a}: {q.sum()*f:.0f} m2" for a,q in rows)); bad=m&~inside&(d>1)&(d<=4); c=0
for s,h in zip(own,hs):
    b=s.buffer(4).bounds; i=slice(int((b[1]-z0)/C),int((b[3]-z0)/C)+1),slice(int((b[0]-x0)/C),int((b[2]-x0)/C)+1); a=bad[i][shapely.contains_xy(s.buffer(4),gx[i],gz[i])].sum()*f; c+=a>3
print("more than 3 m2 out by 1 to 4 m:",c); print("roof without solid ground:",round(float((inside&~house).sum()*f)),"m2")
if "-v" in os.environ.get("V",""):
    lab,k=ndimage.label(bad); left=json.load(open(os.path.expanduser("~/Wanderlust-native/work/sm-homes/houses_left.json")))["houses"]
    for i in range(1,k+1):
        q=lab==i
        if q.sum()*f<2: continue
        p=np.array([gx[q].mean(),gz[q].mean()]); l=min(left,key=lambda h:np.hypot(*(np.array(h["home"])-p))); print(p.round(1),q.sum()*f,"m2 nearest plain",l["id"],round(float(np.hypot(*(np.array(l["home"])-p))),1))
