// Render the isolated landmark at both budgets for comparing profiles before
// placing it. REVIEW=/... to retain frames. Run from project root with Node 24.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'

import { bay } from '../src/bayRoute.js'
import {
  rowPlan,
  pinosPlan,
  bayBlocked,
  bayFrames,
} from '../src/bayFootprint.js'
import { worldAt } from '../src/boarding.js'
let checks = 0
for (const site of [
  bay,
  { points: { aquarium: [-77, 408], light: [31.46, -670] } },
]) {
  const { row, light } = bayFrames(site)
  function solid(frame, u, v, r = 0.31) {
    const { x, z } = worldAt(frame, u, v)
    checks++
    return bayBlocked(site, x, z, r)
  }
  for (const [plan, frame] of [
    [rowPlan, row],
    [pinosPlan, light],
  ]) {
    for (const [l, a, r, b] of Object.values(plan)) {
      assert.ok(l < r && a < b)
      assert.ok(solid(frame, (l + r) / 2, (a + b) / 2))
      for (const u of [l + 0.05, r - 0.05])
        for (const v of [a + 0.05, b - 0.05]) {
          assert.ok(solid(frame, u, v, 0))
        }
    }
  }
  for (let z = -248; z < 45; z += 0.12) assert.ok(!solid(row, 0, z, 2.1))
  for (let z = 5.2; z < 22; z += 0.1) assert.ok(!solid(light, -4, z))
}
for (let d = 5680; d < 6212; d += 0.18)
  for (const u of [-7.24, -4, 0, 4, 8.62]) {
    const p = bay.at(d, u)
    assert.ok(
      !bayBlocked(bay, p.x, p.z, 0.33),
      'Blocked sidewalk or street ' + [d, u],
    )
    checks++
  }
assert.ok(!bayBlocked(bay, -1897, -6560, 0.47))
assert.ok(!bayBlocked(bay, 930.04, -4868.94, 0.47))
console.log({ checks })
if (process.env.CONTACTS_ONLY) process.exit(0)
const server = await createServer({
  server: { host: '127.0.0.1', port: 5784, hmr: false },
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
  await page.route('**/bay-test', (route) =>
    route.fulfill({ contentType: 'text/html', body: '<!doctype html>' }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'bay-test')
  for (const low of [false, true]) {
    const frames = await page.evaluate(async (low) => {
      const T = await import('/node_modules/three/build/three.module.js')

      const [{ bay }, { bayLandmarks }, { bayFrames }, { nighttime }] =
        await Promise.all([
          import('/src/bayRoute.js'),
          import('/src/bayLandmarks.js'),
          import('/src/bayFootprint.js'),
          import('/src/environment.js'),
        ])
      const frames = bayFrames(bay)
      const terrainHeight = bay.terrainHeight
      const scene = new T.Scene()
      scene.background = new T.Color(0x89b5da)
      const root = new T.Group()
      scene.add(root)
      const update = bayLandmarks(root, bay, low)
      const renderer = new T.WebGLRenderer({ antialias: true })
      renderer.setSize(1000, 640)
      renderer.shadowMap.enabled = true
      const camera = new T.PerspectiveCamera(55, 1000 / 640, 0.05, 460)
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
        new T.PlaneGeometry(620, 620, 45, 45),
        new T.MeshStandardMaterial({ color: 0x888681 }),
      )
      ground.rotation.x = -Math.PI * 0.5
      ground.receiveShadow = true
      scene.add(ground)
      const beacon = root.getObjectByProperty('isSprite', true)

      const updateSignal = (time, night) =>
        update(frames.light.x, frames.light.z, time, night)
      updateSignal(1, 1)
      if (!beacon.visible) throw Error('No four-second signal')
      updateSignal(3.5, 1)
      if (beacon.visible) throw Error('Lantern stayed on during eclipse')
      updateSignal(1, 0)
      if (beacon.visible) throw Error('Lantern visible by day')
      const shots = []
      function render(name, point, eye, aim, night = 0, time = 1) {
        const { x, z, angle } = frames[point]
        const c = Math.cos(angle),
          s = Math.sin(angle)
        const y = terrainHeight(
          x + c * eye[0] + s * eye[2],
          z - s * eye[0] + c * eye[2],
        )
        const pt = ([u, v, b]) =>
          new T.Vector3(x + c * u + s * b, v + y, z - s * u + c * b)
        nighttime.value = night
        ground.position.copy(pt([eye[0], 0, eye[2]]))
        sun.target.position.copy(pt(aim))
        sun.position.copy(pt([eye[0] + 8, 23, eye[2] + 12]))
        sun.intensity = night ? 0.12 : 2.35
        sky.intensity = night ? 0.17 : 1.48
        scene.background.set(night ? 0x182c40 : 0xa4cbee)
        camera.position.copy(pt(eye))
        camera.lookAt(pt(aim))
        update(camera.position.x, camera.position.z, time, night)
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

      render('station', 'light', [-13, 1.67, 16], [0, 5.5, 0])
      render('entry', 'light', [-4, 1.67, 12], [0, 2.3, 4])
      render('lit', 'light', [-13, 1.67, 16], [0, 5.5, 0], 1, 1)
      render('eclipse', 'light', [-13, 1.67, 16], [0, 5.5, 0], 1, 3.5)
      render('company', 'row', [0.9, 2, 31], [0, 4, 0])
      render('works', 'row', [7.7, 1.67, 22], [-9, 5, 1])
      render('hotel', 'row', [1, 2, -44], [0, 4, -74])
      render('aquarium', 'row', [-3, 1.62, -218], [0, 9, -253])
      render('atrium', 'row', [-20, 1.62, -241], [-1, 5, -253])
      render('harbour', 'row', [110, 3, -160], [0, 3, -246])
      render('after-dark', 'row', [0.9, 1.75, 35], [0, 4, 0], 1)
      renderer.dispose()
      return shots
    }, low)
    assert.deepEqual(errors, [])
    assert.notEqual(frames[2].data, frames[3].data)
    for (const { name, triangles, calls, error, data } of frames) {
      assert.equal(error, 0)
      assert.ok(triangles > 100 && triangles < (low ? 34000 : 48000))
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
