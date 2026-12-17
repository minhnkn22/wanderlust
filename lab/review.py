"""Compile the lab as one offline HTML file. Include game renders only."""
import base64,io,json,sys
from pathlib import Path
from PIL import Image
def read(f):return json.loads(f.read_text())
def encode(data,format='image/webp'):
    return 'data:'+format+';base64,'+base64.b64encode(data).decode()
def frame(path):
    with Image.open(path) as im:
        dst=io.BytesIO()
        im.convert('RGB').save(dst,format='WEBP',quality=93)
        return encode(dst.getvalue()),im.size
def build(profile,base,out,dest):
    site=read(profile)
    rows={}
    for key,shot in site['shots'].items():
        a,sz=frame(base/(key+'.png'))
        b,res=frame(out/(key+'.png'))
        before=read(base/(key+'.json'))
        after=read(out/(key+'.json'))
        assert sz==res and before['camera']==after['camera']==[site['start']+shot[0],*shot[1:]],key
        assert before['err']==after['err']==0
        rows[key]=dict(a=a,b=b,before=before,after=after)
    def motion(src,mode=''):
        folder=src/'motion'/mode
        d=read(folder/'stride.json')
        d['clip']=encode((folder/'walk.mp4').read_bytes(),'video/mp4')
        return d
    modes={}
    for label,folder in [('walk',''),('run','run')]:
        now=motion(out,folder)
        if max(max(v) for v in now['drift'])>3: raise RuntimeError(f'{label} mid-stance drift exceeds 3 mm')
        modes[label]=dict(old=motion(base,folder),now=now)
    payload=dict(site=site,shots=rows,modes=modes)
    page=Path('lab/review.html').read_text().replace('/*BENCH*/',Path('lab/bench.js').read_text())
    dest.parent.mkdir(exist_ok=True,parents=True)
    dest.write_text(page.replace('/*INPUT*/',json.dumps(payload).replace('</','<\\/')))
    print('Review',dest,dest.stat().st_size)
if __name__=='__main__': build(*map(Path,sys.argv[1:]))
