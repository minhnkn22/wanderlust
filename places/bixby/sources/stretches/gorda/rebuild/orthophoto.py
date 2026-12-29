"""Assemble USGS National Map orthoimagery as RGB in the Gorda town metre frame."""
from pathlib import Path
import datetime,hashlib,json,urllib.request,urllib.parse,math,io
from PIL import Image
import numpy as np
from tools.measuring.network import patiently
from scipy import ndimage

base=Path("sources/stretches/gorda")
meta=json.loads((base/'aerial.json').read_text())
frame=meta["frame"]
x0,y0=frame["at"]
east,north=frame["metres"]
out=Path("build/gorda")
storage=Path("input/ortho")
storage.mkdir(exist_ok=True)
service="https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/export"
credit="USDA, USGS The National Map, Orthoimagery. Service refresh June 2024. The individual capture date varies."
# Fetch one original RGB mosaic. Request coordinates are expressed exactly
# in the place's local affine plane. Native subpixel detail depends on source resolution.
wide,deep=meta["area"]["size"]
left,top=meta["area"]["at"]
def render(name,step):
    plan=json.loads((base/(name+".json")).read_text())
    x,z=plan["area"]["at"]
    dx,dz=plan["area"]["size"]
    w,h=round(dx/step),round(dz/step)
    full=Image.new("RGB",(w,h))
    records=[]
    size=1440
    for j in range(0,h,size):
        for i in range(0,w,size):
            a,b=min(w-i,size),min(h-j,size)
            bbox=[x0+(x+i*step)/east, y0-(z+(j+b)*step)/north, x0+(x+(i+a)*step)/east, y0-(z+j*step)/north]
            # The CRS is geographic. Its units have different ground sizes east and north.
            # Request geographic pixels with equal angular spans, then restore metric spacing.
            aa=round(a*north/east)
            middle=.5*(bbox[2]+bbox[0])
            half=.5*(bbox[3]-bbox[1])*aa/b
            bbox[0]=middle-half; bbox[2]=middle+half
            q=dict(bbox=','.join('%.12f'%v for v in bbox),bboxSR=4326,imageSR=4326,size='%d,%d'%(aa,b),format='png32',f='image')
            url=service+"?"+urllib.parse.urlencode(q)
            target=storage/(name+"-%d-%d.png"%(i,j))
            end=bytes.fromhex("0000000049454e44ae426082")
            if target.is_file() and target.read_bytes().endswith(end):data=target.read_bytes()
            else:
                def read():
                    with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'Atum World map tool'}),timeout=60) as r:
                        data=r.read(18*1024*1024)
                    if not data.startswith(b'\x89PNG') or not data.endswith(end):raise IOError("incomplete orthophoto")
                    Image.open(io.BytesIO(data)).verify()
                    return data
                try: data=patiently(read,url,2)
                except OSError:
                    q["format"]="png24"
                    url=service+"?"+urllib.parse.urlencode(q)
                    data=patiently(read,url,3)
                    target.with_suffix(".url").write_text(url)
                target.write_bytes(data)
            if target.with_suffix(".url").is_file():url=target.with_suffix(".url").read_text()
            image=Image.open(io.BytesIO(data))
            assert image.size==(aa,b)
            tile=image.convert("RGB").resize((a,b),Image.Resampling.LANCZOS)
            full.paste(tile,(i,j))
            records.append(dict(url=url,bytes=len(data),sha256=hashlib.sha256(data).hexdigest(),tile=target.name))
            print(name,i,j,len(data),flush=True)
    p=Path("input")/(name+"-sources.json")
    p.write_text(json.dumps(dict(credit=credit,accessed=str(datetime.date.today()),images=records),indent=2)+'\n')
    # Do not invent a near-infrared channel when the service only supplies colour.
    assert np.std(np.asarray(full.crop((w//3,h//3,2*w//3,2*h//3))))>6
    full.save(out/(name+".png"),compress_level=1)
for name,step in (('aerial',1.),('aerial_fine',.4)):
    if not (out/(name+'.png')).is_file(): render(name,step)
