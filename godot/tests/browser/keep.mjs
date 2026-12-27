// node godot/tests/browser/keep.mjs PAGE OUT: a trip in Chrome lives through going somewhere else, a page out of sight and a page that is opened again.
//   It reads what the browser itself has kept, and leaves pictures for the eye. About a minute.
import assert from 'node:assert/strict'
import { createServer } from 'node:http'
import { mkdirSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { chromium } from 'playwright'
const [page_, out] = process.argv.slice(2)
const { handler } = await import(pathToFileURL(join(process.env.ATUM ?? '../anka-world', 'tools/play/web/serve.mjs')))
const server = createServer(handler(page_)).listen(8765, '127.0.0.1')
const profile = mkdtempSync(join(tmpdir(), 'keep-'))
mkdirSync(out, { recursive: true })
const context = await chromium.launchPersistentContext(profile, { viewport: { width: 1280, height: 720 }, channel: 'chrome', headless: true, args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio'] })
const page = context.pages()[0] ?? await context.newPage()
// Chrome without a window never hides a page, so the test says it.
await page.addInitScript(() => {
  window.away_ = false
  Object.defineProperty(document, 'hidden', { get: () => window.away_ })
  Object.defineProperty(document, 'visibilityState', { get: () => (window.away_ ? 'hidden' : 'visible') })
  window.look_ = (away) => { window.away_ = away; document.dispatchEvent(new Event('visibilitychange')) }
})
const wait = (s) => new Promise((k) => setTimeout(k, s * 1000))
const begin = async () => {
  await page.goto('http://127.0.0.1:8765/', { waitUntil: 'commit' })
  await page.waitForFunction(() => window.curtain === 'open', null, { timeout: 60000 })
  await wait(1)
}
// The numbers of the trip as they lie in the browser's store.
const kept = async () => {
  const files = await page.evaluate(() => new Promise((done, bad) => {
    const open = indexedDB.open('/userfs')
    open.onerror = bad
    open.onsuccess = () => {
      const store = open.result.transaction('FILE_DATA').objectStore('FILE_DATA'), all = {}
      store.openCursor().onsuccess = ({ target: { result: at } }) => {
        if (!at) { open.result.close(); return done(all) }
        if (at.value.contents && /\.(auto|manual)$/.test(at.key)) all[at.key] = Array.from(new Uint8Array(at.value.contents.buffer ?? at.value.contents))
        at.continue()
      }
    }
  }))
  const auto = Object.entries(files).find(([k]) => k.endsWith('.auto'))
  assert(auto, 'The browser has kept no trip: ' + Object.keys(files))
  const bytes = Buffer.from(auto[1]), trip = {}
  for (const name of ['mileage', 'water', 'station', 'cash', 'energy']) {
    // A name with its length before it, filled up to four bytes, then the kind of number and the number.
    const length = Buffer.alloc(4)
    length.writeUInt32LE(name.length)
    const at = bytes.indexOf(Buffer.concat([length, Buffer.from(name)])) + 4 + Math.ceil(name.length / 4) * 4
    const kind = bytes.readUInt32LE(at), long = kind >> 16 & 1
    trip[name] = (kind & 255) === 2 ? (long ? Number(bytes.readBigInt64LE(at + 4)) : bytes.readInt32LE(at + 4)) : long ? bytes.readDoubleLE(at + 4) : bytes.readFloatLE(at + 4)
  }
  return trip
}
try {
  await begin()
  await page.mouse.click(640, 200)
  await page.keyboard.press('g', { delay: 120 })
  // A busy computer gets less far in the same time.
  let driven = {}
  for (let i = 0; i < 12 && !(driven.mileage > 20); i++) { await wait(6); driven = await kept().catch(() => ({})) }
  assert(driven.mileage > 20, 'Nothing driven is kept: ' + JSON.stringify(driven))
  await page.evaluate(() => look_(true))
  await wait(3)
  const left = await kept()
  await wait(6)
  assert.deepEqual(await kept(), left, 'It drives on where nobody looks')
  await page.screenshot({ path: join(out, 'keep-away.png') })
  await page.evaluate(() => look_(false))
  await page.keyboard.press('Escape', { delay: 120 })
  await wait(1)
  await page.keyboard.press('Shift+Slash', { delay: 120 })
  await wait(1)
  await page.screenshot({ path: join(out, 'keep-guide.png') })
  await page.keyboard.press('Shift+Slash', { delay: 120 })
  await page.keyboard.press('Shift+Digit4', { delay: 120 })
  let there = left
  for (let i = 0; i < 8 && Math.abs(there.station - left.station) <= 500; i++) { await wait(6); there = await kept() }
  await page.screenshot({ path: join(out, 'keep-there.png') })
  assert(there.mileage >= left.mileage && there.water <= left.water && Math.abs(there.station - left.station) > 500, 'Going somewhere else began a new trip: ' + JSON.stringify({ left, there }))
  await begin()
  await wait(7)
  const again = await kept()
  await page.screenshot({ path: join(out, 'keep-again.png') })
  assert(again.mileage >= there.mileage && Math.abs(again.station - there.station) < 1, 'Another trip after opening it again: ' + JSON.stringify({ there, again }))
  console.log('PASS keep', JSON.stringify({ driven, left, there, again }))
} finally {
  await context.close()
  server.close()
  rmSync(profile, { recursive: true, force: true })
}
