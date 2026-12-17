import { sightlines } from './sightlines.mjs'
const field = sightlines()
import { references } from './roadReview.mjs'
import { readFileSync, writeFileSync } from 'node:fs'
import region from '../src/builder/passage.json' with { type: 'json' }
import { districts } from '../src/roadSurvey.js'
import { ridge } from '../src/highland.js'
import data from '../src/data/coastal.json' with { type: 'json' }
const section = districts(region.chapters, data.length)
const source = (set, id) =>
  'data:image/png;base64,' +
  readFileSync('lab/miles/' + set + '/' + id + '.png').toString('base64')
const study = id => 'data:image/webp;base64,' + readFileSync('lab/miles/solar/'+id+'.webp').toString('base64')
const ref = references(data.length)

const stations = readFileSync('lab/mileposts.csv', 'utf8')
  .trim()
  .split('\n')
  .slice(1)
  .map((row) => {
    const [mile, s, lat, lon] = row.split(',').map(Number)
    return [
      mile,
      s,
      lat,
      lon,
      section(s)[1],
      Math.round(ridge.height(s)),
      ref(s),
    ]
  })
const verges = {
  west: 'Compare the exposed guardrail, dark sage and fine shoulder grasses west of Malibu.',
  farms:
    'USGS colour at twice the sampling density, field edges and coastal vegetation near Monterey Bay.',
  city: 'The approach to Lombard Street follows the mapped Presidio Parkway class. Its paving and verge are inferred.',
}
const cuts = [
  ['northRim',506200,'Garrapata · 7:04 PM','At the north Big Sur survey join, compare the corrected road height and cooler evening light. The nearby headland remains.'],
  ['arcBluff',503824,'Bixby overlook','Two stages of the same overlook. Low coastal shrubs break up the old hedge. The deck and pullout are modeled amenities.'],
  [
    'arch',
    503824,
    'Bixby Creek',
    'Open concrete arches and paired towers replace the placeholder supports.',
  ],
  [
    'west',
    44112,
    'Western Malibu',
    'The Santa Monica Mountains now meet open coastal scrub.',
  ],
  [
    'valley',
    200705,
    'Santa Ynez Mountains',
    'Follow the inland grade through the hills towards Lompoc.',
  ],
  [
    'sur',
    441800,
    'Big Sur',
    'Compare the contours across the inlet with the previously repeated mountain backdrop.',
  ],
  [
    'road',
    503725,
    'Bridge approach',
    'The view from the northbound lane shows how the towers meet the parapet.',
  ],
  [
    'farms',
    563300,
    'Monterey Bay',
    'Low agricultural buildings and fields replace the artificial sand hills.',
  ],
  [
    'north',
    643830,
    'San Mateo Coast',
    'Look for pasture and cultivation between the highway and the ocean.',
  ],
  [
    'city',
    724200,
    'San Francisco',
    'Street trees and façades follow the urban approach. The cross streets remain simplified.',
  ],
].map(([id, s, name, note]) => ({
  id,
  s,
  name,
  note: verges[id] ?? note,
  before: ['northRim','arcBluff'].includes(id) ? study(id+'Before') : source(verges[id] ? 'new' : 'old', id),
  after: study(id),
}))
const graph = stations
  .map(([m, , , , , h]) => m + ',' + (45 - h * 0.123))
  .join(' ')
const html = `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><link rel="icon" href="data:,"><title>Wanderlust · Highway 1 field review</title>
<style>
*{box-sizing:border-box}body{margin:0 auto;padding:30px 22px 55px;background:#0b151e;color:#f4f2ed;max-width:1100px;font:15px/1.5 system-ui}small{font:bold 11px system-ui;letter-spacing:.18em;color:#ffce7a}h1{font:italic 900 clamp(28px,4vw,46px)/1.03 system-ui;letter-spacing:-.055em;margin:.28em 0}header,footer,nav,.row{display:flex;align-items:center;gap:10px;flex-wrap:wrap;justify-content:space-between}nav{margin:15px 0;justify-content:start;gap:6px}button,a{font:650 13px system-ui;cursor:pointer;border:1px solid #cfe8ff35;background:#182836;padding:9px 13px;border-radius:20px;color:inherit;text-decoration:none}button[aria-pressed=true],#drive{color:#1c2831;background:#ffd489}figure{margin:auto;position:relative;max-height:65vh;overflow:hidden;border-radius:14px;aspect-ratio:1200/760;background:#152637}img{position:absolute;width:100%;inset:0}figure input{position:absolute;inset:0;width:100%;height:100%;margin:0;cursor:ew-resize;opacity:0}figure:focus-within{outline:2px solid #ffcc69}b{position:absolute;top:12px;background:#071a29c9;border-radius:6px;padding:5px 10px;font:700 11px system-ui;letter-spacing:.1em}#bar{position:absolute;height:100%;border-left:2px solid white;pointer-events:none}#bar:after{position:absolute;top:50%;transform:translate(-50%,-50%);content:'↔';padding:6px 10px;background:#fff;color:#13283c;border-radius:50%;font-weight:800}p{color:#bed0df;margin:12px auto 22px;text-align:center}section{border:1px solid #ffffff26;border-radius:15px;padding:20px;background:#122535}svg{display:block;width:100%;height:66px}#mile{display:block;accent-color:#ffcf6a;width:100%;margin:0}#coords,footer{color:#acc2d4;font-size:13px}#place{font-size:20px;font-weight:700}footer{margin-top:14px}a:hover,button:hover{border-color:#ffd489}
#witness{margin-top:18px;display:flex;gap:20px;align-items:center;flex-wrap:wrap;border-top:1px solid #ffffff24;padding-top:18px}#aerial{width:202px;height:202px;position:relative;background:#213f50;border-radius:10px;overflow:hidden}#aerial svg{height:100%}#aerial small{position:absolute;right:7px;top:7px;text-shadow:0 0 3px black;color:white}#context{flex:1 1 240px}#nearby,#reviewCount{color:#acc2d4;margin:4px 0 14px}#road{font-weight:700;font-size:17px}#context select{background:#0b151e;color:white;padding:10px;border-radius:7px}#context .row{justify-content:flex-start}
#aerial canvas,#aerial svg{position:absolute;inset:0;width:100%;height:100%}
#tune{display:flex;gap:10px;flex-wrap:wrap;align-items:flex-end;margin:12px 0}
#tune label{display:grid;gap:4px;color:#acc2d4;font-size:12px}
#tune input,#deck{font:600 14px system-ui;color:white;background:#0b151e;border-radius:8px;padding:9px;border:1px solid #587485;width:126px}
#deck{width:100%;max-width:300px}
#local{margin-top:18px;padding-top:20px;border-top:1px solid #ffffff27}
#cards{margin-top:15px;display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,320px),1fr));gap:16px}
#cards article{background:#0a1824;border-radius:12px;overflow:hidden;min-width:0}
#cards img{position:static;display:block;width:100%;object-fit:contain;height:clamp(200px,24vw,300px);background:#08131c}
#cards article div{padding:15px}
#cards strong{display:block;font-size:19px;margin:6px 0}
#cards p{margin:4px 0 10px;text-align:left}
#cards a{border:none;border-radius:0;background:none;padding:0;text-decoration:underline;text-underline-offset:3px;color:#a2dcd4}
#cards .meta{font-size:13px;color:#9fb7c8}
#cards button{margin-top:10px}
#localLabel{color:#bed0df;margin:7px 0}
#reviewCount{margin-top:8px;margin-bottom:0}
#course{fill:#ffd489}
#upload{font-size:13px;display:flex;gap:8px;flex-wrap:wrap;align-items:center;color:#dfedff}
#upload input{max-width:100%}
#upload input::file-selector-button{font:600 13px system-ui;color:#e1f8f4;background:#20534f;padding:8px 13px;border:0;border-radius:18px;cursor:pointer}
#localLabel{font-size:14px}
#cards button{margin-right:8px}
#drive{white-space:nowrap}
h1{margin-top:0.25em}
#local{scroll-margin-top:12px}
#context,#place,.row>div{min-width:0}
#context select{max-width:100%}
@media(max-width:520px){body{padding:15px 10px}section{padding:12px}#aerial{margin:auto}#tune input{width:114px}#fixed{display:inline-block;margin-top:8px}}
</style>
<header><div><small>WANDERLUST　 /　 REALISM LAB</small><h1>California, mile by mile</h1></div><small>${cuts.length} FIXED VIEWS　 /　 ${field.media.length} PHOTOS　 /　 452 MILEPOSTS</small></header>
<nav aria-label="Comparison locations"></nav>
<figure><img id="after" alt="Updated game scene"><img id="before" alt="Earlier build at the same coordinates"><b style="left:12px">BEFORE</b><b style="right:12px">AFTER</b><div id="bar"></div><input aria-label="Compare scenes" type="range" id="compare" min="0" max="100" value="40"></figure>
<p><span id="note"></span>　<a id="fixed">Drive this stretch</a></p>
<section><div class="row"><div><small>NORTHBOUND　 /　 GAME ROAD PROFILE</small><div id="place"></div><div id="coords"></div></div><div class="row"><a id="earth" target="_blank" rel="noopener">Google Earth</a><a id="map" target="_blank" rel="noopener">Check map</a><a id="drive">Drive from here</a></div></div>
<svg viewBox="0 0 451 46" preserveAspectRatio="none"><polygon points="0,46 ${graph} 451,46" fill="#56ad9a99"/><polyline points="${graph}" fill="none" stroke="#7dd0c0" stroke-width="1"/><line id="cursor" y1="0" y2="46" stroke="#ffd489" stroke-width="1.3"/></svg>
<input id="mile" type="range" aria-label="Game mile from Santa Monica" min="0" max="451" value="313"><div class="row"><span>Santa Monica</span><span>San Francisco</span></div>
<div id="tune"><label>Route miles<input type="number" min="0" step="any" id="fraction"></label><label>Route metres<input type="number" min="0" max="${field.length}" step="any" id="station"></label><label>View bearing °<input id="bearing" type="number" step="any"></label><button id="align">Face road</button><a id="share">Link to position</a></div>
<div id="witness">
<div id="aerial" role="img" aria-label="USGS aerial photograph centred on route position, north up"><canvas width="242" height="242" id="crop"></canvas>
<svg viewBox="0 0 112 112"><polyline id="path" fill="none" stroke="#ffd882" stroke-width="1" opacity=".85"/><path id="course" d="M56,50 L60,60 L56,58 L52,60 Z" fill="#fff" stroke="#172f47" stroke-width=".9"/><circle id="cameraTag" cx="56" cy="56" r="2.5" fill="#43ffdd" stroke="#0b151e" stroke-width="1" visibility="hidden"/></svg><small>↑ N</small></div>
<div id="context"><small>USGS AERIAL　 /　 1.28 KM ACROSS</small><div id="road"></div><div id="nearby"></div><div class="row"><a id="street" target="_blank" rel="noopener">Check street view</a><select id="audit" aria-label="My review for this mile"><option value="">Awaiting review</option><option>Road mismatch</option><option>Landscape mismatch</option><option>Structures mismatch</option><option>No street coverage</option><option>Reviewed</option></select><button id="export">Export log</button></div><div id="reviewCount"></div></div>
</div><div id="local">
<div class="row"><small>ON LOCATION　 /　 PHOTO REFERENCES</small><select id="deck" aria-label="Explore photo locations"></select></div>
<div id="localLabel"></div>
<label id="upload">Compare a local game capture <input type="file" id="frame" accept="image/png,image/jpeg,image/webp"></label>
<div id="cards"></div></div></section>
<footer>Drag across the game views to compare builds. The lower slider selects a start mile independently. The road profile includes level pads at stops. Coordinates are estimates in the game’s route frame. The arrow shows the requested viewing direction. Reviews apply to the whole mile containing the cursor. Google Earth and Street View open externally. Historic and regional photographs are comparison material and can face a different direction from the game. External street imagery may be unavailable or offset. Road names are estimates matched to © OpenStreetMap contributors via OpenFreeMap. USGS The National Map imagery.</footer>
<script>
const field=${JSON.stringify(field)}; const views=${JSON.stringify(cuts)},route=${JSON.stringify(stations)},get=id=>document.getElementById(id)
const clip=()=>{let p=get('compare').value+'%';get('before').style.clipPath='inset(0 calc(100% - '+p+') 0 0)';get('bar').style.left=p}
const logKey='wanderlust/pacific/road-review/1'
let log={},saved=true
try { log=JSON.parse(localStorage.getItem(logKey))||{} } catch {saved=false}
function progress(){
  get('reviewCount').textContent=Object.keys(log).length+' / '+route.length+' miles logged · '+(saved?'Saved in this browser':'Session only')
}
get('audit').onchange=e=>{
 const i=get('mile').value
 if(e.target.value)log[i]=e.target.value
 else delete log[i]
 try {localStorage.setItem(logKey, JSON.stringify(log))} catch {saved=false}
 progress()
}
get('export').onclick=()=>{
 const a=document.createElement('a')
 a.href=URL.createObjectURL(new Blob([JSON.stringify(route.map(([mile,s,lat,lon,section,height,{heading}])=>({mile,s,lat,lon,section,height,heading,status:log[mile]||'Awaiting review'})),null,2)],{type:'application/json'}))
 a.download='Wanderlust-mile-review.json'
 a.click()
 setTimeout(()=>URL.revokeObjectURL(a.href),10000)
}
const unit=1609.344
const tiles=new Map(field.cells.map((c,i)=>[c.join(','),i]))
const sheet=new Image()
const canvas=get('crop'), ctx=canvas.getContext('2d')
let current=0, bearing=0, selected
function point(s){
 const pts=field.points
 let l=0,h=pts.length-1
 while(h-l>1){const j=(l+h)>>1;if(pts[j][2]<=s)l=j;else h=j}
 const a=pts[l],b=pts[h],t=(s-a[2])/(b[2]-a[2])
 return a.map((v,i)=>v+t*(b[i]-v))
}
function paint(){
 if(!sheet.naturalWidth)return
 const [x,z]=point(current),size=field.size,n=field.colourSamples,pix=canvas.width/1280
 const left=x-640,top=z-640
 ctx.clearRect(0,0,canvas.width,canvas.height)
 for(let a=Math.floor(left/size);a<=(x+640)/size;a++)for(let b=Math.floor(top/size);b<=(z+640)/size;b++){
  const i=tiles.get(a+','+b)
  if(i==null)continue
  const px=Math.round((a*size-left)*pix),py=Math.round((b*size-top)*pix)
  ctx.drawImage(sheet,i%field.columns*(n+1)+.5,Math.floor(i/field.columns)*(n+1)+.5,n,n,px,py,121,121)
 }
}
sheet.onload=paint;sheet.src=field.aerial
function link(url,label){
 const a=document.createElement('a')
 a.href=url;a.textContent=label;a.target='_blank';a.rel='noopener noreferrer'
 return a
}
function photoCard(v){
 const card=document.createElement('article')
 const img=new Image();img.src=v.src;img.alt=v.title;card.append(img)
 const body=document.createElement('div');card.append(body)
 const add=(tag,text,cls='')=>{const el=document.createElement(tag);el.textContent=text;el.className=cls;body.append(el);return el}
 add('small',v.kind.toUpperCase()+'  /  '+(v.gps?'CAMERA TAG':'PLACE ONLY'))
 add('strong',v.title)
 add('p',v.caption)
 const distance=Math.abs(current-v.s)
 const about=add('p','Mile '+(v.s/unit).toFixed(2)+' · '+(distance/1000).toFixed(2)+' km along the route to '+(v.gps?'the nearest road point. ':'the area anchor. '),'meta')
 if(v.gps)about.append(link('https://www.openstreetmap.org/?mlat='+v.gps[0]+'&mlon='+v.gps[1]+'#map=16/'+v.gps.join('/'),'Reported camera site'),' · '+v.offset+' m from route')
 const credit=add('p',v.author+' · ','meta')
 const cc=v.license.match(/^CC (BY(?:-SA)?) ([0-9.]+)$/)
 const url=cc?'https://creativecommons.org/licenses/'+cc[1].toLowerCase()+'/'+cc[2]+'/':v.license==='CC0'?'https://creativecommons.org/publicdomain/zero/1.0/':null
 credit.append(url?link(url,v.license):v.license,' · ',link(v.file,'Original'),' · resized WebP')
 if(distance>1)add('button','Go to route anchor').onclick=()=>locationAt(v.s,null,v)
 return card
}
const deck=get('deck')
deck.add(new Option('Jump to a photographed place…',''))
for(const v of field.media)deck.add(new Option((v.s/unit).toFixed(1)+' mi · '+v.title,v.id))
deck.onchange=()=>{const v=field.media.find(v=>v.id===deck.value);if(v)locationAt(v.s,null,v)}
let localFrame
function dropFrame(){
 if(localFrame)URL.revokeObjectURL(localFrame)
 localFrame=null
 get('frame').value=''
}
get('frame').onchange=e=>{
 const file=e.target.files[0]
 if(localFrame)URL.revokeObjectURL(localFrame)
 localFrame=file?URL.createObjectURL(file):null
 photos()
}
function photos(){
 const ordered=field.media.slice().sort((a,b)=>Math.abs(a.s-current)-Math.abs(b.s-current))
 const pool=ordered.filter(v=>Math.abs(v.s-current)<=v.radius)
 if(pool.includes(selected))pool.unshift(...pool.splice(pool.indexOf(selected),1))
 deck.value=pool[0]?.id||''
 const mark=get('cameraTag')
 mark.setAttribute('visibility','hidden')
 const [,,,lat,lon]=point(current)
 const gps=pool[0]?.gps
 let marked=false
 if(gps){
   const dx=(gps[1]-lon)*111320*Math.cos(lat*Math.PI/180)
   const dz=(lat-gps[0])*110980
   if(Math.max(Math.abs(dx),Math.abs(dz))<620){
     mark.setAttribute('cx',56+112*dx/1280)
     mark.setAttribute('cy',56+112*dz/1280)
     mark.setAttribute('visibility','visible')
     marked=true
   }
 }
 const cards=get('cards')
 cards.replaceChildren()
 get('localLabel').textContent=pool.length?'Place context only. Camera tags use published coordinates. A place-only record has no verified camera location.':'No local reference here. The closest photograph is '+(Math.abs(current-ordered[0].s)/1000).toFixed(1)+' km away along the drive.'
 if(marked)get('localLabel').textContent+=' The mint dot marks the first photo’s reported camera position.'
 if(localFrame){
  const card=document.createElement('article'),img=new Image(),body=document.createElement('div')
  img.src=localFrame;img.alt='Local comparison frame'
  body.innerHTML='<small>GAME  /  LOCAL CAPTURE</small><strong></strong><p>Saved only in this tab. Moving to another position clears the image.</p><button>Remove capture</button>'
  body.querySelector('strong').textContent=get('frame').files[0]?.name || 'View from your drive'
  body.querySelector('button').onclick=()=>{dropFrame();photos()}
  img.onerror=()=>{body.querySelector('p').textContent='Could not load this file. Try PNG, JPEG or WebP.'}
  card.append(img,body);cards.append(card)
 }
 if(!pool.length){
  const next=document.createElement('button')
  next.textContent='Go to '+ordered[0].title
  next.onclick=()=>locationAt(ordered[0].s,null,ordered[0]);cards.append(next)
  return
 }
 const near=views.filter(v=>Math.abs(v.s-current)<1)
 if(near.length&&!localFrame) {
  const card=document.createElement('article'),img=new Image(),body=document.createElement('div')
  img.src=near[0].after;img.alt=near[0].name+' in game'
  body.innerHTML='<small>GAME  /  FIXED CAMERA</small><strong>'+near[0].name+'</strong><p>'+near[0].note+'</p>'
  card.append(img,body);cards.append(card)
 }
 for(const v of pool)cards.append(photoCard(v))
}
function locationAt(s,angle=null,focus=null){
 if(s!==current)dropFrame()
 current=Math.min(field.length,Math.max(0,s));selected=focus
 const m=current/unit,i=Math.floor(m+1e-10)
 const [x,z,,lat,lon]=point(current)
 const [u,v]=point(Math.min(field.length,current+18)),[a,b]=point(Math.min(current,field.length-18))
 const direction=(360+Math.atan2(u-a,b-v)*180/Math.PI)%360
 bearing=angle===null?direction:((angle%360)+360)%360
 const label=Number(bearing.toFixed(angle===null?2:6))%360
 const name=field.chapters.findLast(row=>row[0]<=current)[1]
 const [,kind,ref,road]=field.spans.findLast(row=>row[0]<=current)
 const h=current/25,j=Math.floor(h),height=Math.round((field.grade[j]+(field.grade[j+1]-field.grade[j])*(h-j))/10)
 const line=[]
 for(let d=-1050;d<=1050;d+=15){
  const [px,pz]=point(Math.max(0,Math.min(field.length,current+d)))
  line.push((56+(px-x)*112/1280).toFixed(2)+','+(56+(pz-z)*112/1280).toFixed(2))
 }
 get('path').setAttribute('points',line.join(' '))
 get('course').setAttribute('transform','rotate('+label+' 56 56)')
 get('road').textContent=(road||kind||'Unmatched alignment')+' · Road '+direction.toFixed(1)+'° · View '+label+'°'
 const landmarks=route[i][6].landmarks
 get('nearby').textContent=landmarks.length?'Mapped in this mile · '+landmarks.join(' · '):'No named settlements or crossings in this mile'
 const coords=lat.toFixed(6)+','+lon.toFixed(6)
 get('street').href='https://www.google.com/maps/@?api=1&map_action=pano&viewpoint='+coords+'&heading='+label+'&pitch=0&fov=60'
 get('earth').href='https://earth.google.com/web/@'+coords+',0a,650d,60y,'+label+'h,55t,0r'
 get('map').href='https://www.openstreetmap.org/#map=16/'+coords.replace(',','/')
 get('share').href='?station='+Number(current.toFixed(4))+'&heading='+label
 get('audit').value=log[i]||''
 get('place').textContent='Mile '+Number(m.toFixed(4))+' · '+name
 get('coords').textContent=lat.toFixed(6)+'° N　'+Math.abs(lon).toFixed(6)+'° W　 /　 '+height+' m in game'
 get('fraction').value=Number(m.toFixed(7));get('station').value=Number(current.toFixed(4));get('bearing').value=label
 get('cursor').setAttribute('x1',Math.min(451,m));get('cursor').setAttribute('x2',Math.min(451,m))
 get('mile').value=i;get('drive').href='./?mile='+(Math.abs(i-m)<1e-10?i:Number(m.toFixed(9)))
 paint();photos();progress()
}
get('station').onchange=e=>locationAt(+e.target.value)
get('fraction').onchange=e=>locationAt(+e.target.value*unit)
get('bearing').onchange=e=>locationAt(current,+e.target.value,selected)
get('align').onclick=()=>locationAt(current,null,selected)
function show(v){
 get('fixed').href='./?mile='+(v.s/1609.344).toFixed(5)+(v.id==='northRim'?'&hour=19.067':v.id==='arcBluff'?'&hour=12.55':'')
 get('before').src=v.before;get('after').src=v.after;get('note').textContent=v.note
 document.querySelectorAll('nav button').forEach(b=>b.setAttribute('aria-pressed',b.textContent===v.name))
 locationAt(v.s)
}
for(const v of views){const b=document.createElement('button');b.textContent=v.name;b.onclick=()=>show(v);document.querySelector('nav').append(b)}
get('mile').oninput=e=>locationAt(+e.target.value*unit)
get('compare').oninput=clip;clip()
const q=new URLSearchParams(location.search)
function query(k){return q.get(k)?.trim()&&Number.isFinite(+q.get(k))?+q.get(k):null}
const requested=query('station')??(query('mile')===null?null:query('mile')*unit)
show(requested===null?views[0]:views.reduce((a,b)=>Math.abs(a.s-requested)<Math.abs(b.s-requested)?a:b))
if(requested!==null){locationAt(requested,query('heading'));document.querySelector('section').scrollIntoView()}
if(/^#view-[0-9-]+$/.test(location.hash)&&'BroadcastChannel' in window){
 const channel=new BroadcastChannel('wanderlust-'+location.hash.slice(1))
 history.replaceState(null,'',location.pathname+location.search)
 const from=current
 const timer=setTimeout(()=>channel.close(),45000)
 channel.onmessage=({data})=>{
   clearTimeout(timer)
   channel.close()
   if(current!==from||localFrame||!(data instanceof Blob)||data.type!=='image/jpeg')return
   localFrame=URL.createObjectURL(data)
   photos()
 }
 channel.postMessage('ready')
}
</script></html>`
writeFileSync('dist/coast.html', html)
