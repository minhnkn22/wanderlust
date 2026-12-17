import assert from 'node:assert/strict'
import { existsSync, mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { lodges } from '../src/lodges.js'

const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5874 },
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
  const page = await browser.newPage({ viewport: { width: 1120, height: 680 } })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e)
    console.error(e.stack)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') console.log(m.text())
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
     window.inn=([station,coords,hour])=>{
       jump('route',station)
       trip.density=0
       trip.weather=1
       trip.hour=hour
       const a=along(station)
       const at=([x,y,z])=>{const pos=worldAt(a,x,z);return new T.Vector3(pos.x,y,pos.z)}
       for(let j=0;j<4;j++)frame(previous+90)
       const g=scene.getObjectByName('lodge/'+coords[0])
       if(!g)throw Error('Motel missing')
       const eyes=at(coords[1])
       g.userData.animate(time,5,eyes,.5)
       const path=[]
       for(const v of [0,5])for(let x=8;x<=17.8;x+=.18){
         const q=worldAt(a,x,v)
         const h=area.height(q.x,q.z)
         if(!valid(q.x,q.z,.3)||h<-.015||h>.08)path.push([x,v,h])
       }
       if(coords[3]) {
         camera.position.copy(eyes); camera.lookAt(at(coords[2]));camera.fov=64
         camera.updateProjectionMatrix()
         camera.updateMatrixWorld()
         quality=1;resize();renderer.info.autoReset=false;renderer.info.reset()
         draw(scene,camera,1)
       }
       let tris=0
       g.traverseVisible(e=>{if(e.geometry)tris+=(e.geometry.index?.count||e.geometry.attributes.position.count)/3})
       return {path,triangles:tris,frame:[renderer.info.render.calls,renderer.info.render.triangles,renderer.getContext().getError()]}
     }
    `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?sur', { timeout: 150000 })
  await page.waitForFunction(() => window.inn, null, { timeout: 90000 })
  await page.addStyleTag({ content: '#hud,#toast {display:none!important}' })
  if (process.env.REVIEW) mkdirSync(process.env.REVIEW, { recursive: true })
  const run = async (q, name, from, to, hour = 16.7) => {
    const state = await page.evaluate(
      (data) => window.inn(data),
      [q.s, [q.uid.slice(6), from, to, !!name && !process.env.PROBE], hour],
    )
    console.log(q.name, state)
    assert.deepEqual(state.path, [])
    assert.equal(state.frame[2], 0)
    if (name && process.env.REVIEW)
      await page.screenshot({
        path: process.env.REVIEW + '/' + name + '.png',
        timeout: 180000,
      })
  }
  await run(lodges[0], 'entry', [1, 2.125, 10], [16, 2, 1], 17.8)
  await run(lodges[0], 'office', [15.97, 1.66, 0.54], [19, 1.48, -0.1], 18.7)
  await run(lodges[11], 'bed', [15.87, 1.59, 4.24], [19.91, 1.29, 5.3], 19.7)
  if (process.env.ALL)
    for (const q of lodges) await run(q, null, [15.91, 1.6, 0])
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
