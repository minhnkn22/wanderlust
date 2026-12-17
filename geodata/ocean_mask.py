"""Clip distant relief against the same OSM edition as the local coastline."""
from pathlib import Path
import subprocess
import gzip
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw
from get import url, decode
from alignment import corridor
import numpy as np

def download(tile):
    x, y, z = tile
    f = Path(f'{z}-{x}-{y}.pbf')
    if not f.exists():
        b = subprocess.check_output(['curl','-fsSL','--retry','2','--max-time','25','--compressed',url.format(z=z,x=x,y=y)])
        f.write_bytes(b)
    return f

def water_map():
    tiles=corridor(10,.4)
    with ThreadPoolExecutor(max_workers=6) as pool:
        list(pool.map(download,tiles))
    table=np.full((1024,1024),-1,dtype=int)
    maps=[]
    for x,y,z in tiles:
        b=download((x,y,z)).read_bytes()
        if b[:2]==b'\x1f\x8b':
            b=gzip.decompress(b)
        layer=decode(b,default_options={'y_coord_down':True}).get('water',{})
        img=Image.new('L',(1024,1024),0)
        draw=ImageDraw.Draw(img)
        for f in layer.get('features',[]):
            if f['properties'].get('class') not in ('ocean','sea'):
                continue
            g=f['geometry']
            polys=[g['coordinates']] if g['type']=='Polygon' else g['coordinates'] if g['type']=='MultiPolygon' else []
            for poly in polys:
                for k,ring in enumerate(poly):
                    draw.polygon([(a*1024/layer['extent'],b*1024/layer['extent']) for a,b in ring],fill=0 if k else 1)
        table[y,x]=len(maps)
        maps.append(np.asarray(img))
    atlas=np.stack(maps)
    def mask(px,pz):
        # A 1024 px z10 mask shares z12's 256 px global grid.
        i=np.rint(px).astype(int)
        j=np.rint(pz).astype(int)
        t=table[j//1024,i//1024]
        if t.min()<0:
            raise ValueError('Incomplete sea coverage')
        return atlas[t,j%1024,i%1024]>0
    return mask
