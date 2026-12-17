import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
import { createServer } from 'vite'
const dir = process.env.REVIEW || 'lab/vehicles/light'
mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5493 },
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
  const page = await browser.newPage({
    viewport: { width: 1024, height: 600 },
  })
  page.setDefaultTimeout(210000)
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.log(m.text())
    }
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `

 const draw=present
 present=()=>{}
 const step=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}
 window.illumination=(s, hour, angle, tilt)=>{
   disengage()
   jump('route',s)
   trip.hour=hour
   trip.weather=1
   trip.density=0
   view=3
   orbit=angle
   pitchView=tilt
   step(14)
   renderer.info.autoReset=false
   renderer.info.reset()
   quality=1
   resize()
   draw(scene,camera,1)
   return {light:scene.userData.skyState,sun:scene.userData.sun.toArray(),x:p.x,z:p.z,s:p.s,hour,angle,tilt,calls:renderer.info.render.calls,triangles:renderer.info.render.triangles,err:renderer.getContext().getError()}
 }
 step(3)
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?hotel', { timeout: 175000 })
  await page.waitForFunction(() => window.illumination, null, {
    timeout: 175000,
  })
  await page.keyboard.press('u')
  const report = {}
  const views = {
    beach: [16120, 16.62, -0.12, 0.015],
    morning: [44112, 8.14, -0.29, -0.034],
    night: [44112, 20.1, -0.48, -0.12],
  }
  for (const [id, pose] of Object.entries(views)) {
    if (process.env.LENS && !process.env.LENS.split(',').includes(id)) continue
    console.log(
      id,
      (report[id] = await page.evaluate(
        (pose) => window.illumination(...pose),
        pose,
      )),
    )
    assert.equal(report[id].err, 0)
    await page.screenshot({
      type: 'jpeg',
      quality: 94,
      path: dir + '/' + id + '.jpg',
      timeout: 180000,
    })
    writeFileSync(dir + '/report.json', JSON.stringify(report, null, 2))
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
