// Use the normal animation loop. Only the initial approach uses fast travel.
import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { createServer } from 'vite'

// Lab-only boundaries. Keep the ordinary drive and the post-frame clock.
const profile = process.env.PROFILE === '1'
const light = process.env.LIGHT === '1'
function instrument(source, needle, replacement) {
  assert.equal(source.split(needle).length, 2, needle)
  return source.replace(needle, replacement)
}

const server = await createServer({
  server: { host: '127.0.0.1', port: 5781, hmr: false },
  logLevel: 'error',
})
let browser
try {
  await server.listen()
  browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
    channel: process.env.CHROMIUM_PATH ? undefined : 'chromium',
    args:
      process.platform === 'darwin'
        ? ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist']
        : [],
  })
  const page = await browser.newPage({
    viewport: { width: 1280, height: 720 },
    reducedMotion: 'reduce',
  })
  const errors = []
  page.on('pageerror', (error) => errors.push(error.message))
  if (profile) {
    await page.route('**/src/architecture.js*', async (route) => {
      const response = await route.fetch()
      const source = await response.text()
      // Also run against the original synchronous sector builder.
      const staged = source.includes('function advanceSector(slot)')
      const work = staged
        ? 'const { node, bounds, rows } = advanceBuild(slot, true)'
        : 'slot.node = add(rows, k)'
      const body = instrument(
        source,
        work,
        `const start = performance.now()
        ${work}
        window.sectors?.push([${staged ? 'slot.index' : 'k'}, performance.now() - start])`,
      )
      await route.fulfill({ response, body })
    })
    await page.route('**/src/coast.js*', async (route) => {
      const response = await route.fetch()
      let body = instrument(
        await response.text(),
        'const g = create()',
        `const start = performance.now()
        const g = create()
        window.sampleFrame?.loads.push([key, performance.now() - start])`,
      )
      if (body.includes('function prepareTerrain(')) {
        body = instrument(
          body,
          'advanceBuild(slot)',
          `
          const began = performance.now()
          advanceBuild(slot)
          window.sampleFrame?.loads.push(['terrainPrep', performance.now() - began])`,
        )
      }
      await route.fulfill({ response, body })
    })
  }
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    let source = await response.text()
    if (profile) {
      for (const [key, boundary] of [
        ['update', 'if (hidden && !transfer) return'],
        ['updated', '    overlap()\n    pedestrian ='],
        ['render', '    renderView()'],
      ]) {
        source = instrument(
          source,
          boundary,
          `if (window.sampleFrame) window.sampleFrame.${key} = performance.now()
          ${boundary}`,
        )
      }
    }
    const loop = 'renderer.setAnimationLoop(frame)'
    assert.equal(source.split(loop).length, 2)
    await route.fulfill({
      response,
      body: source.replace(
        loop,
        `
      const context = renderer.getContext()
      const debug = context.getExtension('WEBGL_debug_renderer_info')
      window.gpuName = debug && context.getParameter(debug.UNMASKED_RENDERER_WEBGL)
      window.useLight = () => { trip.graphics = 2 }
      window.readDrive = () => ({
        graphics:trip.graphics, economy:economyMode,
        x:p.x, z:p.z, station:p.s, mileage:trip.mileage, speed:p.speed, auto:trip.auto,
        traffic:traffic.filter(t=>t.enabled).length, parked:!!parked,
        recovering:!!recovery, frame:renderer.info.render.frame,
        width:canvas.width, height:canvas.height, time,
        lost:renderer.getContext().isContextLost()
      })
      if (${profile}) for (const name of ['getProgramParameter','getProgramInfoLog','getShaderInfoLog','bufferData','texImage2D','texSubImage2D','generateMipmap','getActiveUniform','linkProgram']) {
        const original = context[name]
        context[name] = function(...args) {
          const t0 = performance.now()
          const result = original.apply(this,args)
          const ms = performance.now()-t0
          if(ms>3) window.sampleFrame?.loads.push([name,ms])
          return result
        }
      }
      renderer.setAnimationLoop(now => {
        ${profile ? 'window.sampleFrame = { start:performance.now(), loads:[] }' : ''}
        frame(now)
        window.onDriveFrame?.()
      })`,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0], {
    waitUntil: 'domcontentloaded',
  })
  await page.fill('#characterName', 'Alex')
  await page.click('#saveStyle')
  if (light) await page.evaluate(() => window.useLight())
  async function travel(name, button) {
    await page.keyboard.press('t')
    await page.fill('#search', name)
    await page
      .locator('#stops button')
      .filter({ hasText: name })
      .first()
      .click()
    await page.click('#' + button)
  }
  await travel('The dune trail', 'fast')
  await page.waitForFunction(
    () => Math.abs(window.readDrive().station - 15339) < 1,
  )
  await travel('Moonbucks', 'autogo')
  await page.waitForFunction(
    () => {
      const p = window.readDrive()
      return !p.auto && !p.speed && Math.abs(p.station - 15444) < 1
    },
    null,
    { timeout: 120000 },
  )
  await travel('Malibu Pier', 'autogo')
  await page.waitForFunction(() => window.readDrive().auto)
  const report = await page.evaluate(
    () =>
      new Promise((resolve, reject) => {
        const start = window.readDrive()
        const deltas = []
        const stalls = []
        const samples = []
        const prep = []
        if (window.sampleFrame) window.sectors = []
        let last = start,
          previous = performance.now(),
          began = previous,
          active = 0,
          recoveries = 0
        window.onDriveFrame = () => {
          const now = performance.now()
          const next = window.readDrive()
          if (
            document.hidden ||
            next.lost ||
            next.parked ||
            Math.abs(next.station - last.station) > 6
          )
            return reject(
              Error(JSON.stringify({ hidden: document.hidden, last, next })),
            )
          if (now - began > 300000)
            return reject(Error('Time limit near ' + next.station))
          if (next.recovering && !last.recovering) recoveries++
          if (next.traffic) active++
          if (next.frame !== last.frame) {
            deltas.push(now - previous)
            if (window.sampleFrame) {
              const { start, update, updated, render, loads } =
                window.sampleFrame
              const sectors = window.sectors.splice(0)
              for (const [key, ms] of loads)
                if (key === 'terrainPrep') prep.push(ms)
              if (
                now - previous > 75 ||
                sectors.length ||
                loads.some(([k]) => /^r\d+$|^-?\d+:-?\d+$/.test(k))
              ) {
                samples.push({
                  station: next.station,
                  ms: now - previous,
                  outside: start - previous,
                  simulation: update - start,
                  update: updated - update,
                  animation: render - updated,
                  render: now - render,
                  loads,
                  sectors,
                })
              }
            }
            if (now - previous > 100)
              stalls.push({ station: next.station, ms: now - previous })
            previous = now
          }
          last = next
          if (next.auto) return
          window.onDriveFrame = null
          deltas.sort((a, b) => a - b)
          prep.sort((a, b) => a - b)
          resolve({
            start,
            end: last,
            renderer: window.gpuName,
            frames: deltas.length,
            wallSeconds: (previous - began) / 1000,
            active,
            recoveries,
            p95ms: deltas[Math.floor(deltas.length * 0.95)],
            maxMs: deltas.at(-1),
            stallsOver100ms: stalls.length,
            slowest: stalls.sort((a, b) => b.ms - a.ms).slice(0, 5),
            ...(window.sampleFrame && { samples }),
            ...(prep.length && {
              terrainPrep: {
                slices: prep.length,
                p95ms: prep[Math.floor(prep.length * 0.95)],
                maxMs: prep.at(-1),
                totalMs: prep.reduce((a, b) => a + b, 0),
              },
            }),
          })
        }
      }),
  )
  console.log(JSON.stringify({ browser: browser.version(), ...report }))
  assert(report.frames > 100 && report.active > 0)
  assert.equal(report.start.graphics, light ? 2 : 0)
  assert.equal(report.end.graphics, report.start.graphics)
  if (profile) {
    assert(
      report.samples.some((row) => row.loads.some(([key]) => key === 'r61')),
    )
    assert(report.samples.some((row) => row.sectors.length))
  }
  assert(report.end.mileage - report.start.mileage > 2200)
  assert(Math.abs(report.end.station - 17698) < 1 && !report.end.speed)
  assert.deepEqual(errors, [])
} finally {
  await browser?.close()
  await server.close()
}
