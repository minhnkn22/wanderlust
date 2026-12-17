// Fixed simulation ticks and camera pose for before/after comparisons.
import { createServer } from 'vite'
import { chromium } from 'playwright'
import { existsSync, mkdirSync } from 'node:fs'
import assert from 'node:assert/strict'
const out = process.argv[2] || 'dist/pier-test'
mkdirSync(out, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5207 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } })
  page.setDefaultTimeout(120000)
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.message)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    await route.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
    const renderTest=present
    present=()=>{}
    go('route',17698)
    trip.hour=16.3
    trip.weather=1
    exit()
    const pierYaw=Math.atan2(107.41,194.59)
    window.pierPose=(u,v,a)=>{
      p.x=-16281.63+u*Math.cos(pierYaw)+v*Math.sin(pierYaw)
      p.z=-2922.66-u*Math.sin(pierYaw)+v*Math.cos(pierYaw)
      p.angle=facing=Math.PI+pierYaw+a; pitch=-0.16
      for(let i=0;i<32;i++) frame(previous+1000/60)
    }
    window.pierDraw=()=>{
      for(let i=0;i<120;i++) frame(previous+1000/60)
      renderer.info.autoReset=false; renderer.info.reset()
      renderTest(scene,camera,1)
      return {seated, calls:renderer.info.render.calls, triangles:renderer.info.render.triangles}
    }
  `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0])
  await page.waitForFunction(() => !!window.pierDraw)
  await page.keyboard.press('u')
  await page.evaluate(() => document.fonts.ready)
  for (const [name, u, v, a] of [
    ['walk', 2.3, 22, 0.47],
    ['bench', 3.88, 26, 1.55],
  ]) {
    if (name === 'bench' && process.argv.includes('--baseline')) break
    await page.evaluate((pose) => window.pierPose(...pose), [u, v, a])
    await page.waitForTimeout(1250)
    if (name === 'bench') await page.keyboard.press('e')
    const state = await page.evaluate(() => window.pierDraw())
    console.log(name, state)
    assert.equal(state.seated, name === 'bench' ? 1 : 0)
    await page.screenshot({ path: out + '/' + name + '.png' })
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
