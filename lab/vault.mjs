import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
import { glideAlongRail, parkedVehicles, easePast } from '../src/rightOfWay.js'
import { clearanceHit } from '../src/recovery.js'

for (const sign of [1, -1])
  for (const yaw of [0, -1.9, 2.45]) {
    const p = { x: 0, z: 0, angle: yaw + 0.11 }
    const glide = glideAlongRail(
      p,
      yaw,
      p.angle,
      sign * 18,
      0.05,
      sign,
      () => true,
    )
    assert.ok(Math.abs(glide.speed) > 17)
    assert.ok((glide.x * Math.cos(yaw) - glide.z * Math.sin(yaw)) * sign > 0)
    assert.equal(
      glideAlongRail(p, yaw, p.angle, sign * 18, 0.05, sign, () => false),
      null,
    )
  }
for (const direction of [-1, 1]) {
  const pinned = { x: 0, z: -4.843 * direction, angle: 0 }
  const last = { x: 0, z: 0, angle: 0 }
  const escaped = easePast(last, direction * 5, pinned, 0.05, (q) => q.x <= 0)
  assert.ok(escaped && escaped.x < 0 && clearanceHit(escaped, pinned) < 0)
  assert.equal(
    easePast(last, direction * 5, pinned, 0.05, () => false),
    null,
  )
}
const bay = { x: 0, z: 0, angle: 0 }
const bays = parkedVehicles((x, z, r, test) => test({ bay }))
const driver = { x: 0, z: 3, angle: 0, speed: 4 }
assert.ok(bays.push(driver, () => true))
assert.ok(clearanceHit(driver, bay) < 0)
assert.equal(bays.bayAt(bay.x, bay.z), bay)

const server = await createServer({
  server: { host: '127.0.0.1', port: 5243, hmr: false },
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
  const page = await browser.newPage({ viewport: { width: 900, height: 540 } })
  page.on('pageerror', (e) => console.error(e.stack))
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    await route.fulfill({
      response,
      body: (await response.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
   const drawFrame=present
   present=()=>{}
   window.vaultTest = () => {
     trip.density=0
     go('route',15444)
     exit()
     finishTransfer()
     const frames = (k) => { while (k-->0) frame(previous+1000/60) }
     frames(2)
     const stats = { roofs: roofs.map(r=>[r.start,r.end,r.peak]), cars: traffic.slice(0,3).map(t=>t.roof.peak) }
     function vault(car,run,draw=false) {
       Object.assign(p,worldAt(car,-1.34,0.3),{ angle: car.angle - Math.PI/2 })
       spring.reset()
       gait.stop()
       keys.add('KeyW')
       if (run) keys.add('ShiftLeft')
       frames(36)
       const blocked=localAt(car,p)[0]
       spring.press()
       let peak=0
       for(let i=0;i<100;i++){
         if(localAt(car,p)[0] > -.4)keys.clear()
         frames(1)
         peak=Math.max(peak,spring.lift)
       }
       keys.clear()
       const here=()=>({lift:spring.lift, on:!!spring.perch, y:avatar.root.position.y, local:localAt(car,p)})
       const stand=here()
       if(draw && new URLSearchParams(location.search).has('draw'))drawFrame(scene,camera,1)
       keys.add('KeyW')
       if(run)spring.press()
       frames(153)
       const off=here()
       keys.clear()
       return {peak,blocked,stand,off}
     }
     stats.own=vault(parked,false,true)
     stats.sprint=vault(parked,true)
     const opponent=traffic[1]
     const other={ ...worldAt(parked,-4.2,-9),angle:parked.angle}
     trip.density=1
     opponent.enabled=opponent.root.visible=true
     opponent.pushed={ ...other,vx:0,vz:0,spin:0 }
     opponent.root.position.set(other.x,0,other.z)
     opponent.root.rotation.y=other.angle
     stats.traffic=vault(other,false)
     trip.density=0
     if (railSpan(40)||railSpan(length-40))throw Error("Unrendered approach beam")
     let station=15502
     while(station<16000){
       const q=worldAt(along(station),-6.58,0)
       if (railAt(project(q.x,q.z,station),.27))break
       station++
     }
     if(station===16000)throw Error('No beam found')
     const road=along(station)
     function guard(run) {
       Object.assign(p,worldAt(road,-5.95,0),{s:station,angle:road.angle+Math.PI/2})
       spring.reset()
       gait.stop()
       keys.add('KeyW')
       if(run)keys.add('ShiftLeft')
       frames(36)
       const blocked = localAt(road,p)[0]
       spring.press()
       let peak=0
       for(let i=0;i<105;i++){
         frames(1)
         peak=Math.max(peak,spring.lift)
       }
       keys.clear()
       return {station,blocked,after:localAt(road,p)[0],peak}
     }
     stats.guard=guard(false)
     stats.sprintGuard=guard(true)
     go('route',station)
     Object.assign(p,worldAt(road,-5.34,0),{speed:19,angle:road.angle+.24})
     heading=p.angle
     keys.add('KeyW')
     for(let i=0;i<28;i++)drive(1/90)
     keys.clear()
     stats.glide={speed:p.speed,d:project(p.x,p.z,p.s).d,metres:p.s-station}
     go('sm')
     parked={...p}
     const cafe=area.plan.venues.find(v=>v.uid===itinerary.firstStop.venue)
     const spot=placed(cafe,-cafe.court.depth-2.83,cafe.court.bays[0])
     const guest=area.bayAt(spot.x,spot.z)
     if (!guest?.roof)throw Error('No café roof')
     stats.courtyard=vault(guest,false)
     return stats
   }
   `,
      ),
    })
  })
  await page.goto(
    server.resolvedUrls.local[0] +
      '?malibu' +
      (process.env.DRAW ? '&draw' : ''),
    { timeout: 120000 },
  )
  await page.waitForFunction(() => window.vaultTest !== undefined, undefined, {
    timeout: 45000,
  })
  const r = await page.evaluate(() => window.vaultTest())
  console.log(JSON.stringify(r, null, 2))
  if (process.env.DRAW) await page.screenshot({ path: '/tmp/vault.png', timeout: 120000 })
  for (const q of [r.own, r.sprint, r.traffic, r.courtyard]) {
    assert.ok(q.blocked < -1)
    assert.ok(q.stand.on && q.stand.lift > 1.3)
    assert.ok(!q.off.on && q.off.lift === 0 && q.off.local[0] > 1)
  }
  for (const q of [r.guard, r.sprintGuard])
    assert.ok(q.blocked > -6.4 && q.after < -7 && q.peak > 0.75)
  assert.ok(r.glide.metres > 4 && r.glide.speed > 15 && r.glide.d < 5.52)
} finally {
  await browser.close()
  await server.close()
}
