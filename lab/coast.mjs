import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
const server = await createServer({
  server: { host: '127.0.0.1', port: 5313 },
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
 window.tableState=n=>{
  advance(n)
  const props=[]
  area.group.traverse(o=>{if(o.name.startsWith('Table/')&&o.visible)props.push(o.name)})
  return {seat:seat?.table,cash:pack.cash,items:props,order:store.action?.name,drink:pack.sips,bites:pack.bites,walk:!!parked}
 }
 window.testStops=()=>{
 const trace=[]
 for(const goal of placesOfInterest){
    for(const dir of [1,-1]){
    jump('route',goal.s-dir*145,dir<0)
    trip.density=1;trip.hour=17;trip.tanks[3]=80
    choose(goal,true)
    let i=0
    while(trip.auto&&i++<1100)advance(1)
    const [x,z]=localAt(along(goal.s),p)
    trace.push([goal.name,dir,i,x,z])
    console.log(JSON.stringify(trace.at(-1)))
    if(trip.auto||x>-6.7||x<-12.7||Math.abs(z)>4)throw Error('Missed stop '+JSON.stringify(trace))
   }
 }
 return trace
 }

 window.returnCheck=()=>{
    const trace=[]
    for(const id of districts.keys()){
     for(const z of [0,-89]){
      go(id)
      parked=null
      trip.auto=false;trip.destination=trip.nav=null
      trip.density=1;trip.tanks[model]=80
      Object.assign(p,{x:2.55,z,speed:0,angle:0})
      pilot()
      let i=0
      while(area.id!=='route'&&trip.auto&&i++<4400)advance(1)
      trace.push([id,z,i,area.id,trip.auto,p.s])
      if(area.id!=='route'||!trip.auto||trip.destination)throw Error('Could not resume '+JSON.stringify([trace,p,town?.status,trip.destination]))
      const s=p.s
      advance(100)
      const dir=s>length-100?-1:1
      if(!trip.auto||area.id!=='route'||(p.s-s)*dir<1)throw Error('Highway handoff '+JSON.stringify([trace,p,trip.auto]))
     }
    }
    return trace
 }
 window.tryBench=()=>{
  const stop=placesOfInterest.find(v=>v.vista==='ragged')
  jump('route',stop.s)
  const test=(x,z)=>{
    const pos=worldAt(along(stop.s),x,z)
    if(!valid(pos.x,pos.z,.27))throw Error('path obstruction at '+x+' '+z)
  }
  for(let z=0;z<=27;z+=.25)test(-14.47,z)
  for(let x=-14.47;x>=-90;x-=.25)test(x,27)
  jump('route',placesOfInterest.at(-1).s)

  parked={...p}
  Object.assign(p,worldAt(along(placesOfInterest.at(-1).s),-14.6,4.8))
  interact()
  advance(28)
  if(!seat?.vista)throw Error('could not sit')
  interact()
  advance(30)
  if(seat)throw Error('could not stand')
  Object.assign(p,worldAt(along(placesOfInterest.at(-1).s),-13.4,-3.4))
  advance(12)
  interact()
 }
 `,
      ),
    })
  })
  for (const query of ['creek&table=outside', 'sm&table=inside']) {
    await page.goto(server.resolvedUrls.local[0] + '?district=' + query, {
      timeout: 120000,
    })
    await page.waitForFunction(() => window.tableState, null, {
      timeout: 120000,
    })
    const state = (n) => page.evaluate((n) => window.tableState(n), n)
    console.log(await state(36))
    await page.keyboard.press('q')
    for (const sel of [
      '[data-menu=latte]',
      '[data-menu=club]',
      '[data-tip="15"]',
      '#payCafe',
    ])
      await page.locator(sel).click({ timeout: 2200 })
    console.log(await state(205))
    const table = await state(255)
    console.log(table)
    assert.equal(table.items.length, 2)
    assert.equal(table.cash, 3137)
    await page.keyboard.press('4')
    assert.equal((await state(70)).drink, 2)
    await page.keyboard.press('3')
    assert.equal((await state(95)).bites, 2)
    await page.keyboard.press('e')
    const bag = await state(30)
    assert.equal(bag.items.length, 0)
    assert.equal(bag.drink, 2)
    assert.equal(bag.bites, 2)
    assert.deepEqual(errors, [])
  }
  console.log(await page.evaluate(() => window.returnCheck()))
  console.log(await page.evaluate(() => window.testStops()))
  assert.deepEqual(errors, [])

  await page.evaluate(() => window.tryBench())
  assert.ok(
    await page
      .locator('.roadbook')
      .evaluate((el) => el.scrollWidth <= el.clientWidth + 1),
    'field notes fit the window',
  )
  if (process.env.REVIEW) await page.screenshot({ path: process.env.REVIEW })
  await page.locator('.roadbook #local').click({ timeout: 4000 })
  await page.locator('.roadbook #wait').click({ timeout: 4000 })
  await page.evaluate(() => window.tableState(100))
  await page.keyboard.press('0')
  assert.match(
    await page.locator('.roadbook footer').innerText(),
    /Rested here/,
  )
  await page.locator('.roadbook [data-place="1"]').click()
  await page.locator('.roadbook #mark').click()
  assert.deepEqual(errors, [])
  console.log(
    'Table service, highway returns, roadside pull-ins, seating and guide interactions passed',
  )
} finally {
  await browser.close()
  await server.close()
}
