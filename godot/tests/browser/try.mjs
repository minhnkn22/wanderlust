// node godot/tests/browser/try.mjs PAGE OUT [seconds]: opens the browser build in Chrome, tells what it says and how fast it draws, and takes a picture.
//   VIEWS="s,off,up,s,off,up;..." [HOUR=17]  pictures from those places instead, for a build with --beside views.gd
//   FRESH=1  with nothing kept from the last time    BROWSER=webkit  the engine of Safari    LINE=2.5,160  megabytes a second and a way there and back in ms
import { createServer } from 'node:http'
import { mkdirSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { chromium, webkit } from 'playwright'
const [page_, out, secs = '15'] = process.argv.slice(2)
const { handler } = await import(pathToFileURL(join(process.env.ATUM ?? '../anka-world', 'tools/play/web/serve.mjs')))
const { VIEWS, HOUR, FRESH, BROWSER, LINE } = process.env
const server = createServer(handler(page_)).listen(8765, '127.0.0.1')
await new Promise((k) => server.once('listening', k))
const kept = FRESH ? mkdtempSync(join(tmpdir(), 'try-')) : join(out, `kept-${BROWSER ?? 'chrome'}`)
mkdirSync(out, { recursive: true })
const size = { viewport: { width: 1280, height: 720 } }
const context = BROWSER === 'webkit' ? await webkit.launchPersistentContext(kept, size) : await chromium.launchPersistentContext(kept, { ...size, channel: 'chrome', headless: true, args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'] })
const page = context.pages()[0] ?? await context.newPage()
if (LINE) {
  const [speed, latency] = LINE.split(',').map(Number)
  await (await context.newCDPSession(page)).send('Network.emulateNetworkConditions', { offline: false, latency, downloadThroughput: speed * 1e6, uploadThroughput: 1e6 })
}
const said = new Map(), t0 = Date.now(), at = () => ((Date.now() - t0) / 1000).toFixed(0) + ' s'
let shot = Promise.resolve(), done = false, bytes = 0
page.on('console', (m) => {
  const k = m.text().slice(0, 300)
  said.set(k, (said.get(k) ?? 0) + 1)
  const view = k.match(/^VIEW (\S+)/)
  if (view) shot = page.screenshot({ path: join(out, view[1] + '.png') }).catch((e) => console.log(String(e).slice(0, 200)))
  if (k.includes('VIEWS OK')) done = true
})
page.on('pageerror', (e) => said.set('PAGE ERROR ' + String(e).slice(0, 400), 1))
page.on('crash', () => { said.set('CRASHED', 1); done = true })
page.on('response', (r) => { bytes += Number(r.headers()['content-length'] ?? 0) * (r.status() === 200) })
await page.addInitScript(() => { window.frames_ = []; let last = 0; const step = (t) => { if (last) frames_.push(t - last); last = t; requestAnimationFrame(step) }; requestAnimationFrame(step) })
if (VIEWS) await page.route('http://127.0.0.1:8765/', async (route) => {
  const answer = await route.fetch()
  await route.fulfill({ response: answer, body: (await answer.text()).replace('"args":[]', `"args":${JSON.stringify(['--', '--capture-trial', '--views', VIEWS, ...(HOUR ? ['--hour', HOUR] : [])])}`) })
})
await page.goto('http://127.0.0.1:8765/', { waitUntil: 'commit' })
let begun = 0
while (!done && Date.now() - t0 < 85e3 && !(begun && !VIEWS && Date.now() - begun > secs * 1e3)) {
  await new Promise((k) => setTimeout(k, begun ? 5000 : 1000))
  const x = await Promise.race([page.evaluate(() => { const f = frames_.splice(0).sort((a, b) => a - b); return { n: f.length, mid: f[f.length >> 1], p95: f[Math.floor(f.length * 0.95)], max: f.at(-1), heap: Math.round((performance.memory?.totalJSHeapSize ?? 0) / 1e6), away: !document.getElementById('status') } }), new Promise((k) => setTimeout(k, 20000, {}))]).catch((e) => ({ why: String(e).slice(0, 100) }))
  if (!begun && x.away) { begun = Date.now(); console.log(at(), `the game is there, ${(bytes / 1e6).toFixed(0)} MB`) }
  else if (begun && x.n) console.log(at(), `${x.n} frames: middle ${x.mid.toFixed(0)} ms, 95 of 100 within ${x.p95.toFixed(0)}, longest ${x.max.toFixed(0)}; ${x.heap} MB kept, ${(bytes / 1e6).toFixed(0)} MB come`)
}
await shot
if (!VIEWS) await page.screenshot({ path: join(out, 'end.png') }).catch((e) => console.log('no picture', String(e).slice(0, 100)))
for (const [k, n] of [...said].slice(0, 40)) console.log(n, k)
console.log('renderer', JSON.stringify(await page.evaluate(() => window.atumRenderer).catch(() => null)))
await context.close()
if (FRESH) rmSync(kept, { recursive: true, force: true })
server.close()
process.exit(0)
