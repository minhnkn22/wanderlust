// Getting out of the car and back in, in the real game, for each default
// character: the head stays under the roof until the body is clear of it,
// the hips start on the driver's seat, and nothing jumps between frames.
import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { driverSeat } from '../src/cabinSystems.js'
const server = await createServer({
  root: process.env.ROOT,
  server: { hmr: false, port: 5086, host: '127.0.0.1', fs: { strict: !process.env.ROOT } },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || undefined,
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const roof = 1.611, // metres over the road, lab/vehicles/juniper.json
  errors = [],
  failures = []
async function ride(who) {
  const page = await browser.newPage({ viewport: { width: 900, height: 560 } })
  page.setDefaultTimeout(90000)
  page.on('pageerror', (e) => errors.push(e.message))
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `window.labEval=(c)=>eval(c)
         renderer.render=(s)=>s.updateMatrixWorld()
         window.labStep=(n=1,ms=33)=>{for(let i=0;i<n;i++)frame(previous+ms)}
         // The walking character's joints in the car's own frame.
         window.labBody=()=>{
           if(!transfer)return null
           const bones={}
           avatar.root.updateMatrixWorld(true)
           avatar.worn().model.traverse((o)=>{if(/^Bip01_(Head|Pelvis)$/.test(o.name))bones[o.name.slice(6)]=o})
           const at=(o)=>{const p=ride.root.worldToLocal(o.getWorldPosition(camera.position.clone()));return [p.x,p.y,p.z]}
           return {u:transfer.elapsed,head:at(bones.Head),hips:at(bones.Pelvis)}
         }
         frame(previous+33)`,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?mile=314.55&hour=11&view=driver')
  await page.waitForFunction(() => window.labEval)
  const run = (code) => page.evaluate((c) => window.labEval(c), code)
  await run(`customize.restore({...customize.snapshot(),characterName:'Lab',character:'${who}'});0`)
  await page.waitForFunction((w) => window.labEval(`avatar.worn()?.key==='${w}'&&inside.figure.key==='${w}'`), who)
  await page.evaluate(() => window.labStep(10, 50))
  const film = (go) =>
    page.evaluate((go) => {
      window.labEval(go)
      const frames = []
      for (let i = 0; i < 400; i++) {
        window.labStep(1, 33)
        const b = window.labBody()
        if (b) frames.push(b)
        else if (frames.length) break
      }
      return frames
    }, go)
  for (const [name, go] of [['out', 'p.speed=0;exit();0'], ['in', 'exit();0']]) {
    const frames = await film(go)
    const note = (text) => failures.push(`${who} ${name}: ${text}`)
    if (frames.length < 40) note(`only ${frames.length} frames of the door animation`)
    if (!frames.length) continue
    // The Biped's head joint is at the base of the skull, 20 cm under its crown.
    const under = frames.filter((f) => Math.abs(f.head[0]) < 0.7)
    const top = Math.max(...under.map((f) => f.head[1])) + 0.2
    const seated = (name === 'out' ? frames[0] : frames.at(-1)).hips
    let jump = 0
    for (let i = 1; i < frames.length; i++)
      for (const j of ['head', 'hips'])
        jump = Math.max(jump, Math.hypot(...frames[i][j].map((x, k) => x - frames[i - 1][j][k])))
    console.log(`${who} ${name}: crown at most ${top.toFixed(2)} m under the roof; hips on the seat at ${seated.map((x) => x.toFixed(2))}; largest step ${(jump * 100).toFixed(1)} cm in ${frames.length} frames`)
    if (top > roof) note(`the head is ${((top - roof) * 100).toFixed(0)} cm through the roof`)
    if (seated[1] > 0.8) note(`the hips are ${seated[1].toFixed(2)} m up, not on the seat`)
    if (Math.abs(seated[2] - (0.203 - driverSeat.slide)) > 0.15) note(`the hips are at ${seated[2].toFixed(2)}, off the seat`)
    if (jump > 0.15) note(`the body jumps ${(jump * 100).toFixed(0)} cm in a frame`)
  }
  await page.close()
}
try {
  await Promise.all(['pf', 'pm'].map(ride))
  assert.deepEqual(errors, [])
  assert.deepEqual(failures, [])
  console.log('Getting out and in passed')
} finally {
  await browser.close()
  await server.close()
}
