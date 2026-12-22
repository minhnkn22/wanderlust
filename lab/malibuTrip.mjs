// Use a real browser profile across launches. Never seed or restore storage in the lab.
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { mkdtemp, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { landing } from '../src/boarding.js'
import { stationPoints } from '../src/roadBreak.js'

const server = await createServer({
  server: { host: '127.0.0.1', port: 5769, hmr: false },
  logLevel: 'error',
})
const profile = await mkdtemp(join(tmpdir(), 'wanderlust-malibu-'))
let context, page
const errors = []
// SOUND=1 taps the game's live foam bus without changing its output.
// Use a real user gesture to unlock audio after each browser restart.
async function checkFoam(side) {
  if (!process.env.SOUND) return
  const levels = await page.evaluate(() => window.foamLevels())
  console.log('Foam L/R RMS', side, levels)
  const [left, right] = levels
  assert(left > 0 && right > 0)
  assert(side === 'left' ? left > right : right > left)
}
async function restart(query = '') {
  await context?.close()
  context = await chromium.launchPersistentContext(profile, {
    executablePath:
      process.env.CHROMIUM_PATH ||
      (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
    args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
    viewport: { width: 1200, height: 760 },
    reducedMotion: 'reduce',
  })
  page = context.pages()[0]
  page.setDefaultTimeout(5000)
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.stack)
  })
  if (process.env.SOUND) {
    await page.route('**/src/sound.js*', async (route) => {
      const response = await route.fetch()
      await route.fulfill({
        response,
        body: (await response.text()) + `
          window.foamLevels = async () => {
            if (ctx?.state !== 'running') throw Error('Audio is locked')
            const splitter = ctx.createChannelSplitter(2)
            sprayPan.connect(splitter)
            const meters = [0,1].map(i => {
              const meter = ctx.createAnalyser()
              splitter.connect(meter, i)
              return meter
            })
            try {
              await new Promise(resolve => setTimeout(resolve, 900))
              return meters.map(meter => {
                const data = new Float32Array(meter.fftSize)
                meter.getFloatTimeDomainData(data)
                return Math.sqrt(data.reduce((sum, x) => sum + x*x, 0)/data.length)
              })
            } finally {
              sprayPan.disconnect(splitter)
              splitter.disconnect()
            }
          }
        `,
      })
    })
  }
  // The game owns all state and storage. As in lab/afternoon.mjs, replace
  // presentation with fixed frames and steer via the game's look and W inputs.
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    const source = await response.text()
    const guarded = source.replace(
      'function relocate(r, dt) {',
      "function relocate(r, dt) { throw Error('Unexpected relocation')",
    )
    assert.notEqual(guarded, source)
    const body = guarded.replace(
      'renderer.setAnimationLoop(frame)',
      `
      present = () => {}
      const shopFrame = along(15444)
      const deckFrame = pierPoint(0, 0)
      deckFrame.angle -= Math.PI
      const walkFrames = {shop: shopFrame,deck: deckFrame}
      function advance() {
        const {x,z} = p
        frame(previous + 100)
        if(Math.hypot(x-p.x,z-p.z) > (parked ? .55 : 5))
          throw Error('Discontinuous movement at ' + p.s)
      }
      window.advanceTrip = (steps, drive) => {
        for(let i=0;i<steps;i++){
          advance()
          if(drive && !trip.auto)break
        }
        const {coffee, sips, held, cash, receipt} = pack
        const {destination, mileage, hour, auto, hasCup, coffeeLeft} = trip
        return {
          area:area.id, p:{...p}, facing, pitch, parked, seat, seated, model,
          color:ride.coat.color.getHex(), coffee, sips, held, cash, receipt,
          destination:destination && JSON.parse(JSON.stringify(destination)),
          tank:trip.tanks[model], mileage, hour, auto, transfer:!!transfer,
          hasCup, coffeeLeft, clear:bodyClear(parked || p),
          shop:localAt(shopFrame,p), deck:localAt(deckFrame,p)
        }
      }
      window.walkTo = (frameName,u,v) => {
        if (!parked || seat || transfer) throw Error('Not free to walk')
        const target = worldAt(frameName === 'car' ? parked : walkFrames[frameName],u,v)
        const distance = () => Math.hypot(p.x-target.x,p.z-target.z)
        const limit = 30 + Math.ceil(distance()*9)
        aim(Math.atan2(p.x-target.x,p.z-target.z)-p.angle,0)
        keys.add('KeyW')
        for(let i=0;i<limit && distance()>.24;i++)advance()
        keys.delete('KeyW')
        window.advanceTrip(8)
        if(distance()>.4) throw Error('Blocked walking to '+[frameName,u,v]+' '+JSON.stringify(window.advanceTrip(0)))
      }
    `,
    )
    assert.notEqual(body, guarded)
    await route.fulfill({ response, body })
  })
  await page.goto(server.resolvedUrls.local[0] + query, { timeout: 120000 })
  await page.waitForFunction(() => window.advanceTrip, null, { timeout: 90000 })
}
const step = (n = 1, drive = false) =>
  page.evaluate(([n, drive]) => window.advanceTrip(n, drive), [n, drive])
const walk = (ref, ...points) =>
  page.evaluate(
    ([ref, points]) => {
      for (const [x, z] of points) window.walkTo(ref, x, z)
    },
    [ref, points],
  )
const key = (key) => page.keyboard.press(key)
async function travel(name, button) {
  await key('t')
  await page.fill('#search', name)
  await page.locator('#stops button').filter({ hasText: name }).first().click()
  await page.click('#' + button)
}
function parity(before, after, label) {
  for (const field of [
    'area',
    'p',
    'facing',
    'pitch',
    'parked',
    'seat',
    'seated',
    'model',
    'color',
    'coffee',
    'sips',
    'held',
    'cash',
    'receipt',
    'destination',
    'mileage',
    'tank',
    'auto',
    'transfer',
  ]) {
    assert.deepEqual(after[field], before[field], label + ' ' + field)
  }
  console.log(
    label,
    'matched',
    JSON.stringify({
      car: after.parked,
      foot: after.p,
      seat: after.seat,
      model: after.model,
      paint: after.color,
      cash: after.cash,
      coffee: after.coffee,
      sips: after.sips,
      destination: after.destination.name,
    }),
  )
}
async function door(car, enter) {
  await key('f')
  const after = await step(40)
  assert.equal(after.transfer, false)
  assert.deepEqual(enter ? after.p : after.parked, car)
  assert.equal(!after.parked, enter)
  assert(after.clear, 'parked car must clear obstacles')
  if (enter) {
    assert(after.hasCup)
    assert.equal(after.coffeeLeft, after.sips)
  }
}
try {
  await server.listen()
  await restart()
  console.log(
    'Chromium',
    context.browser().version(),
    'Node',
    process.version,
    process.platform,
    process.arch,
  )
  await page.fill('#characterName', 'Alex')
  await page.click('#saveStyle')
  await step(3)
  // The only shortcut sets the starting line, 105 m before Moonbucks.
  await travel('The dune trail', 'fast')
  const start = await step(2)
  assert(
    start.hour < 12 &&
      start.p.s === 15339 &&
      start.model === 3 &&
      !start.parked,
  )
  assert.equal(start.coffee, 0)
  console.log('Morning start', start.p.s, start.hour, start.cash)
  await travel('Moonbucks', 'autogo')
  const shop = await step(500, true)
  assert(
    shop.mileage > 100 &&
      !shop.auto &&
      !shop.p.speed &&
      Math.abs(shop.shop[1]) < 1 &&
      shop.shop[0] > 7,
  )
  console.log('parked Moonbucks', shop.shop)
  await door(shop.p, false)
  const approach = [
    [-1.78, -3.35],
    [1.65, -3.35],
    [1.65, 0],
  ]
  await walk('car', ...approach)
  await walk('shop', stationPoints.entrance, stationPoints.counter)
  await key('e')
  await page.click('[data-buy="coffee"]')
  await page.click('#pay')
  await step(30)
  await travel('Malibu Pier', 'navigate')
  // Let the 12-second timer fire without any manual save.
  const paid = await step(125)
  assert.equal(paid.cash, start.cash - 350)
  assert.match(paid.receipt, /^Moonbucks/)
  assert(
    !paid.seat &&
      Math.hypot(paid.p.x - paid.parked.x, paid.p.z - paid.parked.z) > 9,
  )
  assert.equal(paid.coffee, 1)
  assert.equal(paid.held, 'coffee')
  assert.equal(paid.sips, 3)
  assert.equal(paid.destination.outing, 'pier')
  console.log('paid', paid.receipt, paid.shop)
  await restart()
  parity(paid, await step(0), 'counter auto')
  await walk('shop', stationPoints.entrance)
  await walk('car', ...approach.toReversed(), landing)
  await door(shop.p, true)
  await key('g')
  const pier = await step(3000, true)
  console.log('parked pier', pier.deck, pier.mileage)
  assert(
    !pier.auto &&
      !pier.p.speed &&
      Math.abs(pier.p.s - 17698) < 1 &&
      pier.mileage - shop.mileage > 2200,
  )
  assert.equal(pier.sips, 3)
  assert.equal(pier.coffee, 1)
  await door(pier.p, false)
  await walk('deck', [0, -2], [0, 46], [3.8, 46])
  await key('e')
  const seat = await step(25)
  assert(seat.seat?.pier && seat.seated === 1 && !seat.seat.table)
  await key('4')
  await step(40)
  await travel('Surfrider Beach', 'navigate')
  const bench = await step(1)
  assert(bench.hour < 12 && bench.seated === 1)
  assert.equal(bench.destination.outing, 'point')
  assert.equal(bench.sips, 2)
  assert.equal(bench.coffee, 1)
  assert.equal(bench.cash, paid.cash)
  assert.equal(bench.held, 'coffee')
  assert.deepEqual(bench.parked, pier.p)
  await checkFoam('left')
  console.log(
    'bench',
    bench.deck,
    bench.sips,
    bench.cash,
    bench.destination.name,
  )
  // Quit from pause immediately. No further frame or simulated pagehide.
  await key('Escape')
  await page.click('#saveTrip')
  assert.equal(await page.textContent('#saveTrip'), 'Saved on this device')
  await restart()
  const resumed = await step(0)
  parity(bench, resumed, 'bench auto')
  assert.equal(resumed.hour, bench.hour)
  async function returnToRoad(label) {
    const settled = await step(3)
    assert(settled.seated === 1 && settled.held === 'coffee')
    assert.deepEqual(settled.seat, bench.seat)
    await key('e')
    assert.equal((await step(22)).seat, null)
    await walk('deck', [-3.8, 46])
    await key('e')
    const opposite = await step(22)
    assert(
      opposite.seated === 1 &&
        opposite.seat?.pier &&
        opposite.seat.x !== bench.seat.x,
    )
    await checkFoam('right')
    await key('e')
    assert.equal((await step(22)).seat, null)
    await walk('deck', [0, 46], [0, -2])
    await walk('car', landing)
    await door(pier.p, true)
    await key('g')
    const onward = await step(600, true)
    assert(
      Math.abs(onward.p.s - bench.destination.s) < 1 &&
        !onward.parked &&
        !onward.auto,
    )
    assert(onward.mileage - pier.mileage > 250)
    assert.equal(onward.destination, null)
    console.log(
      label,
      'opposite bench and drive to Surfrider',
      onward.p.s,
      onward.mileage,
      onward.sips,
      onward.cash,
    )
    assert.equal(onward.sips, 2)
    assert.equal(onward.coffee, 1)
    assert.equal(onward.cash, bench.cash)
  }
  await returnToRoad('after auto')
  // Leave the two slots deliberately different. A direct start must
  // neither resume the normal game nor replace it with a preview.
  const later = await step(125)
  await restart('?dream')
  const preview = await step(130)
  assert(
    preview.parked &&
      !preview.seat &&
      !preview.sips &&
      Math.abs(preview.deck[1] - 175) < 1,
  )
  await restart()
  const current = await step(0)
  assert.deepEqual(current.p, later.p)
  assert.equal(current.parked, null)
  assert.equal(current.sips, 2)
  console.log('Preview isolated, normal resume at', current.p.s)
  await key('Escape')
  await page.click('#loadTrip')
  const manual = await step(0)
  parity(bench, manual, 'bench manual')
  assert.equal(manual.hour, bench.hour)
  await returnToRoad('after manual')
  assert.deepEqual(errors, [])
  console.log('Malibu continuity passed')
} finally {
  await context?.close()
  await server.close()
  await rm(profile, { recursive: true, force: true })
}
