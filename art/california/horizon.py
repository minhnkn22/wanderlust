from coord import *
from survey import cached
from PIL import Image
from scipy import ndimage as nd
from concurrent.futures import ThreadPoolExecutor
import zlib
def tile(t):
 i,j=t
 f=cached(f'dem{i}-{j}.png',f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/11/{i}/{j}.png')
 a=np.array(Image.open(f),float)
 return a[:,:,0]*256+a[:,:,1]+a[:,:,2]/256-32768
with ThreadPoolExecutor(6) as pool:
 tiles=list(pool.map(tile,[(i,j) for j in range(815,820)for i in range(346,352)]))
dem=np.vstack([np.hstack(tiles[k:k+6])for k in range(0,len(tiles),6)])
angles=(np.arange(1536)+.5)*np.pi/768-np.pi
d=np.geomspace(430,37500,206)[:,None]
x=np.sin(angles)*d
z=np.cos(angles)*d
rows=[]
for s in range(13700,20701,100):
 pos=line.interpolate(s)
 u=(((x+pos.x)/90600+61.503)/360*2048-346)*256-.5
 v=((1-np.arcsinh(np.tan(np.radians(34.011-(z+pos.y)/111100)))/np.pi)*1024-815)*256-.5
 h=nd.map_coordinates(dem,[v,u],order=1)
 t=np.arctan2(h-8-.000000078*d*d,d)
 row=np.column_stack([np.amax(t[(d[:,0]>a)&(d[:,0]<b)],axis=0) for a,b in [(429,1650),(1650,5570),(5570,14400),(14400,37000)]])
 rows.append(row)
(src/'assets/horizon.bin').write_bytes(zlib.compress(np.rint(np.clip(np.array(rows)*625,0,255)).astype('u1').tobytes(),9))
