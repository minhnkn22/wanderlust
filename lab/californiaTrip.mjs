// One G from a fresh profile. See lab/north.md for the separate segmented test.
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'

const seconds = Number(process.env.TRIP_SECONDS || 54000)
assert(Number.isSafeInteger(seconds) && seconds > 0)

// Runs inside play.js on this page only. As in lab/malibuTrip.mjs, advance
// the real frame at its 100 ms cap. Suppress only unsampled presentation.
function observe(limit) {
  const draw = present
  let frames = 0,
    renders = 0,
    services = 0,
    trafficFrames = 0
  let lastMove = 0,
    lastProgress = 0,
    recovering = false,
    stopped = 0,
    high = 0
  const minimum = { food: 100, water: 100, comfort: 100, energy: 100 }
  const needs = Object.keys(minimum)
  let minTank = trip.tanks[model],
    started
  const events = []
  const round = (n) => Math.round(n * 100) / 100
  function record(event, details = {}) {
    events.push({
      event,
      frame: frames,
      seconds: frames / 10,
      wallSeconds: round((performance.now() - started) / 1000),
      hour: round(trip.hour),
      area: area.id,
      x: round(p.x),
      z: round(p.z),
      station: round(p.s),
      mileage: round(trip.mileage),
      speed: round(p.speed),
      goal: trip.destination?.name,
      cash: pack.cash,
      battery: round(trip.tanks[model]),
      needs: [trip.food, trip.water, trip.comfort, trip.energy].map(round),
      traffic: traffic.filter((t) => t.enabled).length,
      auto: trip.auto,
      transfer: !!transfer,
      town: town?.status,
      signal: town?.stop?.street,
      hold: driver.junction?.hold,
      foot: trip.footAssist || undefined,
      action: store.action?.kind,
      charging: !!trip.charging,
      ...details,
    })
  }
  let block
  window.tripBlock = (reason) => {
    if (!block) {
      block = reason
      record('blocked', { reason, toast: el('toast').textContent })
    }
  }
  const stop = window.tripBlock
  let sampledArea = area.id,
    patio = false,
    paid = false
  present = (...args) => {
    if (
      area.id === sampledArea &&
      frames % 10000 &&
      !pack.tripEnd &&
      !(seat?.patio && !patio)
    )
      return
    // Include the scene as well as any film passes, like lab/north.mjs.
    const { info } = renderer
    const reset = info.autoReset
    info.autoReset = false
    info.reset()
    draw(...args)
    info.autoReset = reset
    sampledArea = area.id
    renders++
    const gl = renderer.getContext()
    const error = gl.getError()
    const { calls, triangles } = renderer.info.render
    record('render', {
      calls,
      triangles,
      error,
      width: canvas.width,
      height: canvas.height,
    })
    if (error || gl.isContextLost() || !calls || triangles <= 2)
      stop('render failed')
  }
  window.driveCalifornia = (n) => {
    if (!frames) {
      started = performance.now()
      const origin = area.plan?.locate(p.x, p.z)?.venue?.uid
      record('start', {
        origin,
        model,
        density: trip.density,
        limit: trip.limit,
        length,
      })
      if (
        !normalStart ||
        !parked ||
        origin !== itinerary.origin ||
        trip.mileage ||
        pack.tripEnd ||
        trip.destination?.venue !== itinerary.firstStop.venue ||
        !trip.density
      )
        stop('expected a fresh guest room')
    }
    if (frames === 8) record('G')
    for (let i = 0; i < n && !block && !pack.tripEnd; i++) {
      const car = parked || p
      const { x, z, s } = car
      const before = area.id,
        clock = time,
        visit = !!footPilot?.visit,
        charging = !!trip.charging
      frames++
      frame(previous + 100)
      if (
        !Number.isFinite(
          time + p.x + p.z + p.s + trip.mileage + trip.tanks[model],
        ) ||
        Math.abs(time - clock - 0.1) > 1e-6
      )
        stop('frame did not advance')
      const next = parked || p
      if (before === area.id && Math.hypot(next.x - x, next.z - z) > 5)
        stop('vehicle discontinuity')
      if (before !== area.id) {
        record('gateway', { from: before })
        const departure =
          before === 'sm' && area.id === 'route' && p.s < 100 && paid
        const arrival =
          before === 'route' && area.id === 'sf' && high > length - 100
        if (!departure && !arrival) stop('unexpected gateway')
      }
      if (area.id === 'route' && traffic.some((t) => t.enabled)) trafficFrames++
      for (const key of needs) minimum[key] = Math.min(minimum[key], trip[key])
      minTank = Math.min(minTank, trip.tanks[model])
      if (
        !patio &&
        seat?.patio &&
        seat.table?.uid === itinerary.firstStop.venue
      ) {
        patio = true
        record('patio')
      }
      const cafe = pack.cafes?.[itinerary.firstStop.venue]
      if (
        !paid &&
        patio &&
        trip.destination?.finish &&
        cafe?.orders === 1 &&
        pack.receipt
      ) {
        paid = true
        record('breakfast', { receipt: pack.receipt, items: cafe.items })
      }
      if (!visit && footPilot?.visit) {
        services++
        record('service', { services })
      }
      if (visit && !footPilot?.visit) record('visit ended')
      if (charging !== !!trip.charging) record(charging ? 'unplug' : 'plug')
      const active = !!(recovery || town?.rescue)
      if (active !== recovering)
        record(active ? 'recovering' : 'recovery ended', {
          reason: recovery?.reason,
        })
      recovering = active
      if (area.id === 'route' && !parked) {
        if (before === area.id && Math.abs(p.s - s) > 6)
          stop('station discontinuity')
        high = Math.max(p.s, high)
      }
      if (!parked && !transfer && Math.abs(p.speed) < 0.22) {
        if (++stopped === 32) record('stopped', { since: (frames - 31) / 10 })
      } else {
        if (stopped >= 32) record('stop ended', { duration: stopped / 10 })
        stopped = 0
      }
      if (trip.mileage >= lastMove + 10) {
        lastMove = trip.mileage
        lastProgress = frames
      }
      if (frames - lastProgress >= 3000)
        stop('under 10 m driven in 300 seconds')
      if (
        frames > 10 &&
        !trip.auto &&
        !footPilot &&
        !transfer &&
        !store.action &&
        !trip.awaitPower &&
        !trip.charging &&
        !pack.tripEnd
      )
        stop('assist disengaged')
      if (frames % 3000 === 0)
        record('progress', { services, trafficFrames, renders })
    }
    const done = !!pack.tripEnd
    if (done || block || frames === limit) {
      record(done ? 'arrival' : 'last', {
        end: pack.tripEnd,
        distance:
          area.id === 'sf'
            ? round(Math.hypot(p.x - journeyEnd.x, p.z - journeyEnd.z))
            : undefined,
        stamps: JSON.parse(localStorage.getItem(progressKey))?.stamps,
        services,
        trafficFrames,
        renders,
        minTank: round(minTank),
        minimum,
      })
    }
    return { events: events.splice(0), frames, done, block, paid }
  }
}

const server = await createServer({
  server: { host: '127.0.0.1', port: 5773, hmr: false },
  logLevel: 'error',
})
let browser
try {
  await server.listen()
  browser = await chromium.launch({
    executablePath:
      process.env.CHROMIUM_PATH ||
      (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
    args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
  })
  const page = await browser.newPage({
    viewport: { width: 960, height: 600 },
    reducedMotion: 'reduce',
  })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.stack)
  })
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    let body = await response.text()
    for (const token of [
      'function reset() {',
      'function jump(id, s, reverse, pier, uid, landmark) {',
      'function go(id, s = 0, reverse = false, pier = false) {',
      "if (state === 'restored') {",
      'Object.assign(p, test)',
      'Object.assign(p, next)',
    ]) {
      assert.equal(body.split(token).length, 2, token)
      const mark = 'window.tripBlock?.(' + JSON.stringify(token) + ');'
      body = body.replace(
        token,
        token.endsWith('{') ? token + mark : mark + token,
      )
    }
    const loop = 'renderer.setAnimationLoop(frame)'
    assert(body.includes(loop))
    await route.fulfill({
      response,
      body: body.replace(
        loop,
        '(' + observe.toString() + ')(' + seconds * 10 + ')',
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0], { timeout: 120000 })
  await page.waitForFunction(() => window.driveCalifornia, null, {
    timeout: 90000,
  })
  await page.fill('#characterName', 'Alex')
  await page.click('#saveStyle')
  console.log(
    JSON.stringify({
      utc: new Date(),
      node: process.version,
      platform: process.platform,
      arch: process.arch,
      chromium: browser.version(),
      seconds,
    }),
  )
  let result
  do {
    if (result?.frames === 8) await page.keyboard.press('g')
    result = await page.evaluate(
      (n) => window.driveCalifornia(n),
      result ? Math.min(250, seconds * 10 - result.frames) : 8,
    )
    for (const event of result.events) console.log(JSON.stringify(event))
    assert.deepEqual(errors, [])
    assert(!result.block, result.block)
  } while (!result.done && result.frames < seconds * 10)
  if (result.done) {
    const { end, area, distance, stamps, services, trafficFrames, renders } =
      result.events.at(-1)
    assert(
      area === 'sf' &&
        /Fort Point/.test(end.name) &&
        distance < 45 &&
        stamps.includes('fort-point'),
    )
    assert(result.paid && services && trafficFrames && renders >= 4)
    for (const id of ['dewey', 'berkeley', 'incline', 'pch'])
      assert(stamps.includes(id), id)
  } else {
    console.error('INCOMPLETE at simulation limit')
    process.exitCode = 2
  }
} finally {
  await browser?.close()
  await server.close()
}
