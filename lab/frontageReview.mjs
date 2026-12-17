import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync, mkdirSync } from 'node:fs'
import { createServer } from 'vite'

const output = process.env.REVIEW || '/tmp/frontage-review'
mkdirSync(output, { recursive: true })
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5598 },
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
  const page = await browser.newPage({ viewport: { width: 1200, height: 700 } })
  page.setDefaultTimeout(155000)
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
   window.streetReview=([x,z,X,Z,h=1.85,hour=9.6,fov=63])=>{
     disengage()
     if(area.id!=='sm')go('sm')
     trip.destination=null;trip.density=0;trip.hour=hour;trip.weather=1
     Object.assign(p,{x,z:z+8,angle:Math.atan2(x-X,z-Z),speed:0});orient()
     for(let j=0;j<12;j++)frame(previous+95)
     camera.position.set(x,h,z);camera.lookAt(X,2.65,Z);camera.fov=fov;camera.updateProjectionMatrix();camera.updateMatrixWorld()
     renderer.info.autoReset=false;renderer.info.reset();quality=1;resize()
     draw(scene,camera,1)
     return [renderer.info.render.calls,renderer.info.render.triangles,renderer.getContext().getError()]
   }
   `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?district=sm&light=morning', {
    timeout: 145000,
  })
  await page.waitForFunction(() => window.streetReview)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  await page.addStyleTag({
    content: 'body>*:not(#game){display:none!important}',
  })
  const views = {
    dewey: [2419, 2668, 2385, 2654],
    bend: [2373, 2625, 2369, 2591, 2.3],
    pier: [2401, 2440, 2390, 2390, 2.1],
    houses: [2584, 1406, 2604, 1362],
    market: [2032, 1005, 2061, 1022],
    berkeley: [3697, 553, 3677, 524, 2],
    lincoln: [924, 2119, 939, 2096],
    ocean: [7, 98, 34, 65],
  }
  for (const name of process.env.SHOTS?.split(',') || Object.keys(views)) {
    const view = views[name]
    const res = await page.evaluate((a) => window.streetReview(a), view)
    console.log(name, res)
    assert.equal(res[2], 0)
    await page.screenshot({ path: output + '/' + name + '.jpg', quality: 93 })
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
