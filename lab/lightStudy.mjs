// Run node lab/lightStudy.mjs from the game root. These are the two dated
// capture sets from the work session. Supply remapped folders in the same
// order to reproduce the page elsewhere. See driverLight.mjs and north.mjs.
import { execFileSync } from 'node:child_process'
import { writeFileSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
const [
  a = '/tmp/wl-dawn-a',
  b = '/tmp/wl-dawn-b',
  c = '/tmp/monterey-test',
  d = '/tmp/monterey-fixed',
  lamp = '/tmp/sky-lamp-proof.png',
  dest = '/workspace/Wanderlust-light-study.html',
] = process.argv.slice(2)
const passes = [
  [a, b, 'png', 'Landscape'],
  [c, d, 'png', 'Terrain fix'],
  ['lab/vehicles/lightBefore', 'lab/vehicles/light', 'jpg', 'Cabin'],
]
const frames = [
  [
    0,
    'surDusk',
    'Big Sur',
    'Last light',
    477681,
    17.24,
    'Follow the sun’s reflection through the bend. The brightest streak shifts from the guardrail toward the road ahead.',
  ],
  [
    0,
    'field',
    'Monterey Bay',
    'Field rows',
    563054,
    16.1,
    'Look beyond the wire fence. Individual crop rows run across the parcel, with gaps exposing soil at the field edge.',
  ],
  [
    0,
    'grove',
    'Gaviota Coast',
    'Orchard',
    158915,
    14.25,
    'The far slope carries rows of trees. The verge shifts from bright green to a patchwork of straw, soil and low scrub.',
  ],
  [
    0,
    'vine',
    'San Luis Obispo',
    'Vineyard',
    327969,
    15.8,
    'Small planted rows converge between the fence and the foothills. The planting pattern is an estimate inside a mapped parcel.',
  ],
  [
    1,
    'northBluff',
    'Garrapata',
    'Ocean reveal',
    506600,
    19.067,
    'The local survey dipped toward sea level, hiding the ocean behind a false rise. Blending the two elevation profiles brings the Pacific back into view.',
  ],
  [
    1,
    'northRim',
    'Garrapata',
    'Bluff edge',
    506200,
    19.067,
    'Compare the headland beyond the guardrail and the band of water to its right, 400 metres south of the previous view.',
  ],
  [
    2,
    'beach',
    'Malibu',
    'Through glass',
    16120,
    16.62,
    'Watch the sunlight catch the windshield pillar and the driver’s knuckles. The sky and the cabin lighting both changed between these frames.',
  ],
  [
    2,
    'night',
    'Western Malibu',
    'After dark',
    44112,
    20.1,
    'Trace the warm strip across the passenger door and its faint reflection in the glass. Compare the dashboard map and the ridge outside.',
  ],
]
function binary(file, thumb = false) {
  const preserve = file.endsWith('.jpg') && !thumb
  const bytes = preserve
    ? readFileSync(file)
    : execFileSync('convert', [
        file,
        ...(thumb
          ? ['-thumbnail', '152x98^', '-gravity', 'center', '-extent', '152x98']
          : []),
        '-strip',
        '-quality',
        thumb ? '85' : '93',
        'webp:-',
      ])
  return (
    'data:image/' +
    (preserve ? 'jpeg' : 'webp') +
    ';base64,' +
    bytes.toString('base64')
  )
}
const size = (f) =>
  execFileSync('identify', ['-format', '%w / %h', f], { encoding: 'utf8' })
const pairs = frames.map(([pass, id, title, name, station, hour, copy]) => {
  const [before, after, ext, group] = passes[pass]
  const paths = [before, after].map((p) => join(p, id + '.' + ext))
  const ratio = size(paths[0])
  assert.equal(ratio, size(paths[1]))
  const stamp = new Date(Math.round(hour * 60) * 60000)
    .toISOString()
    .slice(11, 16)
  return {
    id,
    title,
    name,
    group,
    stamp,
    where: station.toLocaleString('en-US') + ' m',
    copy,
    ratio,
    thumb: binary(paths[1], true),
    a: binary(paths[0]),
    b: binary(paths[1]),
  }
})
const html = `<!doctype html><html lang="en">
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Wanderlust · Light along the coast</title>
<style>
:root{color-scheme:dark;--paper:#fcf4e8;--muted:#a2b4bc;--accent:#ffc580;--rule:#31414d}
*{box-sizing:border-box}
body{background:#0d1922;color:var(--paper);margin:0;font:15px/1.5 system-ui,sans-serif}
main{width:min(96%,1310px);margin:auto;padding:10px 20px 26px}
header,.row,footer,.key,.control,nav button{display:flex;align-items:center}
header,.row,footer{justify-content:space-between;gap:15px}
header{padding:14px 0;border-bottom:1px solid var(--rule)}
.key{gap:10px;font-weight:850;font-size:15px;letter-spacing:.17em}
small,.meta,header>span{font:600 11px/1.45 ui-monospace,monospace;letter-spacing:.13em;text-transform:uppercase;color:var(--muted)}
small{color:var(--accent)}
h1{font:normal clamp(30px,3.5vw,52px)/1.1 Georgia,serif;margin:0;letter-spacing:-.03em}
.row{padding:22px 0}
button{background:none;color:var(--paper);border:1px solid var(--rule);cursor:pointer;font:inherit}
button:hover,button:focus-visible{border-color:var(--accent)}
.control{gap:10px}
.control button{width:41px;height:41px;border-radius:50%;display:grid;place-items:center}
.control svg{width:20px}
#number{font-variant-numeric:tabular-nums;color:var(--accent);font-size:14px;margin-right:4px}
article{display:grid;grid-template-columns:minmax(0,1fr) 256px;gap:24px;align-items:start}
#stage{position:relative;overflow:hidden;border-radius:12px;isolation:isolate;background:#070e14;touch-action:pan-y;width:100%;aspect-ratio:var(--shape);max-width:calc(71vh * var(--shape));margin-inline:auto}
#stage:focus-within{outline:2px solid var(--accent);outline-offset:4px}
#stage img,#slide{position:absolute;inset:0;width:100%;height:100%;margin:0}
#slide{cursor:ew-resize;opacity:0;touch-action:pan-y}
#stage b{position:absolute;top:14px;padding:5px 9px;border-radius:5px;color:white;background:#07121fbd;letter-spacing:.12em;font-size:10px}
#left{left:14px}#right{right:14px}
#cut{position:absolute;left:var(--split);top:0;bottom:0;width:2px;transform:translateX(-1px);background:#fff;box-shadow:0 0 6px #07121f60;pointer-events:none}
#cut svg{position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);width:44px;filter:drop-shadow(0 2px 3px #17293877)}
#before{clip-path:inset(0 calc(100% - var(--split)) 0 0)}
nav{display:grid;gap:5px}
nav button{padding:7px;gap:12px;border:1px solid transparent;border-radius:9px;text-align:left;line-height:1.25}
nav button[aria-pressed=true]{background:#253640;border-color:#ffbf70}
nav button[aria-pressed=true] span{color:var(--accent)}
nav img{width:76px;aspect-ratio:76/49;border-radius:5px;object-fit:cover}
nav strong{font-weight:650;font-size:14px;display:block}
nav span{font-size:13px;color:var(--muted)}
#caption{padding-top:18px;display:grid;gap:6px}
#caption p{margin:0;max-width:76ch;color:#d0dce0}
#label{color:var(--accent)}
footer{border-top:1px solid var(--rule);margin-top:24px;padding-top:15px;color:var(--muted);font-size:13px;align-items:start}
footer p{margin:0;max-width:74ch}
details{max-width:360px}summary{color:var(--paper);cursor:pointer}
details img{width:104px;float:left;margin:10px 14px 0 0;border-radius:6px}details p{margin-top:10px}
@media(max-width:980px){
article{display:flex;flex-direction:column;gap:16px}article>div{width:100%}
nav{display:flex;overflow-x:auto;width:100%;padding-bottom:7px;scrollbar-color:#475862 transparent;scrollbar-width:thin}
nav button{flex:0 0 auto;padding:5px 10px 5px 5px}
nav img{width:58px}footer{flex-wrap:wrap}#stage{max-width:none}}
@media(max-width:620px){
main{width:100%;padding:0 14px 22px}.key{font-size:12px;letter-spacing:.1em}
header>span{font-size:10px}.row{padding:16px 0}
h1{font-size:27px}.control{gap:5px}.control button{width:34px;height:34px}
#number{display:none}.meta{font-size:10px}.control svg{width:17px}
#stage b{font-size:9px;top:8px}#left{left:8px}#right{right:8px}#cut svg{width:35px}
#caption{padding-top:12px}#caption p{font-size:14px}}
</style>
<main>
<header><div class="key"><svg viewBox="0 0 40 40" width="33" aria-hidden="true"><circle cx="20" cy="20" r="16" stroke="#ffc580" fill="none"/><path d="M2 20H8M32 20H38M20 2V8M20 32V38" stroke="#ffc580" stroke-width="2"/><path d="M30 7L24 23L16 17Z" fill="#ffc580"/><path d="M10 33L24 23L16 17Z" fill="#fff4dd"/></svg>WANDERLUST</div><span>California &nbsp; / &nbsp; Field study</span></header>
<div class="row"><h1>Light along the coast</h1>
<div class="control"><span id="number"></span>
<button aria-label="Previous view" id="prev"><svg viewBox="0 0 24 24"><path d="M20 12H4M11 5L4 12L11 19" stroke="currentColor" stroke-width="2" fill="none"/></svg></button>
<button aria-label="Next view" id="next"><svg viewBox="0 0 24 24"><path d="M4 12H20M13 5L20 12L13 19" stroke="currentColor" stroke-width="2" fill="none"/></svg></button></div></div>
<article>
<div><div id="stage"><img id="after" alt=""><img id="before" alt=""><b id="left">BEFORE</b><b id="right">AFTER</b>
<div id="cut"><svg viewBox="0 0 44 44"><circle cx="22" cy="22" r="21" fill="#fff9ef"/><path d="M18 16L12 22L18 28M26 16L32 22L26 28" stroke="#122134" stroke-linecap="round" stroke-width="2" fill="none"/></svg></div>
<input id="slide" type="range" min="0" max="100" step="1" value="41" aria-label="Reveal earlier build on left" aria-describedby="help"></div>
<div id="caption" aria-live="polite"><div class="meta" id="label"></div><p id="copy"></p></div></div>
<nav aria-label="Matched game views"></nav>
</article>
<footer><p id="help">Drag to compare game captures at the same station, time and camera settings. The two Garrapata views show an intermediate terrain correction.</p>
<details><summary>Streetlamp detail</summary><img src="${binary(lamp)}" alt="Original sky panorama crop of a pole and lamp against a pink sky"><p>The lamp above Big Sur matched this crop of the original sky texture, <code>sky.webp</code>. The landscape now uses clear-horizon panoramas. The lamp is difficult to see in the paired captures.</p></details></footer>
</main>
<script>
const pairs=${JSON.stringify(pairs)},get=id=>document.getElementById(id)
let index=0
const tabs=pairs.map((p,i)=>{
 const button=document.createElement('button')
 button.innerHTML='<img alt=""><div><strong></strong><span></span></div>'
 button.querySelector('img').src=p.thumb
 button.querySelector('strong').textContent=p.title
 button.querySelector('span').textContent=p.name
 button.onclick=()=>choose(i)
 document.querySelector('nav').append(button)
 return button
})
function choose(i){
 index=(i+pairs.length)%pairs.length
 const p=pairs[index]
 get('stage').style.setProperty('--shape',p.ratio)
 get('before').alt=p.title+' · '+p.name+' before'
 get('after').alt=p.title+' · '+p.name+' after'
 get('before').src=p.a;get('after').src=p.b
 get('copy').textContent=p.copy
 get('number').textContent='0'+(index+1)+' / 0'+pairs.length
 get('label').textContent=p.title+'   /   '+p.group+'   ·   '+p.stamp+'   ·   '+p.where
 tabs.forEach((b,n)=>b.setAttribute('aria-pressed',n===index))
 const tab=tabs[index],nav=tab.parentNode
 if(nav.scrollWidth>nav.clientWidth)nav.scrollLeft=tab.offsetLeft-nav.offsetLeft+(tab.offsetWidth-nav.clientWidth)/2
}
function update(){
 const value=get('slide').value
 get('stage').style.setProperty('--split',value+'%')
 get('left').hidden=value<22
 get('right').hidden=value>78
 get('slide').setAttribute('aria-valuetext',value+'% before, '+(100-value)+'% after')
}
get('slide').oninput=update
get('prev').onclick=()=>choose(index-1)
get('next').onclick=()=>choose(index+1)
choose(Math.max(0,pairs.findIndex(p=>p.id===location.hash.slice(1))))
update()
</script></html>`
writeFileSync(dest, html)
console.log(dest, html.length)
