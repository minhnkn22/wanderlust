// Exercise real movement, service and return to the car in all mapped café rotations.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5463 },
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
      window.inStore=(idx)=>{
        trip.density=0
        trip.graphics=2
        const v=coffeeStops[idx]
        if(v!==coffeeStart){
          trip.hour=10.2
          explore()
          const link=el('window').querySelector('[data-coffee="'+v.id+'"]')
          if(!link)throw Error('Travel start missing')
          link.click()
        }
        ticks(5)
        if(!parked || !bodyClear(parked))throw Error(v.id+' no bay')
        const local=()=>v.local(p.x,p.z)
        const check=(ok,label)=>{if(!ok)throw Error(v.id+' '+label+JSON.stringify({local:local(),parked,seat:seat?.angle,room,action:store.action?.kind,modal,toast:el('toast').textContent}))}
        const walk=(key,test)=>{
          keys.add(key)
          for(let i=0;i<240 && !test();i++)ticks()
          keys.clear()
          ticks(8)
          check(test(),'cannot walk '+key)
        }
        const order=(id)=>{
          const pad=el('window')
          check(modal==='shop' && pad.querySelector('.orderDesk h1')?.textContent===v.name,'menu')
          pad.querySelector('[data-menu="'+id+'"]').click()
          const price=v.menu.find(r=>r.id===id).price, cash=pack.cash
          pad.querySelector('#payCafe').click()
          check(!!store.action,'pay')
          for(let i=0;i<510 && store.action;i++)ticks()
          check(pack.cash===cash-price && !store.action,'incorrect payment '+(cash-pack.cash)+' expected '+price)
        }
        const start={...p}
        const guest=v.regular
        trip.hour=(guest.hours[0]+10)/60
        const at=v.local(v.seats[guest.seat].x,v.seats[guest.seat].z)
        Object.assign(p,v.at(at.u-Math.sign(at.u)*.98,at.v))
        ticks(6)
        check(!chair() && footClear(p.x,p.z),'seat occupied')
        interact()
        check(visits[v.locals[0].id],'greet')
        Object.assign(p,start)
        trip.hour=10.2
        ticks(3)
        walk('KeyW',()=>local().v < -3.79)
        check(room==='coffeehouse' && counterHere()===v,'room')
        interact()
        order('house')
        walk('KeyS',()=>local().v > -1.25)
        walk('KeyD',()=>local().u > 1.4)
        check(!!chair(),'no chair')
        interact()
        ticks(30)
        check(seat?.table?.uid===v.uid,'wrong seat')
        tableMenu()
        order('special')
        check(seat.order?.[0]?.id==='special' && pack.cafes[v.uid].orders===2,'service')
        cameraMode()
        ticks(6)
        check(Math.abs(camera.position.y-(v.room.tableHeight+.419+area.height(p.x,p.z)))<.02,'table camera height')
        cameraMode()
        trip.hour=23
        tableMenu()
        check(modal==='shop' && el('waitCafe'),'closed')
        el('waitCafe').click()
        ticks(8)
        check(openNow(v,trip.hour),'reopen')
        const curb=Math.hypot(parked.x-v.x,parked.z-v.z)
        pilot()
        let left=false
        for(let i=0;i<825 && parked;i++) {
          ticks()
          if(local().v>0)left=true
        }
        check(left && !parked,'auto exit')
        ticks(35)
        return {venue:v.name,curb,returning:trip.auto,receipt:pack.receipt}
      }
      ticks()
      `,
    )
    await route.fulfill({ response: res, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?coffee=paloma')
  await page.waitForFunction(() => window.inStore)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  for (const i of [0, 1, 2]) {
    const row = await page.evaluate((i) => window.inStore(i), i)
    console.log(row)
    assert(row.curb < 32 && row.returning)
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
