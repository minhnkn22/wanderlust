// Fixed views and street probes for the city build-out. See lab/cityBuildout.md.
// VIEWS=<dir> writes PNGs. Without it only the probes run.
import { cityFixture } from './cityBuildoutFixture.mjs'
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync, readFileSync, mkdirSync } from 'node:fs'
import { createServer } from 'vite'
const spec = JSON.parse(readFileSync(new URL('./cityBuildout.json', import.meta.url)))
const only = process.env.CITY?.split(',')
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5371 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage', '--no-sandbox'],
})
try {
  for (const [id, city] of Object.entries(spec)) {
    if (only && !only.includes(id)) continue
    const page = await browser.newPage({ viewport: { width: 1200, height: 760 } })
    page.setDefaultTimeout(145000)
    const errors = []
    page.on('pageerror', (e) => errors.push(e.message))
    page.on('console', (m) => m.type() === 'error' && errors.push(m.text()))
    await page.route('**/src/play.js*', async (route) => {
      const res = await route.fetch()
      await route.fulfill({
        response: res,
        body: (await res.text()).replace(
          'renderer.setAnimationLoop(frame)',
          `
 ${cityFixture}
 const draw=present
 present=()=>{}
 const step=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}
 window.cityReady=true
 window.capture=()=>{
   step()
   renderer.info.autoReset=false;renderer.info.reset();quality=1;resize();window.composition?.();draw(scene,camera,1)
   return [renderer.info.render.calls,renderer.info.render.triangles,renderer.getContext().getError()]
 }`,
        ),
      })
    })
    await page.goto(server.resolvedUrls.local[0] + city.start, { timeout: 120000 })
    await page.waitForFunction(() => window.cityReady, null, { timeout: 120000 })
    if (await page.locator('#styleStudio.setup[open]').count()) {
      await page.fill('#characterName', 'Alex')
      await page.click('#saveStyle')
    }
    await page.addStyleTag({ content: '#hud,#deck,#guide,#toast {display:none!important}' })
    if (city.drive) {
      // Assisted drive from the shareable start through the signalled crossing.
      const start = await page.evaluate(() => window.cityStatus())
      assert.ok(start.signals.some((s) => s.startsWith(city.start.split('=')[1] + ':')), 'signal missing')
      await page.keyboard.press('g')
      const end = await page.evaluate((n) => window.cityDrive(n), city.drive.frames)
      console.log(id, 'drive', JSON.stringify(start), JSON.stringify(end))
      assert.ok(end.auto && Math.hypot(end.x - start.x, end.z - start.z) > city.drive.advance, 'assisted drive should clear the crossing')
      assert.ok(end.traffic > 0, 'network traffic should be present')
      await page.keyboard.press('g')
      console.log(id, 'stop', JSON.stringify(await page.evaluate(() => window.cityStop())))
      await page.keyboard.press('f')
      await page.evaluate(() => window.cityDrive(20))
    }
    for (const walk of process.env.VIEWS_ONLY ? [] : city.walks || []) {
      const got = await page.evaluate((w) => window.cityWalk(w), walk)
      console.log(id, 'walk', walk.name, JSON.stringify(got))
      assert.ok(got.onFoot, walk.name + ' must be on foot')
      if (walk.blocked) assert.ok(got.left > walk.blocked, walk.name + ' should be stopped by a wall')
      else assert.ok(got.left < 0.6, walk.name + ' should be walkable')
      if (walk.spot) assert.equal(got.spot, walk.spot, walk.name)
      if (walk.rise) assert.ok(got.high - got.low > walk.rise, walk.name + ' rise')
    }
    for (const view of city.views || []) {
      const place = await page.evaluate((v) => window.cityView(v), view)
      const info = await page.evaluate(() => window.capture())
      console.log(id, 'view', view.name, JSON.stringify(place), 'calls', info[0], 'triangles', info[1], 'gl', info[2])
      assert.equal(info[2], 0)
      if (process.env.VIEWS) {
        mkdirSync(process.env.VIEWS, { recursive: true })
        await page.screenshot({ path: `${process.env.VIEWS}/${id}-${view.name}.png`, timeout: 90000 })
      }
    }
    assert.deepEqual(errors, [])
    await page.close()
  }
} finally {
  await browser.close()
  await server.close()
}
