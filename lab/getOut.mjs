// Getting out of the car and back in, in the real game, for each default
// character: the head stays under the roof until the body is clear of it,
// the hips start on the driver's seat, nothing jumps between frames, and a
// hand is on the door as it opens and as it closes.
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
const errors = [],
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
           const at=o=>ride.body.worldToLocal(o.getWorldPosition(new T.Vector3())).toArray()
           const head=at(bones.Head), hips=at(bones.Pelvis)
           // How far a hand wholly on the door is from its place there.
           const on=Object.values(avatar.worn().arms).filter((a)=>a.held?.flat&&a.held.weight>0.9).map((a)=>a.miss)
           const hand=on.length?Math.max(...on):null
           if(Math.abs(head[0])>=0.7)return {head,hips,hand}
           // Measure the highest skinned vertex against the glass above it.
           // Undo the CPU skinning bind inverse to get world coordinates.
           const crown=new T.Vector3(0,-Infinity,0), v=new T.Vector3()
           const toCar=ride.body.matrixWorld.clone().invert()
           avatar.worn().model.traverseVisible(o=>{
             if(!o.isSkinnedMesh)return
             const m=toCar.clone().multiply(o.bindMatrixInverse.clone().invert())
             for(let i=0;i<o.geometry.attributes.position.count;i++){
               o.getVertexPosition(i,v).applyMatrix4(m)
               if(v.y>crown.y)crown.copy(v)
             }
           })
           const origin=ride.body.localToWorld(crown.clone().setY(3))
           const down=new T.Vector3(0,-1,0).transformDirection(ride.body.matrixWorld)
           const hit=new T.Raycaster(origin,down).intersectObject(ride.body.getObjectByName('roof'))[0]
           return {head,hips,hand,clearance:hit && 3-hit.distance-crown.y}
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
  const places = [
    ['highway', ''],
    ['sand', `go('route',15360)
      const a=along(15360)
      Object.assign(p,{x:a.x-26*Math.cos(a.angle),z:a.z+26*Math.sin(a.angle),angle:a.angle+Math.PI/2})
      heading=p.angle`],
    ['district', "go('sm')"],
  ]
  for (const [place, setup] of places) {
    if (setup) await run(`trip.density=0;${setup};window.labStep(10,50);0`)
    for (const [name, go] of [['out', 'p.speed=0;exit();0'], ['in', 'exit();0']]) {
      const frames = await film(go)
      const note = (text) => failures.push(`${who} ${place} ${name}: ${text}`)
      if (frames.length < 40) note(`only ${frames.length} frames of the door animation`)
      if (!frames.length) continue
      const under = frames.filter((f) => Math.abs(f.head[0]) < 0.7)
      const clearance = Math.min(...under.map((f) => f.clearance))
      const seated = (name === 'out' ? frames[0] : frames.at(-1)).hips
      let jump = 0
      for (let i = 1; i < frames.length; i++)
        for (const j of ['head', 'hips'])
          jump = Math.max(jump, Math.hypot(...frames[i][j].map((x, k) => x - frames[i - 1][j][k])))
      console.log(`${who} ${place} ${name}: ${(clearance * 100).toFixed(1)} cm headroom, hips at ${seated.map((x) => x.toFixed(2))}, largest step ${(jump * 100).toFixed(1)} cm in ${frames.length} frames`)
      if (!Number.isFinite(clearance)) note('no roof measurement')
      else if (clearance < 0) note(`the head is ${(-clearance * 100).toFixed(1)} cm through the roof`)
      if (seated[1] < 0.52 || seated[1] > 0.68) note(`hip height ${seated[1].toFixed(2)} m is off the cushion`)
      if (Math.abs(seated[2] - (0.203 - driverSeat.slide)) > 0.05) note(`the hips are at ${seated[2].toFixed(2)}, off the seat`)
      // A hand on the door as it opens and again as it closes. Between, the
      // door swings out of an arm's reach and is let go.
      const touch = [0, 1].map(
        (half) => frames.filter((f, i) => Math.floor((2 * i) / frames.length) === half && f.hand != null && f.hand < 0.02).length,
      )
      console.log(`  a hand on the door for ${touch[0]} frames of the first half and ${touch[1]} of the second`)
      if (touch.some((n) => n < 3)) note(`a hand is on the door for only ${touch.join(' and ')} frames`)
      if (jump > 0.15) note(`the body jumps ${(jump * 100).toFixed(0)} cm in a frame`)
    }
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
