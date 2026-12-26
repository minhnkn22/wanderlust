import sys,json,numpy as np,shapely
from shapely.geometry import LineString
from shapely.ops import substring
sys.path.insert(0,'$HOME/anka-world')
from tools.measuring import lidar
R='$HOME/wanderlust/godot/regions/'
line=LineString([p[:2] for p in json.load(open(R+'malibu_highway/plan.json'))['line']])
f=json.load(open(R+'malibu_beach/photo.json'))['frame']
lon=lambda x:f['at'][0]+(x-f['is'][0])/f['metres'][0]; lat=lambda z:f['at'][1]-(z-f['is'][1])/f['metres'][1]
boxes=[]
for i in range(int(line.length//100)+1):
    x0,z0,x1,z1=substring(line,i*100,min(line.length,(i+1)*100)).buffer(38).bounds
    boxes.append((lon(x0),lat(z1),lon(x1),lat(z0)))
g=lidar.fetch('https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23',boxes)
x=f['is'][0]+(g['lon']-f['at'][0])*f['metres'][0]; z=f['is'][1]-(g['lat']-f['at'][1])*f['metres'][1]
b=line.buffer(36); shapely.prepare(b); k=shapely.contains_xy(b,x,z)
np.savez('both.npz',x=x[k],z=z[k],y=g['z'][k].astype('f4'),kind=g['kind'][k].astype('u1'),nth=g['nth'][k].astype('u1'),light=g['light'][k].astype('f4'))
print(k.sum(),{a:(v.dtype,v.shape) for a,v in g.items()})
