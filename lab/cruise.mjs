import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
import refined from '../src/data/refined.json' with { type: 'json' }
const server = await createServer({
  server: { host: '127.0.0.1', port: 5186, hmr: false },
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
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  // Use the live controller, route and traffic pool, skipping only drawing
  // and collision response. Measure overlaps BEFORE either car can be pushed.
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    const body = (await response.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
    window.testProject=({start,end})=>{
      let maxError=0,sideError=0,n=0
      for(let s=start;s<=end;s+=2){
        const a=along(s)
        for(const d of [-5,-2,0,2,5]){
          const out=project(a.x+d*Math.cos(a.angle),a.z-d*Math.sin(a.angle),s-13)
          maxError=Math.max(maxError,Math.abs(out.s-s),Math.abs(out.d-Math.abs(d)))
          if(d && out.side!==Math.sign(d))sideError++
          n++
        }
      }
      return {maxError,sideError,n}
    }
    window.driveTest=({start,dir,limit,density,dt,metres,rain=0,offset=ridge.centre(start,mainLane)})=>{
      if(area.id!=='route'||Math.abs(p.s-start)>550)go('route',start,dir===-1)
      const q=along(start)
      const yaw=q.angle+(dir===-1?Math.PI:0)
      Object.assign(p,{...q,angle:yaw,x:q.x+offset*Math.cos(yaw),z:q.z-offset*Math.sin(yaw),speed:0})
      Object.assign(trip,newTrip(),{density,limit,rain})
      traffic.forEach(v=>v.enabled=false)
      driver.following=false
      engage(trip,p)
      let drift=0,low=99,edge=0,clearance=99,steps=0,hits=0,barriers=0,peak=0,signals=0,blink=0
      while((p.s-start)*dir<metres&&steps++<180000){
        flow(dt)
        cruise(trip,p,dt,3,driver)
        if(!blink&&trip.signal)signals++
        blink=trip.signal
        const road=along(p.s),dx=p.x-road.x,dz=p.z-road.z
        const lane=(dx*Math.cos(road.angle)-dz*Math.sin(road.angle))*dir
        const tilt=Math.abs(Math.sin(p.angle-road.angle))
        if((p.s-start)*dir>40){
          low=Math.min(lane,low)
          drift=Math.max(drift,Math.abs(lane-ridge.centre(p.s,driver.lane)))
          const outside=lane+1.03+tilt*2.43
          edge=Math.max(edge,outside)
          clearance=Math.min(clearance,ridge.width(p.s)-outside)
        }
        if(!valid(p.x,p.z,1.09))barriers++
        peak=Math.max(peak,p.speed)
        for(const v of traffic){
          if(!v.enabled||Math.abs(v.d-p.s)>12)continue
          const a=along(v.d),dx=p.x-a.x,dz=p.z-a.z
          const side=dx*Math.cos(a.angle)-dz*Math.sin(a.angle)-v.sign*ridge.centre(v.d,v.lane)
          const dzRoad=dx*Math.sin(a.angle)+dz*Math.cos(a.angle)
          const tilt=Math.abs(Math.sin(p.angle-a.angle))
          if(Math.abs(side)<2.06+1.1*tilt&&Math.abs(dzRoad)<4.84-.65*tilt)hits++
        }
      }
      return {metres:Math.round((p.s-start)*dir),drift,low,edge,clearance,hits,barriers,peak,signals}
    }`,
    )
    await route.fulfill({ response, body })
  })
  await page.goto(server.resolvedUrls.local[0], { timeout: 90000 })
  await page.waitForFunction(() => window.driveTest !== undefined)
  const tests = process.argv.includes('--refined')
    ? []
    : [
        [15339, 1, 85, 0, 0.025],
        [15339, 1, 155, 0, 0.025],
        [15339, 1, 85, 2, 0.025],
        [15339, 1, 155, 2, 0.025],
        [21000, -1, 90, 2, 1 / 60, 1],
        [15444, 1, 90, 1, 1 / 60, 0, 8],
        [283000, 1, 155, 2, 0.025],
        [285000, -1, 90, 2, 0.025],
        [720000, 1, 85, 2, 0.025],
      ]
  if (process.argv.includes('--refined')) {
    for (const { start, end } of refined.alignments) {
      const a = Math.floor(start / 500) * 500
      const b = Math.ceil((end + 200) / 500) * 500
      const proj = await page.evaluate((bounds) => window.testProject(bounds), {
        start: a,
        end: b,
      })
      console.log({ a, b, ...proj })
      assert(proj.maxError < 0.05 && proj.sideError === 0)
      for (const [speed, density] of [
        [85, 0],
        [155, 2],
      ])
        for (const [s, dir] of [
          [a, 1],
          [b, -1],
        ])
          tests.push([s, dir, speed, density, 0.025, 0, undefined, b - a])
    }
  }
  for (const [start, dir, limit, density, dt, rain, offset, span] of tests) {
    const metres = span ?? (start === 720000 ? 7100 : 10000)
    const res = await page.evaluate((x) => window.driveTest(x), {
      start,
      dir,
      limit,
      density,
      dt,
      rain,
      offset,
      metres,
    })
    console.log(JSON.stringify({ start, dir, limit, density, ...res }))
    assert.deepEqual(errors, [])
    assert(res.metres >= metres && res.low > 1.03 && res.clearance > 0)
    assert.equal(res.barriers, 0)
    assert.equal(res.hits, 0)
    if (!density) assert(res.drift < 0.3)
  }
} finally {
  await browser.close()
  await server.close()
}
