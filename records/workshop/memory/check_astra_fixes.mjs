// Focused Chrome verification for Astra review findings F2, F3, F4 (30 fps via CDP), and F6 (3 interleaved warm pairs).
import http from 'node:http'
import { createRequire } from 'node:module'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const require = createRequire('$HOME/wanderlust/package.json')
const { chromium } = require('playwright')
const { handler } = await import('$HOME/Wanderlust-native/work/neon-engine/tools/play/web/serve.mjs')

const args = process.argv.slice(2)
const arg = (k, d) => { const i = args.indexOf(k); return i >= 0 ? args[i + 1] : d }
const newDir = arg('--new', '')
const baseDir = arg('--base', '')
const outPath = arg('--out', '')
const only = arg('--only', 'all') // 'all', 'f6', 'f234'

if (!newDir) { console.error('Need --new <pageDir>'); process.exit(2) }

const serveDir = (dir) => new Promise((res) => {
  const srv = http.createServer(handler(dir))
  srv.listen(0, '127.0.0.1', () => res({ srv, url: `http://127.0.0.1:${srv.address().port}/` }))
})

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

async function launchChrome() {
  const userDataDir = mkdtempSync(join(tmpdir(), 'astra-chrome-'))
  const ctx = await chromium.launchPersistentContext(userDataDir, {
    channel: 'chrome',
    headless: true,
    viewport: { width: 1280, height: 720 },
    deviceScaleFactor: 1,
    args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'],
  })
  const page = ctx.pages()[0] || await ctx.newPage()
  const errors = []
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`))
  page.on('console', (m) => {
    const t = m.text()
    if (m.type() === 'error' || (/shader/i.test(t) && /(error|failed|MAX_TEXTURE_IMAGE_UNITS)/i.test(t))) errors.push(`console: ${t}`)
  })
  return { ctx, page, errors, close: async () => { await ctx.close(); rmSync(userDataDir, { recursive: true, force: true }) } }
}

async function waitReady(page, timeout = 90000) {
  await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout })
}

async function measureWarmBoot(url) {
  const ch = await launchChrome()
  try {
    const t0 = Date.now()
    await ch.page.goto(url, { waitUntil: 'commit' })
    await waitReady(ch.page)
    const readyMs = Date.now() - t0
    const ahead = await ch.page.evaluate(() => {
      const a = window.atumAhead
      return a ? { all: a.all, done: a.done, pipesAll: a.pipesAll ?? 0, pipesDone: a.pipesDone ?? 0, pipesWarmed: a.pipesWarmed ?? 0, pipesSkipped: a.pipesSkipped ?? 0, missed: a.missed } : null
    })
    return { readyMs, ahead, errors: ch.errors }
  } finally { await ch.close() }
}

const results = {}
const newSrv = await serveDir(newDir)
const baseSrv = baseDir ? await serveDir(baseDir) : null

try {
  // --- F6: 3 interleaved warm pairs (base vs new) ---
  if ((only === 'all' || only === 'f6') && baseSrv) {
    // 1 warm-up each so Metal shader cache & OS page cache are warm for both builds.
    await measureWarmBoot(baseSrv.url)
    await measureWarmBoot(newSrv.url)
    const pairs = []
    for (let i = 0; i < 3; i++) {
      const b = await measureWarmBoot(baseSrv.url)
      const n = await measureWarmBoot(newSrv.url)
      pairs.push({ pair: i + 1, baseMs: b.readyMs, newMs: n.readyMs, deltaMs: n.readyMs - b.readyMs, baseErr: b.errors.length, newErr: n.errors.length, newAhead: n.ahead })
    }
    const deltas = pairs.map((p) => p.deltaMs).sort((a, b) => a - b)
    const meanDelta = Math.round(pairs.reduce((s, p) => s + p.deltaMs, 0) / pairs.length)
    results.f6 = { pairs, medianDeltaMs: deltas[1], meanDeltaMs: meanDelta }
    console.log('F6:', JSON.stringify(results.f6))
  }

  if (only === 'all' || only === 'f234') {
    // --- F2: Reload at Bixby -> return to Santa Monica ---
    {
      const ch = await launchChrome()
      try {
        await ch.page.goto(newSrv.url, { waitUntil: 'commit' })
        await waitReady(ch.page)
        await ch.page.evaluate(() => window.storyDebug.jumpScene('big_sur'))
        await ch.page.waitForFunction(() => window.storyState?.activeScene === 'big_sur' && !window.storyState?.changing, null, { timeout: 90000 })
        await ch.page.evaluate(() => window.storyDebug.goStretch('bixby', -66, -166))
        await ch.page.waitForFunction(() => window.storyState?.stretch === 'bixby' && !window.storyState?.changing, null, { timeout: 90000 })
        await sleep(500)
        await ch.page.evaluate(() => { sessionStorage.setItem('storyKeepSave', '1'); window.storyDebug.saveNow() })
        await sleep(1200)
        const preferSaved = await ch.page.evaluate(() => localStorage.getItem('atumAheadPlace'))
        // Reload at Bixby!
        await ch.page.reload({ waitUntil: 'commit' })
        await waitReady(ch.page)
        const atBixby = await ch.page.evaluate(() => ({
          scene: window.storyState?.activeScene,
          stretch: window.storyState?.stretch,
          bigSurReady: window.atumAhead?.readyFor('big_sur'),
          drivePendingAtBixby: window.atumAhead?.pending('drive'),
          pipesAll: window.atumAhead?.pipesAll,
          pipesDone: window.atumAhead?.pipesDone,
        }))
        // Now return to Santa Monica!
        await ch.page.evaluate(() => window.storyDebug.jumpScene('sm'))
        await ch.page.waitForFunction(() => window.storyState?.activeScene === 'sm' && !window.storyState?.changing, null, { timeout: 90000 })
        await sleep(300)
        const backAtSm = await ch.page.evaluate(() => ({
          scene: window.storyState?.activeScene,
          stood: window.storyState?.stood,
          driveReadyAfterReturn: window.atumAhead?.readyFor('drive'),
          drivePendingAfterReturn: window.atumAhead?.pending('drive'),
          missed: window.atumAhead?.missed,
        }))
        results.f2 = { preferSaved, atBixby, backAtSm, errors: ch.errors }
        console.log('F2:', JSON.stringify(results.f2))
      } finally { await ch.close() }
    }

    // --- F3: Evening save opened on Dewey Street AND at Bush Street ---
    {
      const ch = await launchChrome()
      try {
        // 3a. Evening save on Dewey Street (test reload WITH cleared prefer so curtain must wait on 'evening' itself!)
        await ch.page.goto(newSrv.url, { waitUntil: 'commit' })
        await waitReady(ch.page)
        await ch.page.evaluate(() => window.storyDebug.setHour(20.5))
        await sleep(500)
        await ch.page.evaluate(() => { sessionStorage.setItem('storyKeepSave', '1'); window.storyDebug.saveNow() })
        await sleep(1200)
        const deweyPrefer = await ch.page.evaluate(() => localStorage.getItem('atumAheadPlace'))
        // Clear prefer to prove restore waits for 'evening' even without boot prefer!
        await ch.page.evaluate(() => localStorage.removeItem('atumAheadPlace'))
        await ch.page.reload({ waitUntil: 'commit' })
        await waitReady(ch.page)
        const deweyReload = await ch.page.evaluate(() => ({
          scene: window.storyState?.activeScene,
          hour: window.storyState?.hour,
          eveningReadyOnOpen: window.atumAhead?.readyFor('evening'),
          eveningPendingOnOpen: window.atumAhead?.pending('evening'),
          missed: window.atumAhead?.missed,
        }))

        // 3b. Evening save at Bush Street (reload with cleared prefer!)
        await ch.page.evaluate(() => window.storyDebug.jumpScene('sf_bush'))
        await ch.page.waitForFunction(() => window.storyState?.activeScene === 'sf_bush' && !window.storyState?.changing, null, { timeout: 90000 })
        await ch.page.evaluate(() => window.storyDebug.setHour(20.5))
        await sleep(500)
        await ch.page.evaluate(() => { sessionStorage.setItem('storyKeepSave', '1'); window.storyDebug.saveNow() })
        await sleep(1200)
        const bushPrefer = await ch.page.evaluate(() => localStorage.getItem('atumAheadPlace'))
        await ch.page.evaluate(() => localStorage.removeItem('atumAheadPlace'))
        await ch.page.reload({ waitUntil: 'commit' })
        await waitReady(ch.page)
        const bushReload = await ch.page.evaluate(() => ({
          scene: window.storyState?.activeScene,
          hour: window.storyState?.hour,
          bushEveningReadyOnOpen: window.atumAhead?.readyFor('sf_bush evening'),
          eveningPendingOnOpen: window.atumAhead?.pending('evening'),
          bushPendingOnOpen: window.atumAhead?.pending('sf_bush'),
          missed: window.atumAhead?.missed,
        }))
        results.f3 = { deweyPrefer, deweyReload, bushPrefer, bushReload, errors: ch.errors }
        console.log('F3:', JSON.stringify(results.f3))
      } finally { await ch.close() }
    }

    // --- F4: Emulated 30 fps machine in Chrome via CDP CPU throttling ---
    {
      const ch = await launchChrome()
      try {
        await ch.page.goto(newSrv.url, { waitUntil: 'commit' })
        await waitReady(ch.page)
        // Skip opening cards so we are in open play (curtain open, watching=false).
        for (let i = 0; i < 4; i++) { await ch.page.keyboard.press('Enter'); await sleep(350) }
        const cdp = await ch.ctx.newCDPSession(ch.page)
        // Tune CPU throttling until steady rAF cadence is >= 28 ms (~30 fps) to truly emulate a 30 fps MacBook.
        let chosenRate = 6, probeMedian = 0
        for (const rate of [6, 10, 14, 18]) {
          await cdp.send('Emulation.setCPUThrottlingRate', { rate })
          await ch.page.evaluate(() => {
            window.__probeDts = []
            let p = 0
            const tk = (t) => { if (p) window.__probeDts.push(t - p); p = t; if (window.__probeDts.length < 30) requestAnimationFrame(tk) }
            requestAnimationFrame(tk)
          })
          await sleep(1200)
          probeMedian = await ch.page.evaluate(() => {
            const a = (window.__probeDts || []).slice().sort((x, y) => x - y)
            return a.length ? Number(a[a.length >> 1].toFixed(1)) : 0
          })
          chosenRate = rate
          if (probeMedian >= 28) break
        }
        // Measure actual rAF cadence while asking for background 'town' + 'bubueys' (non-urgent!).
        await ch.page.evaluate(() => {
          window.__rafDts = []
          let prev = 0
          const tick = (t) => { if (prev) window.__rafDts.push(t - prev); prev = t; if (window.__rafDts.length < 240) requestAnimationFrame(tick) }
          requestAnimationFrame(tick)
        })
        await sleep(600)
        const before = await ch.page.evaluate(() => ({
          townPending: window.atumAhead?.pending('town'),
          bubPending: window.atumAhead?.pending('bubueys'),
          pipesWarmed: window.atumAhead?.pipesWarmed,
        }))
        await ch.page.evaluate(() => { window.atumAhead?.soon('town bubueys', false) })
        await sleep(8000)
        const after = await ch.page.evaluate(() => {
          const dts = (window.__rafDts || []).slice().sort((a, b) => a - b)
          return {
            rafCount: dts.length,
            rafMedianMs: dts.length ? Number(dts[dts.length >> 1].toFixed(1)) : 0,
            rafP95Ms: dts.length ? Number(dts[Math.floor(dts.length * 0.95)].toFixed(1)) : 0,
            townPending: window.atumAhead?.pending('town'),
            bubPending: window.atumAhead?.pending('bubueys'),
            pipesWarmed: window.atumAhead?.pipesWarmed,
          }
        })
        await cdp.send('Emulation.setCPUThrottlingRate', { rate: 1 })
        results.f4 = { throttleRate: chosenRate, probeMedianMs: probeMedian, before, after, progressed: (after.townPending + after.bubPending) < (before.townPending + before.bubPending) || (after.townPending === 0 && after.bubPending === 0), errors: ch.errors }
        console.log('F4:', JSON.stringify(results.f4))
      } finally { await ch.close() }
    }
  }
} finally {
  newSrv.srv.close()
  if (baseSrv) baseSrv.srv.close()
}

if (outPath) writeFileSync(outPath, JSON.stringify(results, null, 2))
