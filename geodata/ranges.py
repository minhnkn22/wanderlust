"""Bake a tiled, inland and offshore relief volume for the road horizon.
Run the acquisition in miles.py first. This step uses only its cached DEMs.
"""
import json, zlib, math
from pathlib import Path
import numpy as np
from PIL import Image
from alignment import corridor, centers, pixels
from ocean_mask import water_map
is_ocean=water_map()
water_count=0
false_land=0

spacing, side, radius = 64, 20, 6300
extent = side * spacing
x,z = centers(140)
tiles = sorted(set(
    (a,b) for xx,zz in zip(x,z)
    for a in range(math.floor((xx-radius)/extent), math.floor((xx+radius)/extent)+1)
    for b in range(math.floor((zz-radius)/extent), math.floor((zz+radius)/extent)+1)
))
sources = corridor(12,1.24)
lookup = np.full((4096,4096),-1,dtype='i2')
heights = []
for k,(i,j,zoom) in enumerate(sources):
    data = np.asarray(Image.open(f'{zoom}-{i}-{j}.png').convert('RGB')).astype(np.float32)
    h = data[...,0] * 256 + data[...,1] + data[...,2] / 256 - 32768
    # Keep water, including the abyss, just under sea level when filtering.
    heights.append(np.maximum(-4.,h))
    lookup[j,i] = k
src = np.stack(heights)
def sample(i,j):
    key = lookup[j//256,i//256]
    if key.min()<0:
        raise ValueError('Incomplete corridor coverage')
    return src[key,j%256,i%256]

rows = []
axis = np.arange(side)*spacing
for k in range(0,len(tiles),128):
    a,b = np.array(tiles[k:k+128]).T[:, :,None,None]
    px,pz = pixels(a*extent+axis,b*extent+axis[:,None],12)
    i,j = np.floor(px).astype(int), np.floor(pz).astype(int)
    u,v = px-i,pz-j
    elev = ((1-u)*sample(i,j)+u*sample(i+1,j))*(1-v)+((1-u)*sample(i,j+1)+u*sample(i+1,j+1))*v
    sea = is_ocean(px,pz)
    water_count += np.count_nonzero(sea)
    false_land += np.count_nonzero(sea & (elev>.9))
    rows.append(np.where((elev>.9)&~sea,np.maximum(1,np.rint(elev/2)),0))
h = np.concatenate(rows).astype('<i2')
d = np.diff(h,axis=2,prepend=np.zeros_like(h[:,:,:1])).astype('<i2')
# Separate byte planes to give DEFLATE the long runs of sign bytes.
planes = d.view('u1').reshape(-1,2).T.copy()
packed = zlib.compress(planes.tobytes(),9)
Path('../src/assets/ranges.bin').write_bytes(packed)
meta = dict(version=1,spacing=spacing,side=side,vertical=2,tiles=tiles)
Path('../src/data/ranges.json').write_text(json.dumps(meta,separators=(',',':'))+'\n')
print('tiles, samples, peak, bytes',len(tiles),h.size,h.max()*2,len(packed))
print('mapped ocean samples, above threshold',water_count,false_land)
