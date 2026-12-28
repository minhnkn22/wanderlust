from common import *; from PIL import Image
import shapely; from scipy.ndimage import map_coordinates as mc
sys.path.insert(0,E)
X0,Z0=-355.04,-1252.89
z1=lambda x,y:(x/2,900+y/2); z2=lambda x,y:(720+x/2.5,140+(y-962)/2.5)
SE=[z1(*p) for p in ((170,920),(230,870),(275,845),(315,815),(360,780),(510,630),(543,597),(577,562),(617,520),(662,485),(697,450),(775,380),(935,205),(1040,110),(1072,86),(1103,52),(1140,20))]+[(605,870),(628,834)]+[z2(*p) for p in ((240,2270),(285,2245),(330,2200),(362,2165),(438,2092),(470,2055),(762,1772))]+[z2(825+k*460/12,1730-k*445/12) for k in range(13)]
NW=[z1(570,210)]+[z2(*p) for p in ((90,1985),(130,1950),(180,1915),(213,1866),(248,1833),(288,1808),(322,1775),(845,1255),(885,1220),(925,1190),(968,1142),(1003,1108))]
im=np.asarray(Image.open('ang0.png')).astype(float) if os.path.exists('ang0.png') else np.asarray(Image.open('ang.png')).astype(float)
u=np.array([.729,-.685]); n=np.array([.685,.729])
def paint(c):
    r,g,b=c; m=sum(c)/3
    if r-g>18: return "#6e1d1f"
    if b-r>22: return "#2b4262"
    return "#e6e7e6" if m>165 else "#a9adb0" if m>140 else "#6d7175" if m>112 else "#17181a"
out=[]; line=[]
for side,row in ((1,SE),(-1,NW)):
    for x,y in row:
        c=np.mean([im[int(y+a*u[1]*4+b*n[1]*8),int(x+a*u[0]*4+b*n[0]*8)] for a in(-1,0,1) for b in(-1,0,1)],0); out.append({"at":[round(X0+x/8,2),round(Z0+y/8,2)],"yaw":round(float(np.arctan2(-n[0]*side,-n[1]*side)),3),"paint":paint(c)}); line.append(side)
from tools.streets import coloured; from pathlib import Path
def on(p):
    t=json.load(open(R+'game/data/story/sm/town.json')); f=Path(R+'game/data/story/sm/s_%d_%d.glb.bin'%tuple(np.floor(np.array(p)/64)))
    for tr,kk in zip(*coloured.sheet(f)):
        d=[(tr[(a+1)%3][0]-tr[a][0])*(p[1]-tr[a][1])-(tr[(a+1)%3][1]-tr[a][1])*(p[0]-tr[a][0]) for a in range(3)]
        if min(d)>=0 or max(d)<=0: return t['sheet'][kk]
for o,s in zip(out,line):
    p=np.array(o['at']); f=[on(p+n*s*v) for v in (-2.3,0,1.8,2.4,3.0)]; o['_']=f
    print(o['at'],o['paint'],s,f)
json.dump([{k:v for k,v in o.items() if k!='_'} for o in out],open('bays.json','w')); print(len(out))
keep=[]
for o,s in zip(out,line):
    p=np.array(o['at'])
    for back in (0,.4,.8,1.2):
        q=p-n*s*back
        if on(q)=='road' and on(q+n*s*2.2) in('road','kerb') and on(q-n*s*2.2)=='road': keep.append({"at":q.round(2).tolist(),"yaw":o["yaw"],"paint":o["paint"]}); break
print(len(keep)); f=R+'sources/streets/sm/stands.json'
json.dump({"about":"The bays at right angles to Nebraska Avenue, along the last 200 m before Berkeley Street: which had a car in NAIP 2022, and how light it was. Which model stands there is invented","cars":keep},open(f,'w'),indent=1)
f=R+'sources/streets/sm/street.py'; t=open(f).read(); a='READ = json.loads((OWN / "stands.json").read_text()) if LEG else {}'
if a in t: open(f,'w').write(t.replace(a,'READ = json.loads((OWN / "stands.json").read_text())'))
