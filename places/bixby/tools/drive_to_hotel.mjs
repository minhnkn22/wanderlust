// Normal-speed browser drive. Run from the repo root with Chrome installed.
// node places/bixby/tools/drive_to_hotel.mjs URL NEW_FOLDER [--photos]
// Allow a full day. The short story_browser_check.mjs tests use separate trips.
import assert from 'node:assert/strict'
import { appendFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { chromium } from 'playwright'

const [, , address, folder, photos] = process.argv
if (!address || !folder || (photos && photos !== '--photos')) throw Error('Pass URL NEW_FOLDER [--photos]')
const url = new URL(address)
url.searchParams.set('drive', 'coast')
const data = 'places/bixby/game/data'
const read = f => JSON.parse(readFileSync(join(data, f), 'utf8'))
const journey = read('journey.json')
const hotel = read('venues/sf_golden_gate.json')
const from = journey.drives.coast
mkdirSync(folder)
let errorCount = 0
const browser = await chromium.launch({
  channel: 'chrome', headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio'],
})
const record = (name, row) => appendFileSync(join(folder, name + '.jsonl'), JSON.stringify(row) + '\n')
const started = performance.now()
const seconds = () => Math.round((performance.now() - started) / 1000)
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } })
  const problem = message => {
    const row = { elapsed: seconds(), message: message.slice(0, 400) }
    if (++errorCount <= 50) record('errors', row)
  }
  page.on('pageerror', e => problem(e.message))
  page.on('console', m => {
    if (m.type() === 'error' || /SCRIPT ERROR|SHADER ERROR|INVALID_OPERATION/.test(m.text())) problem(m.text())
  })
  await page.goto(url.href, { waitUntil: 'commit' })
  await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready &&
    !window.storyState.changing, null, { timeout: 180000 })
  const initial = await page.evaluate(rescue => {
    // Watch the published state. This never changes the clock, car or location.
    const road = window.roadCheck = { frames: [], rescued: false, changes: [], lowestCharge: 100 }
    let last = 0, prior = ''
    function frame(ms) {
      const s = window.storyState
      if (last) road.frames.push(ms - last)
      last = ms
      if (s.notice === rescue) road.rescued = true
      if (s.ready && !s.changing) {
        road.lowestCharge = Math.min(s.battery, road.lowestCharge)
        const section = s.stretch || s.activeScene
        if (section !== prior) {
          road.changes.push([section, s.drivenMetres, s.hour, s.battery])
          prior = section
        }
      }
      requestAnimationFrame(frame)
    }
    requestAnimationFrame(frame)
    return { ...window.storyState, release: document.querySelector('base')?.getAttribute('href') || 'offline' }
  }, journey.trip.power.rescue_notice)
  assert(initial.activeScene === from.scene && initial.seated && initial.view === from.view)
  assert(initial.drivenMetres === 0 && initial.previewCount === 3)
  const ready = seconds()
  if (photos) await page.keyboard.press('KeyU')
  await page.keyboard.press('KeyG')
  await page.waitForFunction(() => window.storyState.itself, null, { timeout: 15000 })
  let next = 0, moved = seconds(), progress = 0, sectionCount = 0
  for (;;) {
    const s = await page.evaluate(() => {
      const { activeScene, stretch, x, z, station, hour, drivenMetres, speed, itself, battery, charging,
        parkingState, notice, waitedGround, draws, view, seated, changing, previewCount } = window.storyState
      const road = window.roadCheck
      const frames = road.frames.splice(0).sort((a, b) => a - b)
      const pct = f => Math.round((frames[Math.floor(frames.length * f)] || 0) * 10) / 10
      return { activeScene, stretch, x, z, station, hour, drivenMetres, speed, itself, battery, charging,
        parkingState, notice, waitedGround, draws, view, seated, changing, previewCount,
        changes: road.changes.splice(0), rescued: road.rescued, lowestCharge: road.lowestCharge, frames: frames.length,
        medianMs: pct(.5), p95Ms: pct(.95), worstMs: pct(.999999) }
    })
    const elapsed = seconds()
    const arrived = s.activeScene === hotel.scene && !s.changing && !s.itself && s.speed < .1 &&
      Math.hypot(s.x - hotel.at[0], s.z - hotel.at[2]) < 20
    if (s.changes.length) {
      sectionCount += s.changes.length
      console.log(elapsed, 's', s.changes.map(r => r[0]).join(' '), Math.round(s.drivenMetres), 'm', s.hour.toFixed(2), 'h')
    }
    if ((s.drivenMetres >= next && !s.changing) || arrived) {
      if (photos) {
        s.image = String(Math.round(s.drivenMetres)).padStart(7, '0') + '.jpg'
        await page.screenshot({ type: 'jpeg', quality: 91, path: join(folder, s.image) })
      }
      next = (Math.floor(s.drivenMetres / 1000) + 1) * 1000
    }
    record('drive', { elapsed, ...s })
    assert(!s.rescued, 'Emergency charge')
    if (s.drivenMetres >= progress + 4) {
      moved = elapsed
      progress = s.drivenMetres
    }
    assert(elapsed - moved < 300, 'Five minutes without advancing')
    assert(elapsed < 16 * 3600, 'Longer than sixteen hours')
    if (arrived) {
      assert(s.seated && s.drivenMetres > 725000 && sectionCount > 200)
      const summary = { release: initial.release, ready, elapsed, sectionCount, end: s, errorCount }
      writeFileSync(join(folder, 'arrival.json'), JSON.stringify(summary, null, 2) + '\n')
      assert.equal(errorCount, 0, 'Inspect browser errors')
      console.log('HOTEL OK', sectionCount, 'visits', s.drivenMetres, 'm')
      break
    }
    await page.waitForTimeout(3000)
  }
} finally {
  await browser.close()
}
