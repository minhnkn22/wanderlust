// Keep the production ledger tied to the same validated pairs as the Lab.
// A frame at a junction is evidence for one shot, never the whole chapter.
import { writeFileSync } from 'node:fs'
import { join, basename, dirname } from 'node:path'
import passage from '../../src/builder/passage.json' with { type: 'json' }
import photos from '../../src/builder/pacificPhotos.json' with { type: 'json' }

const esc = (t) =>
  String(t)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('"', '&quot;')
const miles = (d) => (d / 1609.344).toFixed(1)
export function regionEvidence(chapters, extent, frames) {
  const rows = chapters.map(([s, name, , ref], i) => {
    const end = chapters[i + 1]?.[0] ?? extent
    if (!Number.isFinite(s + end) || s >= end || (!i && s !== 0))
      throw Error('Invalid regional station ' + name)
    return { name, s, end, ref, frames: [] }
  })
  for (const {
    id,
    title,
    view: [kind, at],
    refs,
  } of frames) {
    const station = typeof at === 'number' ? at : kind === 'sm' ? 0 : kind === 'sf' ? extent : NaN
    const row = rows.findLast((r) => station >= r.s)
    if (!row || station > extent) throw Error('Unassigned view ' + id)
    row.frames.push({ id, title, reference: !!Object.keys(refs).length })
  }
  return rows
}
export function writeCoverage(target, frames, extent) {
  const rows = regionEvidence(passage.chapters, extent, frames)
  const withViews = rows.filter((r) => r.frames.length)
  const count = frames.filter((f) => Object.keys(f.refs).length).length
  const lab = basename(target)
  const cells = rows
    .map(({ s, end, name, ref, frames }, index) => {
      const sample = photos[ref]
      const query = '?mile=' + ((s + end) / 3218.688).toFixed(5) + '&hour=16.5'
      return `<article data-empty="${!frames.length}">
    <div><small>${String(index + 1).padStart(2, '0')} &nbsp; / &nbsp; MI ${miles(s)} – ${miles(end)}</small><h2>${esc(name)}</h2>
    <a data-drive href="./Wanderlust.html${query}">Drive midpoint ↗</a> ${sample ? `<a class="photo" href="${esc(sample.file)}">Regional photo ↗</a>` : ''}</div>
    <div class="shots">${frames.length ? frames.map((f) => `<a href="./${lab}#${f.id}">${esc(f.title)}${f.reference ? '<b title="Reference photo attached"> ●</b>' : ''}</a>`).join('') : '<em>Needs a fixed camera comparison</em>'}</div></article>`
    })
    .join('')
  const html = `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>California coverage · Wanderlust</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#0c1924;color:#f3f6f8;font:16px/1.5 system-ui,sans-serif}main{max-width:1140px;margin:auto;padding:30px 5vw 70px}header,section{display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:18px}header{margin-bottom:60px}strong{font-weight:950;font-size:21px;font-style:italic;letter-spacing:-.05em}h1{font:550 clamp(40px,6vw,74px)/1.02 system-ui;letter-spacing:-.06em;margin:10px 0 14px}h2{font-size:21px;letter-spacing:-.035em;margin:.15em 0}p{max-width:725px;color:#bfccd3}small{letter-spacing:.09em;font-size:12px;color:#8dafc5;font-weight:650}a{color:#ffd876;text-decoration:none;font-size:14px;font-weight:600}a:hover{text-decoration:underline}section{padding:24px 0}label{cursor:pointer;display:flex;align-items:center;gap:8px}input{width:19px;height:19px;accent-color:#ffd876}article{border-top:1px solid #2a3b48;padding:21px 0;display:grid;grid-template-columns:minmax(220px,32%) 1fr;gap:16px}.shots{display:flex;flex-wrap:wrap;align-content:center;gap:8px}.shots a{padding:5px 11px;border:1px solid #394b56;border-radius:7px;color:white;font-weight:500}.shots a:hover{background:#1c3440}.photo{margin-left:10px;color:#99dfd1}b{color:#73dac3}em{color:#95acbb;font-size:14px}main:has(:checked) [data-empty=false]{display:none}@media(max-width:660px){article{grid-template-columns:1fr}section{margin-top:14px}}
</style>
<main><header><strong>WANDERLUST</strong><a href="./${lab}">Open Realism Lab ↗</a></header>
<small>CALIFORNIA &nbsp; / &nbsp; ${miles(extent)} MI</small><h1>Where we’ve looked</h1>
<p>Each link below compares two game builds from the same camera. A <b>●</b> marks a view with reference photography. Regional photos are broader context. Side trips are filed under their highway exit.</p>
<p>A view covers one angle. To sign off a region, check its location against source imagery, test the drive and walks both ways, reload a save, and verify performance on a laptop.</p>
<section><div>${withViews.length} of ${rows.length} regions sampled &nbsp; · &nbsp; ${frames.length} pairs &nbsp; · &nbsp; ${count} with references</div><label><input type="checkbox"> Show gaps only (${rows.length - withViews.length})</label></section>
${cells}</main><script>if(location.protocol!=='file:')for(const a of document.querySelectorAll('[data-drive]'))a.href='./'+a.search</script></html>`
  writeFileSync(join(dirname(target), 'coverage.html'), html)
  writeFileSync(
    join(dirname(target), 'coverage.json'),
    JSON.stringify(rows, null, 2),
  )
  console.log(
    withViews.length,
    'regions sampled,',
    rows.length - withViews.length,
    'without matched views,',
    count,
    'views with photo references',
  )
}
