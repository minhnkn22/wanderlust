import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server =
  !process.env.BUILD_URL &&
  (await createServer({
    server: { hmr: false, host: '127.0.0.1', port: 5409 },
    logLevel: 'error',
  }))
if (server) await server.listen()
const url = process.env.BUILD_URL || server.resolvedUrls.local[0]
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const context = await browser.newContext({
    viewport: { width: 960, height: 620 },
  })
  const errors = []
  context.on('page', (p) => {
    p.on('pageerror', (e) => {
      errors.push(e.message)
      console.log(e.message)
    })
    p.on('console', (m) => {
      if (m.type() === 'error') {
        errors.push(m.text())
        console.log(m.text().slice(0, 400))
      }
    })
  })
  context.setDefaultTimeout(155000)
  const page = await context.newPage()
  if (!process.env.LIVE) {
    // Software WebGL can queue dozens of seconds of continuous 3D frames.
    // Allow Three's real animation callback to present two complete frames,
    // then leave RAF for CSS, Playwright and the explicit capture request.
    await page.addInitScript(() => {
      const raf = window.requestAnimationFrame.bind(window)
      const ticks = new WeakMap()
      window.requestAnimationFrame = (cb) =>
        raf((now) => {
          const count = ticks.get(cb) ?? 0
          ticks.set(cb, count + 1)
          if (count < 2) cb(now)
        })
    })
  }
  await page.goto(url + '?mile=314.55&hour=19.067&view=driver', {
    waitUntil: 'domcontentloaded',
  })
  await page.locator('#trip').waitFor({ state: 'visible' })
  await page.waitForFunction(() =>
    document.getElementById('clock')?.textContent?.includes('PM'),
  )
  console.log('Driver ready', await page.locator('#clock').textContent())
  if (process.env.REVIEW)
    await page.screenshot({ path: process.env.REVIEW + '/driver.png' })
  await page.keyboard.press('t')
  const view = page.locator('#compareView')
  await view.waitFor({ state: 'visible' })
  const mapRect = await page.locator('#routeMap').boundingBox()
  const toolsRect = await page.locator('#pinpoint').boundingBox()
  console.log('Location strip',toolsRect,'map',mapRect)
  if (process.env.REVIEW) await page.screenshot({path:process.env.REVIEW+'/travel.png'})
  assert(toolsRect.y >= mapRect.y + mapRect.height && toolsRect.height < 90)
  const link = new URL(await view.evaluate((a) => a.href))
  assert(
    Math.abs(Number(link.searchParams.get('station')) / 1609.344 - 314.55) <
      0.7,
  )
  const pos = await page.locator('#pinPosition').textContent()
  console.log(pos, link.search)
  assert.match(pos, /36\.[0-9]+°  -121\./)
  assert.match(
    await page.locator('#roadView').getAttribute('href'),
    /heading=[0-9]+/,
  )
  assert.match(
    await page.locator('#earthView').getAttribute('href'),
    /earth.google.com/,
  )
  const open = context.waitForEvent('page')
  await view.evaluate((a) => a.click())
  const second = await open
  await second.waitForFunction(
    () =>
      document.querySelector('#cards img[alt="Local comparison frame"]')
        ?.naturalWidth > 400,
  )
  const station = await second.locator('#station').inputValue()
  const frame = await second.evaluate(async () => {
    const img = document.querySelector(
      '#cards img[alt="Local comparison frame"]',
    )
    const canvas = document.createElement('canvas')
    canvas.width = 48
    canvas.height = 32
    const ctx = canvas.getContext('2d')
    ctx.drawImage(img, 0, 0, 48, 32)
    const sample = ctx
      .getImageData(0, 0, 48, 32)
      .data.filter((v, k) => k % 4 !== 3)
    return Math.max(...sample) - Math.min(...sample)
  })
  assert(frame > 20)
  console.log(
    'Camera transferred to the same-origin viewer',
    station,
    'm. Pixel range',
    frame,
  )
  if (process.env.REVIEW)
    await second
      .locator('#local')
      .screenshot({ path: process.env.REVIEW + '/local.png' })
  await second.locator('#mile').fill('11')
  assert.equal(
    await second.locator('#cards img[alt="Local comparison frame"]').count(),
    0,
  )
  assert.match(
    await second.locator('#road').textContent(),
    /Pacific Coast Highway/,
  )
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  if (server) await server.close()
}
