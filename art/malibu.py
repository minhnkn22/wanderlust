# Terrarium elevation in quarter metres, two adjacent z13 tiles at Malibu
import numpy as np,urllib.request as req,io,zlib
from PIL import Image
tiles=[]
for x in [1395,1396]:
 b=req.urlopen(f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/13/{x}/3271.png').read()
 t=np.asarray(Image.open(io.BytesIO(b)),float)
 tiles.append(t[:,:,0]*256+t[:,:,1]+t[:,:,2]/256-32768)
h=np.hstack(tiles)
open('src/assets/malibu.bin','wb').write(zlib.compress((np.clip(h,0,2000)*4).round().astype('<u2').tobytes(),9))
