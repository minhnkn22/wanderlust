// Render the isolated landmark at both budgets for comparing profiles before
// placing it. REVIEW=/... to retain frames. Run from project root with Node 24.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { cliffAt, cliffClear } from '../src/cliffAccess.js'
import { lightBlocked, lightPlan, pointWalks } from '../src/cliffFootprint.js'
import { worldAt } from '../src/boarding.js'
import { cliff } from '../src/cliffRoute.js'

for (const site of [
  cliff,
  { points: { light: [-37, 99], statue: [35, -87] } },
]) {
  const { light, statue } = site.points
  assert.ok(lightBlocked(site, ...light))
  assert.ok(lightBlocked(site, ...statue))
  function solid(x, z, r = 0) {
    const p = worldAt(
      { angle: lightPlan.angle, x: light[0], z: light[1] },
      x,
      z,
    )
    return lightBlocked(site, p.x, p.z, r)
  }
  for (const o of [lightPlan.tower, lightPlan.hall, lightPlan.mast]) {
    assert.ok(solid(o.x, o.z))
    assert.ok(solid(o.x + o.w * 0.495, o.z + o.d * 0.495))
  }
  for (let z = -6; z < 7; z += 0.05) assert.ok(!solid(4, z, 0.4))
  assert.ok(solid(3.31, 1.32, 0.25))
  assert.ok(!solid(3.43, 1.32, 0.25))
  assert.ok(!solid(3.1, -5.35, 0.25))
}

let probes = 0,
  length = 0
for (const path of pointWalks) {
  for (let i = 1; i < path.length; i++) {
    const [x, z] = path[i - 1],
      [a, b] = path[i],
      size = Math.hypot(a - x, b - z)
    length += size
    const n = Math.ceil(size / 0.16)
    for (let k = 0; k <= n; k++) {
      const u = x + ((a - x) * k) / n,
        v = z + ((b - z) * k) / n
      const hit = cliffAt(
        cliff.anchor.x + cliff.points.light[0] + u,
        cliff.anchor.z + cliff.points.light[1] + v,
      )
      assert.ok(
        hit && cliffClear(hit, 0.28),
        'Blocked at museum offset ' + u + ', ' + v,
      )
      probes++
    }
  }
}
console.log({ length, probes })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5737, hmr: false },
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
  const page = await browser.newPage()
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text().slice(0, 540))
  })
  await page.route('**/light-test', (route) =>
    route.fulfill({ contentType: 'text/html', body: '<!doctype html>' }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'light-test')
  for (const low of [false, true]) {
    const frames = await page.evaluate(async (low) => {
      const T = await import('/node_modules/three/build/three.module.js')
      const [{ cliff }, { cliffLight }, { terrainHeight }] = await Promise.all([
        import('/src/cliffRoute.js'),
        import('/src/cliffLight.js'),
        import('/src/cliffGrade.js'),
      ])
      const scene = new T.Scene()
      scene.background = new T.Color(0x89b5da)
      const root = new T.Group()
      scene.add(root)
      const update = cliffLight(root, cliff, low)
      const renderer = new T.WebGLRenderer({ antialias: true })
      renderer.setSize(1000, 640)
      renderer.shadowMap.enabled = true
      const camera = new T.PerspectiveCamera(47, 1000 / 640, 0.05, 180)
      const sun = new T.DirectionalLight(0xffefce, 2.3),
        sky = new T.HemisphereLight(0xccddff, 0xe8d8b2, 1.56)
      sun.castShadow = true
      sun.shadow.mapSize.width = sun.shadow.mapSize.height = 1024
      Object.assign(sun.shadow.camera, {
        left: -14,
        right: 14,
        top: 14,
        bottom: -14,
      })
      sun.shadow.normalBias = 0.009
      scene.add(sun, sun.target, sky)
      const ground = new T.Mesh(
        new T.PlaneGeometry(135, 135, 45, 45),
        new T.MeshStandardMaterial({ color: 0x849661 }),
      )
      ground.rotation.x = -Math.PI * 0.5
      ground.receiveShadow = true
      scene.add(ground)
      const beacon = root.getObjectByProperty('isSprite', true)
      update(0, 0, 5, 1)
      if (!beacon.visible) throw Error('Missed five-second flash')
      update(0, 0, 7.5, 1)
      if (beacon.visible) throw Error('Lantern stayed on')
      update(0, 0, 10, 0)
      if (beacon.visible) throw Error('Lantern flashing by day')
      const shots = []
      function render(name, point, eye, aim, night = 0, time = 0.5) {
        const [x, z] = cliff.points[point]
        const y = root.getObjectByName(
          point === 'light' ? 'Surfing Museum' : 'Surfer overlook',
        ).position.y
        const pt = ([u, v, b]) => new T.Vector3(x + u, v + y, z + b)
        ground.position.set(x, y, z)
        const v = ground.geometry.attributes.position
        for (let i = 0; i < v.count; i++)
          v.setZ(i, terrainHeight(x + v.getX(i), z - v.getY(i)) - y)
        v.needsUpdate = true
        ground.geometry.computeVertexNormals()
        sun.target.position.set(x, y, z)
        sun.position.copy(pt([eye[0], 11, eye[2]]))
        sun.intensity = night ? 0.12 : 2.35
        sky.intensity = night ? 0.17 : 1.48
        scene.background.set(night ? 0x182c40 : 0xa4cbee)
        camera.position.copy(pt(eye))
        camera.lookAt(pt(aim))
        update(x, z, time, night)
        renderer.render(scene, camera)
        const { triangles, calls } = renderer.info.render
        shots.push({
          name,
          triangles: triangles - ground.geometry.index.count / 3,
          calls: calls - 1,
          error: renderer.getContext().getError(),
          data: renderer.domElement.toDataURL('image/webp', 0.955),
        })
      }
      await new Promise((r) => setTimeout(r, 350))
      render('profile', 'light', [-20, 1.83, -8], [0, 5, 0])
      render('door', 'light', [8, 1.67, -2.9], [2.5, 1.7, -0.8])
      render('dusk', 'light', [-20, 1.83, -8], [0, 5, 0], 1, 5)
      render('night', 'light', [-20, 1.83, -8], [0, 5, 0], 1, 7.5)
      render('statue', 'statue', [6.45, 1.68, 1], [0, 2.27, 0])
      renderer.dispose()
      return shots
    }, low)
    assert.deepEqual(errors, [])
    assert.notEqual(frames[2].data, frames[3].data)
    for (const { name, triangles, calls, error, data } of frames) {
      assert.equal(error, 0)
      assert.ok(triangles > 100 && triangles < 18000)
      console.log({ low, name, triangles, calls })
      if (process.env.REVIEW) {
        mkdirSync(process.env.REVIEW, { recursive: true })
        writeFileSync(
          process.env.REVIEW + '/' + name + (low ? 'Low' : '') + '.webp',
          Buffer.from(data.split(',')[1], 'base64'),
        )
      }
    }
  }
} finally {
  await browser.close()
  await server.close()
}
