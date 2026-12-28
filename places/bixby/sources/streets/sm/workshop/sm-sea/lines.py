# lines.py: the six streets' own lines, smoothed over 12 m, 60 m further at both ends where the street goes on: lines.json {key: [[x,z],..]}, and the way's place along each
from common import *
import xml.etree.ElementTree as ET
from shapely.geometry import Point
from scipy.ndimage import gaussian_filter1d
def smooth(L,sig=12):
    n=int(L.length/2); s=np.linspace(0,L.length,n+1); p=np.array([L.interpolate(v).coords[0] for v in s]); st=L.length/n
    pad=30; a=p[0]+(p[0]-p[3])/3*np.arange(pad,0,-1)[:,None]; b=p[-1]+(p[-1]-p[-4])/3*np.arange(1,pad+1)[:,None]; q=np.vstack([a,p,b]); q=gaussian_filter1d(q,sig/2/st,axis=0,mode="nearest"); return q   # 60 m beyond both ends, straight on
def cut(a,b): return substring(WAY,a,b)
def aside(p,d):
    t=np.gradient(p,axis=0); t/=np.hypot(*t.T)[:,None]; return p+np.stack([t[:,1],-t[:,0]],-1)*d
out={"olympic":aside(smooth(cut(400,2962)),9.0),"lincoln":smooth(cut(2972,3625)),"smb":smooth(cut(3635,4486)),"ocean":smooth(cut(4495,5118)),"incline":smooth(cut(5124,5570),6),"pch":smooth(cut(5584,6059))}
json.dump({k:np.round(v,2).tolist() for k,v in out.items()},open("lines.json","w"))
for k,v in out.items(): print(k,len(v),"%.0f m"%LineString(v).length,v[0].round(),v[-1].round())
