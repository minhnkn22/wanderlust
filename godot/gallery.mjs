// Build a standalone comparison from actual framebuffer captures. The game
// never reads these images. The browser and native cameras share a pose.
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
const asImage = (file) =>
  'data:image/webp;base64,' + readFileSync(file).toString('base64')
const original = (id) =>
  asImage(
    id.startsWith('15444')
      ? 'records/runs/malibu/roadside/after/' + id + '.webp'
      : 'records/runs/malibu-shore/after/' + id + '.webp',
  )
const scenes = [
  ['15444-14-normal-driver', 'Driver’s seat'],
  ['15444-14-normal-walk', 'Café entrance'],
  ['15444-21-normal-walk', 'After dark'],
  ['carbon', 'Carbon Beach'],
  ['pier', 'Pier rail'],
  ['15444-21-normal-driver', 'Night drive'],
]
const baseline = process.argv[4] || 'records/runs/engines/visual-parity/baseline'
const nativePass = process.argv.includes('--native')
if (nativePass)
  scenes.unshift(['rain', 'Wet highway'], ['front', 'Golden hour'], ['coast', 'Coast road'], ['bench', 'Pier bench'])
const images = scenes.map(([id, title]) => ({
  title,
  before: nativePass ? null : original(id),
  previous: asImage(join(baseline, id + '.webp')),
  after: asImage(join(process.argv[2], id + '.webp')),
}))
const html = `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Malibu One · Native comparison</title>
<style>
html{color-scheme:light dark}body{font:14px/1.45 var(--font-sans,system-ui);margin:0 auto;max-width:1280px}
nav{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:10px}select,button{font:inherit;border:1px solid color-mix(in srgb,currentColor 22%,transparent);padding:5px 11px;border-radius:30px;background:transparent;color:inherit;cursor:pointer}button[aria-pressed=true]{background:#12605e;color:white;border-color:transparent}figure{position:relative;aspect-ratio:16/9;margin:0;border-radius:9px;overflow:hidden;background:#182528}img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}#web{clip-path:inset(0 50% 0 0)}#edge{position:absolute;top:0;bottom:0;left:50%;width:2px;background:#fff;box-shadow:0 0 4px #0006}label{display:flex;gap:10px;align-items:center;margin:12px 0}input{flex:1;min-width:40px;accent-color:#388b85}small{display:block;opacity:.82}
</style>
<nav aria-label="Choose a view"></nav>
<figure><img id="native" alt="Native Godot rendering"><img id="web" alt="Three.js rendering"><div id="edge"></div></figure>
<label><select aria-label="Left reference">${nativePass ? '' : '<option value="before">Three.js</option>'}<option value="previous">Previous Godot</option></select><input aria-label="Comparison divider" type="range" value="50" min="0" max="100">Current Godot</label>
<small>Move the divider right for the selected reference or left for Godot. Camera position, aim and field of view match. Actors, wave phase, display resolution and lighting can differ.</small>
<script>
const shots=${JSON.stringify(images)}
const nav=document.querySelector('nav'), slider=document.querySelector('input')
const reference=document.querySelector('select')
let active=0
reference.onchange=()=>choose(active)
function choose(index){
 active=index
 document.getElementById('web').src=shots[index][reference.value]
 document.getElementById('web').alt=reference.selectedOptions[0].text+' · '+shots[index].title
 document.getElementById('native').src=shots[index].after
 Array.from(nav.children).forEach((button,i)=>button.setAttribute('aria-pressed',i===index))
}
shots.forEach(({title},i)=>{const b=document.createElement('button');b.textContent=title;b.onclick=()=>choose(i);nav.append(b)})
slider.oninput=()=>{document.getElementById('edge').style.left=slider.value+'%';document.getElementById('web').style.clipPath='inset(0 '+(100-slider.value)+'% 0 0)'}
choose(0)
slider.oninput()
</script></html>`
writeFileSync(process.argv[3], html)
