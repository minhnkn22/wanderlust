// Use the game's walking boom and Model Y seat. Only the lab sets the pose.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'

const dir = process.env.REVIEW || 'dist/terrain'
mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5783, hmr: false },
  logLevel: 'error',
})
let browser
try {
  await server.listen()
  browser = await chromium.launch({
    channel: 'chromium',
    args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist'],
  })
  const page = await browser.newPage({
    viewport: { width: 1280, height: 720 },
    reducedMotion: 'reduce',
  })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.addInitScript(() => {
    let seed = 175
    Math.random = () =>
      (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  })
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    const body = (await response.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
      const originalDraw=present
      present=()=>{}
      window.pose=({station,walk,mode})=>{
        trip.graphics=mode
        jump('route',station)
        const a=along(station)
        if(walk){
          parked={...p}
          Object.assign(p,worldAt(a,10,0))
          facing=p.angle=a.angle-1.18
          pitch=.15
        } else {
          view=3;orbit=-.67;pitchView=.25
        }
        intro=0;time=12;trip.hour=14.4;trip.weather=1;trip.density=0
        for(let k=0;k<10;k++)frame(previous+100)
      }
      window.shoot=()=>{
        frame(previous+100)
        renderer.info.autoReset=false;renderer.info.reset()
        originalDraw(scene,camera,trip.graphics)
        const data=canvas.toDataURL('image/webp',.92)
        const {calls,triangles}=renderer.info.render
        return {data,calls,triangles,eye:camera.position.toArray(),angle:camera.rotation.toArray(),
          fov:camera.fov,mode:trip.graphics,walk:!!parked,error:renderer.getContext().getError()}
      }
      `,
    )
    await route.fulfill({ response, body })
  })
  await page.goto(server.resolvedUrls.local[0])
  await page.fill('#characterName', 'Alex')
  await page.click('#saveStyle')
  const views = {}
  for (const station of [16540, 17100]) {
    for (const mode of [0, 2]) {
      for (const walk of [true, false]) {
        const name = [
          station,
          mode ? 'light' : 'normal',
          walk ? 'walk' : 'driver',
        ].join('-')
        await page.evaluate((pose) => window.pose(pose), {
          station,
          walk,
          mode,
        })
        await page.waitForTimeout(650)
        const { data, ...stats } = await page.evaluate(() => window.shoot())
        assert.equal(stats.error, 0)
        assert.equal(stats.walk, walk)
        assert.equal(stats.mode, mode)
        assert(data.startsWith('data:image/webp;') && data.length > 6000)
        views[name] = stats
        writeFileSync(
          dir + '/' + name + '.webp',
          Buffer.from(data.split(',')[1], 'base64'),
        )
        console.log(name, stats.calls, stats.triangles)
      }
    }
  }
  assert.deepEqual(errors, [])
  writeFileSync(dir + '/views.json', JSON.stringify(views, null, 2) + '\n')
} finally {
  await browser?.close()
  await server.close()
}
