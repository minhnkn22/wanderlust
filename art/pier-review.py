"""Package fixed-view comparisons from two light-view capture folders."""
from base64 import b64encode
from pathlib import Path
import sys, json
from io import BytesIO
from PIL import Image
before, after, output = map(Path, sys.argv[1:4])
from html import escape
profile = json.loads(Path(sys.argv[4]).read_text()) if len(sys.argv)>4 else {}
title = escape(profile.get('title','Malibu Pier'))
frames = []
for key, name in profile.get('views',[('pierWalk','Arrival'),('espresso','Service window'),('pacific','Ocean deck'),('twin','Looking inland'),('pierNight','Blue hour')]):
    pair = [name]
    for folder in [before, after]:
        meta = json.loads((folder / (key + '.json')).read_text())
        assert not meta['err']
        if folder == before:
            camera = meta['camera']
        assert camera == meta['camera']
        data = BytesIO()
        Image.open(folder / (key + '.png')).convert('RGB').save(data, 'WEBP', quality=94)
        pair.append('data:image/webp;base64,'+b64encode(data.getvalue()).decode())
    frames.append(pair)
output.write_text('''<!doctype html><html lang="en"><meta charset=utf-8><meta name="viewport" content="width=device-width, initial-scale=1">
<title>''' + title + ''' • Coastline</title>
<style>
*{box-sizing:border-box}
body{background:#0b181d;color:#faf5e7;font-family:system-ui,sans-serif;width:min(94vw,1152px);margin:4vh auto}
header{display:flex;align-items:baseline;gap:18px;flex-wrap:wrap}
h1{font:normal clamp(34px,5vw,60px) Georgia,serif;letter-spacing:-.045em;margin:0}
small{color:#ecc089;letter-spacing:.18em;font-size:11px}
nav{display:flex;flex-wrap:wrap;gap:8px;margin:20px 0}
button{cursor:pointer;color:#e7f1f0;background:#193139;font:500 14px system-ui;padding:9px 16px;border-radius:40px;border:none}
button[aria-pressed=true]{background:#f4cd9c;color:#11252e}
figure{position:relative;margin:0;aspect-ratio:16/9;overflow:hidden;border-radius:12px;--cut:36%}
img{position:absolute;inset:0;width:100%;pointer-events:none}
#old{clip-path:inset(0 calc(100% - var(--cut)) 0 0)}
span{position:absolute;top:0;bottom:0;left:var(--cut);width:2px;background:white}
span:after{content:'‹　›';position:absolute;top:50%;transform:translate(-50%,-50%);font:24px/40px system-ui;text-align:center;width:40px;height:40px;color:#11272f;background:#fff;border-radius:50%}
input{position:absolute;inset:0;width:100%;height:100%;margin:0;opacity:0;cursor:ew-resize}
figure:focus-within{outline:2px solid #ecc089}
b{position:absolute;top:12px;background:#081c22bd;padding:5px 10px;border-radius:6px;font-size:12px}
p{color:#b9cccd;font-size:14px;line-height:1.6}
</style><header><h1>''' + title + '''</h1><small>COASTLINE &nbsp; / &nbsp; REALISM LAB</small></header><nav></nav>
<figure><img id="updated" alt="New scene"><img id="old" alt="Original scene"><span></span><b style="left:12px">Before</b><b style="right:12px">After</b><input type=range min=0 max=100 value=36 aria-label="Before and after split"></figure>
<p>Drag the divider or use the arrow keys. Each pair shows the same camera, weather and time of day in the game. Buildings and businesses include original designs for this simulation.</p>
<script>const shots=''' + json.dumps(frames).replace('<',r'\u003c') + '''
const nav=document.querySelector('nav'),slider=document.querySelector('input')
slider.oninput=()=>document.querySelector('figure').style.setProperty('--cut',slider.value+'%')
for(const [name,l,r] of shots){
 const b=document.createElement('button');b.textContent=name;nav.append(b)
 b.onclick=()=>{for(const t of nav.children)t.setAttribute('aria-pressed',t===b);document.querySelector('#old').src=l;document.querySelector('#updated').src=r}
}
nav.firstChild.click()
</script></html>''')
