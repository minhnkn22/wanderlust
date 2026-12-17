// Browser integration at new inland streets. Exercise the real
// walkability/height queries, street labels and continuous returns.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'

const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5375 },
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
    const body =
      "import {localWalks,strollAt} from '/src/streetPaths.js';import {edges as roads,deckLevel} from '/src/blockGraph.js';\n" +
      (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
      present=()=>{}
      const tickFrames=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}
      window.circuit=(id)=>{
        trip.graphics=2
        trip.limit=45
        trip.density=window.driveDensity
        const at=blockStart(id)
        if(streetStart?.name!==at.name){
          jump('route',at.s)
          Object.assign(p,{x:at.x,z:at.z,s:at.s,angle:at.angle})
          orient()
          choose(journeyEnd,false)
        } else if(Math.hypot(p.x-at.x,p.z-at.z)>.5)throw Error('Missed street start')
        tickFrames(6)
        const label=el('street').textContent
        if(!bodyClear(p))throw Error('Blocked start on '+at.name)
        exit()
        tickFrames(32)
        if(!parked)throw Error('Could not get out on '+at.name)
        exit()
        tickFrames(32)
        if(parked)throw Error('Could not get back in on '+at.name)
        pilot()
        let gate,fade=false,progress=0,steps=0
        for(;steps<1700;steps++){
          tickFrames()
          if(recovery?.fade!=null){fade=true;break}
          if(recovery?.path)gate=recovery.path.gate.n
          if(gate&&!recovery){
            progress=(p.s-gate.s)*trip.dir
            if(progress>=70)break
          }
        }
        const lane=project(p.x,p.z,p.s).d
        return {label,street:at.name,gate:gate?.id,progress,fade,auto:trip.auto,lane,steps}
      }
      window.directions=(id)=>{
        const at=blockStart(id)
        jump('route',at.s)
        Object.assign(p,{x:at.x,z:at.z,s:at.s,angle:at.angle})
        orient()
        trip.hour=12
        tickFrames(5)
        exit()
        tickFrames(32)
        if(!parked)throw Error('No foot access')
        const path=localWalks(at.x,at.z).find(v=>v.a.id===id)
        if(!path)throw Error('No sidewalk path')
        const neighbor=strollAt(path,time)
        Object.assign(p,{x:neighbor.x+.35,z:neighbor.z+.32})
        tickFrames(2)
        if(pedestrian?.id!==path.id)throw Error('No contact on '+at.name)
        interact()
        return {street:at.name,main:path.main,reply:el('toast').textContent}
      }
      window.pavement=()=>{
        let checks=0,issues=[]
        const record=(e,d,msg)=>{if(!issues.some(q=>q.id===e.id))issues.push({id:e.id,d,msg})}
        for(const e of roads){
          p.s=(e.from.s+e.to.s)/2
          p.x=(e.from.x+e.to.x)/2
          p.z=(e.from.z+e.to.z)/2
          area.update(p)
          for(let d=0;d<=e.length;d+=2)for(const u of [1.7,-1.7]){
            const x=e.from.x+e.dx*d-e.dz*u,z=e.from.z+e.dz*d+e.dx*u
            checks++
            if(!valid(x,z,1.06))record(e,d,'collision '+[u,facadeBlocked(x,z,1.06,p.s),area.sidewalkBlocked(x,z,1.06,p.s),area.parkedBlocked(x,z,1.06)])
            const gap=area.height(x,z)+ridge.height(p.s)-deckLevel(e,d)
            if(!Number.isFinite(gap)||Math.abs(gap)>.19)record(e,d,'deck '+gap)
          }
        }
        return {checks,issues}
      }
      tickFrames()
    `,
      )
    await route.fulfill({ response: res, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?block=lompoc-14~lompoc-7')
  await page.waitForFunction(() => window.circuit)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  await page.evaluate(
    (d) => (window.driveDensity = d),
    Number(process.env.DENSITY || 0),
  )
  const out = []
  for (const id of [
    'lompoc-14~lompoc-7',
    'pismo-31~pismo-34',
    'guadalupe-14~guadalupe-18',
    'oxnard-2~oxnard-4',
    'cruz-1~cruz-2',
  ]) {
    const row = await page.evaluate((id) => window.circuit(id), id)
    console.log(id, row)
    out.push(row)
  }
  for (const id of ['pismo-31~pismo-34', 'cruz-1~cruz-2']) {
    const { reply, street, main } = await page.evaluate(
      (id) => window.directions(id),
      id,
    )
    console.log(reply)
    assert(reply.includes(street) && reply.includes(main))
  }
  const survey = await page.evaluate(() => window.pavement())
  console.log(survey)
  assert.deepEqual(survey.issues, [])
  for (const row of out) {
    assert.equal(row.label, row.street)
    assert(
      row.auto && !row.fade && row.gate && row.lane < 6 && row.progress >= 70,
    )
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
