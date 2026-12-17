"""Discover Poly Haven scans or reproduce the reviewed subset. Run from repo root."""
import argparse,json,hashlib
from pathlib import Path
from urllib.request import Request,urlopen
from PIL import Image,ImageOps
p=argparse.ArgumentParser()
p.add_argument('--cache',type=Path,default=Path('/tmp/coast-scans'))
p.add_argument('--find',nargs='+')
p.add_argument('--pin',action='store_true')
a=p.parse_args()
a.cache.mkdir(parents=True,exist_ok=True)
def get(url,file):
    f=a.cache/file
    if not f.exists():
        with urlopen(Request(url,headers={'User-Agent':'CoastlineRealismLab/1.0'}),timeout=90) as res:
            f.write_bytes(res.read())
    return f
def api(endpoint,file):
    return json.loads(get('https://api.polyhaven.com/'+endpoint,file).read_bytes())
if a.find:
    for kind,file in [('textures','materials'),('models','catalog')]:
        catalog=api('assets?t='+kind,file+'.json')
        def score(item):
            name,meta=item
            labels=' '.join([name,*meta.get('tags',[]),*meta.get('categories',[])]).lower()
            return sum((word in labels)+2*(word in name) for word in a.find)
        for item in sorted(catalog.items(),key=score,reverse=True)[:15]:
            if score(item):print(kind,score(item), 'https://polyhaven.com/a/'+item[0])
    exit()
manifest=Path('lab/scans.json')
sources=json.loads(manifest.read_text()) if not a.pin else {}
if a.pin:
    catalog=api('assets?t=textures','materials.json')
    for name in ['scuba_suede','fabric_leather_02','asphalt_07','yellow_stone_wall']:
        files=api('files/'+name,name+'.json')
        sources[name]=dict(license='CC0-1.0',source='https://polyhaven.com/a/'+name,artists=list(catalog[name]['authors']),maps={k:files[k]['1k']['jpg'] for k in ['Diffuse','nor_gl','arm']})
for name,src in sources.items():
    cabin=name in ('scuba_suede','fabric_leather_02')
    for k,m in src['maps'].items():
        file=get(m['url'],name+'_'+k+'.jpg')
        data=file.read_bytes()
        if hashlib.md5(data).hexdigest()!=m['md5']: raise ValueError(file)
        sha=hashlib.sha256(data).hexdigest()
        if a.pin:m['sha256']=sha
        if sha!=m['sha256']:raise ValueError(file)
        im=Image.open(file).convert('RGB')
        if k=='arm' and not cabin:continue
        if k=='Diffuse' and cabin:
            im=ImageOps.autocontrast(im.convert('L'),cutoff=1).point(lambda p:180+p*.29)
        if k=='arm': im=im.getchannel(1).point(lambda p:135+p*.46)
        if k=='Diffuse' and name=='asphalt_07':im=ImageOps.grayscale(im)
        dim=768 if not cabin else 512
        im.resize((dim,dim),Image.Resampling.LANCZOS).save('src/assets/'+name+'_'+k+'.webp',quality=84)
if a.pin:manifest.write_text(json.dumps(sources,indent=2,ensure_ascii=False)+'\n')
