// Deterministic full-game captures. Instrument the private test server only.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync, writeFileSync, existsSync } from 'node:fs'
import assert from 'node:assert/strict'
import views from './views.json' with { type: 'json' }
const dir = process.env.REVIEW || 'lab/benchmarks/current'
mkdirSync(dir, { recursive: true })
const server = await createServer({
  root: process.env.GAME_SOURCE || process.cwd(),
  server: { host: '127.0.0.1', port: 5721, hmr: false },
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
    viewport: {
      width: +(process.env.FRAME_W || 1280),
      height: +(process.env.FRAME_H || 720),
    },
  })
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
  await page.addInitScript(() => {
    let seed = 175
    Math.random = () =>
      (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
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
    const step=()=>frame(previous+100)
    window.compose=([kind,where,eye,aim,h,fov,weather=1,behind])=>{
      const route=typeof where==='number'
      jump(route?'route':kind,route?where:0)
      // Stream the deck in walking range, as it is when arriving on foot.
      if(kind==='pier'&&eye[2]>0){startDream();Object.assign(p,pierPoint(eye[0],eye[2]-3));facing=p.angle}
      // Local foliage, shop detail, parked cars and walkers follow the
      // player. Stand behind the lens on both sides of a comparison.
      if(behind && route){
        const u=eye[0]-aim[0],v=eye[2]-aim[2],d=behind/Math.hypot(u,v)
        Object.assign(p,worldAt(along(where),eye[0]+d*u,eye[2]+d*v))
        orient()
      }
      if(!route){const [x,z,angle]=where;Object.assign(p,{x,z,angle});orient()}
      trip.weather=weather;trip.hour=h;trip.density=0;trip.graphics=1;view=0
      for(let k=0;k<12;k++)step()
      const anchor=route?along(where):{...p}
      const at=([u,y,v])=>{const q=kind==='pier'?pierPoint(u,v):worldAt(anchor,u,v);return new T.Vector3(q.x,kind==='wharf'?y+ridge.height(where)+area.group.position.y:y,q.z)}
      window.shoot=mode=>{
         step()
         if(behind && behind<1){ride.root.visible=false;avatar.root.visible=false}
         renderer.info.autoReset=false;renderer.info.reset();quality=1;resize()
         camera.position.copy(at(eye));camera.lookAt(at(aim));camera.fov=fov;camera.updateProjectionMatrix();camera.updateMatrixWorld()
         draw(scene,camera,mode)
         const data=renderer.domElement.toDataURL('image/webp',.964)
         const {calls,triangles}=renderer.info.render
         return {data,calls,triangles,error:renderer.getContext().getError(),hour:trip.hour}
      }
    }
    step()
  `,
      ),
    })
  })
  await page.goto(server.resolvedUrls.local[0] + '?coast=bixby' + (process.env.PROBE ? '&probe=' + process.env.PROBE : '') +
      // Extra game switches for a comparison, e.g. QUERY=scans=off.
      (process.env.QUERY ? '&' + process.env.QUERY : ''))
  await page.waitForFunction(() => window.compose)
  if (await page.locator('#styleStudio.setup[open]').count()) {
    await page.fill('#characterName', 'Alex')
    await page.click('#saveStyle')
  }
  const list = process.argv.slice(2)
  for (const name of list.length ? list : Object.keys(views)) {
    assert.ok(views[name], name)
    await page.evaluate((view) => window.compose(view), views[name])
    await page.waitForTimeout(680)
    const { data, ...stats } = await page.evaluate(
      (mode) => window.shoot(mode),
      Number(process.env.MODE || 1),
    )
    // A road-edge camera hundreds of kilometres from the origin used to
    // lose most of the lower quarter of this daylight view to a black wedge.
    if (name === 'shellRoad' && dir.endsWith('/current')) {
      const fraction = await page.evaluate(async (src) => {
        const image = new Image()
        image.src = src
        await image.decode()
        const canvas = document.createElement('canvas')
        canvas.width = 160
        canvas.height = 90
        const ctx = canvas.getContext('2d')
        ctx.drawImage(image, 0, 0, 160, 90)
        const strip = ctx.getImageData(0, 68, 160, 22).data
        let black = 0
        for (let i = 0; i < strip.length; i += 4)
          if (Math.max(strip[i], strip[i + 1], strip[i + 2]) < 6) black++
        return black / (strip.length / 4)
      }, data)
      assert(fraction < 0.05, 'Terrain obscures the Shell Beach approach')
    }
    assert.equal(stats.error, 0)
    assert.ok(data.startsWith('data:image/webp;') && data.length > 6000)
    console.log(name, stats)
    writeFileSync(
      dir + '/' + name + '.webp',
      Buffer.from(data.split(',')[1], 'base64'),
    )
    writeFileSync(
      dir + '/' + name + '.json',
      JSON.stringify({ view: views[name], ...stats }) + '\n',
    )
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
