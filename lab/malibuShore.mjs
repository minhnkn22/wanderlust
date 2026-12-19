// Matched full-game cameras, including film. Only the lab page stops the loop.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'

const dir = process.env.REVIEW || 'dist/malibu-shore'
mkdirSync(dir, { recursive: true })
const replay = process.argv.includes('--check')
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH,
  args: ['--enable-unsafe-swiftshader'],
})
let server
try {
  const page = await browser.newPage({ viewport: { width: 800, height: 450 } })
  if (!replay) {
    server = await createServer({
      server: { host: '127.0.0.1', port: 5774, hmr: false },
      logLevel: 'error',
    })
    await server.listen()
    await capture(page)
  }
  await verify(page)
} finally {
  await browser.close()
  await server?.close()
}

async function capture(page) {
  page.setDefaultTimeout(90000)
  const errors = []
  page.on('pageerror', (e) => {
    console.error(e.stack)
    errors.push(e.message)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.addInitScript(() => {
    let seed = 175
    Math.random = () =>
      (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    const body = (await res.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
      const drawShore=present
      present=()=>{}
      window.shoreView=async ({deck,hour,mode,at})=>{
        const {bedAt}=await import('/src/tide.js')
        if(deck&&!window.onDeck){startDream();window.onDeck=true}
        const base=along(15360)
        const point=(d,u)=>deck?pierPoint(u,d):worldAt(base,-d,u)
        function edge(u,target){
          let lo=0,hi=160
          for(let i=0;i<20;i++){
            const d=(lo+hi)/2, {x,z}=point(d,u)
            if(surf(x,z)<target)lo=d
            else hi=d
          }
          return point(hi,u)
        }
        const eye=deck?pierPoint(4.83,36):edge(0,-4.3)
        const aim=deck?edge(18,-1):edge(-7,-.7)
        Object.assign(p,eye)
        trip.hour=hour;trip.weather=1;trip.density=0;trip.graphics=mode;view=0
        time=at-.5
        for(let i=0;i<5;i++)frame(previous+100)
        const floor=deck?0:area.height(eye.x,eye.z)
        const water=scene.userData.water.uniforms
        const samples=[]
        for(let i=-10;i<=10;i++){
          const {x,z}=edge(deck?18:0,-1+i*.2)
          const q=surf(x,z),bed=bedAt(x,z),ground=area.height(x,z)
          const wave=swellAt(x,z,q,time,water.seaWind.value)
          samples.push({q,bed,ground,depth:wave.height-2.4-ground})
        }
        window.shootShore=()=>{
          quality=1;resize()
          ride.root.visible=avatar.root.visible=false
          camera.position.set(eye.x,floor+1.67,eye.z)
          camera.lookAt(aim.x,-2.4,aim.z)
          camera.fov=54;camera.updateProjectionMatrix();camera.updateMatrixWorld()
          renderer.info.autoReset=false;renderer.info.reset()
          drawShore(scene,camera,mode)
          const data=renderer.domElement.toDataURL('image/webp',.96)
          const {calls,triangles}=renderer.info.render
          const gl=renderer.getContext()
          const units=renderer.info.programs.filter(({program})=>gl.getUniformLocation(program,'shoreClock')).map(({program})=>{
            let count=0
            for(let i=0;i<gl.getProgramParameter(program,gl.ACTIVE_UNIFORMS);i++){
              const u=gl.getActiveUniform(program,i)
              if([gl.SAMPLER_2D,gl.SAMPLER_2D_SHADOW,gl.SAMPLER_CUBE].includes(u.type))count+=u.size
            }
            return count
          })
          return {data,calls,triangles,samplers:Math.max(...units),
            error:gl.getError(),eye:camera.position.toArray(),aim:[aim.x,-2.4,aim.z],
            hour:trip.hour,time:water.time.value,fine:water.fineWater.value,walk:!!parked,samples}
        }
      }
    `,
    )
    await route.fulfill({ response: res, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?walk=malibu')
  await page.waitForFunction(() => window.shoreView)
  const stats = {}
  for (const [name, deck, hour, mode, at] of [
    ['carbon', false, 11, 1, 2],
    ['return', false, 11, 1, 4.6],
    ['light', false, 17.5, 2, 7],
    ['pier', true, 17.5, 1, 9],
    ['pier-return', true, 17.5, 1, 11.6],
    ['deck', true, 11, 2, 11],
  ]) {
    await page.evaluate((v) => window.shoreView(v), { deck, hour, mode, at })
    await page.waitForTimeout(550)
    const { data, samples, ...info } = await page.evaluate(() =>
      window.shootShore(),
    )
    info.bedError = Math.max(...samples.map((s) => Math.abs(s.bed - s.ground)))
    info.line = samples.find((s) => s.depth > 0)?.q
    console.log(name, info)
    assert.deepEqual(errors, [])
    assert.ok(
      info.bedError < 0.005 && samples[0].depth < 0 && samples.at(-1).depth > 0,
    )
    assert.ok(Math.abs(info.time - at) < 1e-5)
    assert.ok(data.length > 6000)
    assert.equal(info.fine, 2 - mode)
    stats[name] = info
    writeFileSync(
      dir + '/' + name + '.webp',
      Buffer.from(data.split(',')[1], 'base64'),
    )
  }
  writeFileSync(dir + '/views.json', JSON.stringify(stats, null, 2) + '\n')
}

// Replay from the retained frames without starting Vite or loading WebGL.
// Compare absolute pixel changes. A mean colour alone can miss a moving
// edge when highlights and shadows trade places under the film pass.
async function verify(page) {
  const stats = JSON.parse(readFileSync(dir + '/views.json', 'utf8'))
  for (const name of ['carbon', 'return', 'light', 'pier', 'deck']) {
    const info = stats[name]
    assert.equal(info.error, 0)
    assert.ok(info.walk && info.bedError < 0.005)
    assert.ok(info.samplers > 0 && info.samplers <= 16)
  }
  assert.deepEqual(stats.carbon.eye, stats.return.eye)
  assert.deepEqual(stats.carbon.aim, stats.return.aim)
  assert.equal(stats.carbon.hour, stats.return.hour)
  assert.ok(stats.return.line - stats.carbon.line > 0.8)
  if (stats['pier-return']) {
    const later = stats['pier-return']
    assert.deepEqual(later.eye, stats.pier.eye)
    assert.deepEqual(later.aim, stats.pier.aim)
    assert.equal(later.hour, stats.pier.hour)
    assert.equal(later.error, 0)
    assert.ok(later.walk && later.fine === 1 && later.bedError < 0.005)
    assert.ok(Math.abs(later.time - stats.pier.time - 2.6) < 1e-5)
  }
  const frames = ['carbon', 'return'].map(
    (name) =>
      'data:image/webp;base64,' +
      readFileSync(dir + '/' + name + '.webp').toString('base64'),
  )
  const [edge, dry] = await page.evaluate(async (sources) => {
    const frames = await Promise.all(
      sources.map(async (src) => {
        const img = new Image()
        img.src = src
        await img.decode()
        const ctx = new OffscreenCanvas(800, 450).getContext('2d')
        ctx.drawImage(img, 0, 0)
        return ctx
      }),
    )
    return [244, 650].map((x) => {
      const [a, b] = frames.map((ctx) => ctx.getImageData(x, 308, 64, 48).data)
      let sum = 0
      for (let i = 0; i < a.length; i++) sum += Math.abs(a[i] - b[i])
      return sum / (64 * 48 * 3)
    })
  }, frames)
  console.log('Mean absolute RGB change', { edge, dry })
  assert.ok(edge > 15 && edge > 3 * dry)
}
