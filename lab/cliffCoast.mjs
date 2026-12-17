import { cliff } from '../src/cliffRoute.js'
import {
  surfBreak,
  foamGrid,
  waveCount,
  breakPeriod,
  breakWidth,
} from '../src/cliffBreak.js'
import assert from 'node:assert/strict'
import { createServer } from 'vite'
import { chromium } from 'playwright'
import { existsSync, mkdirSync } from 'node:fs'
const grid = foamGrid(cliff)
assert(grid.nx * grid.nz < 1.5e6)
let checks = 0
for (let j = 2; j < grid.nz - 1; j += 7)
  for (let i = 40; i < grid.nx - 40; i += 7) {
    const distance = (grid.data[j * grid.nx + i] - 128) * 0.5
    if (Math.abs(distance) > 63) continue
    const x = grid.lo[0] + i * grid.step - cliff.anchor.x
    const z = grid.lo[1] + j * grid.step - cliff.anchor.z
    assert(Math.abs(cliff.shore(x, z) + distance) < 0.251)
    checks++
  }
assert(checks > 1350)
assert.throws(() => foamGrid(cliff, -1))
for (const key of cliff.surf) {
  const c = cliff.points[key]
  for (let t = 0; t < breakPeriod; t += 0.5)
    for (let k = 0; k < waveCount; k++)
      for (let u = -breakWidth / 2; u < breakWidth / 2; u += 6) {
        const s = surfBreak(c, t, u, k)
        assert(!cliff.inland(s.x, s.z))
        assert(s.fade >= 0 && s.fade <= 1 && s.y >= -0.32)
        const b = surfBreak([c[0] - 108, c[1] + 198], t, u, k)
        assert(Math.hypot(s.x - b.x - 108, s.z - b.z + 198) < 1e-8)
        const a = surfBreak(c, t, u + 0.01, k)
        assert(Math.abs(Math.atan2(s.x - a.x, s.z - a.z) - s.angle) < 0.001)
      }
}
const test = {
  coast: [
    [140, 0],
    [10, 0],
    [0, -60],
    [-71, 20],
    [-126, 20],
  ],
  anchor: { x: 200, z: 120 },
}
assert.deepEqual(
  foamGrid(test).data,
  foamGrid({ ...test, coast: [...test.coast].reverse() }).data,
)
console.log('Foam controls', checks, grid.data.byteLength)
if (!process.env.REVIEW) process.exit(0)
const dir = process.env.REVIEW
mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5798 },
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
  const page = await browser.newPage({ viewport: { width: 960, height: 550 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.route('**/cliff-test', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<body style="margin:0"></body>',
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'cliff-test')
  console.log(
    await page.evaluate(async () => {
      const { cliff } = await import('/src/cliffRoute.js')
      const { capPositions } = await import('/src/cliffGrade.js')
      const { cliffCoast } = await import('/src/cliffCoast.js')
      const { sky } = await import('/src/sky.js')
      const { ridge } = await import('/src/highland.js')
      const datum = -ridge.height(cliff.s)
      const T = await import('/node_modules/three/build/three.module.js')
      const scene = new T.Scene(),
        camera = new T.PerspectiveCamera(39, 960 / 550, 0.15, 1300),
        renderer = new T.WebGLRenderer({
          antialias: true,
          preserveDrawingBuffer: true,
        })
      renderer.setSize(960, 550)
      document.body.appendChild(renderer.domElement)
      const atmosphere = sky(scene, renderer, true)
      const groups = []
      const info = []
      const a = cliff.anchor
      for (const low of [true, false]) {
        const root = new T.Group()
        root.position.set(a.x, datum, a.z)
        scene.add(root)
        const cap = new T.BufferGeometry()
        cap.setAttribute('position', new T.BufferAttribute(capPositions(), 3))
        root.userData.terrainCap = cap
        const start = performance.now()
        const animate = cliffCoast(root, cliff, low)
        const elapsed = performance.now() - start
        groups.push({ root, animate })
        root.visible = false
        for (const key of ['steamer', 'mitchell', 'arch'])
          animate(...cliff.points[key], 14, 0)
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
        const arch = root.getObjectByName('Sea arch')
        const d = arch.geometry.boundingBox.getSize(new T.Vector3())
        if (
          Math.abs(d.x - cliff.archProfile.width) > 0.01 ||
          Math.abs(d.z - cliff.archProfile.depth) > 0.01 ||
          Math.abs(arch.geometry.boundingBox.max.y - cliff.archProfile.height) >
            0.01
        )
          throw Error('Invalid arch dimensions')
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
          coastline: { s: cliff.s, x: a.x, z: a.z, angle: 0, coast: 40 },
          s: cliff.s,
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
      window.waterComparison = (x, z, s, h) => {
        // Isolate the derivative calculation by rendering the same water
        // uniforms, camera and input geometry twice in one WebGL context.
        groups.forEach(({ root }) => (root.visible = false))
        const base = -ridge.height(s)
        camera.position.set(x, base + h, z)
        camera.lookAt(x + 3, base - 0.32, z + 6)
        const v = {
          x,
          z,
          angle: 0,
          latitude: 36.95,
          rotation: 0,
          s,
          time: 13,
          trip: { graphics: 1, weather: 1 },
          coastline: { s, x, z, angle: 0, coast: 40 },
        }
        atmosphere(camera.position, 13, 14, v)
        const water = scene.userData.water,
          source = water.fragmentShader
        const gl = renderer.getContext()
        const frame = (shader) => {
          water.fragmentShader = shader
          water.needsUpdate = true
          renderer.render(scene, camera)
          const data = new Uint8Array(960 * 550 * 4)
          gl.readPixels(0, 0, 960, 550, gl.RGBA, gl.UNSIGNED_BYTE, data)
          return data
        }
        const before = frame(
          source.replace(
            /vec3 gradient=cross[^;]+;\s*vec3 slope=[^;]+;/,
            'vec3 slope=normalize(cross(dFdx(w),dFdy(w)));',
          ),
        )
        const after = frame(source)
        let missing = 0,
          repaired = 0,
          remaining = 0,
          delta = 0
        for (let i = 0; i < before.length; i += 4) {
          if (after[i] + after[i + 1] + after[i + 2] === 0) remaining++
          if (before[i] + before[i + 1] + before[i + 2] === 0) {
            missing++
            if (after[i] + after[i + 1] + after[i + 2] > 0) repaired++
          } else
            for (let j = 0; j < 3; j++)
              delta += Math.abs(after[i + j] - before[i + j])
        }
        return {
          missing,
          repaired,
          remaining,
          delta: delta / (960 * 550 - missing) / 3,
          error: gl.getError(),
        }
      }
      return info
    }),
  )
  await page.waitForLoadState('networkidle')
  for (const [name, ...args] of [
    ['cap', [-1942, 15.4, 2207], [-2018, 3, 2191], 14],
    ['beach', [-2065, 2.5, 2145], [-2018, 3, 2191], 14],
    ['break', [778, 12.7, 1968], [921, 0, 1968], 15],
    ['cliffs', [881, 13, 1630], [744, 4, 2020], 14],
    ['sunset', [693, 12.75, 1972], [255, 2, 1910], 17.45, 0],
  ]) {
    const [calls, tris, error] = await page.evaluate(
      (data) => window.draw(...data),
      args,
    )
    assert(!error)
    console.log(name, calls, tris)
    await page.screenshot({ path: dir + '/' + name + '.jpg', quality: 91 })
  }
  for (const [key, ...data] of [
    ['West Cliff', cliff.anchor.x - 2065, cliff.anchor.z + 2145, cliff.s, 2.5],
    ['Pismo', -197232, -124990, 295952, 1.75],
    ['Malibu', -16280, -2820, 16500, 1.8],
  ]) {
    const result = await page.evaluate(
      (data) => window.waterComparison(...data),
      data,
    )
    console.log(key, result)
    assert.equal(result.error, 0)
    assert.equal(result.remaining, 0)
    assert(result.delta < 4)
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
