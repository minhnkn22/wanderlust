# bridges.py: the two footbridges over the Highway, heights out of the laser -> src for stands.json (footbridges, rails)
import sys; from common import *; from points import around
import xml.etree.ElementTree as ET
S=R+"sources/streets/sm/"; r=ET.parse(S+"map.osm").getroot(); n={x.get("id"):pl.metres(float(x.get("lon")),float(x.get("lat"))) for x in r.iter("node")}; way={w.get("id"):[n[k.get("ref")] for k in w.iter("nd") if k.get("ref") in n] for w in r.iter("way")}
P,K=around(-4420,-160,-4060,180)
def lie(line,first=None,last=None):
    L=LineString(line); s=np.arange(0,L.length,1.5); s=np.r_[s,L.length]; q=np.array([L.interpolate(v).coords[0] for v in s]); y=[]
    for a in q:
        d=np.hypot(*(P[:,:2]-a).T)<.55; v=P[d&(K==1),2]; g=P[d&(K==2),2]; h=np.histogram(v,np.arange(4,40,.25)) if len(v) else None
        y.append(np.nan if h is None or h[0].max()<6 else h[1][h[0].argmax()]+.12)
    print(" ".join("%.0f:%.1f"%(a,b) for a,b in zip(s,y)),"| ground",np.round([np.median(P[(np.hypot(*(P[:,:2]-a).T)<1.5)&(K==2),2]) if ((np.hypot(*(P[:,:2]-a).T)<1.5)&(K==2)).any() else np.nan for a in (q[0],q[-1])],1)); return s,q,np.array(y)

from scipy.interpolate import splprep,splev
from tools.streets.traced import Along
def refine(C,wide):
    C=np.array(C,float); t=np.r_[0,np.cumsum(np.hypot(*np.diff(C[:,:2],axis=0).T))]; s=np.linspace(0,t[-1],int(t[-1]/1.8)+1); q=np.stack([np.interp(s,t,C[:,k]) for k in range(3)],1)
    from scipy.ndimage import gaussian_filter1d as g
    for k in(0,1): q[:,k]=g(q[:,k],1.2,mode="nearest")
    y=[]
    for a in q:
        v=P[(np.hypot(*(P[:,:2]-a[:2]).T)<.8)&(K!=7)&(K!=18)&(abs(P[:,2]-a[2])<1.6),2]; y.append(np.median(v) if len(v)>5 else np.nan)
    y=np.array(y); ok=np.isfinite(y); y=np.interp(s,s[ok],y[ok]) if ok.any() else q[:,2]; y=g(np.clip(y,q[:,2]-1,q[:,2]+1),1.5,mode="nearest"); print(np.round(y,1).tolist()); return [[round(float(v),2) for v in (a,b,h)] for (a,b),h in zip(q[:,:2],y)]
A=refine([(-4318,-81,10.2),(-4329,-70,11),(-4338.5,-60.2,11.6),(-4351,-48.5,11.4),(-4356.5,-43.5,10.9),(-4359.5,-37.5,10),(-4357,-32,9.2),(-4351.5,-30,8.4),(-4346.5,-32.3,7.5),(-4344.8,-37,6.7),(-4347,-42.5,6)],1.6)
Bb=refine([(-4109,102,25.3),(-4103,107,24.8),(-4097.5,112.5,24.2),(-4093,119,23.2),(-4091.3,126,22.4),(-4094,133,21),(-4100,137.3,20),(-4106,137.5,18.6),(-4110,134,17.2),(-4109.2,130.6,16.2),(-4105,129.6,15.4),(-4102,131.5,14.9)],1.3)
# The one over the Highway at the foot of the Incline: straight across, then once round and down to the beach side.
Cc=refine([(-4117.3,121.2,12),(-4126.5,130.5,11.8),(-4135.5,139.6,11.4),(-4144,148.6,10.9),(-4149.8,154.8,10.45),(-4153.5,156.3,10.35),(-4157.3,155,10),(-4159,151.6,9.6),(-4158,147.6,9.15),(-4154.4,145,8.6),(-4150,145.6,8.1),(-4146.6,147.4,7.6)],1.6)
# Its last flight, below the span, no point shows: from there straight down to the pavement.
Cc+=[[-4144.6,149.0,6.75],[-4142.6,150.6,5.9],[-4141.2,151.8,5.35]]
L=Along([pl.metres(*p) for p in json.load(open(S+"kerbs_sea.json"))["lines"]["incline"]])
line=lambda a,b,o:[[round(float(v),2) for v in L.at(s,np.interp(s,[390,400,440,478],[o,o-(1.2 if o>8 else 0),o-(2.6 if o>8 else 0),o-(3.8 if o>8 else -.3)]))] for s in np.arange(a,b+.1,8.)]
f=S+"shore/stands.json"; d=json.load(open(f)); d["rails"]=[{"line":line(84,476,8.95),"style":"arches","high":1.37,"thick":.32,"every":3.05},{"line":line(100,468,4.45),"style":"wall","high":1.07,"thick":.42,"top":.22}]
d["footbridges"]=[{"line":A,"wide":3.2,"deep":.6,"columns":[(-4351.5,-48),(-4333,-66),(-4359.5,-37.5),(-4346.5,-32.3)]},{"line":Bb,"wide":2.6,"deep":.55,"columns":[(-4092.6,120),(-4094,133),(-4106,137.5)]},{"line":Cc,"wide":3.0,"deep":.8,"columns":[(-4120.6,124.4),(-4146.4,151.2),(-4158.9,151)]}]
json.dump(d,open(f,"w"),indent=1)
