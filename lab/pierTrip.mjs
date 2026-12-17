// Exercise the game loop with real walking, driving, service, camera and input handlers.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const shore = process.env.SHORE === '1'
const bay = process.env.SF === '1'
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5781 },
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
    const res = await route.fetch()
    const source = await res.text()
    const guarded = source.replace(
      'function relocate(r, dt) {',
      "function relocate(r, dt) {throw Error('Unexpected relocation')",
    )
    assert.notEqual(guarded, source)
    const body = guarded.replace(
      'renderer.setAnimationLoop(frame)',
      `
      present=()=>{}
      const ticks=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}

      trip.graphics=2
      window.advance=(n=1,walk=false)=>{
        while(n-->0&&(!walk||footPilot||transfer))ticks()
        return {end:pack.tripEnd,goal:footPilot?.stops?.[0],auto:trip.auto,here:area.id,bite:outing.cast&&lure(time,outing.cast),caught:pack.releases||0,x:p.x,z:p.z,angle:p.angle,ok:!!parked&&footClear(p.x,p.z),parked:!!parked,walking:!!footPilot,shop:counterHere()?.id,seat:!!seat,cash:pack.cash,receipt:pack.receipt,ride:activeRide?.id,height:camera.position.y,done:visits['ocean-park-ride-sunwheel']||visits['pier39-ride-roundabout'],toast:el('toast').textContent}
      }
      ticks(2)
      `,
    )
    await route.fulfill({ response: res, body })
  })
  await page.goto(
    server.resolvedUrls.local[0] +
      (shore
        ? '?bayside=wharf&hour=11'
        : bay
          ? '?pier39=arrival&hour=15'
          : '?pierday=trail&hour=15'),
  )
  await page.waitForFunction(() => window.advance)
  const step = (n, walk) =>
    page.evaluate(([n, w]) => window.advance(n, w), [n, walk])
  const press = (k) => page.keyboard.press(k)
  const visit = async (id) => {
    await press('l')
    await page
      .locator('#window [data-local="' + id + '"]')
      .click({ timeout: 4000 })
    const s = await step(shore ? 6400 : 3800, true)
    console.log(id, s)
    assert.equal(s.walking, false)
    return s
  }
  await press('t')
  await page.locator('#chapter').click({ timeout: 5000 })
  await page
    .locator(
      '#outings [data-pier="' +
        (shore ? 'wharf' : bay ? 'arrival' : 'trail') +
        '"]',
    )
    .click({ timeout: 5000 })
  const start = await step(3)
  console.log('Start', start)
  assert.ok(start.ok && start.parked)
  if (shore) {
    async function buy(id, item, cost) {
      const s = await visit(id)
      assert.ok(s.shop)
      await press('e')
      await page.locator('[data-menu="' + item + '"]').click({ timeout: 4200 })
      await page.locator('#payCafe').click({ timeout: 4200 })
      const served = await step(65)
      assert.equal(served.cash, s.cash - cost)
    }
    const pier = await visit('arrival')
    assert.ok(Math.hypot(pier.x - 44, pier.z + 613) < 2)
    await buy('market', 'cocktail', 1595)
    await visit('hyde')
    await press('e')
    assert.equal((await step(40)).ride, 'powell')
    assert.equal((await step(100)).ride, undefined)
    await visit('square')
    await buy('sundae', 'fudge', 1495)
    await visit('garden')
    await press('e')
    assert.ok((await step(12)).seat)
    await visit('drive')
    let done,
      marina = false,
      crissy = false
    for (let i = 0; i < 85; i++) {
      const s = await step(100)
      if (i % 5 === 0) console.log('Drive', s.x, s.z, s.auto, s.toast)
      if (s.z > 1810 && s.z < 2680 && s.x < 0) marina = true
      if (s.z > 3550 && s.z < 4050 && s.x < 0) crissy = true
      if (s.end || !s.auto) {
        done = s
        break
      }
    }
    console.log('Arrival', done, marina, crissy)
    assert.ok(marina && crissy && done?.end && !done.parked)
  } else if (bay) {
    assert.equal((await visit('bread')).shop, 'sourdough')
    await press('e')
    await page.locator('[data-menu="chowder"]').click({ timeout: 4000 })
    await page.locator('#payCafe').click({ timeout: 4000 })
    const served = await step(55)
    assert.equal(served.cash, start.cash - 1495)
    assert.match(served.receipt, /chowder/i)
    assert.equal((await visit('donuts')).shop, 'minis')
    assert.ok((await visit('carousel')).ok)
    await press('e')
    const ride = await step(85)
    console.log(ride)
    assert.equal(ride.ride, 'roundabout')
    assert.ok(ride.height > 4.2)
    await page.keyboard.down('ArrowLeft')
    assert.notEqual((await step(5)).angle, ride.angle)
    await page.keyboard.up('ArrowLeft')
    assert.ok((await step(305)).done)
    await visit('lions')
    await press('e')
    assert.equal((await step(10)).ride, 'colony')
    await press('e')
    await visit('bench')
  } else {
    const stop = await visit('custard')
    assert.equal(stop.shop, 'custard')
    await press('e')
    await page.locator('[data-menu="trail"]').click({ timeout: 4000 })
    await page.locator('#payCafe').click()
    const served = await step(50)
    assert.equal(served.cash, start.cash - 875)
    assert.match(served.receipt, /Route 66/)
    assert.equal((await visit('cakes')).shop, 'cakes')
    const gate = await visit('wheel')
    assert.ok(gate.ok && Math.abs(gate.x + 438) < 1)
    await press('e')
    const ride = await step(120)
    console.log(ride)
    assert.equal(ride.ride, 'sunwheel')
    assert.ok(ride.height > 24)
    await page.keyboard.down('ArrowLeft')
    assert.notEqual((await step(5)).angle, ride.angle)
    await page.keyboard.up('ArrowLeft')
    assert.ok((await step(369)).done)
    const rail = await visit('fishing')
    await press('j')
    for (let i = 0; i < 21; i++) if ((await step(5)).bite === 'bite') break
    await press('j')
    assert.equal((await step(2)).caught, rail.caught + 1)
    await visit('sunset')
  }
  if (!shore) {
    await press('e')
    assert.ok((await step(13)).seat)
    await press('g')
    const end = await step(4200, true)
    console.log('Back', end)
    assert.ok(!end.parked && !end.walking)
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
