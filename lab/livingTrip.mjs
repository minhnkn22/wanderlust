// Exercise the game loop with real walking, driving, service, camera and input handlers.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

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

      window.inStore=()=>{
        trip.density=0
        trip.graphics=2
        trip.energy=trip.water=trip.food=trip.comfort=98
        pack.cash=30000
        const v=wharfStart
        let label='approach'
        const trace=()=>({label,street:localAt(v.street,p),car:parked&&localAt(v.street,parked),pilot:footPilot?.stops?.length,next:footPilot?.stops?.length&&localAt(v.street,footPilot.stops[0]),pos:p.s,auto:trip.auto,recovery:!!recovery,turn:dockDrive?.plan.length,speed:p.speed,toast:el('toast').textContent,modal})
        const check=(ok,note)=>{if(!ok)throw Error(note+' '+JSON.stringify(trace()))}
        function stepTo(test,max=1800){
          for (let i=0;i<max&&!test();i++){
            frame(previous+100,i%30!==0&&!transfer&&!strandAt(p))
            if(i%400===0)console.info(JSON.stringify(trace()))
            if(!footPilot&&!trip.auto&&!parked&&!recovery&&!test())break
          }
          check(test(),'timeout')
        }
        function stroll(name,max=5200){
          label=name
          localGuide(v)
          const b=el('window').querySelector('[data-local="'+name+'"]')
          check(b,'guide option')
          b.click()
          keys.add('ShiftLeft')
          check(footPilot,'foot pilot')
          stepTo(()=>!footPilot,max)
          keys.clear()
          ticks(5)
          check(!el('toast').textContent.includes('blocked'),'blocked')
        }
        function buy(){
          const kitchen=counterHere()
          check(kitchen?.kind==='kitchen','kitchen desk')
          interact()
          const pad=el('window'),cash=pack.cash
          check(modal==='shop'&&pad.querySelector('[data-menu="chowder"]'),'menu')
          pad.querySelector('[data-menu="chowder"]').click()
          pad.querySelector('#payCafe').click()
          ticks(125)
          check(!store.action&&pack.cash===cash-1395,'paid meal')
          store.use('meal')
          ticks(102)
        }
        ticks(3)
        if(!parked){
          stepTo(()=>!!parked||(!trip.auto&&!dockDrive),1200)
          check(parked?.promenade?.id===v.id,'valid parking')
          stepTo(()=>!!footPilot,180)
          keys.add('ShiftLeft')
          stepTo(()=>!footPilot,8500)
          keys.clear()
          ticks(5)
        }
        if(v.park){
          if(wharfStart&&query.get('spot')==='drive')buy()
          for(const r of v.park.rides){
            if(v.park.rideAt(p)?.id!==r.id)stroll(r.id)
            interact()
            check(activeRide?.id===r.id,'boarding')
            ticks(36)
            check(!avatar.root.visible&&Number.isFinite(camera.position.y+camera.fov),'rider view')
            if(r.id==='dipper'){
              activeRide.age=r.duration-.5
              ticks(20)
              check(visits[v.id+'-ride-'+r.id],'ride completed')
            }else leaveRide()
            check(!activeRide,'exit')
          }
        }else{
          buy()
          stroll('surf')
          check(shopHere(),'surf counter')
          interact()
          const cash=pack.cash
          el('window').querySelector('[data-local="postcard"]').click()
          ticks(60)
          check(pack.cash===cash-250&&Object.keys(pack.keepsakes).length,'postcard')
          stroll('hotel')
          check(seafrontInn(atPort()?.shop,p)?.at==='desk','hotel counter')
          interact()
          el('window').querySelector('[data-stay="2"]').click()
          ticks(60)
          check(pack.roomKey?.hours===2,'room key')
          stroll('bed')
          interact()
          check(!!store.action?.room,'bed')
          ticks(104)
          check(!pack.roomKey&&!store.action,'wake up')
        }
        stroll('beach')
        check(strandAt(p)?.sand&&p.strand===v.id,'on the sand')
        const snapshot=structuredClone(snapshotTrip())
        loadTrip(snapshot)
        ticks(5)
        check(strandAt(p)?.sand&&p.strand===v.id&&Number.isFinite(area.height(p.x,p.z)),'beach save')
        stroll('car',9900)
        ticks(45)
        check(!parked&&trip.auto,'back behind wheel')
        stepTo(()=>!recovery,1250)
        check(project(p.x,p.z,p.s).d<7,'rejoined')
        return {site:v.id,receipt:pack.receipt,car:trace()}
      }
      ticks()
      `,
    )
    await route.fulfill({ response: res, body })
  })
  await page.goto(
    server.resolvedUrls.local[0] +
      '?waterfront=' +
      (process.env.WHARF || 'pismo') +
      '&spot=' +
      (process.env.SPOT || 'drive'),
  )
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
