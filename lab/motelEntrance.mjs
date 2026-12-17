// Run the actual collision, height and walking controllers against every motel.
// A path query alone passed despite a misplaced 9 cm curb in Poppy Fields.
import { lodges } from '../src/lodges.js'
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5752 },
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
  page.setDefaultTimeout(150000)
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.error(m.text())
    }
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    const body = (await res.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
      present=()=>{}
      const ticks=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}

      window.inStore=(s)=>{
        trip.graphics=2
        trip.density=0
        if(s===courtyard?.s){
          if(!parked||trip.energy>15||!footClear(p.x,p.z))throw Error('Invalid preview')
        }
        jump('route',s)
        intro=0;trip.energy=92;trip.food=trip.comfort=trip.water=95;pack.cash=13000;delete pack.roomKey
        const v=nearestLodge(s),a=along(s)
        const local=()=>localAt(a,p).map(n=>+n.toFixed(3))
        const start=()=>Object.assign(p,worldAt(a,11.25,-.36),{s,angle:a.angle-Math.PI/2,speed:0})
        parked={...p,...worldAt(a,8.45,0),speed:0,s}
        start()
        facing=p.angle
        ticks(6)
        const steps=[]
        for(let i=7;i<=18;i+=.1){
          const {x,z}=worldAt(a,i,0),q=project(x,z,s)
          const y=+area.height(x,z).toFixed(4)
          if(!valid(x,z,.27)||Math.abs(y-.05*Math.min(1,Math.max(0,(i-12.7)/.3)))>.001)
            steps.push([i,y])
        }
        keys.add('KeyW')
        for(let i=0;i<93&&local()[0]<17.12;i++)ticks()
        keys.clear()
        ticks(5)
        const manual=local()
        start()
        gait.stop()
        const g=visitsOnRoad.route(s,model,true)
        footPilot={...g,visit:true,path:[],wait:0,retries:0}
        for(let i=0;i<200&&footPilot;i++)ticks()
        const result={name:v.name,steps,manual,auto:local(),modal,room,toast:el('toast').textContent}
        if (modal)close()
        if(s===219444){
          start()
          gait.stop()
          trip.energy=12;trip.hour=8.4
          const initial=pack.cash
          pilot()
          let desk=false,bed=false
          for(let i=0;i<850&&(footPilot||transfer||store.action);i++){
            ticks()
            if(pack.roomKey?.uid===v.uid)desk=true
            if(store.action?.room===v)bed=true
          }
          Object.assign(result,{desk,bed,charged:initial-pack.cash,energy:trip.energy,back:!parked})
        }
        return result
      }
      ticks()
      `,
    )
    await route.fulfill({ response: res, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?motel=poppy')
  await page.waitForFunction(() => window.inStore)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  for (const i of [...lodges]
    .sort(
      (a, b) =>
        Number(b.uid.endsWith('poppy')) - Number(a.uid.endsWith('poppy')),
    )
    .map((v) => v.s)) {
    const row = await page.evaluate((i) => window.inStore(i), i)
    console.log(row)
    assert.deepEqual(row.steps, [])
    assert(
      row.manual[0] > 16.8 &&
        row.auto[0] > 16.8 &&
        row.modal === 'shop' &&
        row.room === 'hotel',
    )
    if (i === 219444)
      assert(
        row.desk &&
          row.bed &&
          row.back &&
          row.charged === 5400 &&
          row.energy > 75,
      )
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
