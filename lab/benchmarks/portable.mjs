// Exercise the shipped document as the only available resource. WebGL
// presentation stays enabled even on the software-rendered CI path.
import { chromium } from 'playwright'
import { existsSync } from 'node:fs'
import { createServer } from 'node:http'
import { createReadStream } from 'node:fs'
import assert from 'node:assert/strict'
import chapter from '../../src/builder/malibu.json' with {type:'json'}
import views from './views.json' with { type: 'json' }

const bay = process.env.MONTEREY
const byway = bay ? 'monterey' : process.env.WESTCLIFF ? 'west-cliff' : null
const key = process.argv[2] || 'valley'
const [space, distance, , , hour] = views[key]
assert.equal(space, byway || process.env.WHARF ? 'wharf' : 'route')
// Use the actual downloaded file. Sending the entire game as base64 in a
// single protocol message can exceed Chromium's DevTools message limit.
const host = createServer((req, res) => {
  if (req.url.split('?')[0] !== '/Wanderlust.html') return res.writeHead(404).end()
  res.writeHead(200, {'Content-Type':'text/html; charset=utf-8'})
  createReadStream('dist/Wanderlust.html').pipe(res)
})
await new Promise(resolve=>host.listen(0,'127.0.0.1',resolve))
host.unref()
const url = new URL('http://127.0.0.1:'+host.address().port+'/Wanderlust.html')
if (bay) url.searchParams.set('monterey', bay)
else if (process.env.WESTCLIFF)
  url.searchParams.set('westcliff', process.env.WESTCLIFF)
else if (process.env.MOTEL) url.searchParams.set('motel', process.env.MOTEL)
else if (process.env.WHARF)
  url.searchParams.set('waterfront', process.env.WHARF)
else if (process.env.COFFEE) url.searchParams.set('coffee', process.env.COFFEE)
else if (process.env.BLOCK) url.searchParams.set('block', process.env.BLOCK)
else url.searchParams.set('mile', (distance / 1609.344).toFixed(5))
if (process.env.SPOT) url.searchParams.set('spot', process.env.SPOT)
url.searchParams.set('hour', hour)
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1100, height: 690 } })
  const errors = []
  const denied = []
  page.setDefaultTimeout(165000)
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error' || m.text().includes('Using lightweight suspension')) errors.push(m.text().slice(0, 220))
  })
  await page.route('**/*', async (r) => {
    if (r.request().isNavigationRequest() && r.request().url() === url.href) {
      return r.continue()
    }
    denied.push(r.request().url().slice(0, 160))
    await r.abort()
  })
  if (process.env.CHASSIS) await page.addInitScript(() => {
    const instantiate = WebAssembly.instantiate
    WebAssembly.instantiate = async (...args) => {
      const result = await instantiate(...args)
      const wasm = result.instance || result
      if (Object.keys(wasm.exports).some(key=>/vehiclecontroller/i.test(key))) window.rideWasm = true
      return result
    }
  })
  await page.addInitScript(() => {
    const raf = requestAnimationFrame.bind(window)
    const ticks = new WeakMap()
    window.requestAnimationFrame = (cb) =>
      raf((t) => {
        const n = ticks.get(cb) || 0
        ticks.set(cb, n + 1)
        if (n < 2) cb(t)
      })
  })
  await page.goto(url.href, { waitUntil: 'domcontentloaded' })
  await page.locator('#trip').waitFor({ state: 'visible' })
  await page.waitForFunction(() =>
    document.getElementById('clock')?.textContent?.match(/[AP]M/),
  )
  if (process.env.CHASSIS) {
    await page.waitForFunction(() => window.rideWasm, null, {timeout: 30000})
    console.log('Offline vehicle WASM initialized')
  }
  if (process.env.REVIEW)
    await page.screenshot({
      path: process.env.REVIEW + '/portable-' + key + '.jpg',
      quality: 90,
    })
  if (process.env.STREET)
    assert.equal(
      await page.locator('#street').textContent(),
      process.env.STREET,
    )
  await page.keyboard.press('t')
  const link = page.locator(byway ? '#earthView' : '#compareView')
  await link.waitFor({ state: 'visible' })
  const pos = await page.locator('#pinPosition').textContent()
  if (process.env.WESTCLIFF) assert.match(pos, /36\.9\d+°.*-122\.0/)
  assert.match(pos, /\d+\.\d+°/)
  if (bay) assert.match(pos, /36\.6\d+°.*-121\.[89]/)
  if (process.env.PASSAGE) {
    await page.locator('#chapter').click()
    const choices=page.locator('#milePicker [data-passage]')
    assert.equal(await choices.count(),chapter.passages.length)
    await page.locator('[data-passage="'+process.env.PASSAGE+'"]').click()
    await page.locator('#window').waitFor({state:'hidden'})
    console.log('Offline scenic drive selected',process.env.PASSAGE)
  }
  if (process.env.ALBUM) {
    await page.locator('#chapter').click()
    await page.locator('#outings [data-album]').click()
    for(const key of ['net','grant','columbus','gardens']){
      await page.locator('[data-place="'+key+'"]').click()
      await page.locator('#golden img').evaluate(im=>im.decode())
    }
    assert.equal(await page.locator('#golden [data-place]').count(),27)
    console.log('Offline album and photographs passed')
  }
  if (byway) {
    await page.locator('#chapter').click()
    const card = page.locator(`[data-site="${byway}"][data-byway="drive"]`)
    await card.scrollIntoViewIfNeeded()
    if (process.env.REVIEW)
      await page.screenshot({
        path: process.env.REVIEW + '/' + byway + '-travel.jpg',
        quality: 94,
      })
    await page.locator(`[data-site="${byway}"][data-byway="light"]`).click()
    await page.locator('#window').waitFor({ state: 'hidden' })
    await page.keyboard.press('l')
    await page
      .locator(`[data-local="${bay ? 'lovers' : 'mitchell'}"]`)
      .waitFor({ state: 'visible' })
  }
  assert.deepEqual(denied, [])
  assert.deepEqual(errors, [])
  console.log('Offline drive and map', key, pos, 'No secondary requests')
} finally {
  host.close()
  await browser.close()
}
