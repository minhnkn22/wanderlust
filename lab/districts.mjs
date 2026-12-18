import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5288, hmr: false },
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
  const page = await browser.newPage({ viewport: { width: 1200, height: 760 } })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.log(m.text())
    }
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
 present=()=>{}
 const advance=(n)=>{for(let i=0;i<n;i++)frame(previous+50)}
 window.locationCheck=()=>{
   const plan=area.plan
   advance(4)
   return {district:area.id,walk:!!parked,car:valid(parked.x,parked.z,1.09),spawn:valid(...plan.spawn,1.09),foot:valid(p.x,p.z,.27),ids:Array.from(districts.keys())}
 }
 window.testBlock=(id)=>{
   go(id)
   trip.density=0
   parked={...p}
   const records=[]
   for(const shopPlan of area.plan.venues){
     const v=shopPlan
     const require=(test,msg)=>{if(!test)throw Error(v.uid+' / '+msg)}
     const clear=()=>valid(p.x,p.z,.27)
     Object.assign(p,placed(v,-3.7,0),{angle:v.yaw-Math.PI/2})
     gait.stop()
     facing=p.angle
     require(clear(),'starting sidewalk')
     for(const bed of v.planters)require(!valid(bed.x,bed.z,.27),'solid planter')
     require(!valid(...Object.values(placed(v,0,4)),0.27),'solid facade')
     require(!valid(...Object.values(placed(v,1,0)),1.09),'vehicle exclusion')
     keys.add('KeyW')
     for(let j=0;j<240 && roomPoint(v,p.x,p.z)[0]<6.45;j++)advance(1)
     keys.delete('KeyW')
     advance(12)
     updateHUD()
     require(current?.uid===v.uid,'walk to counter '+p.x+' / '+p.z)
     require(shelteredRoom()===v.kind,'room acoustics')
     if(v.hours){
       const before=pack.cash
       trip.hour=22
       shop()
       require(!el('payCafe') && el('waitCafe'),'closed kitchen')
       el('waitCafe').click()
       require(Math.abs(trip.hour*60-v.hours[0])<.01&&pack.cash===before,'wait until open')
     }
     const before=pack.cash
     shop()
     require(el('window').querySelector('section>h1')?.textContent===v.staff,'clerk')
     if(v.kind==='cafe'){
      document.querySelector('[data-menu="cold-brew"]').click()
      el('payCafe').click()
     }else el('window').querySelector('[data-choice="0"]').click()
     advance(27)
     const coffee=area.group.getObjectByName('Pickup/'+v.uid+'/coffee')
     if(v.kind==='cafe'){
       require(coffee.visible && coffee.position.y>1.16,'coffee handoff')
       require(pack.cash===before,'charged before delivery')
       require(area.plan.venues.filter(shop=>area.group.getObjectByName('Pickup/'+shop.uid+'/coffee')?.visible).length===1,'duplicate order')
     }
     advance(73)
     require(!coffee?.visible,'order did not clear')
     require(visits[v.uid],'visit')
     if(v.kind==='cafe')require(before-pack.cash===v.menu.find(row=>row.id==='cold-brew').price&&pack.receipt.startsWith(v.name),'coffee receipt')
     if(v.hours){
       shop()
       require(!!el('usual'),'welcome back')
       el('usual').click()
       require(el('lines').textContent.includes(v.menu.find(row=>row.id==='cold-brew').name),'repeat last order')
       close()
     }
     if(v.kind==='hotel')require(morning&&Math.abs(trip.hour-8)<.2,'rest')
     if(v.kind==='surf')require(ride.coat.color.getHex()===0x129ecf,'wrap')
     keys.add('KeyS')
     for(let j=0;j<260 && roomPoint(v,p.x,p.z)[0]>-1.5;j++)advance(1)
     keys.delete('KeyS')
     advance(10)
     require(roomPoint(v,p.x,p.z)[0]<0&&!shelteredRoom(),'walk out')
     for(const table of area.plan.street?.patios||[]){
       if(table.uid!==v.uid)continue
       const chair=table.seats[0]
       Object.assign(p,{x:chair.x-.86,z:chair.z})
       gait.stop()
       require(clear(),'patio approach')
       require(!valid(table.x,table.z,.27),'solid table')
       interact()
       advance(40)
       require(seat?.patio&&seated===1,'sit outside')
       stand()
       advance(40)
       require(!seat&&clear(),'stand on sidewalk')
     }
     records.push(v.uid)
   }
   if(area.plan.mall){
    const checkShop=(ok,label)=>{if(!ok)throw Error(id+' / '+label+' '+p.x+' '+p.z)}
    const cafe=area.plan.venues.find(v=>v.kind==='cafe')
    pack.cash=12000
    pack.deliveries=0
    const start=pack.cash
    Object.assign(p,{x:cafe.counter.x-1.3,z:cafe.z})
    gait.stop()
    shop();document.querySelector('[data-action=collect]').click()
    checkShop(pack.job?.from===cafe.uid,'collect')
    supplies();document.querySelector('[data-supply=track]').click()
    checkShop(trip.destination?.venue===pack.job.to,'tracking')
    saveTrip();pack.job=null;loadTrip()
    checkShop(pack.job?.from===cafe.uid,'restore delivery')
    for(const v of area.plan.shops){
      Object.assign(p,{x:v.x+2.7,z:v.z,angle:Math.PI/2})
      gait.stop();facing=p.angle
      checkShop(valid(p.x,p.z,.27),'promenade')
      checkShop(!valid(v.x,v.z+3,.27)&&!valid(v.x-1,v.z,1.09),'glass and vehicle')
      keys.add('KeyW')
      for(let i=0;i<155&&p.x>v.x-3.18;i++)advance(1)
      keys.delete('KeyW');advance(12);updateHUD()
      checkShop(current?.uid===v.uid,'counter '+v.uid)
      if(pack.job?.to===v.uid){
        shop();document.querySelector('[data-action=deliver]').click()
        checkShop(!pack.job&&pack.cash===start+area.plan.region.trade.delivery,'payment')
      }
      const tryOn=()=>{shop();document.querySelector('[data-action=fitting]').click()}
      const before=pack.cash
      const opt=(name,val)=>document.querySelector('[data-name="'+name+'"][data-style-option="'+val+'"]').click()
      const change=()=>{
        if(v.kind==='barber')opt('hair',customize.snapshot().hair===2?1:2)
        if(v.kind==='boutique')opt('top',customize.snapshot().owned.includes('top/2/'+customize.snapshot().jacket)?3:2)
        if(v.kind==='outlet')opt('denim',customize.snapshot().denim==='#ae8f66'?'#282936':'#ae8f66')
      }
      // A ready-made character has no hair or clothes to change. The shop
      // says so and offers the custom figure; leaving keeps the character.
      // Start each street's first shop on the default character.
      if(v===area.plan.shops[0])customize.restore({...customize.snapshot(),character:'pf'})
      const look=customize.snapshot().character
      const custom=()=>document.querySelector('#options [data-character=classic]')
      const choices=()=>document.querySelectorAll('#options [data-style-option]').length
      tryOn()
      if(look!=='classic'){
        checkShop(el('fixedLook')&&!choices()&&custom(),'ready-made fitting')
        custom().click()
      }
      checkShop(!custom()&&choices(),'custom fitting')
      change();el('discardStyle').click()
      checkShop(before===pack.cash&&customize.snapshot().character===look,'cancel fitting')
      tryOn();custom()?.click();change()
      const price=v.rates.hair||v.rates.top||v.rates.denim
      checkShop(!el('saveStyle').disabled,'available')
      el('saveStyle').click()
      checkShop(before-pack.cash===price,'price '+v.uid+' '+(before-pack.cash))
      checkShop(customize.snapshot().character==='classic','keep custom figure')
      keys.add('KeyS')
      for(let j=0;j<120&&p.x<v.x+1.2;j++)advance(1)
      keys.delete('KeyS');advance(12)
      checkShop(p.x>v.x&&!shelteredRoom(),'exit')
      records.push(v.uid)
    }
    const before=pack.cash
    editing();document.querySelector('[data-style-tab="2"]').click()
    document.querySelector('#closet button').click()
    checkShop(!el('saveStyle').disabled,'rewear')
    el('saveStyle').click()
    checkShop(pack.cash===before,'owned item should be free')
    saveTrip();pack.cash=0;loadTrip()
    checkShop(pack.cash===before&&customize.snapshot().created,'restore wallet + look')
   }
   saveTrip()
   visits={}
   loadTrip()
   if(area.id!==id||!parked||!records.every(key=>visits[key]))throw Error(id+' save')
   return records
 }
 window.districtId=()=>area.id
 window.escapeCheck=()=>{
   const d=links[0].plan
   if(area.id!=='route'||!trip.auto||Math.abs(p.s-d.station+145)>.5)throw Error('Short approach')
   let i=0
   while(trip.auto&&i++<1100)advance(1)
   if(area.id!==d.id||trip.auto)throw Error('Turn failed')
   const c=area.crossing
   trip.density=0
   const x=area.plan.lane(1,c.z)
   Object.assign(c,{phase:'walk',x:x-.35,dir:1,speed:0})
   Object.assign(p,{x,z:c.z,angle:0,speed:0})
   heading=p.angle
   if(!c.obstructs(x,c.z,1.1)||!valid(x+.12,c.z,1.1)||valid(x-.12,c.z,1.1))throw Error('Collision release')
   const v=d.businesses.find(v=>v.kind==='hotel')
   choose({id:d.id,name:v.name,venue:v.uid,...v.door,s:d.station},true)
   for(let j=0;j<850&&trip.auto;j++)advance(1)
   if(!bodyClear(p)||Math.hypot(p.x-v.door.x,p.z-v.door.z)>18||trip.auto)throw Error('Overlap recovery '+JSON.stringify(p))
   return 'Short approach and live pedestrian overlap recovery passed'
 }
 window.townChecks=()=>{
   const link=links[0],d=link.plan
   trip.density=0
   const loc=()=>area.id==='route'?link.local(p):{...p}
   const step=(n,cap)=>{
     for(let i=0;i<n;i++){
       const a=loc(),inTown=area.id===d.id
       advance(1)
       const b=loc(),delta=Math.hypot(a.x-b.x,a.z-b.z)
       // One 50 ms frame covers up to 1.341 m at the new 60 mph ceiling.
       // Only account for measured motion on the same district surface.
       // Keep the original jump limit when switching coordinate systems.
       const travel=inTown&&area.id===d.id?Math.min(60*.44704,Math.max(Math.abs(a.speed),Math.abs(b.speed)))*.05+.001:0
       if(delta>Math.max(cap,travel))throw Error('junction jump '+delta+' at '+area.id+' '+JSON.stringify(b))
     }
   }
   for(const dir of [1,-1]){
     disengage()
     trip.destination=null
     const inside=dir===1
     go(inside?'route':d.id,d.station)
     const q={x:link.x+dir*2.6,z:link.z-(inside?4:12),angle:inside?0:Math.PI}
     Object.assign(p,inside?link.global(q):q,{speed:4})
     heading=yaw=prevAngle=p.angle
     keys.add('KeyW')
     step(23,1)
     keys.delete('KeyW')
     if(area.id!==(inside?d.id:'route')||p.speed<3)throw Error('manual turn '+JSON.stringify(loc()))
   }
   for(const dir of [1,-1]){
     go('route',d.station-dir*114,dir<0)
     const v=d.businesses.find(v=>v.kind==='cafe')
     choose({id:d.id,name:v.name,venue:v.uid,...v.door,s:d.station},true)
     for(let i=0;i<1200&&trip.auto;i++)step(1,1.2)
     if(area.id!==d.id||trip.auto||Math.hypot(p.x-v.door.x,p.z-v.door.z)>15)throw Error('missed cafe '+JSON.stringify(loc()))
     choose({id:'route',name:d.junction.route,s:d.station+dir*550},true)
     for(let i=0;i<1400&&area.id===d.id&&trip.auto;i++)step(1,1)
     if(area.id!=='route'||!trip.auto||trip.dir!==dir)throw Error('missed highway')
     disengage()
   }
   go(d.id)
   const v=d.businesses.find(v=>v.kind==='cafe')
   Object.assign(p,{x:v.x+1,z:v.z,angle:1.6})
   choose({id:d.id,name:v.name,venue:v.uid,...v.door,s:d.station},true)
   for(let i=0;i<700&&trip.auto;i++)advance(1)
   if(!bodyClear(p)||trip.auto)throw Error('failed to clear obstruction')
   return 'Manual and assisted junctions, both directions and obstructed street passed'
 }
 window.orderChecks=()=>{
   const v=area.plan.venues.find(v=>v.kind==='cafe')
   parked={...p}
   Object.assign(p,{x:v.counter.x-1.28,z:v.z})
   pack.cash=5000
   advance(2)
   shop()
   const tips=pack.tips||0
   for(const sel of ['[data-menu=latte]','[data-menu=club]','[data-tip="15"]','#payCafe'])document.querySelector(sel).click()
   advance(90)
   if(pack.cash!==5000||store.action?.product?.id!=='club')throw Error('early payment or missing second course')
   advance(90)
   if(pack.cash!==3137||pack.tips-tips!==243||pack.servings.meal.at(-1).id!=='club'||pack.servings.coffee.at(-1).id!=='latte')throw Error('missing order '+JSON.stringify(pack))
   return pack.receipt
 }
 window.driveCheck=()=>{
   const d=[...districts.values()].find(d=>d.approach)
   trip.density=1
   scenicDrive(d)
   const start=p.s
   let n=0
   while(area.id==='route'&&trip.auto&&n++<5800)advance(1)
   while(area.id===d.id&&trip.auto&&n++<7100)advance(1)
   if(area.id!==d.id||trip.auto||!valid(p.x,p.z,1.09))throw Error('failed handoff '+area.id+' / '+p.s)
   return {start,end:p.s,id:area.id,auto:trip.auto}
 }
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?district=creek', {
    timeout: 120000,
  })
  await page.waitForFunction(() => window.testBlock, null, { timeout: 120000 })
  const start = await page.evaluate(() => window.locationCheck())
  console.log(start)
  assert.equal(start.district, 'creek')
  assert(start.walk && start.car && start.foot && start.spawn)
  for (const id of start.ids) {
    console.log(await page.evaluate((id) => window.testBlock(id), id))
  }
  await page.keyboard.press('t')
  await page.locator('#search').fill('Cross Creek')
  await page.locator('#fast').click({ timeout: 3500 })
  assert.equal(await page.evaluate(() => window.districtId()), 'creek')
  await page.keyboard.press('t')
  await page.locator('#search').fill('Marlin')
  await page.locator('#fast').click()
  const retail = await page.evaluate(() => window.locationCheck())
  assert(
    retail.walk && retail.car && retail.foot && retail.district === 'creek',
  )
  console.log(await page.evaluate(() => window.driveCheck()))
  console.log(await page.evaluate(() => window.townChecks()))
  console.log(await page.evaluate(() => window.orderChecks()))
  await page.goto(server.resolvedUrls.local[0] + '?drive=creek&near=1', {
    timeout: 120000,
  })
  await page.waitForFunction(() => window.escapeCheck, null, { timeout: 120000 })
  console.log(await page.evaluate(() => window.escapeCheck()))
  assert.deepEqual(errors, [])
  console.log('All district interactions, saves and fast travel passed')
} finally {
  await browser.close()
  await server.close()
}
