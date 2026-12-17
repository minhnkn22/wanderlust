import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5273 },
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
  const page = await browser.newPage({ viewport: { width: 960, height: 640 } })
  page.on('pageerror', (e) => console.log(e.stack))
  await page.addInitScript(() => {
    let seed = 4211
    Math.random = () =>
      ((seed = Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  })
  await page.route('**/src/play.js*', async (r) => {
    const response = await r.fetch()
    await r.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
 const render=present;present=()=>{}
 const bay=along(15444)
 const pos=()=>localAt(bay,p)
 window.play=(code,n=0)=>{
   if(code)keys.add(code)
   for(let i=0;i<n;i++)frame(previous+50)
   keys.clear()
   return {t:time.toFixed(2),uv:pos().map(a=>+a.toFixed(2)),angle:+(p.angle-bay.angle).toFixed(2),park:!!parked,pilot:trip.auto,hour:+trip.hour.toFixed(2),sips:pack.sips,target:el('hint')?.textContent,modal}
 }
 window.still=()=>render(scene,camera,1)
 window.turn=a=>aim(a,0)
 window.play(null,1)
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?afternoon', {
    timeout: 90000,
  })
  await page.waitForFunction(() => window.play)
  page.setDefaultTimeout(4500)
  const walk = (key, n) =>
    page.evaluate(([key, n]) => window.play(key, n), [key, n])
  const log = async (n, key) => {
    let r = await walk(key, n)
    console.log(JSON.stringify(r))
    return r
  }
  const press = (k) => page.keyboard.press(k)
  const turn = (a) => page.evaluate((a) => window.turn(a), a)
  await log(2)
  await press('g')
  const arrived = await log(1150)
  assert(!arrived.pilot && Math.abs(arrived.uv[1]) < 2)
  await press('f')
  await log(56)
  await log(53, 'KeyW')
  await log(50, 'KeyD')
  await log(51, 'KeyS')
  await turn(-Math.PI / 2)
  await log(105, 'KeyW')
  await log(16)
  await press('e')
  for (const selector of ['#ask', '[data-buy="coffee"]', '#pay'])
    await page.locator(selector).click()
  const coffee = await log(48)
  assert.equal(coffee.sips, 3)
  await press('4')
  assert.equal((await log(72)).sips, 2)
  await log(105, 'KeyS')
  await log(68, 'KeyD')
  await log(760, 'KeyS')
  const coast = await log(50)
  assert(coast.uv[0] < -38)
  await turn(Math.PI)
  await press('4')
  const dusk = await log(1080)
  assert.equal(dusk.sips, 1)
  await turn(-Math.PI)
  await log(710, 'KeyW')
  await log(48, 'KeyA')
  await log(15)
  await press('f')
  const boarded = await log(105)
  assert(!boarded.park)
  await press('g')
  const night = await log(Math.ceil((300 - Number(boarded.t)) * 20))
  assert(night.hour >= 19 && night.pilot && night.uv[1] < -70)
  if (process.env.CLIP) {
    await press('m')
    await press('Shift+r')
    for (let i = 0; i < 3; i++) {
      await walk(null, 4)
      await page.evaluate(() => window.still())
      await page.waitForTimeout(450)
    }
    const file = page.waitForEvent('download', { timeout: 15000 })
    await press('Shift+r')
    await (await file).saveAs(process.env.CLIP)
  }
  console.log('Afternoon complete')
} finally {
  await browser.close()
  await server.close()
}
