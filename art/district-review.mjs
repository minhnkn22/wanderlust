// node art/district-review.mjs dist/blocks dist/districts.html
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const [, , dir, output] = process.argv
const read = (p) => JSON.parse(readFileSync(p, 'utf8'))
const specs = 'src/builder/districts'
const views = readdirSync(specs)
  .filter((file) => file.endsWith('.json'))
  .map((file) => read(specs + '/' + file))
  .filter((d) => readdirSync(dir).includes(d.id + 'Street.png'))
assert(views.length)
const html = views
  .map((d, i) => {
    const prefix = dir + '/' + d.id + 'Street'
    const stats = read(prefix + '.json')
    assert.equal(stats.err, 0)
    const snapshot = readFileSync(prefix + '.png').toString('base64')
    const cafe = d.lots.find((v) => v.kind === 'cafe') || d.lots[0]
    return `<section id="view-${i}" ${i ? 'hidden' : ''}>
 <img width="1152" height="648" alt="${cafe.name} on ${d.road}" src="data:image/png;base64,${snapshot}">
 <footer><div><h2>${cafe.name}</h2>${d.road} &nbsp; / &nbsp; ${d.style}</div>
 <p>${stats.calls} draw calls &nbsp; · &nbsp; ${stats.triangles.toLocaleString('en-US')} triangles</p>
 <a href="./?district=${d.id}" hidden>Walk here ↗</a></footer></section>`
  })
  .join('')
writeFileSync(
  output,
  `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Coastline · Three streets</title>
<style>
*{box-sizing:border-box}body{font:15px system-ui,sans-serif;margin:0 auto;color:#233541;background:#f6f4ed;max-width:1240px;padding:3vh 4vw}
header,nav,footer{display:flex;align-items:center;gap:1rem;flex-wrap:wrap;justify-content:space-between}nav{gap:5px}h1{font:clamp(30px,3.8vw,48px) Georgia;margin:6px 0 0}h2{font:29px Georgia;margin:.4em 0 .1em}small{font-weight:750;letter-spacing:.12em;color:#34675a}
button,a{font:inherit;border:1px solid #bbc6bf;border-radius:40px;padding:.55em .85em;color:inherit;text-decoration:none;cursor:pointer;background:transparent}
button[aria-pressed=true],a{background:#123d36;color:#fff;border-color:#123d36}button:hover{border-color:#123d36}
img{display:block;width:100%;height:auto;margin:22px auto 0;border-radius:5px}footer{font-size:14px}p{color:#5d6866;margin-left:auto}
@media(max-width:800px){p{margin:0}body{font-size:13px}}
</style>
<header><div><small>COASTLINE &nbsp; / &nbsp; REALISM LAB</small><h1>One kit, three streets</h1></div><nav>${views.map((d, i) => `<button aria-controls="view-${i}" aria-pressed="${!i}">${d.name}</button>`).join('')}</nav></header>
${html}
<script>
const tabs=[...document.querySelectorAll('button')]
tabs.forEach((tab,i)=>tab.onclick=()=>tabs.forEach((t,j)=>{
  document.getElementById('view-'+j).hidden=i!==j
  t.setAttribute('aria-pressed',i===j)
}))
if(location.protocol.startsWith('http'))document.querySelectorAll('a').forEach(a=>a.hidden=false)
</script></html>`,
)
