import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5291 },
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
  const page = await browser.newPage({ viewport: { width: 1200, height: 760 } })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.log(m.text())
    }
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
 present=()=>{}
 const center=pierPoint(0,0)
 window.checkDeck=(n=1)=>{
   for(let i=0;i<n;i++)frame(previous+50)
   const [x,z]=localAt({...center,angle:center.angle-Math.PI},p)
   return {x,z,cash:pack.cash,sips:pack.sips,seat:seat?.pier,view:camera.fov,walk:!!parked,receipt:pack.receipt,foot:avatar.root.position.y}
 }
 window.heading=(u,z)=>{
   const a=pierPoint(u,z)
   p.angle=Math.atan2(p.x-a.x,p.z-a.z)
 }
 window.testCar=()=>{
   const spot=worldAt(parked,-1.8,.36)
   const car=valid(parked.x,parked.z,1.09)
   const foot=valid(spot.x,spot.z,.27)
   Object.assign(p,spot,{s:parked.s})
   gait.stop()
   return {car,foot}
 }
 window.checkSave=()=>{saveTrip();pack.sips=0;loadTrip()}
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?dream', { timeout: 120000 })
  await page.waitForFunction(() => window.checkDeck, null, { timeout: 120000 })
  const step = (n) => page.evaluate((n) => window.checkDeck(n), n)
  const key = (k) => page.keyboard.press(k)
  const start = await step(6)
  console.log('start', start)
  async function walkTo(u, z) {
    await page.evaluate(([u, z]) => window.heading(u, z), [u, z])
    await page.keyboard.down('w')
    let r
    for (let i = 0; i < 280; i++) {
      r = await step(2)
      if (Math.hypot(u - r.x, z - r.z) < 0.41) break
    }
    await page.keyboard.up('w')
    r = await step(11)
    console.log('walk', u, z, r.x, r.z, r.foot)
    assert(Math.hypot(u - r.x, z - r.z) < 0.59)
    assert(Math.abs(r.foot - 0.019) < 0.01)
  }
  await walkTo(0, 196)
  await walkTo(-3, 196)
  await key('e')
  await page.locator('[data-pier="coffee"]').click({ timeout: 3000 })
  const bought = await step(51)
  assert.equal(bought.cash, start.cash - 350)
  assert.equal(bought.sips, 3)
  await walkTo(-1, 205.7)
  await walkTo(-2, 213.3)
  await walkTo(-13.86, 213.6)
  await key('e')
  assert((await step(18)).seat)
  await key('4')
  assert.equal((await step(64)).sips, 2)
  await page.evaluate(() => window.checkSave())
  const restored = await step(3)
  assert(restored.seat && restored.sips === 2)
  await key('6')
  assert.equal((await step()).view, 42)
  await key('6')
  await key('e')
  // A restored seat starts fully seated. Finish standing before moving to the car.
  assert.equal((await step(50)).seat, undefined, 'still seated after standing')
  assert.deepEqual(await page.evaluate(() => window.testCar()), {
    car: true,
    foot: true,
  })
  await step(4)
  await key('f')
  assert.equal((await step(61)).walk, false)
  assert.deepEqual(errors, [])
  console.log('Sunset deck passed')
} finally {
  await browser.close()
  await server.close()
}
