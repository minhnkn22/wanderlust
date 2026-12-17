"""Build a compact height grid for a route section, at 1/4 metre precision.
Run from project root. Pulls public Mapzen Terrarium tiles on demand.
"""
from pathlib import Path
import subprocess,json,math,zlib
from PIL import Image
import numpy as np

def bake(name,west,north,east,south,zoom=14):
    n=2**zoom
    def tile(x,z):
        lon,lat=x/90600-118.497,34.011-z/111100
        return (lon+180)*n/360,(1-math.asinh(math.tan(math.radians(lat)))/math.pi)*n/2
    a,b=tile(west,north)
    c,d=tile(east,south)
    x0,y0=math.floor(a*256),math.floor(b*256)
    x1,y1=math.ceil(c*256),math.ceil(d*256)
    out=np.zeros((y1-y0,x1-x0),dtype='<i2')
    for y in range(y0//256,(y1-1)//256+1):
        for x in range(x0//256,(x1-1)//256+1):
            file=Path(f'geodata/{zoom}-{x}-{y}.png')
            if not file.exists():
                subprocess.run(['curl','-fsSL','--retry','2',f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{zoom}/{x}/{y}.png','-o',str(file)],check=True)
            u,v=max(x0,x*256),max(y0,y*256)
            w,h=min(x1,x*256+256)-u,min(y1,y*256+256)-v
            rgb=np.array(Image.open(file).convert('RGB'),dtype=float)
            r,g,b=rgb[v%256:v%256+h,u%256:u%256+w].transpose(2,0,1)
            out[v-y0:v-y0+h,u-x0:u-x0+w]=np.rint(np.maximum(0,(r-128)*256+g+b/256)*4)
    assert out.min()>=0 and out.max()<8000
    Path('src/assets/'+name+'.bin').write_bytes(zlib.compress(out.tobytes(),9))
    Path('src/data/'+name+'.json').write_text(json.dumps(dict(origin=[x0,y0],size=[x1-x0,y1-y0],zoom=zoom,unit=.25))+'\n')
    print(name,out.shape,out.min(),out.max())

if __name__=='__main__':
    bake('palisades',-13400,-4200,600,680)
