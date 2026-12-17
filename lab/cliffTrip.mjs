// Exercise the game loop with real walking, driving, service, camera and input handlers.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const bay = !!process.env.MONTEREY
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5767 },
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
      present=()=>{}
      const ticks=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}

      window.bywayTest=(start,density)=>{
        const {site:cliff,gate}=bywayFor('${bay ? 'monterey' : 'west-cliff'}')
        trip.density=density
        trip.graphics=2
        const trace=()=>({local:cliff.local(p),d:detour?.d,s:p.s,dir:detour?.dir,auto:trip.auto,walk:footPilot?.stops?.length,goal:footPilot?.stops?.[0]&&cliff.local(footPilot.stops[0]),blocked:detour?.wait,parked:!!parked,turn:!!dockDrive,speed:p.speed,toast:el('toast').textContent})
        const check=(ok,msg)=>{if(!ok)throw Error(msg+' '+JSON.stringify(trace()))}
        function to(test,max=16000){
          let k=0
          while(!test()&&k++<max){
            frame(previous+100,k%90!==0&&!transfer)
            if(k%1000===0||k===1)console.info(JSON.stringify(trace()))
            check(Number.isFinite(p.x+p.z+p.angle+area.height(p.x,p.z)),'bad position')
            if(!parked&&!transfer&&!trip.auto&&!footPilot)break
          }
          check(test(),'timeout')
          console.info(JSON.stringify(trace()))
        }
        ticks(2)
        if(start==='merge'){
          const {a,n}=gate.approach
          Object.assign(p,worldAt({...n,angle:a.angle},-1.18,-46),{angle:a.angle+Math.PI,s:n.s,speed:0})
          orient()
          trip.destination=journeyEnd
          trip.auto=true
          detour=null
          trip.dir=1
          recover()
          to(()=>!recovery,1000)
          check(project(p.x,p.z,p.s).d<7,'merge')
          return trace()
        }
        if(!parked){
          to(()=>!trip.auto)
          check(cliffAt(p.x,p.z)?.d>(cliff.tour.end??4165)-5,'arrival')
          exit()
          ticks(40)
          check(parked,'exit')
          window.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyL'}))
          document.querySelector('[data-local="${bay ? 'light' : 'arch'}"]')?.click()
          check(footPilot,'no path')
          keys.add('ShiftLeft')
          to(()=>!footPilot,3600)
          check(visits[cliff.id+'-${bay ? 'light' : 'arch'}'],'walk')
        }
        const pose={...p}
        loadTrip(structuredClone(snapshotTrip()))
        ticks(3)
        check(parked&&Math.hypot(p.x-pose.x,p.z-pose.z)<.1,'save')
        keys.add('ShiftLeft')
        pilot()
        check(footPilot,'return')
        to(()=>!parked&&!transfer,3600)
        keys.clear()
        ticks(6)
        check(detour&&trip.auto,'back in car')
        if(start==='light')return trace()
        to(()=>!detour&&!recovery)
        check(trip.auto&&project(p.x,p.z,p.s).d<7,'merge')
        return trace()
      }
      ticks()
      `,
    )
    await route.fulfill({ response: res, body })
  })
  const spot = process.env.SPOT || 'turn'
  await page.goto(
    server.resolvedUrls.local[0] +
      (bay ? '?monterey=' : '?westcliff=') +
      (spot === 'merge' ? 'manual' : spot),
  )
  await page.waitForFunction(() => window.bywayTest)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  console.log(
    await page.evaluate(
      ([s, t]) => window.bywayTest(s, t),
      [spot, Number(process.env.DENSITY || 0)],
    ),
  )
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
