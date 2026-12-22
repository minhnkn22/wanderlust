// Use the game's walking boom and Model Y seat. Only the lab sets the pose.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { kitchenPins } from '../src/goldenRoute.js'

const roadside = !!process.env.ROADSIDE
const baseline =
  process.env.BASELINE && JSON.parse(readFileSync(process.env.BASELINE))
const dir = process.env.REVIEW || (roadside ? 'dist/roadside' : 'dist/terrain')
mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5783, hmr: false },
  logLevel: 'error',
})
let browser
try {
  await server.listen()
  browser = await chromium.launch({
    channel: 'chromium',
    args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist'],
  })
  const page = await browser.newPage({
    viewport: { width: 1280, height: 720 },
    reducedMotion: 'reduce',
  })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.addInitScript(() => {
    let seed = 175
    Math.random = () =>
      (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  })
  await page.route('**/src/play.js*', async (route) => {
    const response = await route.fetch()
    const body = (await response.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
      const originalDraw=present
      present=()=>{}
      window.pose=({station,walk,mode,hour})=>{
        trip.graphics=mode
        const stop=${roadside}
        jump('route',station-(stop&&!walk?16:0))
        const a=along(station)
        if(walk){
          parked={...p}
          if(stop)Object.assign(parked,worldAt(a,8.45,-5))
          Object.assign(p,stop?worldAt(a,9.7,1.3):worldAt(a,10,0))
          facing=p.angle=a.angle-(stop?1.39:1.18)
          pitch=stop ? -.09 : .15
        } else {
          view=3;orbit=stop ? -.64 : -.67;pitchView=stop ? .18 : .25
        }
        intro=0;time=12;trip.hour=hour;trip.weather=1;trip.density=0
        for(let k=0;k<10;k++)frame(previous+100)
      }
      window.shoot=()=>{
        frame(previous+100)
        renderer.info.autoReset=false;renderer.info.reset()
        originalDraw(scene,camera,trip.graphics)
        const data=canvas.toDataURL('image/webp',${roadside ? 0.78 : 0.92})
        const {calls,triangles}=renderer.info.render
        const gl=renderer.getContext()
        const extra={}
        if(${roadside}){
          extra.apronSamplers=0
          const types=[gl.SAMPLER_2D,gl.SAMPLER_CUBE,gl.SAMPLER_2D_SHADOW,gl.SAMPLER_2D_ARRAY,gl.SAMPLER_3D]
          extra.samplers=Math.max(...renderer.info.programs.map(({program})=>{
            let count=0
            for(let i=0;i<gl.getProgramParameter(program,gl.ACTIVE_UNIFORMS);i++){
              const {type,size}=gl.getActiveUniform(program,i)
              if(types.includes(type))count+=size
            }
            if(gl.getUniformLocation(program,'scanPaving'))
              extra.apronSamplers=Math.max(extra.apronSamplers,count)
            return count
          }))
          extra.bytes=0
          scene.traverse(o=>{
            if(o.parent?.userData.station && o.geometry && o.material.vertexColors)
              for(const a of Object.values(o.geometry.attributes))extra.bytes+=a.array.byteLength
          })
        }
        return {data,calls,triangles,...extra,eye:camera.position.toArray(),angle:camera.rotation.toArray(),
          fov:camera.fov,mode:trip.graphics,walk:!!parked,error:renderer.getContext().getError()}
      }
      `,
    )
    await route.fulfill({ response, body })
  })
  await page.goto(server.resolvedUrls.local[0])
  await page.fill('#characterName', 'Alex')
  await page.click('#saveStyle')
  const views = {}
  const stations = roadside
    ? [15444, kitchenPins.find((site) => site.kitchen === 'net').s]
    : [16540, 17100]
  for (const station of stations) {
    const settings = roadside
      ? [
          [0, 14],
          [0, 21],
          [2, 18.3],
        ]
      : [
          [0, 14.4],
          [2, 14.4],
        ]
    for (const [mode, hour] of settings) {
      for (const walk of [true, false]) {
        const name = [
          station,
          ...(roadside ? [hour] : []),
          mode ? 'light' : 'normal',
          walk ? 'walk' : 'driver',
        ].join('-')
        await page.evaluate((pose) => window.pose(pose), {
          station,
          walk,
          mode,
          hour,
        })
        await page.waitForTimeout(650)
        const { data, ...stats } = await page.evaluate(() => window.shoot())
        assert.equal(stats.error, 0)
        assert.equal(stats.walk, walk)
        assert.equal(stats.mode, mode)
        if (roadside)
          assert(stats.bytes > 0 && stats.samplers <= 16, JSON.stringify(stats))
        if (baseline) {
          for (const k of ['eye', 'angle', 'fov', 'mode', 'walk'])
            assert.deepEqual(stats[k], baseline[name][k], name + ' ' + k)
          if (roadside) assert(stats.apronSamplers > 0)
        }
        assert(data.startsWith('data:image/webp;') && data.length > 6000)
        views[name] = stats
        writeFileSync(
          dir + '/' + name + '.webp',
          Buffer.from(data.split(',')[1], 'base64'),
        )
        console.log(name, stats.calls, stats.triangles)
      }
    }
  }
  assert.deepEqual(errors, [])
  writeFileSync(dir + '/views.json', JSON.stringify(views, null, 2) + '\n')
} finally {
  await browser?.close()
  await server.close()
}
