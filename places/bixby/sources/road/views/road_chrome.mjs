// The road's page in Chrome: every view asked for at every hour, as a picture and with what it cost, then a drive along the stretch if a speed is given.
//   ATUM=atum-world [PLAYWRIGHT=.../playwright/index.js] [QUERY='?stretch=bixby&plants=0'] node road_chrome.mjs PAGE OUT views hours [mph]     (PAGE is made by road_page.sh)
import { createServer } from 'node:http'
import { createRequire } from 'node:module'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
const { chromium } = createRequire(import.meta.url)(process.env.PLAYWRIGHT ?? join(process.env.HOME, 'wanderlust/node_modules/playwright/index.js'))
const [pageDir, out, views, hours, mph] = process.argv.slice(2)
const atum = process.env.ATUM
const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')))
const server = createServer(handler(pageDir))
await new Promise((resolve) => server.listen(8048, '127.0.0.1', resolve))
const profile = mkdtempSync(join(tmpdir(), 'road-'))
const context = await chromium.launchPersistentContext(profile, { viewport: { width: 1280, height: 720 }, channel: 'chrome', headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'] })
const page = context.pages()[0] ?? (await context.newPage())
const said = []
page.on('console', (m) => { if (['error', 'warning'].includes(m.type())) said.push(m.text().slice(0, 300)) })
page.on('pageerror', (e) => said.push('PAGE ' + String(e).slice(0, 300)))
mkdirSync(out, { recursive: true })
const numbers = {}
try {
  const began = Date.now()
  await page.goto('http://127.0.0.1:8048/' + (process.env.QUERY ?? ''))
  await page.waitForFunction(() => window.atumLook, null, { timeout: 240000 })
  numbers._start = { ready_ms: Date.now() - began }
  for (const view of views.split(',').filter(Boolean)) for (const hour of hours.split(',')) {
    await page.evaluate(([v, h]) => { window.atumLook.done = null; window.atumLook.show(v, h) }, [view, Number(hour)])
    await page.waitForFunction(() => window.atumLook.done, null, { timeout: 120000 })
    await page.waitForTimeout(1500)
    const name = `${view}_${hour.replace('.', '')}`
    numbers[name] = JSON.parse(await page.evaluate(() => window.atumLook.done))
    numbers[name].heap_mb = await page.evaluate(() => Math.round(performance.memory.usedJSHeapSize / 1048576))
    await page.screenshot({ path: join(out, name + '.png') })
    console.log(name, JSON.stringify(numbers[name]))
  }
  if (mph) {
    await page.evaluate((v) => { window.atumLook.done = null; window.atumLook.drive('', v) }, Number(mph))
    for (let k = 0; k < 8; k++) { await page.waitForTimeout(20000); await page.screenshot({ path: join(out, `drive_${k}.png`) }); if (await page.evaluate(() => window.atumLook.done)) break }
    await page.waitForFunction(() => window.atumLook.done, null, { timeout: 600000 })
    numbers._drive = JSON.parse(await page.evaluate(() => window.atumLook.done))
    console.log("drive", JSON.stringify({ ...numbers._drive, trail: undefined }))
  }
} catch (e) { console.log('FAILED', String(e).slice(0, 400)) }
numbers._said = [...new Set(said)].slice(0, 40)
writeFileSync(join(out, 'numbers.json'), JSON.stringify(numbers, null, 1))
console.log('said', numbers._said.length, numbers._said.slice(0, 12).join('\n'))
await context.close(); server.close(); rmSync(profile, { recursive: true, force: true })
