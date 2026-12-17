import { chromium } from 'playwright'
import { createServer } from 'vite'
import assert from 'node:assert/strict'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
const dest = process.env.REVIEW || '/tmp/wanderlust-pier'
mkdirSync(dest, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5508, hmr: false },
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
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e.message)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.error(m.text())
    }
  })
  await page.route('**/fixture', (r) =>
    r.fulfill({
      body: '<html><link rel="icon" href="data:,"></html>',
      contentType: 'text/html',
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'fixture')
  const frames = await page.evaluate(async () => {
    const T = await import('/node_modules/three/build/three.module.js')
    const { pier, pierPoint, onPier, byCafe, byStand, promenade } =
      await import('/src/pier.js')
    const { nighttime } = await import('/src/environment.js')
    const renderer = new T.WebGLRenderer({
      antialias: true,
      preserveDrawingBuffer: true,
    })
    renderer.setSize(960, 540)
    const out = []
    const scene = new T.Scene()
    const fog = new T.Color(0xafd1e6)
    scene.fog = new T.FogExp2(fog, 0.004)
    scene.background = fog
    const ambient = new T.HemisphereLight(0xfff9f8, 0xddc7ad, 1.29)
    scene.add(ambient)
    const sun = new T.DirectionalLight(0xffedd0, 2.1)
    sun.position.set(20, 30, -28)
    scene.add(sun, sun.target)
    renderer.shadowMap.enabled = true
    renderer.shadowMap.type = T.PCFShadowMap
    sun.castShadow = true
    sun.shadow.mapSize.set(1024, 1024)
    Object.assign(sun.shadow.camera, {
      left: -24,
      right: 24,
      top: 24,
      bottom: -24,
      near: 1,
      far: 96,
    })
    sun.shadow.normalBias = 0.02
    const camera = new T.PerspectiveCamera(48, 960 / 540, 0.15, 350)
    const root = new T.Group()
    pier(root)
    const group = root.children[0]
    group.rotation.set(0, 0, 0)
    group.position.set(0, 0, 0)
    scene.add(group)
    const ocean = new T.Mesh(
      new T.PlaneGeometry(750, 750),
      new T.MeshBasicMaterial({ color: 0x467f99 }),
    )
    ocean.rotation.x = -Math.PI / 2
    ocean.position.y = -5
    scene.add(ocean)
    const load = []
    scene.traverse((o) => {
      const img = o.material?.map?.image
      if (img?.decode) load.push(img.decode())
    })
    await Promise.all(load)
    function check(x, z, expected = true, r = 0.27) {
      const q = pierPoint(x, z)
      if (onPier(q.x, q.z, r) !== expected)
        throw Error('Bad contact ' + [x, z, r])
    }
    for (let z = -6; z < 221.55; z += 0.1) check(0, z)
    for (let i = 1; i < promenade.length; i++) {
      const a = promenade[i - 1],
        b = promenade[i]
      for (let j = 0; j <= 100; j++) {
        const t = j / 100
        if (!onPier(a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t, 0.27))
          throw Error('Blocked walk ' + i)
      }
    }
    check(0, -2, false, 1.09)
    check(-3, 196)
    check(2.75, 196)
    if (!byCafe(pierPoint(-3, 196)) || !byStand(pierPoint(2.75, 196)))
      throw Error('Service aisle blocked')
    const views = {
      entry: [0, 1.69, -18, 0, 2.42, 2],
      pier: [0, 1.69, 32, 0, 2.2, 10],
      towers: [0, 1.69, 158, 0, 3.9, 195],
      facade: [-1, 1.69, 178, -9, 3.63, 191],
      store: [0, 1.69, -7, 7, 1.62, 2],
      night: [0, 1.69, -18, 0, 2.42, 2],
    }
    for (const [name, [x, y, z, tx, ty, tz]] of Object.entries(views)) {
      const n = name === 'night'
      nighttime.value = n ? 1 : 0
      ambient.intensity = n ? 0.28 : 1.29
      sun.intensity = n ? 0.09 : 2.1
      if (n) fog.set(0x243043)
      sun.target.position.set(0, 0, tz)
      sun.position.set(-19, 23, tz - 17)
      root.userData.pier(1, pierPoint(x, z), 0.02, null, new T.PointLight())
      camera.position.set(x, y, z)
      camera.lookAt(tx, ty, tz)
      renderer.render(scene, camera)
      out.push({
        name,
        uri: renderer.domElement.toDataURL('image/jpeg', 0.925),
        err: renderer.getContext().getError(),
        calls: renderer.info.render.calls,
        tris: renderer.info.render.triangles,
      })
    }
    return out
  })
  const report = {}
  for (let { name, uri, ...info } of frames) {
    console.log(name, info)
    assert.equal(info.err, 0)
    report[name] = info
    writeFileSync(
      dest + '/' + name + '.jpg',
      Buffer.from(uri.split(',')[1], 'base64'),
    )
  }
  writeFileSync(dest + '/metrics.json', JSON.stringify(report, null, 2))
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
