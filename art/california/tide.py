from tiles import *
import scipy.ndimage as nd,zlib
from PIL import Image,ImageDraw
a=Image.new('L',(1621,471))
d=ImageDraw.Draw(a)
import shapely as sh
for poly in sh.get_parts(unary_union(water)):
 d.polygon([((x+19000)/4,(z+3980)/4) for x,z in poly.exterior.coords],fill=255)
sea=np.array(a)
dist=nd.gaussian_filter(nd.distance_transform_edt(sea)-nd.distance_transform_edt(255-sea),1.1)*4
(src/'assets/tide.bin').write_bytes(zlib.compress(np.clip(np.rint(127+dist),0,255).astype('u1').tobytes(),9))
