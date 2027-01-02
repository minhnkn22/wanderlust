// The car's screen and the trip guide (web/) on a page that only pretends to be the game: a canvas and a made-up state.
//
//   PLAYWRIGHT=…/node_modules/playwright/index.mjs node places/bixby/tests/web_layer.mjs            # everything but YouTube itself
//   … --youtube                       # plays a real film in the floating frame, moves, resizes and puts it away
//   … --shots DIR [--back DAY.jpg,NIGHT.jpg] [--only trip,guide] [--wide 1280] [--light day]   # pictures of every app, by day and by night
//
// Needs Google Chrome, and no Godot, no released page and, without --youtube, no network.
import assert from 'node:assert/strict'
import { createServer } from 'node:http'
import { mkdir, readFile } from 'node:fs/promises'
import { dirname, extname, join, normalize } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const HERE = join(dirname(fileURLToPath(import.meta.url)), '..')
const flag = (name) => process.argv.includes('--' + name)
const value = (name) => (flag(name) ? process.argv[process.argv.indexOf('--' + name) + 1] : null)
const playwright = await import(process.env.PLAYWRIGHT ? pathToFileURL(process.env.PLAYWRIGHT) : 'playwright')
const chromium = playwright.chromium ?? playwright.default.chromium

const places = JSON.parse(await readFile(join(HERE, 'web/data/places.json')))
const words = JSON.parse(await readFile(join(HERE, 'sources/words/words.json')))
const route = JSON.parse(await readFile(join(HERE, 'web/data/route.json')))
const journey = JSON.parse(await readFile(join(HERE, 'game/data/journey.json')))

// As the page is released: the files lie in a folder of their own, and the server knows few types and says so.
const backs = value('back')?.split(',') ?? []
const index = `<!doctype html><html><head><base href="v-test/"><meta charset="utf-8"><style>html,body{margin:0;height:100%;overflow:hidden;touch-action:none;background:#123}canvas{outline:none;display:block;width:100vw;height:100vh}</style></head><body><canvas id="canvas" tabindex="0"></canvas>
<script>
window.keys = []; window.noise = []; window.__storyCmds = []
for (const kind of ['keydown', 'keyup']) canvas.addEventListener(kind, (e) => keys.push(kind + ':' + e.code))
for (const kind of ['pointerdown', 'wheel']) document.addEventListener(kind, () => noise.push(kind))
window.addEventListener('error', (e) => window.__bad = e.message)
canvas.focus()
</script>
<script type="module">
const begun = setInterval(() => { if (!window.storyState) return; clearInterval(begun); import('./web/layer.js') }, 50)
</script></body></html>`
const kinds = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png' }
const server = createServer(async (request, response) => {
  const path = normalize(decodeURIComponent(new URL(request.url, 'http://x').pathname))
  response.setHeader('X-Content-Type-Options', 'nosniff')
  if (path === '/') return response.setHeader('Content-Type', 'text/html').end(index)
  if (path.startsWith('/back/')) return response.end(await readFile(backs[+path.slice(6)]))
  const file = path === '/v-test/words.json' ? 'sources/words/words.json' : path.startsWith('/v-test/web/') ? path.slice(8) : null
  try {
    response.setHeader('Content-Type', kinds[extname(path)] ?? 'application/octet-stream')
    response.end(await readFile(join(HERE, file)))
  } catch {
    response.writeHead(404).end()
  }
})
await new Promise((done) => server.listen(0, '127.0.0.1', done))
const home = `http://127.0.0.1:${server.address().port}/`

// A short road of stops, with the names of the real journey.
const named = Object.fromEntries(journey.checkpoints.map((stop) => [stop.id, stop.name]))
const ids = journey.checkpoints.map((stop) => stop.id).filter((id) => route.stops[id])
const far = { lat: 30, lon: -130 }
const state = (more = {}) => ({
  ready: true, seated: true, speed: 24.6, hour: 10.5, clock: '10:30 AM', area: 'Big Sur', battery: 0.78, cruiseMph: 55, cruiseMost: 155,
  plate: 'PCH 101', hudTabs: false, autopilot: true, cardOpen: false, wordsHidden: false, street: 'Cabrillo Highway', gauges: {},
  place: { id: 'bixby', name: named.bixby ?? 'Bixby Bridge', metres: 21400 },
  trip: ids.map((id, i) => ({ id, name: named[id], stamped: i < ids.indexOf('bixby'), canStart: i <= ids.indexOf('bixby') + 1, tracked: id === 'bixby' })),
  ...far, ...more,
})

const browser = await chromium.launch({ channel: 'chrome', headless: !flag('headed') })
const problems = []
async function open({ size = [1280, 720], now = state(), touch = false, calm = false, seen, back } = {}) {
  const context = await browser.newContext({ viewport: { width: size[0], height: size[1] }, hasTouch: touch, reducedMotion: calm ? 'reduce' : 'no-preference', deviceScaleFactor: 1 })
  const page = await context.newPage()
  page.setDefaultTimeout(8000)
  page.asked = []
  page.on('request', (request) => page.asked.push(request.url()))
  page.on('pageerror', (error) => problems.push(String(error)))
  page.on('console', (line) => line.type() === 'error' && !/ERR_INTERNET_DISCONNECTED|ERR_BLOCKED|ERR_FAILED/.test(line.text()) && !line.location().url.includes('youtube') && problems.push(line.text()))
  // The stand-in does not reach for the network. What would go to YouTube is answered here.
  if (!flag('youtube') && !back) await context.route(/youtube|ytimg/, (request) => (request.request().url().includes('/embed/') ? request.fulfill({ contentType: 'text/html', body: PLAYER }) : request.abort()))
  if (seen) await context.addInitScript((v) => localStorage.getItem('wanderlust.guide.v1') ?? localStorage.setItem('wanderlust.guide.v1', v), JSON.stringify(seen))
  await page.goto(home)
  if (back) await page.evaluate(async (n) => { const img = new Image(); img.src = '/back/' + n; await img.decode(); canvas.width = innerWidth; canvas.height = innerHeight; canvas.getContext('2d').drawImage(img, 0, 0, innerWidth, innerHeight) }, back === 'night' ? 1 : 0)
  await page.evaluate((s) => (window.storyState = s), now)
  await page.waitForFunction(() => window.wanderlustScreen)
  await page.evaluate(() => document.fonts.ready)
  return page
}
// A player that speaks as YouTube's does and counts from the moment that it was made: if it starts again, one sees it.
const PLAYER = `<body style="background:#264;color:#fff;font:30px sans-serif"><p id="t"></p><script>
const born = Date.now() - 1000 * (new URLSearchParams(location.search).get('start') ?? 0); let state = 1, n = 0
const say = (m) => parent.postMessage(JSON.stringify(m), '*')
addEventListener('message', (e) => { const m = JSON.parse(e.data); if (m.event === 'listening') say({ event: 'initialDelivery', info: { playerState: state, videoData: { title: 'A film of the coast' } } })
  if (m.func === 'pauseVideo') { state = 2; say({ event: 'onStateChange', info: 2 }) } if (m.func === 'playVideo') { state = 1; say({ event: 'onStateChange', info: 1 }) }
  if (m.func === 'test') say({ event: m.args[0], info: m.args[1] }) })
setInterval(() => { t.textContent = Math.round((Date.now() - born) / 100) / 10; say({ event: 'infoDelivery', info: { currentTime: (Date.now() - born) / 1000, playerState: state } }) }, 200)
</script>`

const set = (page, more) => page.evaluate((m) => Object.assign(window.storyState, m), more)
const heard = (page) => page.evaluate(() => window.__storyCmds.splice(0))
// What lies over the game's panels has a check of its own and is left out of the others.
const COVERS = /^(reading|screen):/
const sent = async (page) => (await heard(page)).filter((line) => !COVERS.test(line))
const shown = (page, what) => page.locator(what).isVisible()
const gone = (page, what) => page.locator(what).waitFor({ state: 'hidden', timeout: 3000 })
const seenSoon = (page, what) => page.locator(what).first().waitFor({ state: 'visible', timeout: 4000 })
const still = (page) => page.waitForTimeout(330)
async function inside(page, what) {
  const box = await page.locator(what).boundingBox()
  const { width, height } = page.viewportSize()
  assert.ok(box && box.x >= -0.5 && box.y >= -0.5 && box.x + box.width <= width + 0.5 && box.y + box.height <= height + 0.5, `${what} leaves the window: ${JSON.stringify(box)} in ${width}x${height}`)
  return box
}
const at = (id, more = {}) => { const p = places.find((one) => one.id === id); return { lat: p.lat, lon: p.lon, ...more } }

// The traveller's screen as the game tells of it. The stand-in answers as the game would.
const chooser = JSON.parse(await readFile(join(HERE, 'game/data/traveller.json')))
const traveller = (more = {}) => ({
  open: true, first: true, who: 'pf', name: '', coming: '', look: { ...chooser.first.pf }, nameMost: chooser.name_most,
  choices: { who: chooser.figures, ...Object.fromEntries(Object.entries(chooser.parts).map(([part, { colours }]) => [part, colours.map((one) => ({ id: one.id, colour: '#' + one.colour, name: one.name }))])) },
  ...more,
})
const answer = (page, more) => page.evaluate((m) => Object.assign(window.storyState.traveller, m), more)

const checks = {
  async 'the data covers the coast'() {
    const ids = new Set()
    for (const p of places) {
      assert.ok(!ids.has(p.id), p.id)
      ids.add(p.id)
      const sentences = p.story.match(/[.!?](\s|$)/g).length
      assert.ok(sentences >= 2 && sentences <= 5 && p.story.length < 420, `${p.id}: ${sentences} sentences, ${p.story.length} letters`)
      assert.ok(p.links.length && p.links.every(([, url]) => url.startsWith('https://')), p.id)
      assert.ok(p.radius_m > 0 && p.lat > 33.9 && p.lat < 37.9, p.id)
      if (!p.photo) continue
      assert.ok(p.photo.author && p.photo.license && /^https:\/\/(commons\.wikimedia\.org|storms\.ngs\.noaa\.gov)\//.test(p.photo.page), p.id)
      assert.ok(Math.max(p.photo.w, p.photo.h) <= 960, p.id)
      assert.ok((await readFile(join(HERE, 'web', p.photo.file))).length <= 95000, p.id)
    }
    for (const stop of journey.stops) assert.ok(places.some((p) => p.stop?.includes(stop.id)), 'no place for the stop ' + stop.id)
    // Along the road there is never more than 25 km without one.
    const k = Math.cos((36 * Math.PI) / 180) * 111.32
    const road = route.route.map(([lon, lat]) => [lon * k, lat * 110.95])
    let gone = 0
    const met = []
    road.forEach((p, i) => {
      if (i) gone += Math.hypot(p[0] - road[i - 1][0], p[1] - road[i - 1][1])
      if (places.some((q) => Math.hypot(q.lon * k - p[0], q.lat * 110.95 - p[1]) < q.radius_m / 1000 + 1.5)) met.push(gone)
    })
    met.forEach((km, i) => i && assert.ok(km - met[i - 1] <= 25, `${(km - met[i - 1]).toFixed(1)} km without a place at ${km.toFixed(0)} km`))
  },

  async 'nothing of the layer is in the way at the start'() {
    const page = await open()
    assert.equal(await page.evaluate(() => wanderlustScreen.isOpen()), false)
    assert.equal(await shown(page, '.wl-screen'), false)
    assert.deepEqual(await sent(page), [])
    assert.ok(await shown(page, '[data-tab=screen]'))
    const tabPos = await page.evaluate(() => ({
      screen: document.querySelector('[data-tab=screen]').getBoundingClientRect().left,
      guide: document.querySelector('[data-tab=guide]').getBoundingClientRect().right,
      w: innerWidth,
    }))
    assert.ok(tabPos.screen < 40, `Screen tab should sit on the left edge, got x=${tabPos.screen}`)
    assert.ok(tabPos.guide > tabPos.w - 40, `Guide tab should sit on the right edge, got right=${tabPos.guide} of ${tabPos.w}`)
    assert.ok(places.every((p) => p.photo && p.photo.file), 'every place in the road guide must have a real photo')
    assert.ok(!page.asked.some((url) => !url.startsWith(home) && !url.startsWith('blob:')), 'something was fetched from elsewhere')
    assert.ok(!page.asked.some((url) => url.includes('.webp')), 'a photograph was fetched before it was shown')
    // A press beside the tabs goes to the game.
    assert.equal(await page.evaluate(() => document.elementFromPoint(innerWidth / 2, innerHeight / 2).id), 'canvas')
    // At rest it writes nothing into the page.
    const writes = await page.evaluate(() => new Promise((done) => { let n = 0; const o = new MutationObserver((m) => (n += m.length)); o.observe(document.getElementById('wl'), { subtree: true, childList: true, attributes: true, characterData: true }); setTimeout(() => done(n), 1200) }))
    assert.equal(writes, 0)
    return page
  },

  async 'X opens and closes, and the game keeps its keys'() {
    const page = await open()
    await page.keyboard.press('KeyW')
    await page.keyboard.press('KeyX')
    await seenSoon(page, '.wl-screen')
    await page.keyboard.press('KeyD')
    assert.equal(await page.evaluate(() => wanderlustScreen.isOpen()), true)
    assert.equal(await shown(page, '[data-tab=screen]'), false)
    await page.keyboard.press('Control+KeyX')
    assert.equal(await page.evaluate(() => wanderlustScreen.isOpen()), true)
    await page.keyboard.press('KeyX')
    await gone(page, '.wl-screen')
    assert.equal(await page.evaluate(() => document.activeElement.id), 'canvas')
    const keys = (await page.evaluate(() => window.keys)).filter((key) => !key.includes('Control'))
    assert.deepEqual(keys, ['keydown:KeyW', 'keyup:KeyW', 'keydown:KeyD', 'keyup:KeyD', 'keydown:KeyX', 'keyup:KeyX'], 'only the key with Control and what is not ours')
    // Floating things have no keys before there is a film.
    await page.keyboard.press('Backquote')
    await page.keyboard.press('KeyO')
    assert.deepEqual((await page.evaluate(() => window.keys)).slice(-4), ['keydown:Backquote', 'keyup:Backquote', 'keydown:KeyO', 'keyup:KeyO'])
    // A wheel that was turned before the screen had the keys is let go again.
    await page.evaluate(() => wanderlustScreen.open('games'))
    await page.locator('[data-game=snake]').click()
    await page.evaluate(() => canvas.focus())
    await page.keyboard.down('KeyW')
    await page.locator('.wl-over .wl-main').click()
    await page.evaluate(() => canvas.focus())
    await page.keyboard.up('KeyW')
    assert.equal((await page.evaluate(() => window.keys)).at(-1), 'keyup:KeyW')
    return page
  },

  async 'the interface of the contract'() {
    const page = await open()
    for (const app of ['trip', 'music', 'video', 'games', 'car', 'web']) {
      await page.evaluate((id) => wanderlustScreen.open(id), app)
      assert.ok(await shown(page, `[data-pane=${app}]`), app)
      assert.equal(await page.locator('.wl-head .wl-title').textContent(), words.screen.apps[app])
      assert.equal(await page.locator('.wl-pane:visible').count(), 1)
    }
    await page.evaluate(() => wanderlustScreen.open('no such app'))
    assert.ok(await page.evaluate(() => wanderlustScreen.isOpen()))
    await page.evaluate(() => wanderlustScreen.close())
    await gone(page, '.wl-screen')
    await page.evaluate(() => wanderlustScreen.toggle())
    assert.ok(await shown(page, '[data-pane=web]'), 'it opens where it was left')
    assert.equal(await page.evaluate(() => wanderlustScreen.key(new KeyboardEvent('keydown', { code: 'KeyX' }))), true)
    assert.equal(await page.evaluate(() => wanderlustScreen.key(new KeyboardEvent('keydown', { code: 'KeyW' }))), false)
    await page.evaluate(() => wanderlustScreen.guide('bixby'))
    assert.equal(await page.locator('.wl-story-card h2').textContent(), 'Bixby Bridge')
    await page.keyboard.press('Semicolon')
    await gone(page, '.wl-guide')
    return page
  },

  async 'trip: the line, the stops and their buttons'() {
    const page = await open({ now: state(at('garrapata')), seen: { seen: places.map((p) => p.id), stamps: ids.indexOf('bixby') } })
    await page.evaluate(() => wanderlustScreen.open('trip'))
    await seenSoon(page, '.wl-me')
    assert.equal(await page.locator('.wl-stops li').count(), ids.length)
    assert.match(await page.locator('.wl-next').textContent(), /13 mi/)
    await sent(page)
    const row = page.locator('.wl-stops li[data-stop=point-lobos]')
    await row.locator('.wl-stop-head').click()
    await row.getByText(words.way.track).click()
    await row.getByText('Start here').click()
    assert.deepEqual(await sent(page), ['track:point-lobos', 'start_at:point-lobos'])
    await row.getByText(words.hud.tabs.guide).click()
    await seenSoon(page, '.wl-story-card')
    assert.equal(await page.locator('.wl-story-card h2').textContent(), 'Point Lobos')
    await page.keyboard.press('Semicolon')
    const last = page.locator(`.wl-stops li[data-stop=${ids.at(-1)}]`)
    await last.locator('.wl-stop-head').click()
    assert.ok(await last.getByText('Start here').isDisabled(), 'one cannot start where one has not been')
    const before = await page.locator('.wl-me').getAttribute('transform')
    await set(page, at('pismo'))
    await page.waitForFunction((was) => document.querySelector('.wl-me').getAttribute('transform') !== was, before)
    return page
  },

  async 'car: cruise, plate and switches'() {
    const page = await open()
    await page.evaluate(() => wanderlustScreen.open('car'))
    assert.equal(await page.locator('.wl-cruise-number').textContent(), '55')
    await page.getByLabel('Faster').click()
    await page.getByLabel('Faster').click()
    await page.getByLabel('Slower').click()
    assert.deepEqual(await sent(page), ['did:opened_screen', 'cruise:set:60', 'cruise:set:65', 'cruise:set:60'])
    await set(page, { cruiseMph: 155 })
    await page.waitForFunction(() => document.querySelector('.wl-cruise-number').textContent === '155', null, { timeout: 3000 })
    assert.ok(await page.getByLabel('Faster').isDisabled())
    const field = page.getByLabel(words.plate.label)
    const change = page.getByRole('button', { name: words.plate.change })
    await field.click()
    for (const [typed, good] of [['surf-7', 'SURF7'], ['ab cd efg', 'ABCDEFG'], ['éclair', null], ['"><b>', null], ['', null]]) {
      await field.fill(typed)
      await sent(page)
      await change.click()
      const told = (await sent(page)).filter((command) => command.startsWith('plate:'))
      assert.deepEqual(told, good ? ['plate:' + good] : [], typed)
    }
    await field.fill('')
    await field.pressSequentially('abcdefghijkl')
    assert.ok((await field.inputValue()).length <= 9)
    await change.click()
    assert.ok(!(await sent(page)).some((command) => command.startsWith('plate:')), 'eight letters are too many')
    await page.keyboard.press('Escape')
    await sent(page)
    for (const name of ['Autopilot', 'Lights', 'Window']) await page.locator('.wl-switch', { hasText: name }).click()
    assert.deepEqual(await sent(page), ['act:auto', 'act:lights', 'act:window'])
    await set(page, { seated: false })
    await seenSoon(page, '.wl-pane-car > p')
    assert.ok(await page.locator('.wl-switch').first().isDisabled())
    return page
  },

  async 'keys belong to a field while one types'() {
    const page = await open()
    await page.evaluate(() => wanderlustScreen.open('car'))
    await page.getByLabel(words.plate.label).click()
    assert.deepEqual(await sent(page), ['did:opened_screen', 'focus:1'])
    await page.evaluate(() => (window.keys.length = 0))
    await page.keyboard.type('xo;`x')
    assert.equal(await page.getByLabel(words.plate.label).inputValue(), 'xo;`x')
    assert.ok(await page.evaluate(() => wanderlustScreen.isOpen()))
    assert.deepEqual(await page.evaluate(() => window.keys), [])
    await page.keyboard.press('Escape')
    assert.deepEqual(await sent(page), ['focus:0'])
    assert.equal(await page.evaluate(() => document.activeElement.id), 'canvas')
    assert.ok(await page.evaluate(() => wanderlustScreen.isOpen()), 'the first Escape only leaves the field')
    await page.keyboard.press('Escape')
    await gone(page, '.wl-screen')
    // A field of the page outside the layer is left alone too.
    await page.evaluate(() => { const i = document.createElement('input'); i.id = 'other'; i.style = 'position:fixed;top:0;left:0'; document.body.append(i); i.focus() })
    await page.keyboard.type('x;')
    assert.equal(await page.locator('#other').inputValue(), 'x;')
    assert.equal(await page.evaluate(() => wanderlustScreen.isOpen()), false)
    return page
  },

  async 'by the keyboard alone'() {
    const page = await open()
    await page.keyboard.press('KeyX')
    await page.keyboard.press('Tab')
    assert.equal(await page.evaluate(() => document.activeElement.dataset.app), 'trip')
    await page.keyboard.press('Tab')
    await page.keyboard.press('Enter')
    assert.ok(await shown(page, '[data-pane=music]'))
    const bare = await page.evaluate(() => [...document.querySelectorAll('#wl button, #wl input, #wl a')].filter((n) => n.offsetParent && !(n.getAttribute('aria-label') || n.textContent.trim() || n.closest('label'))).length)
    assert.equal(bare, 0, 'every button has a name')
    await page.keyboard.press('Escape')
    await gone(page, '.wl-screen')
    assert.equal(await page.evaluate(() => document.activeElement.id), 'canvas')
    return page
  },

  async 'large, and small again'() {
    const page = await open()
    await page.evaluate(() => wanderlustScreen.open('trip'))
    await page.locator('.wl-grow').click()
    await still(page)
    const box = await inside(page, '.wl-screen')
    assert.ok(box.width > 1200)
    assert.deepEqual(await sent(page), ['did:opened_screen', 'focus:1'])
    await page.keyboard.press('Escape')
    assert.deepEqual(await sent(page), ['focus:0'])
    await page.locator('.wl-away').click()
    await gone(page, '.wl-screen')
    await page.locator('[data-tab=screen]').click()
    await seenSoon(page, '.wl-screen')
    return page
  },

  async 'music plays from nothing but the browser'() {
    const page = await open()
    // Listens where the sound leaves, and says how loud it was.
    await page.evaluate(() => {
      const connect = AudioNode.prototype.connect
      AudioNode.prototype.connect = function (to, ...rest) {
        if (to === this.context.destination && !window.ear) { window.ear = this.context.createAnalyser(); connect.call(this, window.ear) }
        return connect.call(this, to, ...rest)
      }
    })
    const loud = () => page.evaluate(async () => { let most = 0; const wave = new Float32Array(2048); for (let i = 0; i < 20; i++) { ear.getFloatTimeDomainData(wave); most = Math.max(most, ...wave.map(Math.abs)); await new Promise((r) => setTimeout(r, 60)) } return most })
    await page.evaluate(() => wanderlustScreen.open('music'))
    assert.equal(await page.locator('.wl-station').count(), 3)
    for (const i of [0, 1, 2]) {
      await page.locator(`[data-station="${i}"]`).click()
      assert.equal(await page.locator('.wl-now-title').textContent(), words.screen.music.stations[i].name)
      await page.waitForTimeout(700)
      const level = await loud()
      assert.ok(level > 0.02 && level < 1, `station ${i} is ${level} loud`)
    }
    assert.deepEqual(await sent(page), ['did:opened_screen', 'music:duck:1'])
    await page.keyboard.press('KeyX')
    await gone(page, '.wl-screen')
    assert.ok(await page.locator('[data-tab=screen].wl-sounds').count(), 'it plays on, and the tab says so')
    await page.evaluate(() => wanderlustScreen.open('music'))
    await page.locator('.wl-off').click()
    assert.deepEqual(await sent(page), ['did:opened_screen', 'music:duck:0'])
    await page.waitForTimeout(1500)
    assert.ok((await loud()) < 0.01)
    return page
  },

  async 'YouTube: links, the queue and the floating frame'() {
    const page = await open()
    await page.evaluate(() => wanderlustScreen.open('video'))
    assert.equal(await page.locator('iframe').count(), 0, 'no player before one asks for it')
    const field = page.getByLabel(words.screen.video.field)
    await field.fill('surf films')
    await page.keyboard.press('Enter')
    assert.ok((await page.locator('.wl-told-row').textContent()).includes(words.screen.video.bad))
    assert.equal(await page.locator('iframe').count(), 0)
    await field.fill('https://example.com/watch?v=aqz-KE-bpKQ')
    await page.keyboard.press('Enter')
    assert.equal(await page.locator('iframe').count(), 0)
    await sent(page)
    await field.fill('https://youtu.be/aqz-KE-bpKQ?t=3')
    await page.keyboard.press('Enter')
    await seenSoon(page, 'iframe')
    const src = await page.locator('iframe').getAttribute('src')
    assert.ok(src.startsWith('https://www.youtube-nocookie.com/embed/aqz-KE-bpKQ?'), src)
    await page.waitForFunction(() => window.__storyCmds.includes('music:duck:1'))
    const clockOf = async () => +(await page.frames().at(-1).locator('#t').textContent())
    await page.waitForTimeout(600)
    const docked = await inside(page, '.wl-tube')
    const slot = await page.locator('.wl-slot').boundingBox()
    assert.ok(Math.abs(docked.x - slot.x) < 1 && Math.abs(docked.y - slot.y) < 1 && Math.abs(docked.width - slot.width) < 1, 'docked in its place')
    // Another app, and it floats. Back, and it docks.
    await page.locator('[data-app=trip]').click()
    assert.equal(await page.locator('.wl-tube').getAttribute('data-mode'), 'float')
    await inside(page, '.wl-tube')
    await page.locator('[data-app=video]').click()
    assert.equal(await page.locator('.wl-tube').getAttribute('data-mode'), 'dock')
    await page.keyboard.press('KeyO')
    assert.equal(await page.locator('.wl-tube').getAttribute('data-mode'), 'float')
    await page.keyboard.press('KeyX')
    await gone(page, '.wl-screen')
    // Dragged far out in every direction it stays in the window, and its picture stays 16 to 9.
    const drag = async (what, x, y) => {
      const b = await page.locator(what).boundingBox()
      await page.mouse.move(b.x + Math.min(40, b.width / 2), b.y + b.height / 2)
      await page.mouse.down()
      await page.mouse.move(x, y, { steps: 5 })
      await page.mouse.up()
      const box = await inside(page, '.wl-tube')
      assert.ok(Math.abs(box.width / (box.height - 44) - 16 / 9) < 0.02, JSON.stringify(box))
      assert.ok(box.width >= 355)
      return box
    }
    await drag('.wl-tube-bar', -300, -300)
    await drag('.wl-tube-bar', 2000, 2000)
    const corner = await drag('.wl-tube-bar', 300, 200)
    const big = await drag('.wl-tube-corner.wl-right', 2000, 2000)
    assert.ok(big.width > corner.width && Math.abs(big.x - corner.x) < 1)
    await drag('.wl-tube-corner.wl-right', 0, 0)
    await drag('.wl-tube-corner.wl-left', -500, 900)
    await page.setViewportSize({ width: 700, height: 460 })
    await page.waitForTimeout(150)
    await inside(page, '.wl-tube')
    await page.setViewportSize({ width: 390, height: 780 })
    await page.waitForTimeout(150)
    await inside(page, '.wl-tube')
    await page.setViewportSize({ width: 1280, height: 720 })
    await page.waitForTimeout(150)
    const kept = await inside(page, '.wl-tube')
    // Put away it runs on, and comes back where it was.
    await page.keyboard.press('Backquote')
    await gone(page, '.wl-tube')
    assert.ok(await shown(page, '[data-tab=video]'))
    await page.locator('[data-tab=video]').click()
    assert.deepEqual(await inside(page, '.wl-tube'), kept)
    assert.ok((await clockOf()) > 1.5, 'it has not begun again')
    assert.equal(await page.frames().length, 2)
    const saved = JSON.parse(await page.evaluate(() => localStorage.getItem('wanderlust.video.v1')))
    assert.ok(saved.w > 300 && saved.x >= 0 && saved.x <= 1 && saved.y >= 0 && saved.y <= 1)
    // A film of the game's: silence, and then on.
    await set(page, { cardOpen: true })
    await gone(page, '.wl-tube')
    await page.waitForFunction(() => window.__storyCmds.at(-1) === 'music:duck:0')
    await set(page, { cardOpen: false })
    await page.waitForFunction(() => window.__storyCmds.at(-1) === 'music:duck:1')
    // The queue, and a film that may not be embedded.
    // The screen opens on the left, so the film goes to the right of it.
    await drag('.wl-tube-bar', 2000, 0)
    await page.evaluate(() => wanderlustScreen.open('video'))
    await page.locator('[data-film=WhWc3b3KhnY] .wl-film-add').click()
    assert.equal(await page.locator('.wl-queue li').count(), 1)
    const tell = (event, info) => page.locator('iframe').evaluate((f, m) => f.contentWindow.postMessage(JSON.stringify({ func: 'test', args: m }), '*'), [event, info])
    await tell('onStateChange', 0)
    await page.waitForFunction(() => document.querySelector('iframe').src.includes('WhWc3b3KhnY'))
    await page.waitForTimeout(500)
    // The player gives up in the middle of a film: on from there. A second time at the same place it says so.
    await tell('infoDelivery', { currentTime: 61.7 })
    await tell('onError', 5)
    await page.waitForFunction(() => new URL(document.querySelector('iframe').src).searchParams.get('start') === '61')
    await page.waitForTimeout(900)
    assert.ok(await page.locator('.wl-tube-note').isHidden())
    await tell('onError', 5)
    await seenSoon(page, '.wl-tube-note')
    await tell('onError', 150)
    await seenSoon(page, '.wl-tube-note')
    assert.ok((await page.locator('.wl-tube-note').textContent()).includes(words.screen.video.blocked))
    await page.locator('.wl-tube-close').click()
    assert.equal(await page.locator('iframe').count(), 0)
    assert.equal((await sent(page)).at(-1), 'music:duck:0')
    return page
  },

  async 'what was kept may be nonsense'() {
    const context = await browser.newContext({ viewport: { width: 1280, height: 720 } })
    await context.addInitScript(() => {
      localStorage.setItem('wanderlust.video.v1', '{"w":1e9,"x":-4,"y":"down"}')
      localStorage.setItem('wanderlust.screen.v1', '{"app":"__proto__"}')
      localStorage.setItem('wanderlust.games.v1', '[[[')
      localStorage.setItem('wanderlust.music.v1', '{"station":99,"volume":null}')
      localStorage.setItem('wanderlust.guide.v1', '{"seen":{"a":1},"quiet":"no"}')
    })
    await context.route(/youtube|ytimg/, (request) => (request.request().url().includes('/embed/') ? request.fulfill({ contentType: 'text/html', body: PLAYER }) : request.abort()))
    const page = await context.newPage()
    page.on('pageerror', (error) => problems.push(String(error)))
    await page.goto(home)
    await page.evaluate((s) => (window.storyState = s), state())
    await page.waitForFunction(() => window.wanderlustScreen)
    await page.keyboard.press('KeyX')
    assert.ok(await shown(page, '[data-pane=trip]'))
    await page.evaluate(() => wanderlustScreen.open('video'))
    await page.locator('.wl-film-play').first().click()
    await page.keyboard.press('KeyO')
    await inside(page, '.wl-tube')
    return page
  },

  async 'offline everything else goes on'() {
    const page = await open()
    await page.evaluate(() => wanderlustScreen.guide('bixby'))
    await page.waitForFunction(() => document.querySelector('.wl-photo img')?.naturalWidth > 300)
    await page.context().setOffline(true)
    await page.evaluate(() => wanderlustScreen.open('video'))
    assert.ok((await page.locator('.wl-told-row').textContent()).includes(words.screen.video.offline))
    await page.locator('.wl-film-play').first().click()
    assert.equal(await page.locator('iframe').count(), 0)
    await page.evaluate(() => wanderlustScreen.guide('carmel'))
    await seenSoon(page, '.wl-photo figcaption')
    assert.equal(await page.locator('.wl-photo figcaption').textContent(), words.guide.offline)
    assert.match(await page.locator('.wl-story').textContent(), /Serra/)
    await page.context().setOffline(false)
    await page.waitForFunction(() => document.querySelector('.wl-told-row .wl-told').textContent === '')
    return page
  },

  async 'the game hears what lies over its panels'() {
    const page = await open({ now: state(at('bixby')) })
    await seenSoon(page, '.wl-guide')
    assert.deepEqual((await heard(page)).filter((line) => COVERS.test(line)), ['reading:1'], 'a card about a place')
    await page.evaluate(() => wanderlustScreen.open('trip'))
    await still(page)
    assert.ok((await heard(page)).includes('screen:1'), 'the screen')
    await page.evaluate(() => wanderlustScreen.close())
    await still(page)
    assert.deepEqual((await heard(page)).filter((line) => COVERS.test(line)), ['screen:0'], 'once, when it goes')
    await page.context().close()
  },

  async 'the guide comes once to each place'() {
    const page = await open({ seen: { seen: ['garrapata'], stamps: 11 }, now: state(at('garrapata')) })
    await page.waitForTimeout(700)
    assert.equal(await shown(page, '.wl-guide'), false, 'this one was seen in another visit')
    await set(page, at('bixby'))
    await seenSoon(page, '.wl-guide')
    assert.equal(await page.locator('.wl-story-card h2').textContent(), 'Bixby Bridge')
    await inside(page, '.wl-guide')
    const text = await page.locator('.wl-story-card').textContent()
    for (const needed of [words.guide.more, words.guide.photo, 'Diliff', 'CC BY-SA 3.0', words.guide.real]) assert.ok(text.includes(needed), needed)
    for (const link of await page.locator('.wl-story-card a').all()) {
      assert.match(await link.getAttribute('href'), /^https:/)
      assert.match(await link.getAttribute('rel'), /noopener/)
    }
    assert.equal(await page.evaluate(() => document.activeElement.id), 'canvas', 'it takes no keys')
    // It stays as long as the pointer is on it, and goes by itself afterwards.
    await page.locator('.wl-story').hover()
    assert.equal(await page.locator('.wl-guide.wl-timed').count(), 0)
    await page.mouse.move(200, 300)
    await seenSoon(page, '.wl-guide.wl-timed')
    await page.locator('.wl-guide').waitFor({ state: 'hidden', timeout: 7000 })
    await page.waitForTimeout(600)
    assert.equal(await shown(page, '.wl-guide'), false, 'not twice')
    // By hand it opens again, and stays.
    await page.keyboard.press('Semicolon')
    await seenSoon(page, '.wl-guide')
    assert.equal(await page.locator('.wl-guide.wl-timed').count(), 0)
    await page.locator('.wl-all').click()
    assert.equal(await page.locator('.wl-place').count(), places.length)
    await page.locator('[data-place=pigeon-point]').click()
    assert.equal(await page.locator('.wl-story-card h2').textContent(), 'Pigeon Point')
    await page.keyboard.press('Semicolon')
    await gone(page, '.wl-guide')
    // While the screen is open it only leaves a mark on its tab.
    await page.keyboard.press('KeyX')
    await set(page, at('carmel'))
    await seenSoon(page, '[data-tab=guide].wl-news')
    assert.equal(await shown(page, '.wl-guide'), false)
    await page.locator('[data-tab=guide]').click()
    assert.equal(await page.locator('.wl-story-card h2').textContent(), 'Carmel')
    await inside(page, '.wl-screen')
    await page.keyboard.press('Semicolon')
    await page.keyboard.press('KeyX')
    await gone(page, '.wl-screen')
    // Whoever does not want it is not asked again.
    await page.keyboard.press('Semicolon')
    await page.getByText(words.guide.quiet).click()
    await page.keyboard.press('Semicolon')
    await set(page, at('davenport'))
    await page.waitForTimeout(700)
    assert.equal(await shown(page, '.wl-guide'), false)
    // A new journey: the stamps are gone, and the places are new again.
    await set(page, { trip: state().trip.map((stop) => ({ ...stop, stamped: false })) })
    await page.waitForTimeout(400)
    assert.deepEqual(JSON.parse(await page.evaluate(() => localStorage.getItem('wanderlust.guide.v1'))), { seen: [], quiet: true, stamps: 0 })
    return page
  },

  async 'a film or hidden words: the layer steps back'() {
    const page = await open()
    await page.evaluate(() => wanderlustScreen.open('trip'))
    await set(page, { cardOpen: true, ...at('bixby') })
    await gone(page, '.wl-screen')
    assert.equal(await page.locator('#wl button:visible').count(), 0)
    await page.evaluate(() => (window.keys.length = 0))
    await page.keyboard.press('KeyX')
    assert.deepEqual(await page.evaluate(() => window.keys), ['keydown:KeyX', 'keyup:KeyX'])
    await set(page, { cardOpen: false })
    await seenSoon(page, '.wl-screen')
    await page.keyboard.press('KeyX')
    await set(page, { wordsHidden: true, ...at('lobos') })
    await gone(page, '[data-tab=screen]')
    await page.waitForTimeout(500)
    assert.equal(await shown(page, '.wl-guide'), false)
    return page
  },

  async 'who takes the trip: faces, where a build has some'() {
    const page = await open({ now: state({ traveller: traveller() }) })
    await seenSoon(page, '.wl-trav')
    await still(page)
    assert.equal(await page.locator('.wl-trav-face').count(), 0)
    const faces = (all, face) => ({ face, choices: { ...traveller().choices, face: all.map((id) => ({ id })) } })
    await page.evaluate(() => (window.storyState.traveller.open = false))
    await gone(page, '.wl-trav')
    await set(page, { traveller: traveller(faces(['p001', 'p002', 'p003'], 'p001')) })
    await seenSoon(page, '.wl-trav')
    assert.ok(await shown(page, '.wl-choice-face'))
    assert.deepEqual(await page.locator('.wl-trav-face').allTextContents(), ['1', '2', '3'])
    assert.equal(await page.locator('.wl-trav-face[aria-checked=true]').getAttribute('data-id'), 'p001')
    await sent(page)
    await page.locator('.wl-trav-face').nth(2).click()
    assert.deepEqual(await sent(page), ['traveller:face:p003'])
    // The other figure has others, and one alone is no choice.
    await answer(page, { who: 'pm', ...faces(['p004', 'p005'], 'p005') })
    await still(page)
    assert.equal(await page.locator('.wl-trav-face[aria-checked=true]').getAttribute('data-id'), 'p005')
    await answer(page, faces(['p004'], 'p004'))
    await still(page)
    assert.equal(await shown(page, '.wl-choice-face'), false)
    return page
  },

  async 'who takes the trip: every choice reaches the game'() {
    const page = await open({ now: state({ traveller: { open: false, first: true, who: 'pf', name: '' } }) })
    await still(page)
    assert.equal(await page.locator('.wl-trav').count(), 0)
    await sent(page)
    await set(page, { traveller: traveller() })
    await seenSoon(page, '.wl-trav')
    const began = await sent(page)
    assert.ok(began.includes('focus:1') && began.includes('traveller:here'), String(began))
    const free = began.find((one) => one.startsWith('traveller:frame:')).split(':').slice(2).map(Number)
    await page.waitForTimeout(350)
    const box = await inside(page, '.wl-trav')
    assert.ok(Math.abs(free[2] * 1280 - box.x) < 2 && free[3] === 1, String(free))
    assert.equal(await shown(page, '[data-tab=screen]'), false)
    assert.equal(await page.locator('.wl-trav-go').textContent(), words.traveller.begin)
    // Everything that the data knows is there, under its own word.
    for (const [part, { colours }] of Object.entries(chooser.parts)) {
      assert.deepEqual(await page.locator(`.wl-choice-${part} button`).evaluateAll((all) => all.map((one) => one.getAttribute('aria-label'))), words.traveller.swatches[part], part)
      assert.equal(await page.locator(`.wl-choice-${part} [aria-checked=true]`).getAttribute('data-id'), chooser.first.pf[part])
      await page.locator(`.wl-choice-${part} [data-id=${colours.at(-1).id}]`).click()
      assert.deepEqual(await sent(page), [`traveller:look:{"${part}":"${colours.at(-1).id}"}`])
      await answer(page, { look: { ...chooser.first.pf, [part]: colours.at(-1).id } })
    }
    await page.locator('.wl-trav-who').nth(1).click()
    assert.deepEqual(await sent(page), ['traveller:who:pm'])
    await answer(page, { coming: 'pm' })
    await still(page)
    assert.equal(await page.locator('.wl-trav-coming').textContent(), words.traveller.coming)
    assert.equal(await page.locator('.wl-trav-who[aria-checked=true]').getAttribute('data-id'), 'pm')
    await answer(page, { coming: '', who: 'pm' })
    await still(page)
    assert.equal(await page.locator('.wl-trav-coming').textContent(), '')
    await page.locator('.wl-trav-any').click()
    await page.locator('.wl-trav-first').click()
    await page.locator('.wl-trav-turn button').first().click()
    assert.deepEqual(await sent(page), ['traveller:surprise', 'traveller:reset', 'traveller:turn:-0.45'])
    // The name: any alphabet, no marks, no more than there is room for.
    const field = page.locator('.wl-trav .wl-field')
    await field.fill('<b>{Łucja}  Nguyễn 美咲 and more</b>')
    assert.equal(await field.inputValue(), 'bŁucja Nguyễn 美咲')
    assert.equal((await sent(page)).filter((one) => one.startsWith('traveller:name')).at(-1), 'traveller:name:bŁucja Nguyễn 美咲')
    await answer(page, { name: 'bŁucja Nguyễn 美咲' })
    await page.locator('.wl-trav-go').click()
    assert.equal((await sent(page)).at(-1), 'traveller:done')
    await answer(page, { open: false, first: false })
    await gone(page, '.wl-trav')
    assert.ok((await sent(page)).includes('focus:0'))
    assert.ok(await shown(page, '[data-tab=screen]'))
    const tabPos = await page.evaluate(() => ({
      screen: document.querySelector('[data-tab=screen]').getBoundingClientRect().left,
      guide: document.querySelector('[data-tab=guide]').getBoundingClientRect().right,
      w: innerWidth,
    }))
    assert.ok(tabPos.screen < 40, `Screen tab should sit on the left edge, got x=${tabPos.screen}`)
    assert.ok(tabPos.guide > tabPos.w - 40, `Guide tab should sit on the right edge, got right=${tabPos.guide} of ${tabPos.w}`)
    assert.ok(places.every((p) => p.photo && p.photo.file), 'every place in the road guide must have a real photo')
    assert.equal(await page.evaluate(() => document.activeElement.id), 'canvas')
    // Later, from the car's screen.
    await page.evaluate(() => wanderlustScreen.open('car'))
    await page.locator('.wl-change').click()
    assert.ok((await sent(page)).includes('traveller:open'))
    await gone(page, '.wl-screen')
    await set(page, { traveller: traveller({ first: false, name: 'Ann' }) })
    await seenSoon(page, '.wl-trav')
    assert.equal(await page.locator('.wl-trav-go').textContent(), 'Done')
    assert.equal(await page.locator('.wl-trav .wl-field').inputValue(), 'Ann')
    await sent(page)
    await page.keyboard.press('Escape')
    assert.deepEqual(await sent(page), ['traveller:done'])
    return page
  },

  async 'who takes the trip: by keys, and none for the game'() {
    const page = await open({ now: state({ traveller: traveller() }) })
    await seenSoon(page, '.wl-trav')
    await page.evaluate(() => canvas.focus())
    await sent(page)
    for (const key of ['KeyW', 'KeyX', 'Semicolon', 'Space', 'Escape', 'Enter']) await page.keyboard.press(key)
    assert.deepEqual(await sent(page), [])
    assert.equal(await page.evaluate(() => wanderlustScreen.isOpen()), false)
    await page.keyboard.press('ArrowRight')
    assert.deepEqual(await sent(page), ['traveller:turn:0.225'])
    assert.deepEqual(await page.evaluate(() => window.keys), [])
    await page.keyboard.press('Tab')
    await page.keyboard.press('Tab')
    await page.keyboard.type('Bo x')
    await page.keyboard.press('ArrowLeft')
    assert.ok((await sent(page)).every((one) => !one.includes('turn')), 'in the field the arrows move the mark')
    await page.keyboard.press('Tab')
    await page.keyboard.press('ArrowRight')
    assert.ok((await sent(page)).includes('traveller:who:pm'))
    await page.keyboard.press('Tab')
    await page.keyboard.press('ArrowRight')
    const skin = chooser.parts.skin.colours.map((one) => one.id)
    assert.deepEqual(await sent(page), [`traveller:look:{"skin":"${skin[(skin.indexOf(chooser.first.pf.skin) + 1) % skin.length]}"}`])
    for (let i = 0; i < 7; i++) await page.keyboard.press('Tab')
    assert.equal(await page.evaluate(() => document.activeElement.className.includes('wl-trav-go')), true)
    await page.keyboard.press('Enter')
    assert.deepEqual(await sent(page), ['traveller:done'])
    return page
  },

  async 'who takes the trip: in every window'() {
    for (const size of [[390, 844], [360, 640], [844, 390], [667, 375], [1024, 600], [820, 1180], [1710, 1000]]) {
      const page = await open({ size, touch: size[0] < 900, now: state({ traveller: traveller() }) })
      await seenSoon(page, '.wl-trav')
      await page.waitForTimeout(350)
      for (const what of ['.wl-trav', '.wl-trav-go', '.wl-trav-any', '.wl-trav-turn button:last-child']) await inside(page, what)
      const last = page.locator('.wl-choice-shoes button').last()
      await last.scrollIntoViewIfNeeded()
      const small = await page.locator('.wl-trav button').evaluateAll((all) => all.filter((one) => one.getBoundingClientRect().width < 43.5 || one.getBoundingClientRect().height < (matchMedia('(pointer: fine)').matches ? 37.5 : 43.5)).map((one) => one.outerHTML.slice(0, 90)))
      assert.deepEqual(small, [], size.join('x'))
      const wide = await page.locator('.wl-trav-body').evaluate((one) => one.scrollWidth - one.clientWidth)
      assert.ok(wide <= 1, `${size}: ${wide} too wide`)
      const free = (await sent(page)).filter((one) => one.startsWith('traveller:frame:')).at(-1).split(':').slice(2).map(Number)
      assert.ok(free[2] * size[0] >= 280 && free[3] * size[1] >= 290, `${size}: little room for the figure: ${free}`)
      if (value('shots-trav')) { await last.evaluate((one) => (one.closest('.wl-scroll').scrollTop = 0)); await page.screenshot({ path: join(value('shots-trav'), `panel-${size.join('x')}.png`) }) }
      await page.context().close()
    }
  },

  async 'games: each can be played, and waits when it is not seen'() {
    const page = await open()
    await page.evaluate(() => wanderlustScreen.open('games'))
    assert.equal(await page.locator('.wl-game').count(), 4)
    const start = async (id) => {
      await page.locator(`[data-game=${id}]`).first().click()
      await page.locator('.wl-over .wl-main').click()
    }
    const back = () => page.getByLabel('All games').click()
    // Pairs, by somebody who can see through cards.
    await start('pairs')
    await page.waitForTimeout(50)
    const deck = await page.locator('.wl-flip').evaluateAll((all) => all.map((card) => card.dataset.kind))
    for (const kind of new Set(deck)) for (const [i, one] of deck.entries()) if (one === kind) await page.locator('.wl-flip').nth(i).click()
    await seenSoon(page, '.wl-over')
    assert.match(await page.locator('.wl-over').textContent(), /All pairs found.*Moves 8/)
    await back()
    assert.match(await page.locator('.wl-game[data-game=pairs]').textContent(), /Best: Moves 8/)
    // The light: too soon, and then right.
    await start('reflex')
    await page.waitForTimeout(300)
    await page.keyboard.press('Space')
    assert.match(await page.locator('.wl-over').textContent(), /Too soon/)
    await page.keyboard.press('Space')
    await page.waitForFunction(() => document.querySelector('.wl-launch').dataset.lit === '3', null, { timeout: 7000, polling: 'raf' })
    await page.waitForTimeout(60)
    await page.keyboard.press('Space')
    const ms = +(await page.locator('.wl-over b').textContent()).split(' ')[0]
    assert.ok(ms > 20 && ms < 1500, String(ms))
    await back()
    // The convoy: keys are the game's while it runs, and it stops when the screen closes.
    await sent(page)
    await start('snake')
    assert.ok((await sent(page)).includes('focus:1'))
    await page.evaluate(() => (window.keys.length = 0))
    const picture = () => page.locator('canvas.wl-canvas').evaluate((c) => c.toDataURL())
    const first = await picture()
    await page.waitForTimeout(400)
    assert.notEqual(await picture(), first)
    await page.keyboard.press('ArrowDown')
    assert.deepEqual(await page.evaluate(() => window.keys), [])
    await page.keyboard.press('KeyX')
    await gone(page, '.wl-screen')
    assert.equal((await sent(page)).at(-1), 'focus:0')
    await page.keyboard.press('KeyX')
    assert.match(await page.locator('.wl-over').textContent(), /Paused/)
    const rests = await picture()
    await page.waitForTimeout(400)
    assert.equal(await picture(), rests, 'it stands still while it is paused')
    // Round and round into its own trail: four turns with a line long enough happen only by luck, so it only has to go on.
    await page.locator('.wl-over .wl-main').click()
    for (const key of ['ArrowDown', 'ArrowLeft', 'ArrowUp', 'ArrowRight']) await page.keyboard.press(key)
    await page.keyboard.press('Escape')
    assert.match(await page.locator('.wl-over').textContent(), /Paused/)
    await page.keyboard.press('Escape')
    assert.ok(await shown(page, '.wl-games'))
    // The stack: dropped at random it ends some time.
    await start('stack')
    for (let i = 0; i < 40 && !(await shown(page, '.wl-over')); i++) {
      await page.keyboard.press('Space')
      await page.waitForTimeout(130)
    }
    assert.match(await page.locator('.wl-over').textContent(), /missed the stack.*Boards \d/)
    return page
  },

  async 'with a finger, in a small window'() {
    const page = await open({ size: [844, 390], touch: true })
    await page.locator('[data-tab=screen]').tap()
    await still(page)
    for (const app of ['trip', 'music', 'video', 'games', 'car', 'web']) {
      await page.locator(`[data-app=${app}]`).tap()
      await inside(page, '.wl-screen')
      assert.equal(await page.evaluate(() => { const p = document.querySelector('.wl-pane:not([hidden])'); return p.scrollWidth <= p.clientWidth + 1 }), true, app + ' is too wide')
    }
    await page.locator('[data-app=video]').tap()
    await page.locator('.wl-film-play').first().tap()
    await page.keyboard.press('KeyO')
    await page.evaluate(() => wanderlustScreen.close())
    await still(page)
    const from = await page.locator('.wl-tube-bar').boundingBox()
    const touch = await page.context().newCDPSession(page)
    const finger = (type, x, y) => touch.send('Input.dispatchTouchEvent', { type, touchPoints: type === 'touchEnd' ? [] : [{ x, y }] })
    await finger('touchStart', from.x + 60, from.y + 20)
    for (let i = 1; i < 6; i++) await finger('touchMove', from.x + 60 - i * 40, from.y + 20 - i * 10)
    await finger('touchEnd')
    const to = await inside(page, '.wl-tube')
    assert.ok(to.x < from.x - 100 || to.x < 12, `a finger moves it: ${from.x} to ${to.x}`)
    const small = await page.evaluate(() => [...document.querySelectorAll('#wl button')].filter((n) => n.offsetParent && !n.disabled && !n.matches('.wl-tab')).map((n) => [n.className, n.getBoundingClientRect()]).filter(([, r]) => r.width && (r.width < 43.5 || r.height < 43.5)).map(([name, r]) => `${name} ${r.width}x${r.height}`))
    assert.deepEqual(small, [], 'too small for a finger')
    return page
  },

  async 'upright, as on a telephone'() {
    const page = await open({ size: [390, 780], touch: true, calm: true })
    await page.evaluate(() => wanderlustScreen.open('trip'))
    for (const app of ['trip', 'music', 'video', 'games', 'car', 'web']) {
      await page.locator(`[data-app=${app}]`).tap()
      await inside(page, '.wl-screen')
      assert.equal(await page.evaluate(() => { const p = document.querySelector('.wl-pane:not([hidden])'); return p.scrollWidth <= p.clientWidth + 1 }), true, app + ' is too wide')
    }
    await page.evaluate(() => wanderlustScreen.guide('bixby'))
    await still(page)
    await inside(page, '.wl-guide')
    return page
  },
}

// Real YouTube, in a real Chrome. The film's own clock proves that it plays and never begins again.
async function youtube() {
  const page = await open()
  const time = async () => page.frames().find((frame) => frame.url().includes('/embed/')).evaluate(() => { const v = document.querySelector('video'); return { t: v.currentTime, paused: v.paused, ready: v.readyState, wide: v.videoWidth } })
  const plays = async (what) => {
    // The machine may be busy, and a film needs a moment before its clock runs.
    let a = await time()
    for (let i = 0; i < 40 && !(a.t > 0.3 && a.ready > 2); i++) { await page.waitForTimeout(250); a = await time() }
    await page.waitForTimeout(1500)
    const b = await time()
    assert.ok(!b.paused && b.t > a.t + 0.7, `${what}: ${JSON.stringify([a, b])}`)
    console.log('  ', what, 'at', b.t.toFixed(1), 's')
    return b.t
  }
  await page.evaluate(() => wanderlustScreen.open('video'))
  await page.waitForTimeout(1500)
  const stills = await page.locator('.wl-still img').evaluateAll((all) => all.filter((img) => img.naturalWidth > 200).length)
  console.log('   stills that came:', stills)
  await page.getByLabel(words.screen.video.field).fill('https://www.youtube.com/watch?v=aqz-KE-bpKQ')
  await page.keyboard.press('Enter')
  await page.waitForFunction(() => window.__storyCmds.includes('music:duck:1'), null, { timeout: 30000 })
  await page.waitForTimeout(1500)
  let last = await plays('docked')
  if (value('shots')) await page.screenshot({ path: join(value('shots'), 'youtube-docked.png') })
  const steps = {
    floating: async () => { await page.keyboard.press('KeyO'); await page.keyboard.press('KeyX') },
    moved: async () => {
      const b = await page.locator('.wl-tube-bar').boundingBox()
      await page.mouse.move(b.x + 60, b.y + 20); await page.mouse.down(); await page.mouse.move(400, 200, { steps: 8 }); await page.mouse.up()
      const to = await inside(page, '.wl-tube')
      assert.ok(Math.abs(to.x - b.x) > 100)
    },
    resized: async () => {
      const b = await page.locator('.wl-tube-corner.wl-right').boundingBox()
      const was = (await page.locator('.wl-tube').boundingBox()).width
      await page.mouse.move(b.x + 12, b.y + 12); await page.mouse.down(); await page.mouse.move(b.x + 200, b.y + 120, { steps: 8 }); await page.mouse.up()
      assert.ok((await inside(page, '.wl-tube')).width > was + 100)
    },
    'put away': async () => { await page.keyboard.press('Backquote'); await gone(page, '.wl-tube') },
    'back again': async () => { await page.keyboard.press('Backquote'); await seenSoon(page, '.wl-tube') },
    'docked again': async () => page.keyboard.press('KeyO'),
  }
  for (const [name, act] of Object.entries(steps)) {
    await act()
    const now = await plays(name)
    assert.ok(now > last, 'it began again')
    last = now
    if (value('shots') && ['resized', 'put away'].includes(name)) await page.screenshot({ path: join(value('shots'), `youtube-${name.replace(' ', '-')}.png`) })
  }
  if (flag('shelf')) {
    for (const id of await page.locator('.wl-film').evaluateAll((all) => all.map((film) => film.dataset.film))) {
      await page.evaluate(() => (window.__storyCmds.length = 0))
      await page.locator(`[data-film="${id}"] .wl-film-play`).click()
      for (let i = 0; i < 32; i++) { await page.waitForTimeout(250); const v = await time().catch(() => null); if (v?.t > 0.5 || (await page.locator('.wl-tube-note').isVisible())) break }
      const told = (await page.locator('.wl-tube-note').isVisible()) ? await page.locator('.wl-tube-note').textContent() : ''
      console.log('  ', id, JSON.stringify(await time().catch((error) => error.message)), told)
    }
  }
  await page.context().close()
}

async function shots(folder) {
  await mkdir(folder, { recursive: true })
  const only = value('only')?.split(',')
  for (const size of [[1280, 720], [1710, 1000]].filter(([wide]) => !value('wide') || +value('wide') === wide)) {
    for (const light of value('light') ? [value('light')] : ['day', 'night']) {
      const now = state({ ...at('garrapata'), ...(light === 'night' ? { hour: 21, clock: '9:04 PM', lights: true, windowOpen: false } : { lights: false, windowOpen: true }) })
      const page = await open({ size, now, back: backs.length ? light : undefined, seen: { seen: places.slice(0, 40).map((p) => p.id), stamps: ids.indexOf('bixby') } })
      const take = async (name) => {
        if (only && !only.some((one) => name.startsWith(one))) return
        await page.waitForTimeout(450)
        await page.screenshot({ path: join(folder, `${name}-${size[0]}-${light}.png`) })
      }
      const wants = (name) => !only || only.some((one) => name.startsWith(one))
      await take('tabs')
      for (const app of ['trip', 'music', 'video', 'games', 'car', 'web']) {
        if (!wants(app)) continue
        await page.evaluate((id) => wanderlustScreen.open(id), app)
        if (app === 'music') await page.locator('[data-station="1"]').click()
        if (app === 'video') await page.waitForTimeout(1500)
        await take(app)
        if (app === 'music') await page.locator('.wl-off').click()
        if (app === 'games') {
          for (const id of ['pairs', 'reflex', 'snake', 'stack']) {
            await page.locator(`[data-game=${id}]`).first().click()
            if (id === 'reflex') await take('games-' + id)
            await page.locator('.wl-over .wl-main').click()
            if (id === 'pairs') for (const i of [1, 4, 9, 12]) { await page.locator('.wl-flip').nth(i).click(); await page.waitForTimeout(200) }
            if (id === 'reflex') await page.waitForTimeout(800)
            if (id === 'stack') for (const ms of [620, 1180, 1120, 1080]) { await page.waitForTimeout(ms); await page.keyboard.press('Space') }
            if (id === 'snake') { await page.waitForTimeout(700); await page.keyboard.press('ArrowDown'); await page.waitForTimeout(500); await page.keyboard.press('ArrowRight') }
            await take('games-' + id + '-on')
            await page.getByLabel('All games').click()
          }
        }
      }
      if (wants('traveller')) {
        await page.evaluate(() => wanderlustScreen.close())
        await set(page, { traveller: traveller({ name: 'Ann' }) })
        await seenSoon(page, '.wl-trav')
        await take('traveller')
        await set(page, { traveller: { open: false } })
        await gone(page, '.wl-trav')
      }
      if (wants('large')) {
        await page.evaluate(() => wanderlustScreen.open('trip'))
        await page.locator('.wl-grow').click()
        await take('large')
        await page.locator('.wl-grow').click()
      }
      if (wants('guide')) {
        await page.evaluate(() => wanderlustScreen.guide('bixby'))
        await take('guide-both')
        await page.evaluate(() => wanderlustScreen.close())
        await take('guide')
        await page.locator('.wl-all').click()
        await page.waitForTimeout(600)
        await take('guide-all')
        await page.keyboard.press('Semicolon')
        await set(page, { ...at('carmel') })
        await seenSoon(page, '.wl-guide')
        await page.waitForTimeout(900)
        await take('guide-auto')
      }
      await page.context().close()
    }
  }
}

const began = Date.now()
let failed = 0
if (value('shots') && !flag('youtube')) await shots(value('shots'))
else if (flag('youtube')) {
  try {
    await youtube()
    console.log('ok   a real film plays, moves, grows and is put away without beginning again')
  } catch (error) {
    failed++
    console.log('FAIL youtube:', error.message)
  }
} else {
  const only = value('only')
  for (const [name, check] of Object.entries(checks)) {
    if (only && !name.includes(only)) continue
    const before = problems.length
    try {
      const page = await check()
      await page?.context().close()
      assert.deepEqual(problems.slice(before), [], 'errors in the page')
      console.log('ok  ', name)
    } catch (error) {
      failed++
      console.log('FAIL', name + ':', error.message, (error.stack.match(/web_layer\.mjs:\d+/g) ?? []).slice(0, 3).join(' '))
    }
  }
}
await browser.close()
server.close()
console.log(failed ? `${failed} failed` : 'all passed', `in ${((Date.now() - began) / 1000).toFixed(0)} s`)
process.exit(failed ? 1 : 0)
