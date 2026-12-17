from coord import *
from PIL import Image
import laspy, zlib
from scipy import ndimage as nd
from scipy.spatial import cKDTree
x0,z0=-19000,-3980
w,h=3241,941
shape=h,w
def survey():
 ground=np.zeros(shape)
 count=np.zeros(shape,np.int32)
 top=np.zeros(shape)
 classes=np.zeros(256,int)
 for f in sorted(Path('.').glob('*.laz')):
  a=laspy.read(f)
  x,z=tolocal(np.asarray(a.x),np.asarray(a.y))
  i,j=np.rint((z-z0)*.5).astype(int),np.rint((x-x0)*.5).astype(int)
  sel=(i>=0)&(i<h)&(j>=0)&(j<w)
  c=np.asarray(a.classification)
  classes+=np.bincount(c[sel],minlength=256)
  y=np.asarray(a.z)
  valid=sel&(c==2)
  cell=i[valid],j[valid]
  np.add.at(ground,cell,y[valid])
  np.add.at(count,cell,1)
  valid=sel&(c==1)
  np.maximum.at(top,(i[valid],j[valid]),y[valid])
 print(classes[:20],flush=True)
 np.savez('cache.npz',ground=ground,count=count,top=top)
if not Path('cache.npz').exists():survey()
a=np.load('cache.npz')
count=a['count']
bare=a['ground']/np.maximum(count,1)
dist,ij=nd.distance_transform_edt(count==0,return_indices=True)
dem=nd.gaussian_filter(bare[tuple(ij)],.83)
trees=nd.median_filter(np.maximum(a['top']-dem,0),size=3)
s=np.arange(13500,21000,4)
road=np.array([line.interpolate(t).coords[0] for t in s])
def height(x,z):return nd.map_coordinates(dem,[(z-z0)/2,(x-x0)/2],order=1)
y=nd.gaussian_filter(height(*road.T),6)
# Limit high-frequency terrain to decimetres. The simulation uses a level road bed.
out=src/'assets'
(out/'pch.bin').write_bytes(zlib.compress(np.rint(10*dem).astype('<i2').tobytes(),9))
rgb=np.array(Image.open(out/'pch.webp')).astype(float)
R,G,B=rgb.transpose(2,0,1)
isgreen=(G>B*1.055)&(G>R*.93)&(R<151)
peaks=np.where((trees>3.2)&(trees<29)&isgreen,trees,0)
ij=np.argwhere((peaks==nd.maximum_filter(peaks,5))&(peaks>0))
crowns={}
for i,j in ij:
 x,z=x0+2*int(j),z0+2*int(i)
 if z>-2290:continue
 key=f'{x//160}:{z//160}'
 crowns.setdefault(key,[]).append([x,z,round(peaks[i,j])])
buildings=0
for k in range(22,35):
 f=src.parent/f'public/geo/{k}.json'
 rows=json.load(open(f))
 for a in rows:
  x,z,width,depth,angle=a[:5]
  if not(x0+30<x<x0+6450 and z0+30<z<z0+1850):continue
  u,v=np.meshgrid(np.arange(-.34*width,.34*width,1.8),np.arange(-.34*depth,.34*depth,1.8))
  c,b=np.cos(angle),np.sin(angle)
  heights=nd.map_coordinates(trees,[(z-z0+c*v-b*u)/2,(x-x0+c*u+b*v)/2],order=1)
  ht=np.percentile(heights,63)
  if 2.8<ht<20 and (heights>2.4).mean()>.46:
   buildings+=1
   a[7:]=[round(ht,1)]
 f.write_text(json.dumps(rows,separators=(',',':')))
print(buildings,'roof heights',len(ij),'candidate crowns')
(src/'data/pch.json').write_text(json.dumps({'base':np.clip(y,2,145).round(1).tolist(),'crowns':crowns},separators=(',',':')))
