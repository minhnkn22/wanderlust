from coord import *
import scipy.ndimage as nd
from PIL import Image,ImageDraw
x0,z0=-19000,-3980
w,h=3241,941
rows=np.vstack([np.hstack([np.array(Image.open(f'{x}_{y}.jpg').convert('RGB')) for x in range(11157,11172)]) for y in range(26169,26174)])
xx,yy=Transformer.from_crs(4326,3857,always_xy=True).transform(np.linspace(x0,x0+6480,3241)/90600-118.497,np.ones(w)*34.011)
_,yy=Transformer.from_crs(4326,3857,always_xy=True).transform(np.ones(h)*-118.497,34.011-np.arange(z0,z0+1881,2)/111100)
pixels=np.meshgrid(((.5-yy/40075016.69)*65536-26169)*256-.5,((xx/40075016.69+.5)*65536-11157)*256-.5,indexing='ij')
photo=Image.fromarray(np.dstack([nd.map_coordinates(a,pixels,order=1,mode='nearest')for a in rows.transpose(2,0,1)]))
photo.save(src/'assets/pch.webp',quality=89)
