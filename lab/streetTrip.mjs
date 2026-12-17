// Browser integration at the turn and a second town. Exercise the real
// walkability/height queries, local conversation and cruise return logic.
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync, writeFileSync, mkdirSync } from 'node:fs'
import { createServer } from 'vite'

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
      "import {nearbyPaths as paths,strollAt as personAt} from '/src/streetPaths.js';\n" +
      (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
      present=()=>{}
      const tickFrames=(n=1)=>{for(let i=0;i<n;i++)frame(previous+100)}
      window.street=(id)=>{
        const n=townNodes.find(n=>n.id===id)
        jump('route',n.s)
        trip.graphics=2
        trip.density=0
        trip.hour=13.5
        trip.limit=45
        tickFrames(3)
        const a=n.arms[0]
        const at=(d,u)=>({x:n.x+a.dx*d-a.dz*u,z:n.z+a.dz*d+a.dx*u})
        for(let d=1;d<a.length-4;d+=.5){
          const {x,z}=at(d,1.74)
          if(!valid(x,z,1.09))throw Error('Blocked '+a.name+' at '+d)
          if(Math.abs(area.height(x,z))>.55)throw Error('Deck gap '+d)
        }
        Object.assign(p,at(Math.min(a.length-5,43),1.86),{angle:a.angle,speed:0})
        p.s=project(p.x,p.z,p.s).s
        tickFrames(4)
        const label=el('street').textContent
        const map=el('map').toDataURL()
        pilot()
        const dir=trip.dir
        let fade=false
        for(let i=0;i<550 && Math.abs(p.s-n.s)<85;i++){
          tickFrames()
          if(recovery?.fade!=null)fade=true
        }
        const distance=(p.s-n.s)*dir
        const lane=project(p.x,p.z,p.s).d
        disengage()
        jump('route',n.s)
        exit()
        tickFrames(30)
        if(!parked)throw Error('Did not get out')
        const path=paths(n.s).find(v=>v.n===n && v.a===a)
        const walker=personAt(path,time)
        Object.assign(p,{x:walker.x+.45,z:walker.z+.4})
        tickFrames(2)
        if(!pedestrian?.talk)throw Error('No contact at '+a.name)
        interact()
        const reply=el('toast').textContent
        return {label,street:a.name,lane,distance,fade,reply,map}
      }
      tickFrames()
    `,
      )
    await route.fulfill({ response: res, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?mile=137.16&hour=14')
  await page.waitForFunction(() => window.street)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  for (const id of ['cross-220813', 'cross-296375']) {
    const { map, ...out } = await page.evaluate((id) => window.street(id), id)
    console.log(id, out)
    if (process.env.REVIEW) {
      mkdirSync(process.env.REVIEW, { recursive: true })
      writeFileSync(
        process.env.REVIEW + '/' + id + '.png',
        Buffer.from(map.split(',')[1], 'base64'),
      )
    }
    assert.equal(out.label, out.street)
    assert.equal(out.fade, false)
    assert(out.lane < 5.8 && out.distance >= 85)
    assert(out.reply.includes(out.street))
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
