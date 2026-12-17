// Render the real player rig at a controlled pace. Record world-space ankle
// drift on flat ground from the bone transforms, independently of gait.js.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync, writeFileSync, readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { execFileSync } from 'node:child_process'
const out = process.argv[2] || 'dist/gait'
const bytes = inflateSync(readFileSync('src/assets/driver.bin'))
const bones = JSON.parse(bytes.toString('utf8', 12, 12 + bytes.readUInt32LE()))
const server = await createServer({
  server: { host: '127.0.0.1', port: 5133 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader'],
})
try {
  mkdirSync(out, { recursive: true })
  const page = await browser.newPage()
  page.on('pageerror', (e) => console.error(e.message))
  await page.route('**/stride.html', (route) =>
    route.fulfill({ contentType: 'text/html', body: '<body></body>' }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'stride.html')
  const sample = await page.evaluate(
    async ({ ids, speed, run }) => {
      const { walker } = await import('/src/walker.js')
      const { phaseRate } = await import('/src/gait.js')
      const T = await import('/node_modules/three/build/three.module.js')
      const actor = walker()
      const { dress } = await import('/src/identity.js')
      dress({
        face: 0,
        hair: 1,
        hairColor: '#492f24',
        jacket: '#34455c',
        denim: '#5c7080',
        shades: false,
      })
      const scene = new T.Scene()
      const sun = new T.DirectionalLight(0xffecd4, 3)
      sun.position.set(-2, 3, 3)
      const edge = new T.DirectionalLight(0xcee3ff, 2)
      edge.position.set(2, 2, -3)
      scene.add(
        actor.root,
        new T.HemisphereLight(0xe2eeff, 0xe0c7b7, 2),
        sun,
        edge,
      )
      scene.background = new T.Color(0xd5d8dc)
      const r = new T.WebGLRenderer({
        antialias: true,
        preserveDrawingBuffer: true,
      })
      r.setSize(424, 512)
      const camera = new T.OrthographicCamera(
        -0.81,
        0.81,
        1.82,
        -0.148,
        0.1,
        20,
      )
      camera.position.set(-3.6, 0.34, 1.32)
      camera.lookAt(0, 0, 0)
      const stride = (2 * Math.PI) / phaseRate(run)
      const points = ids.map((id) => actor.root.children[0].skeleton.bones[id])
      const travel = []
      for (let i = 0; i <= 100; i++) {
        actor.pose((i * stride) / 100 / speed, (i * 2 * Math.PI) / 100, 1, run)
        actor.root.updateMatrixWorld(true)
        travel.push(
          points.map((p) => {
            const v = p.getWorldPosition(new T.Vector3())
            v.z += (i * stride) / 100
            return v.toArray()
          }),
        )
      }
      const drift = points.map((_, k) => {
        const slice = travel.slice(
          k * 50 + (run ? 5 : 9),
          k * 50 + (run ? 17 : 44),
        )
        return ['x', 'y', 'z'].map((_, j) => {
          const values = slice.map((p) => p[k][j])
          return Math.round((Math.max(...values) - Math.min(...values)) * 1000)
        })
      })
      window.capture = (i) => {
        const t = i / 30
        actor.pose(t, t * speed * phaseRate(run), 1, run)
        r.render(scene, camera)
        return r.domElement.toDataURL('image/webp', 0.94)
      }
      return { speed, stride, cadence: (120 * speed) / stride, drift }
    },
    {
      ids: ['RightFoot', 'LeftFoot'].map((key) =>
        bones.findIndex((b) => b[0] === key),
      ),
      speed: Number(
        process.env.MPS || (process.argv[3] === 'run' ? 4.38 : 1.48),
      ),
      run: Number(process.argv[3] === 'run'),
    },
  )
  console.log(sample)
  writeFileSync(out + '/stride.json', JSON.stringify(sample))
  await page.waitForTimeout(800)
  for (let i = 0; i < Number(process.env.FRAMES || 90); i++) {
    const frame = await page.evaluate((i) => window.capture(i), i)
    writeFileSync(
      out + '/' + i + '.webp',
      Buffer.from(frame.split(',')[1], 'base64'),
    )
  }
  execFileSync('ffmpeg', [
    '-loglevel',
    'error',
    '-y',
    '-framerate',
    '30',
    '-i',
    out + '/%d.webp',
    '-an',
    '-c:v',
    'libx264',
    '-threads',
    '2',
    '-crf',
    '18',
    '-pix_fmt',
    'yuv420p',
    '-movflags',
    '+faststart',
    out + '/walk.mp4',
  ])
} finally {
  await browser.close()
  await server.close()
}
