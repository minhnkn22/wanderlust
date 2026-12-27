// node try.mjs NAME [seconds] [--safari]: opens the web build in a real browser, tells what it says and how fast it draws
import { createServer } from 'node:http'
import { createReadStream, statSync } from 'node:fs'
import { createRequire } from 'node:module'
const { chromium, webkit } = createRequire(process.env.HOME + '/wanderlust/package.json')('playwright')
const [name, secs = '60'] = process.argv.slice(2), root = new URL('./out/', import.meta.url).pathname
const types = { html: 'text/html', js: 'text/javascript', wasm: 'application/wasm', png: 'image/png' }
const server = createServer((q, r) => {
  const f = root + (q.url.split('?')[0].slice(1) || 'index.html')
  try { r.writeHead(200, { 'content-type': types[f.split('.').pop()] ?? 'application/octet-stream', 'content-length': statSync(f).size }); createReadStream(f).pipe(r) } catch { r.writeHead(404).end() }
}).listen(0, '127.0.0.1')
await new Promise((k) => server.once('listening', k))
const browser = await chromium.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true, args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'] })
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } })
const said = new Map(), t0 = Date.now()
page.on('console', (m) => { const k = m.text().slice(0, 300); said.set(k, (said.get(k) ?? 0) + 1) })
page.on('pageerror', (e) => said.set('PAGE ' + String(e).slice(0, 400), 1))
page.on('crash', () => { said.set('CRASHED', 1) })
await page.addInitScript(() => { window.__f = []; let l = 0; const s = (t) => { if (l) __f.push(t - l); l = t; requestAnimationFrame(s) }; requestAnimationFrame(s) })
await page.goto(`http://127.0.0.1:${server.address().port}/`, { waitUntil: "commit" })
let first = 0
for (let i = 0; i * 5 < +secs; i++) {
  await new Promise((k) => setTimeout(k, 5000))
  const x = await Promise.race([page.evaluate(() => { const f = __f.splice(0).sort((a, b) => a - b); return { n: f.length, mid: f[f.length >> 1], p95: f[Math.floor(f.length * .95)], max: f.at(-1), heap: performance.memory?.totalJSHeapSize / 1e6, status: getComputedStyle(document.getElementById('status') ?? document.body).display } }), new Promise((k) => setTimeout(k, 20000, 'no answer'))]).catch((e) => String(e).slice(0, 100))
  console.log(((Date.now() - t0) / 1000).toFixed(0) + ' s', JSON.stringify(x))
}
await page.screenshot({ path: `${name}.png`, timeout: 20000 }).catch((e) => console.log('no picture', String(e).slice(0, 100)))
for (const [k, n] of [...said].slice(0, 40)) console.log(n, k)
await browser.close(); server.close(); process.exit(0)
