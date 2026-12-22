import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync } from 'node:fs'
import assert from 'node:assert/strict'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5306 },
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
  const page = await browser.newPage()
  page.setDefaultTimeout(120000)
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  await page.route('**/src/play.js*', async (r) => {
    const res = await r.fetch()
    const source = (await res.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
 present=()=>{}
 window.verifyBeach=()=>{
   const from={...p}
   keys.add('KeyW')
   let maximum=-3,drop=0,edge=null
   for(let i=0;i<640;i++){
     frame(previous+50)
     // Walking continues into the water. Measure the crossing itself.
     if(edge===null && surf(p.x,p.z)>=0)edge=surf(p.x,p.z)
     maximum=Math.max(maximum,avatar.root.position.y)
     drop=Math.max(drop,area.height(p.x,p.z)-avatar.root.position.y)
   }
   keys.clear()
   const destination=surf(p.x,p.z)
   Object.assign(p,{x:parked.x-1.96*Math.cos(parked.angle),z:parked.z+1.96*Math.sin(parked.angle),s:parked.s})
   gait.stop()
   exit()
   function waitForDoor(){
     for(let i=0;i<120 && transfer;i++)frame(previous+50)
     if(transfer)throw Error('Door transition did not finish')
   }
   waitForDoor()
   const inside=!parked
   keys.add('KeyW')
   for(let j=0;j<37;j++)frame(previous+50)
   keys.clear()
   const through=project(p.x,p.z,p.s)
   go('route',trailhead)
   exit()
   waitForDoor()
   const clearance=Math.hypot(camera.position.x-p.x,camera.position.z-p.z)
   keys.add('KeyW')
   for(let j=0;j<255;j++)frame(previous+50)
   keys.clear()
   const walked=project(p.x,p.z,p.s)
   return {clearance,from,maximum,drop,edge,destination,inside,left:!!parked,through,walked}
 }`,
    )
    await r.fulfill({ response: res, body: source })
  })
  await page.goto(server.resolvedUrls.local[0] + '?walk=malibu')
  await page.waitForFunction(() => !!window.verifyBeach)
  const d = await page.evaluate(() => window.verifyBeach())
  console.log(d)
  assert(
    d.from.s === 15360 &&
      d.maximum > 1.19 &&
      d.drop < 0.001 &&
      d.edge !== null &&
      d.edge >= 0 &&
      d.edge <= 0.141 &&
      d.destination > d.edge &&
      d.clearance > 2.8 &&
      d.through.d * d.through.side > -5 &&
      d.walked.d * d.walked.side < -10 &&
      d.inside &&
      d.left,
  )
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
