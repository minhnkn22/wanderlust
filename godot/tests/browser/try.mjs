// node godot/tests/browser/try.mjs PAGE OUT [seconds]: opens the browser build in Chrome, tells what it says and how fast it draws, and takes a picture.
//   VIEWS="s,off,up,s,off,up;..." [HOUR=17]  pictures from those places instead, for a build with --beside views.gd
//   It ends with PASS, or with FAILED and a code of 1: a crash, an error, a curtain that stays shut, a tour that is not finished, a window not filled.
//   KEYS="g"  keys pressed once the game can be seen, with SHOTS=5 a picture every so many seconds
//   SWAP=Tab  presses that key every five seconds, so that the lines about frames tell in turn what the game does with it and without it: one run, one load of the machine
//   PROGRAMS=FILE  adds the shaders of this run to the list that the page makes ahead (ahead.js)
//   TOUR=1  through the whole place by day, dusk, night and rain, in the car and on foot; with PROGRAMS it makes the list complete
//   TOUR=evening  three quarters of a minute of driving in the morning, then dusk, night, rain and on foot, and how long the game stood still at each
//   KEEP=1  goes on where the last run was saved, instead of at the beginning
//   CDP=http://127.0.0.1:9333  a Chrome that already runs, perhaps on another computer, which serves the page to itself on port 8765
//   CDP=ws://127.0.0.1:9333/  the same with Safari's engine: `npx playwright-core run-server --port 9333` on that computer
//   INJECT=FILE.js  runs in the page before anything of the game, to try a cause
//   URL_=https://…/  another address that serves the page
//   TAPE=FILE.wav  records what leaves for the loudspeakers; Atum World's `tools/play/clicks.py FILE.wav` finds the clicks in it. HOLD="w"  keys kept down while it runs
//   SIZE=1470,830,2  the window in points, and how many of its pixels make a point
//   FRESH=1  with nothing kept from the last time    BROWSER=webkit  the engine of Safari, or firefox    LINE=2.5,160,30  megabytes a second, a way there and back in ms, and cut in the middle every 30 MB
import { spawnSync } from 'node:child_process'
import { createServer } from 'node:http'
import { mkdirSync, mkdtempSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { chromium, firefox, webkit } from 'playwright'
import { connect as tcp, createServer as connect } from 'node:net'
const [page_, out, secs = '15'] = process.argv.slice(2)
const { handler } = await import(pathToFileURL(join(process.env.ATUM ?? '../anka-world', 'tools/play/web/serve.mjs')))
const { VIEWS, HOUR, FRESH, BROWSER, LINE, KEYS, SHOTS, TOUR, CDP } = process.env
const server = createServer(handler(page_))
if (!CDP) server.listen(LINE ? 0 : 8765, '127.0.0.1')
if (!CDP) await new Promise((k) => server.once('listening', k))
if (LINE) {
  // A line between page and server, shared by all that travels: so many MB a second, each answer so many ms late, and cut in the middle each time that so many MB have come.
  const [speed, late, cut = 0] = LINE.split(',').map(Number)
  let free = 0, come = 0, cuts = 0
  const line = connect((near) => {
    const far = tcp(server.address().port, '127.0.0.1')
    let asked = true
    near.on('data', (d) => { asked = true; far.write(d) }).on('close', () => far.destroy()).on('error', () => far.destroy())
    far.on('data', (d) => {
      far.pause()
      const now = Date.now()
      free = Math.max(free, now) + d.length / speed / 1000
      setTimeout(() => {
        come += d.length
        if (cut && come > cut * 1e6 * (cuts + 1)) { cuts++; near.destroy(); return far.destroy() }
        near.write(d)
        far.resume()
      }, free - now + (asked ? late : 0))
      asked = false
    }).on('close', () => near.end()).on('error', () => near.destroy())
  })
  line.listen(8765, '127.0.0.1')
  process.on('exit', () => console.log(`line ${(come / 1e6).toFixed(0)} MB, cut ${cuts} times`))
}
const kept = FRESH ? mkdtempSync(join(tmpdir(), 'try-')) : join(out, `kept-${BROWSER ?? 'chrome'}`)
mkdirSync(out, { recursive: true })
const [wide, high, dense] = (process.env.SIZE ?? '1280,720,1').split(',').map(Number)
const size = { viewport: { width: wide, height: high }, deviceScaleFactor: dense }
const context = CDP ? await (CDP.startsWith('ws') ? await webkit.connect(CDP) : await chromium.connectOverCDP(CDP)).newContext(size) : BROWSER === 'webkit' ? await webkit.launchPersistentContext(kept, size) : BROWSER === 'firefox' ? await firefox.launchPersistentContext(kept, size) : await chromium.launchPersistentContext(kept, { ...size, channel: 'chrome', headless: true, args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'] })
const page = context.pages()[0] ?? await context.newPage()
const said = new Map(), t0 = Date.now(), at = () => ((Date.now() - t0) / 1000).toFixed(0) + ' s'
// Pictures of the last run must not pass for this one's.
for (const f of readdirSync(out)) if (/^(\d\d-.*|drive-\d+|end)\.png$/.test(f)) rmSync(join(out, f))
const shots = [], lost = []
let done = false, bytes = 0
// A page that has stopped answers nothing, and must not hold the test as well.
const soon = (promise, ms = 15000) => Promise.race([promise, new Promise((k) => setTimeout(k, ms, null))]).catch(() => null)
const ask = (what, ms) => soon(page.evaluate(what), ms)
page.on('console', (m) => {
  const k = m.text().slice(0, 300)
  said.set(k, (said.get(k) ?? 0) + 1)
  const view = k.match(/^VIEW (\S+)/)
  if (view) shots.push(page.screenshot({ path: join(out, view[1] + '.png') }).catch((e) => lost.push(`no picture ${view[1]}: ${String(e).slice(0, 200)}`)))
  if (/^(VIEWS|TOUR) OK/.test(k)) done = true
})
page.on('pageerror', (e) => said.set('PAGE ERROR ' + String(e).slice(0, 400), 1))
page.on('crash', () => { said.set('CRASHED', 1); done = true })
page.on('response', (r) => { bytes += Number(r.headers()['content-length'] ?? 0) * (r.status() === 200) })
// What the page waits for inside WebGL, by call: making shaders is most of it when nothing moves.
if (process.env.GL) await page.addInitScript(() => {
  const spent = window.gl_ = {}, P = WebGL2RenderingContext.prototype
  for (const name of Object.getOwnPropertyNames(P)) {
    const was = Object.getOwnPropertyDescriptor(P, name).value
    if (typeof was !== 'function' || /^uniform\d|^vertexAttrib/.test(name)) continue
    P[name] = function (...a) { const t = performance.now(); try { return was.apply(this, a) } finally { const d = performance.now() - t; const r = spent[name === 'getParameter' ? `getParameter ${a[0]}` : name] ??= [0, 0, 0]; r[0]++; r[1] += d; r[2] = Math.max(r[2], d) } }
  }
})
// What leaves for the loudspeakers: how loud (0 to 1, a mean over the last moment), and how often it was dead silent between two sounds, which one hears as a crackle.
await page.addInitScript(() => {
  const heard = window.heard_ = { state: 'none', loud: [], gaps: 0 }, link = AudioNode.prototype.connect
  AudioNode.prototype.connect = function (to, ...more) {
    const out = link.call(this, to, ...more)
    if (to instanceof AudioDestinationNode && !this.watched_) {
      this.watched_ = true
      const ear = this.context.createAnalyser(), wave = new Float32Array(ear.fftSize = 8192)
      link.call(this, ear)
      if (window.tape_) {
        // Its own processor beside the game's, so that a busy page loses nothing of it. One value for both ears.
        const code = `registerProcessor('tape', class extends AudioWorkletProcessor {
          constructor() { super(); this.part = new Float32Array(12800); this.at = 0; this.from = currentFrame }
          process([from]) { const n = 128, a = from[0], b = from[1] ?? a; for (let i = 0; i < n; i++) this.part[this.at + i] = a ? (a[i] + b[i]) / 2 : 0
            if ((this.at += n) === this.part.length) { this.port.postMessage(this.part.slice()); this.at = 0 } return true } })`
        this.context.audioWorklet.addModule(URL.createObjectURL(new Blob([code], { type: 'text/javascript' }))).then(() => {
          const tape = new AudioWorkletNode(this.context, 'tape')
          const parts = []
          tape_.all.push(parts)
          tape.port.onmessage = ({ data }) => { parts.push(data) }
          tape_.rate = this.context.sampleRate; tape_.began = performance.now()
          link.call(this, tape)
        })
      }
      setInterval(() => {
        ear.getFloatTimeDomainData(wave)
        heard.state = this.context.state
        heard.loud.push(Math.sqrt(wave.reduce((a, v) => a + v * v, 0) / wave.length))
        let still = 0
        for (const v of wave) { still = v === 0 ? still + 1 : 0; if (still === 64 && heard.loud.at(-1) > 0.001) heard.gaps++ }
      }, 250)
    }
    return out
  }
})
if (process.env.TAPE) await page.addInitScript(() => { window.tape_ = { all: [], rate: 0, began: 0 } })
if (!process.env.KEEP) await page.addInitScript(() => { indexedDB.deleteDatabase('/userfs'); indexedDB.deleteDatabase('/home/web_user') })
await page.addInitScript(() => { window.frames_ = []; let last = 0; window.long_ = []; const step = (t) => { if (last) frames_.push(t - last); if (last && t - last > 250) long_.push([Math.round(last / 100) / 10, Math.round(t - last), window.atumRenderer?.light ?? 0]); last = t; requestAnimationFrame(step) }; requestAnimationFrame(step) })
if (VIEWS || TOUR) await page.route('http://127.0.0.1:8765/', async (route) => {
  const answer = await route.fetch()
  await route.fulfill({ response: answer, body: (await answer.text()).replace('"args":[]', `"args":${JSON.stringify(TOUR ? ['--', '--tour', TOUR] : ['--', '--capture-trial', '--views', VIEWS, ...(HOUR ? ['--hour', HOUR] : [])])}`) })
})
if (process.env.PROGRAMS) await page.addInitScript(() => { window.atumAheadRecord = true })
if (process.env.INJECT) await page.addInitScript({ path: process.env.INJECT })
await page.goto(process.env.URL_ ?? 'http://127.0.0.1:8765/', { waitUntil: 'commit' })
let trace = null
if (process.env.PROFILE) {
  trace = await context.newCDPSession(page)
  await trace.send('Profiler.enable'); await trace.send('Profiler.setSamplingInterval', { interval: 2000 }); await trace.send('Profiler.start')
}
let swaps = 0, begun = 0, open = 0, pictures = 1, pressed = false, held = false
while (!done && Date.now() - t0 < (process.env.LIMIT ?? 170) * 1e3 && !(open && !VIEWS && !TOUR && Date.now() - open > secs * 1e3)) {
  if (begun && !open && !VIEWS) await page.waitForFunction(() => window.curtain === 'open', null, { timeout: 5000 }).catch(() => {})
  else await new Promise((k) => setTimeout(k, begun ? 5000 : 1000))
  const x = await Promise.race([page.evaluate(() => { const f = frames_.splice(0).sort((a, b) => a - b); return { n: f.length, mid: f[f.length >> 1], p95: f[Math.floor(f.length * 0.95)], max: f.at(-1), heap: Math.round((performance.memory?.totalJSHeapSize ?? 0) / 1e6), away: !document.getElementById('wait'), curtain: window.curtain } }), new Promise((k) => setTimeout(k, 20000, {}))]).catch((e) => ({ why: String(e).slice(0, 100) }))
  // The game says so itself (main.gd).
  if (!open && x.curtain === 'open') { open = Date.now(); console.log(at(), `the curtain opens, ${(bytes / 1e6).toFixed(0)} MB`) }
  if (open && KEYS && !pressed) {
    pressed = true
    console.log(at(), 'one can see; pressing', KEYS)
    await page.mouse.click(640, 200)
    for (const key of KEYS) { await page.keyboard.press(key, { delay: 120 }); await new Promise((k) => setTimeout(k, 400)) }
  }
  if (open && process.env.HOLD && !held) { held = true; await page.mouse.click(640, 200); for (const key of process.env.HOLD) await page.keyboard.down(key) }
  if (open && SHOTS && Date.now() - open > SHOTS * 1e3 * pictures) await page.screenshot({ path: join(out, `drive-${String(pictures++).padStart(2, '0')}.png`) }).catch((e) => console.log(String(e).slice(0, 120)))
  if (!begun && x.away) { begun = Date.now(); console.log(at(), `the game is there, ${(bytes / 1e6).toFixed(0)} MB`) }
  else if (begun && x.n) console.log(at(), `${x.n} frames: middle ${x.mid.toFixed(0)} ms, 95 of 100 within ${x.p95.toFixed(0)}, longest ${x.max.toFixed(0)}; ${x.heap} MB kept, ${(bytes / 1e6).toFixed(0)} MB come`)
  if (open && process.env.SWAP) { await page.keyboard.press(process.env.SWAP, { delay: 120 }); await page.evaluate(() => { frames_.length = 0 }); console.log(at(), (swaps++ % 2 ? 'back after ' : 'pressed ') + process.env.SWAP) }
}
await Promise.all(shots)
if (trace) {
  const { profile } = await trace.send('Profiler.stop')
  // For a closer look, or to open in Chrome's own tools.
  writeFileSync(join(out, 'start.cpuprofile'), JSON.stringify(profile))
  const by = new Map(profile.nodes.map((n) => [n.id, n])), own = new Map(), all = new Map()
  for (const n of profile.nodes) for (const c of n.children ?? []) by.get(c).up = n
  profile.samples.forEach((id, i) => {
    const ms = profile.timeDeltas[i] / 1000, seen = new Set()
    for (let n = by.get(id), first = true; n; n = n.up, first = false) {
      const name = `${n.callFrame.functionName || '?'}@${n.callFrame.url.split('/').pop()}`
      if (first) own.set(name, (own.get(name) ?? 0) + ms)
      if (!seen.has(name)) { seen.add(name); all.set(name, (all.get(name) ?? 0) + ms) }
    }
  })
  for (const [what, map] of [['own', own], ['with all it calls', all]]) console.log(what, [...map].sort((a, b) => b[1] - a[1]).slice(0, 45).map(([k, v]) => `${v.toFixed(0)} ${k}`).join('\n   '))
}
if (!VIEWS) await page.screenshot({ path: join(out, 'end.png'), timeout: 15000 }).catch((e) => console.log('no picture', String(e).slice(0, 100)))
for (const [k, n] of [...said].slice(0, process.env.ALL ? 400 : 40)) console.log(n, k)
console.log('long frames [begun at s, ms, shaders so far]', JSON.stringify(await ask(() => window.long_)))
if (process.env.GL) console.log('spent in WebGL [calls, ms, longest]', JSON.stringify(await ask(() => Object.entries(gl_).filter(([, r]) => r[1] > 60).sort((a, b) => b[1][1] - a[1][1]))))
// A game that thinks its window is smaller than the page's leaves black strips.
let sizes = ''
const fills = [...said.keys()].filter((k) => k.startsWith('FILLS')).at(-1)
if (fills) {
  const canvas = await ask(() => { const c = document.getElementById('canvas'); return `FILLS ${c.width} x ${c.height}` })
  if (fills !== canvas) sizes = `the game has ${fills}, the page ${canvas}`
}
console.log('sound', JSON.stringify(await ask(() => { const { state, loud, gaps } = heard_; const own = loud.filter((v) => v > 0); return { state, looks: loud.length, withSound: own.length, middle: own.sort((a, b) => a - b)[own.length >> 1], gaps } })))
if (process.env.TAPE) {
  const { rate, words, began, long } = await ask(async () => {
    // The page connects more than the game's own mixer. The one with a sound in it is the one.
    const loud = (parts) => parts.reduce((n, p) => n + p.reduce((a, v) => a + v * v, 0), 0)
    const parts = tape_.all.sort((a, b) => loud(b) - loud(a))[0]
    const all = new Int16Array(parts.reduce((n, p) => n + p.length, 0))
    let at = 0
    for (const p of parts) for (const v of p) all[at++] = Math.max(-1, Math.min(1, v)) * 32767
    const words = await new Promise((k) => { const r = new FileReader(); r.onload = () => k(r.result.split(',')[1]); r.readAsDataURL(new Blob([all])) })
    return { rate: tape_.rate, words, began: tape_.began, long: long_ }
  }, 60000)
  const sound = Buffer.from(words, 'base64'), head = Buffer.alloc(44)
  head.write('RIFF', 0); head.writeUInt32LE(36 + sound.length, 4); head.write('WAVEfmt ', 8); head.writeUInt32LE(16, 16); head.writeUInt16LE(1, 20); head.writeUInt16LE(1, 22)
  head.writeUInt32LE(rate, 24); head.writeUInt32LE(rate * 2, 28); head.writeUInt16LE(2, 32); head.writeUInt16LE(16, 34); head.write('data', 36); head.writeUInt32LE(sound.length, 40)
  writeFileSync(process.env.TAPE, Buffer.concat([head, sound]))
  console.log('tape', (sound.length / 2 / rate).toFixed(1), 's from', (began / 1000).toFixed(2), 's of the page')
}
console.log('shaders', JSON.stringify(await ask(() => { const { all, done, taken, waited, hurried, missed, again } = atumAhead; return { ahead: all, done, taken, waited, hurried, missed, again } })))
console.log('renderer', JSON.stringify(await ask(() => window.atumRenderer)))
// What the game must have done, and must not have said.
const wrong = [...lost]
if (!begun) wrong.push('the game never began')
else if (!open && !VIEWS) wrong.push('the curtain never opened')
else if (!VIEWS && await ask(() => window.curtain) !== 'open') wrong.push('the curtain is shut at the end')
if ((VIEWS || TOUR) && !done) wrong.push('it did not get through ' + (TOUR ? 'the tour' : 'the views'))
for (const k of said.keys()) if (/^(CRASHED|PAGE ERROR)|ERROR:|VIEW .* has not come/.test(k) && !/^ERROR: Node origin and target are in the same position/.test(k)) wrong.push(k)
if (sizes) wrong.push(sizes)
if (!VIEWS && !TOUR && !await ask(() => heard_.state === 'running' && heard_.loud.some((v) => v > 0.001))) wrong.push('nothing is to be heard')
if (process.env.PROGRAMS && !wrong.length) {
  const list = await ask(() => atumAhead.list(), 60000)
  if (list) writeFileSync(process.env.PROGRAMS, list)
  else wrong.push('no list of shaders')
}
console.log(wrong.length ? 'FAILED: ' + wrong.join('\n  ') : 'PASS browser')
// Chrome may take a minute to put its things away. This one is ours alone, known by the folder it keeps.
if (!await soon(context.close().then(() => true), 15000) && !CDP) spawnSync('pkill', ['-9', '-f', kept])
if (FRESH) rmSync(kept, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 })
process.exit(wrong.length ? 1 : 0)
