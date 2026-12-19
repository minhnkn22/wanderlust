import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
import { kitchenPins, specials } from '../src/goldenRoute.js'
import { bayX, chargerZ, pumpZ } from '../src/serviceLayout.js'
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5369 },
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
  const page = await browser.newPage({
    viewport: { width: 1200, height: 760 },
  })
  page.setDefaultTimeout(145000)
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
 const draw=present
 present=()=>{}
 window.previewStop=()=>{
    for(let i=0;i<1000;i++){
      frame(previous+100,true)
      if(store.action?.room&&store.action.pct>.41){
        frame(previous+40)
        window.finishFrame=()=>{
          el('toast').style.opacity=0
          for(let j=0;j<5;j++)frame(previous+30)
          renderer.info.autoReset=false
          renderer.info.reset()
          draw(scene,camera,1)
          return [renderer.info.render.calls,renderer.info.render.triangles,renderer.getContext().getError()]
        }
        return [store.action.name,renderer.info.render.calls,renderer.info.render.triangles]
      }
    }
    throw Error('Bed not reached: '+p.s+' '+trip.footAssist)
 }
 window.blackout=()=>{
    jump('route',36000)
    trip.density=0
    p.speed=11
    trip.energy=0
    for(let i=0;i<82;i++)frame(previous+100,true)
    return [p.speed,trip.energy]
 }
 window.simRoad=(s,dir,kind,density=0)=>{
    jump('route',s-600*dir,dir<0)
    Object.assign(trip,newTrip(),{density,hour:17,energy:kind==='inn'?14:kind==='nap'?30:kind==='coffee'?18:95})
    if(kind==='fuel'||kind==='coffee')Object.assign(trip,{food:9,water:9,comfort:9,tanks:[80,80,80,14]})
    Object.assign(pack,{water:0,meal:0,food:0,coffee:0,ml:0,bites:0,cash:10000,roomKey:null})
    choose({id:'route',s:s+5000*dir,name:'Beyond the stop'},true)
    const seen=[],samples=[],a=along(s)
    let bay, coupled=false, counter=false, mergeFrames=0
    if(kind==='fuel'){
      const blocked=(u,v)=>{
        const {x,z}=worldAt(a,u,v)
        return kiosk(x,z,a,.245)
      }
      for(const side of [-1,1]){
        if(!blocked(10.89,side*${chargerZ}) || !blocked(11.24,side*${pumpZ}) ||
           !blocked(14.8,side*4) || blocked(9.87,side*${chargerZ}))
          throw Error('Station island or window contact at '+s)
      }
      for(let u=9.7;u<18;u+=.05)
        if(blocked(u,0))throw Error('Station entrance at '+s)
    }
    for(let i=0;i<1650;i++){
      // Hidden frames skip the vehicle pose and the physical cable.
      frame(previous+100,!(kind==='fuel' && (trip.charging || ride.root.userData.port?.coupled)))
      if(kind==='fuel' && recovery){
        // A southbound car parks on the opposite shoulder. Re-engaging
        // steers it back across the road. Never accept a fade/relocation.
        if(dir>0 || !bay || recovery.reason!=='engagement' || recovery.fade!=null)
          throw Error('Unexpected recovery at '+s+': '+recovery.reason)
        mergeFrames++
      }
      if(parked && kind==='fuel'){
        if(!bay){
          bay=localAt(a,parked)
          if(!bodyClear(parked))throw Error('Car intersects station at '+s)
        }
        const [u,v]=localAt(a,p)
        coupled ||= !!trip.charging && !!ride.root.userData.port?.coupled
        counter ||= u>17 && Math.abs(v)<.6 && !!trip.charging
      }
      const status=[trip.footAssist,store.action?.name,!!trip.charging,!!transfer,trip.auto].join('|')
      if(status!==seen.at(-1))seen.push(status)
      if(i%50===0)samples.push([i,...localAt(along(s),p).map(x=>+x.toFixed(2)),p.speed,footPilot?.retries,footPilot?.stalled])
      if((p.s-s)*dir>138)break
      if(!footPilot&&!transfer&&!trip.auto)break
    }
    if(kind==='fuel' && (ride.root.userData.port?.coupled || trip.charging))
      throw Error('Departed with cable at '+s)
    return {bay,coupled,counter,mergeFrames,seen,samples,caffeine:trip.caffeine,pose:localAt(along(s),p),energy:trip.energy,food:trip.food,water:trip.water,wc:trip.comfort,battery:trip.tanks[model],auto:trip.auto,goal:trip.destination?.name,hour:trip.hour,cash:pack.cash,driven:(p.s-s)*dir,receipt:pack.receipt}
 }
 `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?break=motel', {
    timeout: 120000,
  })
  await page.waitForFunction(() => window.simRoad !== undefined)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  if (process.env.REVIEW) {
    console.log('Room', await page.evaluate(() => window.previewStop()))
    console.log('Render', await page.evaluate(() => window.finishFrame()))
    await page.screenshot({
      path: process.env.REVIEW + '/sleep.png',
      timeout: 190000,
    })
  }
  const [speed, energy] = await page.evaluate(() => window.blackout())
  assert.equal(speed, 0)
  assert.ok(energy > 24 && energy <= 25)
  for (const args of [
    [15444, 1, 'fuel'],
    [kitchenPins.find((site) => site.kitchen === 'net').s, -1, 'fuel'],
    [15444, 1, 'coffee'],
    [27456, 1, 'inn'],
    [65844, -1, 'nap'],
    [25044, -1, 'fuel', 2],
  ]) {
    const result = await page.evaluate((args) => window.simRoad(...args), args)
    console.log(
      args,
      result.auto,
      result.goal,
      result.cash,
      result.energy,
      result.driven,
    )
    if (!result.auto || result.driven < 138) console.log(result)
    assert.ok(
      result.auto && result.driven >= 138 && result.goal === 'Beyond the stop',
    )
    const coffee = args[2] === 'coffee'
    if (args[2] === 'fuel') {
      const { bay, coupled, counter, mergeFrames } = result
      console.log({ bay, coupled, counter, mergeFrames })
      assert(Math.abs(bay[0] - bayX) < 0.5 && Math.abs(bay[1]) < 1)
      assert(coupled && counter)
    }
    if (coffee || args[2] === 'fuel') {
      assert.ok(
        result.food > 68 &&
          result.water > 75 &&
          result.battery > 99 &&
          result.wc > 94,
      )
      assert.equal(result.cash, coffee ? 8425 : 8775)
      if (coffee) {
        assert(result.energy > 18 && result.caffeine > 0)
        assert.ok(result.seen.some((s) => s.includes('Sipping coffee')))
      }
      for (const label of [
        'Connecting cable',
        'Picking up Spring water',
        'Preparing your order',
        'Eating ' + (specials.get(args[0])?.[6].meal ?? 'lunch'),
        'Drinking water',
        'Restroom break',
        'Returning the cable',
      ])
        assert.ok(
          result.seen.some((s) => s.includes(label)),
          label,
        )
      assert.ok(result.seen.some((s) => s.includes('Entering the shop||true')))
      assert.ok(!result.seen.some((s) => s.includes('Sleeping')))
    } else {
      const night = args[2] === 'inn'
      assert.equal(result.cash, night ? 4600 : 8200)
      assert.ok(
        night ? result.energy > 98 : result.energy > 55 && result.energy < 61,
      )
      assert.ok(result.seen.some((s) => s.includes('Checking in')))
      assert.ok(
        result.seen.some((s) => s.includes(night ? 'Sleeping' : 'Napping')),
      )
    }
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
