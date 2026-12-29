// CHROMIUM=/path/to/chromium node tests/story_save.mjs
// A blank origin in a disposable context. No game files, profile or server.
import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { saveForReload } from '../tools/story_save.mjs'

const browser = await chromium.launch({ executablePath: process.env.CHROMIUM, args: ['--disable-gpu'] })
try {
  const page = await browser.newPage()
  await page.route('http://localhost/**', (route) => route.fulfill({ contentType: 'text/html', body: '<title>Save test</title>' }))
  await page.goto('http://localhost/')
  await page.evaluate(async () => {
    const db = await new Promise((resolve, reject) => {
      const open = indexedDB.open('/userfs', 21)
      open.onupgradeneeded = () => open.result.createObjectStore('FILE_DATA')
      open.onerror = () => reject(open.error)
      open.onsuccess = () => resolve(open.result)
    })
    // The exported project is named Wanderlust. Its actual user:// directory
    // lies below the Emscripten mount. A fresh file at the root is unrelated.
    const project = '/userfs/godot/app_userdata/Wanderlust/'
    const put = (timestamp, suffix = '', base = project) => new Promise((resolve, reject) => {
      const tx = db.transaction('FILE_DATA', 'readwrite')
      const contents = new Uint8Array(64)
      contents.set(new TextEncoder().encode('ATUMKEEP'))
      tx.objectStore('FILE_DATA').put({ timestamp, contents }, base + 'story-preview-v1.auto' + suffix)
      tx.oncomplete = resolve
      tx.onabort = () => reject(tx.error)
    })
    const old = new Date(Date.now() - 5000)
    await put(old)
    window.__storyCmds = []
    window.storyDebug = { saveNow() {
      window.__storyCmds.push('save')
      if (window.stuck) return
      setTimeout(() => {
        window.__storyCmds.shift()
        // A previous write arrives late. The backup and a file outside this project are fresh.
        put(new Date(+old + 100))
        put(new Date(), '.old')
        put(new Date(), '', '/userfs/')
        if (!window.drop) setTimeout(() => put(new Date()), 1500)
      }, 25)
    } }
  })
  const began = Date.now()
  const saved = await page.evaluate(saveForReload, 8000)
  assert.ok(saved.ok, saved.message)
  assert.ok(Date.now() - began >= 1500, 'accepted an old file, backup or wrong project')
  assert.equal(await page.evaluate(() => sessionStorage.getItem('storyKeepSave')), '1')
  await page.evaluate(() => { window.drop = true })
  const lost = await page.evaluate(saveForReload, 600)
  assert.equal(lost.ok, false, 'the previous save must not satisfy a new request')
  assert.match(lost.message, /story-preview-v1\.auto.*timed out.*timestamp/i)
  await page.evaluate(() => { window.stuck = true })
  const stuck = await page.evaluate(saveForReload, 350)
  assert.equal(stuck.ok, false)
  assert.match(stuck.message, /timed out.*queued/i)
  console.log('STORY SAVE OK')
} finally {
  await browser.close()
}
