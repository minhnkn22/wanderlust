// Normal-speed browser drive. Run from the repo root with Chrome installed.
// node places/bixby/tools/drive_to_hotel.mjs URL NEW_FOLDER [--photos] [--story] [--night | --breakfast]
//      [--start DRIVE] [--place STRETCH:X:Z:HOUR:BATTERY] [--until STRETCH]
// Allow a full day from the Incline. --story also walks to the car, eats and checks in.
// --start takes any direct start in journey.json. --place then moves the car, to take up a drive
// that was cut short, and --until ends it on entering a stretch. Neither proves a whole day.
import assert from 'node:assert/strict'
import { appendFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { chromium } from 'playwright'
import { visitor } from './story_on_foot.mjs'

const [, , address, folder, ...args] = process.argv
const option = name => {
  const i = args.indexOf(name)
  return i < 0 ? '' : args.splice(i, 2)[1] || 'missing'
}
const start = option('--start')
const place = option('--place').split(':')
const until = option('--until')
if (!address || !folder || args.some(a => !['--photos', '--night', '--story', '--breakfast'].includes(a)) ||
    (args.includes('--night') && args.includes('--breakfast'))) {
  throw Error('Pass URL NEW_FOLDER [--photos] [--story] [--night | --breakfast] [--start DRIVE] [--place STRETCH:X:Z:HOUR:BATTERY] [--until STRETCH]')
}
const photos = args.includes('--photos')
const night = args.includes('--night')
const morningOnly = args.includes('--breakfast')
const story = morningOnly || args.includes('--story')
if (start && (night || morningOnly)) throw Error('--start replaces --night and --breakfast')
const drive = start || (night ? 'night' : story ? 'story' : 'coast')
const interval = night ? 50 : 1000
const url = new URL(address)
if (drive === 'story') url.searchParams.delete('drive')
else url.searchParams.set('drive', drive)
const data = 'places/bixby/game/data'
const read = f => JSON.parse(readFileSync(join(data, f), 'utf8'))
const journey = read('journey.json')
const hotel = read('venues/sf_golden_gate.json')
const cafe = read('venues/sm_bubueys.json')
const from = journey.drives[drive]
if (drive !== 'story' && !from) throw Error('No direct start called ' + drive)
if (place[0] && (!start || place.length !== 5 || !place.slice(1).every(n => n && Number.isFinite(+n)))) {
  throw Error('--place takes STRETCH:X:Z:HOUR:BATTERY after --start')
}
// A single kilometre can contain both the approach to a landmark and the
// entire view. Use its existing survey coordinates for a closer sequence.
const viewpoints = [...Object.values(journey.drives), ...journey.checkpoints]
  .filter(p => p.scene && Array.isArray(p.at))
const nearView = s => viewpoints.some(p => p.scene === s.activeScene &&
  (!p.stretch || p.stretch === s.stretch) && Math.hypot(s.x - p.at[0], s.z - p.at[2]) <= 600)
mkdirSync(folder)
let errorCount = 0
let missedPictures = 0
let walks
const browser = await chromium.launch({
  channel: 'chrome', headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio'],
})
// Hours of driving should outlast a disk that somebody else fills for a while.
const fullDisk = e => { if (e.code !== 'ENOSPC') throw e; return false }
const record = (name, row) => {
  try { appendFileSync(join(folder, name + '.jsonl'), JSON.stringify(row) + '\n') } catch (e) { fullDisk(e) }
}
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
  const ready = seconds()
  walks = visitor(page, read, record, seconds, photos ? folder : '')
  let breakfastDue = drive === 'story'
  assert.equal(initial.drivenMetres, 0)
  if (breakfastDue) {
    assert(initial.cardIndex === 0 && !initial.seated && initial.previewCount === 1)
    await walks.depart()
  } else {
    assert(initial.activeScene === from.scene && initial.seated && initial.view === from.view)
    assert.equal(initial.previewCount, journey.checkpoints.findIndex(c => c.id === from.next))
    if (night) assert(initial.stretch === from.stretch && initial.hour > 21 && Math.abs(initial.station - 6980) < 1)
  }
  if (place[0]) {
    // Test setup only, before the first metre.
    const [stretch, x, z, hour, battery] = [place[0], ...place.slice(1).map(Number)]
    await page.evaluate(([stretch, x, z]) => window.storyDebug.goStretch(stretch, x, z), [stretch, x, z])
    await page.waitForFunction(id => window.storyState.stretch === id && !window.storyState.changing, stretch, { timeout: 150000 })
    await page.evaluate(([hour, battery]) => { window.storyDebug.setHour(hour); window.storyDebug.setBattery(battery) }, [hour, battery])
    await page.waitForFunction(([hour, battery]) => Math.abs(window.storyState.hour - hour) < .05 &&
      Math.abs(window.storyState.battery - battery) < .1, [hour, battery], { timeout: 15000 })
    await page.evaluate(() => { window.roadCheck.changes.length = 0; window.roadCheck.lowestCharge = 100 })
  }
  async function clearView() {
    if (!photos) return
    await page.keyboard.press('KeyU')
    // The confirmation outlasts the fade, especially on a busy renderer.
    await page.waitForFunction(() => window.storyState.wordsHidden && !window.storyState.notice,
      null, { timeout: 30000 })
  }
  await clearView()
  let startedDriving = false
  let next = 0, nextView = 0, moved = seconds(), progress = 0, sectionCount = 0
  for (;;) {
    const s = await page.evaluate(() => {
      const { activeScene, stretch, x, z, station, hour, drivenMetres, speed, itself, battery, charging,
        parkingState, notice, waitedGround, draws, view, seated, changing, previewCount, wordsHidden, nextStop } = window.storyState
      const road = window.roadCheck
      const frames = road.frames.splice(0).sort((a, b) => a - b)
      const pct = f => Math.round((frames[Math.floor(frames.length * f)] || 0) * 10) / 10
      return { activeScene, stretch, x, z, station, hour, drivenMetres, speed, itself, battery, charging,
        parkingState, notice, waitedGround, draws, view, seated, changing, previewCount, wordsHidden, nextStop,
        changes: road.changes.splice(0), rescued: road.rescued, lowestCharge: road.lowestCharge, frames: frames.length,
        medianMs: pct(.5), p95Ms: pct(.95), worstMs: pct(.999999) }
    })
    const elapsed = seconds()
    const parked = !s.changing && !s.itself && s.speed < .1
    const arrived = parked && s.activeScene === hotel.scene &&
      Math.hypot(s.x - hotel.at[0], s.z - hotel.at[2]) < 20
    const atCafe = breakfastDue && parked && s.activeScene === cafe.scene &&
      Math.hypot(s.x - cafe.at[0], s.z - cafe.at[2]) < 35
    if (s.changes.length) {
      sectionCount += s.changes.length
      console.log(elapsed, 's', s.changes.map(r => r[0]).join(' '), Math.round(s.drivenMetres), 'm', s.hour.toFixed(2), 'h')
    }
    if (photos && !s.changing && (arrived || atCafe || s.drivenMetres >= next ||
        (!night && s.drivenMetres >= nextView && nearView(s)))) {
      s.image = String(Math.round(s.drivenMetres)).padStart(7, '0') + '.jpg'
      const picture = await page.screenshot({ type: 'jpeg', quality: 91 })
      try { writeFileSync(join(folder, s.image), picture) } catch (e) { fullDisk(e); missedPictures++; delete s.image }
      next = (Math.floor(s.drivenMetres / interval) + 1) * interval
      nextView = s.drivenMetres + 90
    }
    record('drive', { elapsed, ...s })
    assert(!s.rescued, 'Emergency charge')
    if (photos && !s.changing) assert(s.wordsHidden, 'The guide returned during the drive')
    if (s.drivenMetres >= progress + 4) {
      moved = elapsed
      progress = s.drivenMetres
    }
    assert(elapsed - moved < 300, 'Five minutes without advancing')
    assert(elapsed < (night ? 600 : 16 * 3600), 'Drive exceeded the time budget')
    if (atCafe) {
      assert(s.seated && s.drivenMetres > 2000)
      await walks.breakfast()
      if (morningOnly) {
        assert.equal(errorCount, 0, 'Inspect browser errors')
        console.log('BREAKFAST OK')
        break
      }
      breakfastDue = false
      startedDriving = false
      await clearView()
      moved = seconds()
    }
    if (arrived) {
      assert(!breakfastDue, 'Passed the café without stopping')
      const [minimum, sections] = start ? [400, 1] : night ? [400, 2] : [story ? 737000 : 725000, 201]
      assert(s.seated && s.drivenMetres > minimum && sectionCount >= sections)
      assert(!until, 'Passed the end of this part')
      const summary = { release: initial.release, drive, ready, elapsed, sectionCount, missedPictures, end: s, errorCount }
      writeFileSync(join(folder, 'arrival.json'), JSON.stringify(summary, null, 2) + '\n')
      assert.equal(errorCount, 0, 'Inspect browser errors')
      console.log('HOTEL OK', sectionCount, 'visits', s.drivenMetres, 'm')
      if (story) {
        const end = await walks.checkIn()
        assert.equal(errorCount, 0, 'Inspect browser errors after check-in')
        assert(end.freeRoam && !end.seated && !end.endCardOpen)
        console.log('WINDOW OK', end.elapsed, 's')
      }
      break
    }
    if (until && !s.changing && s.stretch === until) {
      const summary = { release: initial.release, drive, place: place.join(':'), until, ready, elapsed, sectionCount, missedPictures, end: s, errorCount }
      writeFileSync(join(folder, 'arrival.json'), JSON.stringify(summary, null, 2) + '\n')
      assert.equal(errorCount, 0, 'Inspect browser errors')
      console.log('PART OK', sectionCount, 'visits', s.drivenMetres, 'm to', until)
      break
    }
    if (!startedDriving) {
      await page.keyboard.press('KeyG')
      await page.waitForFunction(() => window.storyState.itself, null, { timeout: 15000 })
      startedDriving = true
    }
    await page.waitForTimeout(3000)
  }
} catch (error) {
  if (walks) await walks.mark('interrupted').catch(() => {})
  throw error
} finally {
  await browser.close()
}
