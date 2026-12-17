import { bay } from '../src/bayRoute.js'
import {
  edgeDistance,
  foamGrid,
  surfBreak,
  breakWidth,
  breakPeriod,
} from '../src/cliffBreak.js'
import style from '../src/builder/bayCoast.json' with { type: 'json' }
import assert from 'node:assert/strict'
import { createServer } from 'vite'
import { chromium } from 'playwright'
import { existsSync, mkdirSync } from 'node:fs'
const grid = foamGrid(bay)
assert(grid.nx * grid.nz < 4.1e6)
let checks = 0
for (let j = 2; j < grid.nz - 1; j += 7)
  for (let i = 40; i < grid.nx - 40; i += 7) {
    const distance = (grid.data[j * grid.nx + i] - 128) * 0.5
    if (Math.abs(distance) > 63) continue
    const x = grid.lo[0] + i * grid.step - bay.anchor.x
    const z = grid.lo[1] + j * grid.step - bay.anchor.z
    assert(Math.abs(bay.shore(x, z) + distance) < 0.251)
    checks++
  }
assert(checks > 1350)
assert.throws(() => foamGrid(bay, -1))

const near = edgeDistance([bay.coast], 31)
const beaches = edgeDistance(bay.beaches, 24, true)
let coves = 0
for (const [x, z] of bay.coast) {
  assert(near(x, z) < 1e-6)
  if (
    x < 445 &&
    beaches(x, z) < 1 &&
    bay.roadAt(x, z).dist > 25 &&
    bay.roadAt(x, z).u > 0
  ) {
    assert(bay.ground(x, z) < 1.54)
    coves++
  }
}
assert(coves > 60)
for (let d = 6200; d < bay.length; d += 2.5)
  for (const u of [-7.24, 0, 8.62]) {
    const { x, z } = bay.at(d, u)
    assert(Math.abs(bay.ground(x, z) - bay.profile(bay.roadAt(x, z).d)) < 0.001)
  }
for (const {
  center: [x, z],
  angle,
  width,
} of style.sets) {
  const c = (Math.cos(angle) * width) / breakWidth,
    s = (Math.sin(angle) * width) / breakWidth
  for (let i = 0; i < 20; i++)
    for (let u = -60; u <= 60; u += 6) {
      const p = surfBreak([0, 0], (breakPeriod * i) / 20, u)
      assert(!bay.inland(x + c * p.x + s * p.z, z + c * p.z - s * p.x))
    }
}
console.log('Sandy shore vertices', coves)
console.log('Foam controls', checks, grid.data.byteLength)
if (!process.env.REVIEW) process.exit(0)
const dir = process.env.REVIEW
mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5848 },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--disable-dev-shm-usage'],
})
try {
  const page = await browser.newPage({ viewport: { width: 800, height: 450 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.route('**/bay-test', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<body style="margin:0"></body>',
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'bay-test')
  console.log(
    await page.evaluate(async () => {
      const { bay } = await import('/src/bayRoute.js')
      const { capPositions } = bay
      const { bayCoast } = await import('/src/bayCoast.js')
      const { sky } = await import('/src/sky.js')
      const { ridge } = await import('/src/highland.js')
      const datum = -ridge.height(bay.s)
      const T = await import('/node_modules/three/build/three.module.js')
      const scene = new T.Scene(),
        camera = new T.PerspectiveCamera(39, 800 / 450, 0.15, 1300),
        renderer = new T.WebGLRenderer({
          antialias: true,
          preserveDrawingBuffer: true,
        })
      renderer.setSize(800, 450)
      document.body.appendChild(renderer.domElement)
      const atmosphere = sky(scene, renderer, true)
      const groups = []
      const info = []
      const a = bay.anchor
      for (const low of [true, false]) {
        const root = new T.Group()
        root.position.set(a.x, datum, a.z)
        scene.add(root)
        const cap = new T.BufferGeometry()
        cap.setAttribute('position', new T.BufferAttribute(capPositions(), 3))
        root.userData.terrainCap = cap
        cap.setIndex(bay.cap.indices)
        cap.computeVertexNormals()
        const ground = new T.Mesh(
          cap,
          new T.MeshLambertMaterial({ color: 0x91834b, side: T.DoubleSide }),
        )
        root.add(ground)
        const start = performance.now()
        const animate = bayCoast(root, bay, low)
        const elapsed = performance.now() - start
        groups.push({ root, animate })
        root.visible = false
        for (const key of ['loversTip', 'kissing', 'light'])
          animate(...bay.points[key], 14, 0)
        let vertices = 0,
          bytes = 0,
          triangles = 0
        root.traverse((o) => {
          if (!o.geometry) return
          const g = o.geometry
          vertices += g.attributes.position.count
          triangles +=
            ((g.index?.count ?? g.attributes.position.count) / 3) *
            (o.count || g.instanceCount || 1)
          for (const att of Object.values(g.attributes)) {
            if (!att.array.every(Number.isFinite))
              throw Error('Invalid vertices')
            if (!g.userData.shared) bytes += att.array.byteLength
          }
          if (!g.userData.shared) bytes += g.index?.array.byteLength ?? 0
        })
        info.push({ low, elapsed, vertices, triangles, bytes })
      }
      window.draw = (eye, center, hour, level = 1, t = 13) => {
        camera.position.set(a.x + eye[0], datum + eye[1], a.z + eye[2])
        camera.lookAt(a.x + center[0], datum + center[1], a.z + center[2])
        groups.forEach(({ root }, i) => (root.visible = i === level))
        groups[level].animate(eye[0], eye[2], t, 0)
        const v = {
          x: camera.position.x,
          z: camera.position.z,
          angle: 0,
          latitude: 36.95,
          rotation: 0,
          coastline: { s: bay.s, x: a.x, z: a.z, angle: 0, coast: 40 },
          s: bay.s,
          time: t,
          trip: { graphics: 2 - level, weather: 1 },
        }
        atmosphere(camera.position, t, hour, v)
        renderer.render(scene, camera)
        return [
          renderer.info.render.calls,
          renderer.info.render.triangles,
          renderer.getContext().getError(),
        ]
      }
      return info
    }),
  )
  await page.waitForLoadState('networkidle')
  for (const [name, ...args] of [
    ['lovers', [-305, 9.8, -5813], [-268, 3, -5849], 14],
    ['loversBeach', [-265, 9, -5744], [-319, 1, -5746], 14],
    ['granite', [-279, 9, -5830], [-288, 3, -5866], 15],
    ['shoals', [-1091, 8.4, -6725], [-1078, 5, -6758], 14],
    ['finger', [-984, 13, -6651], [-1074, 8, -6740], 14],
    ['beach', [-2454, 12, -6680], [-2360, 7, -6623], 14],
    ['sunset', [-534, 12, -5871], [-621, 4, -5934], 17.45, 0],
  ]) {
    if (process.env.SHOTS && !process.env.SHOTS.split(',').includes(name))
      continue
    const [calls, tris, error] = await page.evaluate(
      (data) => window.draw(...data),
      args,
    )
    assert(!error)
    console.log(name, calls, tris)
    await page.screenshot({ path: dir + '/' + name + '.jpg', quality: 91 })
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
