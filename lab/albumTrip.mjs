// Exercise the game loop with real walking, driving, service, camera and input handlers.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5779 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1200, height: 730 } })
  page.setDefaultTimeout(240000)
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'info') console.log(m.text())
    if (m.type() === 'error') {
      errors.push(m.text())
      console.error(m.text())
    }
  })
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    await route.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
     const draw=present
     present=(...a)=>{if(captureNext)draw(...a)}
     trip.graphics=2
     trip.density=0
     const spot=places.find(q=>q.kitchen==='net')
     jump('route',spot.s-190)
     trip.food=trip.comfort=trip.energy=trip.water=98
     trip.hour=12
     window.advance=(n=1)=>{
       while(n-->0) frame(previous+100)
       return {s:p.s,area:area.id,auto:trip.auto,modal,goal:trip.destination?.name,
         cash:pack.cash,album:pack.album,tastings:pack.tastings,receipt:pack.receipt,
         toast:el('toast').textContent,walk:!!footPilot,parked:!!parked}
     }
     window.restoreTrip=()=>{saveTrip();pack.tastings={};pack.album={};pack.postcards={};loadTrip()}
     window.advance(2)
   `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?coast=bixby')
  await page.waitForFunction(() => window.advance, null, { timeout: 45000 })
  const step = (n) => page.evaluate((n) => window.advance(n), n)
  const start = await step(2)
  const click = (sel) => page.locator(sel).click({ timeout: 6500 })
  const open = async () => {
    await page.keyboard.press('t')
    await click('#chapter')
    await click('#outings [data-album]')
  }
  await open()
  assert.equal(await page.locator('[data-place]').count(), 27)
  await click('[data-place=net]')
  await page.locator('#golden img').evaluate((img) => img.decode())
  if (process.env.ALBUM_PREVIEW)
    await page.screenshot({ path: process.env.ALBUM_PREVIEW })
  await click('[data-go]')
  let s = await step(2)
  console.log(s)
  assert.equal(s.goal, 'Tide Basket')
  for (let i = 0; i < 24 && !s.tastings?.net; i++) s = await step(150)
  console.log(s)
  assert.equal(start.cash - s.cash, 875)
  assert(s.album.net && s.tastings.net && s.receipt.includes('cod'))
  s = await step(750)
  assert(!s.walk)
  const photo = page.waitForEvent('download', { timeout: 65000 })
  await page.keyboard.press('7')
  await step(1)
  assert((await photo).suggestedFilename().endsWith('.png'))
  await page.evaluate(() => window.restoreTrip())
  s = await step(2)
  assert(s.album.net && s.tastings.net)
  await open()
  await click('[data-place=net]')
  assert(
    (await page.locator('#golden img').getAttribute('src')).startsWith(
      'data:image/jpeg',
    ),
  )
  await click('[data-flip]')
  await page.locator('#golden img').evaluate((im) => im.decode())
  await click('[data-place=grant]')
  await click('[data-route]')
  assert.equal((await step(1)).goal, 'Chinatown · Dragon Gate')
  assert.deepEqual(errors, [])
  console.log(
    'Travel, ordering, receipt, return, reload and city routing passed',
  )
} finally {
  await browser.close()
  await server.close()
}
