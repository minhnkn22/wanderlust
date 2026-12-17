// Exercise the game loop with real walking, driving, service, camera and input handlers.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5747 },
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
  const page = await browser.newPage({ viewport: { width: 1200, height: 730 } })
  page.setDefaultTimeout(240000)
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'info') console.log(m.text())
    if (m.type() === 'error') {
      errors.push(m.text())
      console.error(m.text())
    }
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    const source = await res.text()
    const guarded = source.replace(
      'function relocate(r, dt) {',
      "function relocate(r, dt) {throw Error('Unexpected relocation')",
    )
    assert.notEqual(guarded, source)
    const body = guarded.replace(
      'renderer.setAnimationLoop(frame)',
      `
      const ctx=bywayFor('${process.env.MONTEREY ? 'monterey' : 'west-cliff'}'),cliff=ctx.site
      const paintFrame=present
      present=()=>{}
      const ticks=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}
      window.locateCliff=(spot)=>{
        visitDrive(typeof spot==='string'?spot:'manual',17.4,ctx)
        if(typeof spot==='number'){
          Object.assign(p,spot>0?cliff.world(spot,1.8):{...cliff.world(0),...worldAt({...cliff.anchor,angle:0},cliff.link.at(-spot,1.8).x,cliff.link.at(-spot,1.8).z),angle:cliff.link.at(-spot,1.8).angle})
          orient()
          pilot()
        }
        trip.graphics=1
        ticks(7)
      }
      window.renderCliff=(v)=>{
        view=v
        ticks(4)
        renderer.info.autoReset=false;renderer.info.reset()
        present=paintFrame
        ticks(1)
        present=()=>{}
        return {position:cliff.local(p),pose:p.angle,baseline:area.height(p.x,p.z),eye:camera.position.y,body:ride.root.position.y,auto:trip.auto,walk:!!parked,calls:renderer.info.render.calls,triangles:renderer.info.render.triangles,error:renderer.getContext().getError()}
      }
      ticks()
      `,
    )
    await route.fulfill({ response: res, body })
  })
  await page.goto(
    server.resolvedUrls.local[0] +
      (process.env.MONTEREY ? '?monterey=manual' : '?westcliff=manual'),
  )
  await page.waitForFunction(() => window.locateCliff)
  const out = process.env.REVIEW || '../scratch/cliff'
  for (const spot of process.argv.slice(2)) {
    const [start, cam] = spot.split('-')
    const where = Number.isFinite(+start)
      ? +start
      : start.startsWith('bay')
        ? -Number(start.slice(3))
        : start
    await page.evaluate((s) => window.locateCliff(s), where)
    await page.waitForTimeout(580)
    const result = await page.evaluate((v) => window.renderCliff(v), +cam || 0)
    console.log(spot, result)
    assert.equal(result.error, 0)
    assert.ok(
      result.eye > result.baseline + 0.15 && result.eye < result.baseline + 12,
    )
    await page.screenshot({
      path: out + '/drive-' + spot + '.jpg',
      quality: 92,
    })
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
