// Test UI state transitions with a deterministic clock, never for performance.
// check.mjs covers the real renderer boot paths on the same static build.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH,
})
try {
  const page = await browser.newPage({
    viewport: { width: 1280, height: 800 },
    deviceScaleFactor: 2,
  })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  const url = process.env.URL || 'http://127.0.0.1:3000/compare/'
  await page.route('**/assets/three-*.js', (r) =>
    r.fulfill({
      contentType: 'application/javascript',
      body: 'export function mount(){return {render(){},dispose(){}}}',
    }),
  )
  await page.route('**/godot.html', (r) =>
    r.fulfill({ contentType: 'text/html', body: '<canvas></canvas>' }),
  )
  await page.goto(url + '?engine=three&lab=1')
  await page.waitForFunction(() => window.assetsReady)
  const begin = () => page.click('#begin')
  const samples = async (id, height, extras) => {
    await page.waitForSelector(
      '#' + id + ' .surface ' + (id === 'three' ? 'canvas' : 'iframe'),
    )
    const width = (height * 16) / 9
    const result = await page.evaluate(
      async ({ id, width, height }) => {
        const surface = document.querySelector('#' + id + ' .surface')
        const size = [surface.clientWidth, surface.clientHeight]
        const original = performance.now.bind(performance)
        let now = original()
        performance.now = () => now
        const counts = []
        for (let stage = 0; stage < 4; stage++) {
          await new Promise(requestAnimationFrame)
          counts.push((window.frameData.split(',').length - 20) / 5)
          now += 100
          window.tick(id, width, height)
          now += 2000
          window.tick(id, width, height)
          for (let i = 0; i < 120; i++) {
            now += 100
            window.tick(id, width, height)
          }
        }
        performance.now = original
        return { size, counts }
      },
      { id, width, height },
    )
    assert.deepEqual(result, {
      size: [width, height],
      counts: [0, 0, 0, extras],
    })
  }
  await begin()
  await samples('three', 720, 24)
  await samples('godot', 720, 24)
  await page.waitForSelector('#field[open]')
  assert.equal(await page.locator('#history article').count(), 2)
  await page.selectOption('#height', '1440')
  await page.selectOption('#density', '48')
  await page.selectOption('#order', 'reverse')
  await begin()
  await samples('godot', 1440, 48)
  await samples('three', 1440, 48)
  await page.waitForSelector('#field[open]')
  const input = page.locator('#import')
  await input.setInputFiles({
    name: 'wrong.json',
    mimeType: 'application/json',
    buffer: Buffer.from('{}'),
  })
  await page.waitForFunction(() =>
    document.querySelector('#status').textContent.startsWith('Import failed'),
  )
  let count = 4
  if (process.argv[2]) {
    count += JSON.parse(readFileSync(process.argv[2])).reports?.length ?? 1
    await input.setInputFiles(process.argv[2])
    await page.waitForSelector('#history article:nth-child(5)')
    assert.match(await page.locator('#history').innerText(), /Cinematic/)
  }
  const download = page.waitForEvent('download')
  await page.click('#save')
  const { reports } = JSON.parse(readFileSync(await (await download).path()))
  assert.equal(reports.length, count)
  assert(
    reports.every((r) =>
      r.stages.every((row) => row.frames === 120 && row.fps === 10),
    ),
  )
  await page.selectOption('#order', 'sweep')
  await begin()
  await samples('three', 720, 24)
  await samples('godot', 720, 24)
  await samples('godot', 1080, 48)
  await samples('three', 1080, 48)
  await page.waitForSelector('#field[open]')
  await begin()
  await page.keyboard.press('Escape')
  await page.waitForSelector('#field[open]')
  assert.equal(
    await page.locator('#history article').count(),
    reports.length + 4,
  )
  assert.deepEqual(errors, [])
  console.log(
    'Synthetic browser check passed. Both orders and sweep, 720p through 1440p, 24 and 48 walkers, report import, rejection, download and cancellation.',
  )
} finally {
  await browser.close()
}
