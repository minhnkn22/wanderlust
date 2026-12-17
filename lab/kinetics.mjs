import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5282 },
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
  const errors = []
  const page = await browser.newPage({ viewport: { width: 960, height: 640 } })
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.stack)
  })
  await page.addInitScript(() => {
    let seed = 4211
    Math.random = () =>
      ((seed = Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  })
  await page.route('**/src/play.js*', async (r) => {
    const response = await r.fetch()
    await r.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
 const render=present;present=()=>{}
 const run=(n,cb)=>{for(let j=0;j<n;j++){frame(previous+50);cb?.(j)}}
 window.hop=(n)=>{
   let top=0,impact=0,flight=0
   const start={...p}
   run(n,()=>{
     top=Math.max(top,spring.lift)
     impact=Math.max(impact,spring.load)
     if(spring.air)flight++
     if(!Number.isFinite(avatar.root.position.y))throw Error('invalid body height')
   })
   return {top,impact,flight,state:spring.state,d:Math.hypot(start.x-p.x,start.z-p.z),park:!!parked}
 }
 window.recoverTest=(offset,yaw,crash,station=15339)=>{
   disengage();trip.destination=null;go('route',station)
   trip.density=crash?1:0
   const road=along(p.s)
   Object.assign(p,worldAt(road,offset,0),{angle:road.angle+yaw})
   run(2)
   if(crash==='stopped'){
     const leader=traffic[1]
     resetFlow(leader,station+5.1,0)
     leader.desired=0
   }else if(crash){
     const other=traffic[0]
     resetFlow(other,station+8,24)
     const q=along(other.d)
     const pt=worldAt(q,-mainLane,0)
     other.root.position.set(pt.x,0,pt.z)
     other.root.rotation.y=q.angle+Math.PI
   }
   const from={...p}
   run(crash?68:1)
   const drift=Math.hypot(p.x-from.x,p.z-from.z)
   const stopped=crash?traffic[crash==='stopped'?1:0].speed:0
   pilot()
   const jump=Math.hypot(p.x-from.x,p.z-from.z)
   let maxStep=0,reverse=false,fade=false,worst=0,prior={...p}
   run(390,()=>{
     if(recovery?.fade!=null)fade=true
     maxStep=Math.max(maxStep,Math.hypot(p.x-prior.x,p.z-prior.z))
     prior={...p}
     reverse||=p.speed<-.1
     for(const v of traffic)if(v.enabled&&v.root.visible)worst=Math.max(worst,clearanceHit(p,bumper(v)))
   })
   traffic[1].desired=20
   return {offset,yaw,drift,stopped,jump,maxStep,fade,reverse,worst,auto:trip.auto,s:p.s,speed:p.speed,d:project(p.x,p.z,p.s).d}
 }
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?walk=malibu', {
    timeout: 95000,
  })
  await page.waitForFunction(() => window.recoverTest)
  const hop = async (n) => page.evaluate((n) => window.hop(n), n)
  const kb = page.keyboard
  await hop(10)
  await kb.down('Space')
  const vertical = await hop(25)
  await kb.up('Space')
  console.log('standing', vertical)
  assert(
    vertical.top > 0.37 &&
      vertical.top < 0.43 &&
      vertical.d < 0.01 &&
      vertical.state === 'ready',
  )
  await kb.down('Shift')
  await kb.down('w')
  await hop(20)
  await kb.press('Space')
  const first = await hop(6)
  await kb.up('w')
  await kb.up('Shift')
  await kb.press('Space')
  await kb.press('f')
  const last = await hop(20)
  console.log('sprint', first, last)
  assert(
    first.flight > 0 && last.park && last.d > 0.9 && last.state === 'ready',
  )
  await kb.press('9')
  await hop(20)
  assert(
    (await page.locator('body > output').last().textContent()).includes('P95'),
  )
  await kb.press('9')
  const trials = []
  for (const args of [
    [4.37, 0, 'stopped'],
    [-4.37, 0, true],
    [7.4, 0, false],
    [1, 1.58, false],
    [10, -1.4, false, 15312],
    [-20, 0, false],
  ]) {
    const info = await page.evaluate(
      (args) => window.recoverTest(...args),
      args,
    )
    console.log(JSON.stringify(info))
    trials.push(info)
  }
  for (const r of trials) {
    assert(r.auto && r.speed > 3 && r.d < 5.7 && r.worst < 0.01)
    assert(r.drift < 0.01 && r.jump < 0.01 && r.stopped === 0)
    if (!r.fade) assert(r.maxStep < 2.2)
  }
  assert.deepEqual(errors, [])
  assert(trials[1].reverse && !trials[1].fade)
  console.log('Recovery passed')
} finally {
  await browser.close()
  await server.close()
}
