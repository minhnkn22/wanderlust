// Walk from a real curb bay to the wharf, order, sit, fish and return to the car.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5762 },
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

      window.inStore=()=>{
        trip.density=0
        trip.graphics=2
        trip.energy=trip.water=trip.food=trip.comfort=98
        pack.cash=30000
        const v=waterfronts[0]
        const trace=()=>({street:localAt(v.street,p),deck:localAt(v.deck,p),car:parked&&localAt(v.street,parked),pilot:footPilot?.stops?.length,position:p.s,auto:trip.auto,wait:recovery?.waiting,dir:trip.dir,speed:p.speed,toast:el('toast').textContent,modal})
        const check=(ok,label)=>{if(!ok)throw Error(label+' '+JSON.stringify(trace()))}
        const stepTo=(test,label,max=6800)=>{
          for(let i=0;i<max&&!test()&&footPilot;i++)ticks()
          check(test(),label)
        }
        const stopAt=(point)=>{
          if(footPilot)pilot()
          footPilot={path:[],wait:0,retries:0,stops:[point],wharf:v}
          stepTo(()=>!footPilot,'manual target',720)
          ticks(4)
          check(Math.hypot(point.x-p.x,point.z-p.z)<.83,'missed stop at '+JSON.stringify(point))
        }
        ticks(6)
        check(wharfStart===v&&parked&&bodyClear(parked),'fresh start')
        explore()
        const btn=el('window').querySelector('[data-waterfront]')
        check(btn,'travel listing')
        btn.click()
        ticks(8)
        check(!modal&&parked&&bodyClear(parked),'travel arrival')
        const bay=localAt(v.street,parked)
        check(Math.abs(bay[0])<6&&bay[1]<-4&&bay[1]>-94,'off street')
        // Walk from the driver's side through the block to the promenade.
        Object.assign(p,worldAt(parked,...landing))
        gait.stop()
        ticks(5)
        pilot()
        check(footPilot?.wharf,'guide from the car')
        stepTo(()=>localAt(v.deck,p)[1]>29,'approach')
        pilot()
        for(const kiosk of v.vendors){
          trip.hour=13.5
          stopAt(kiosk.window)
          check(counterHere()===kiosk,'service')
          interact()
          const pad=el('window')
          check(modal==='shop'&&pad.querySelector('.orderDesk h1')?.textContent===kiosk.name,'menu')
          pad.querySelector('[data-menu="'+kiosk.offer[0]+'"]').click()
          const cash=pack.cash
          pad.querySelector('#payCafe').click()
          check(!!store.action,'checkout')
          ticks(125)
          check(!store.action&&pack.cash===cash-kiosk.menu[0].price&&pack.cafes?.[kiosk.uid]?.orders===1,'receipt')
        }
        stopAt(v.pier(3.5,43))
        stopAt(v.pier(8.44,43.39))
        check(chair()?.picnic,'picnic spot')
        interact()
        ticks(34)
        check(seat?.picnic,'seat')
        store.use('coffee')
        ticks(100)
        stand()
        ticks(35)
        stopAt(v.pier(0,46))
        // From the central aisle follow the same G controller to open water.
        Object.assign(p,v.pier(0,-3))
        ticks(5)
        pilot()
        stepTo(()=>localAt(v.deck,p)[1]>126,'ocean')
        pilot()
        stopAt(v.pier(-3.4,127))
        check(castAngle()!=null,'cast')
        activity('KeyJ')
        check(outing.cast,'rod')
        ticks(14)
        avatar.root.updateMatrixWorld(true)
        let floatY
        avatar.root.traverseVisible(obj=>{
          const a=obj.geometry?.attributes?.position
          if(!a||obj.isSkinnedMesh||obj.frustumCulled)return
          for(let i=0;i<a.count;i++)if(a.getZ(i)>9){
            floatY=new T.Vector3().fromBufferAttribute(a,i).applyMatrix4(obj.matrixWorld).y
            break
          }
        })
        check(Math.abs(floatY-area.group.position.y+.32)<.23,'float elevation '+floatY)
        const releases=pack.releases||0
        for(let i=0;i<450&&outing.cast&&lure(time,outing.cast)!=='bite';i++)ticks()
        activity('KeyJ')
        check(pack.releases===releases+1,'release')
        Object.assign(p,v.pier(0,-3))
        ticks(6)
        keys.add('ShiftLeft')
        pilot()
        stepTo(()=>!footPilot&&localAt(v.deck,p)[1]>357,'far end')
        ticks(10)
        pilot()
        stepTo(()=>!parked,'return to car')
        keys.clear()
        ticks(34)
        check(trip.auto,'drive away')
        for(let i=0;i<870&&recovery;i++){
          check(recovery.fade==null,'car relocation')
          ticks()
        }
        check(trip.auto&&!recovery&&project(p.x,p.z,p.s).d<7,'rejoin highway')
        return {bay,receipt:pack.receipt,tip:visits[v.id+'-tip'],releases:pack.releases,car:trace()}
      }
      ticks()
      `,
    )
    await route.fulfill({ response: res, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?waterfront=pismo')
  await page.waitForFunction(() => window.inStore)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  console.log(await page.evaluate(() => window.inStore()))
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
