import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const output = process.env.VEHICLE_LAB || 'lab/vehicles/review'
mkdirSync(output, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5434, hmr: false },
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
  const page = await browser.newPage({ viewport: { width: 1080, height: 630 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(String(e)))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.route('**/vehicle-lab', (route) =>
    route.fulfill({
      contentType: 'text/html',
      body: '<!DOCTYPE html><style>body{margin:0}</style><link rel="icon" href="data:,">',
    }),
  )
  await page.goto(
    'http://127.0.0.1:' + server.httpServer.address().port + '/vehicle-lab',
  )
  const result = await page.evaluate(async () => {
    const T = await import('/node_modules/three/build/three.module.js')
    const { car } = await import('/src/cars.js')
    const { RoomEnvironment } =
      await import('/node_modules/three/examples/jsm/environments/RoomEnvironment.js')
    const vehicle = car(3),
      scene = new T.Scene(),
      camera = new T.PerspectiveCamera(37, 1080 / 630, 0.02, 100)
    const render = new T.WebGLRenderer({
      antialias: true,
      preserveDrawingBuffer: true,
    })
    render.setSize(1080, 630)
    document.body.appendChild(render.domElement)
    scene.add(vehicle.root)
    scene.background = new T.Color(0xc6cfdb)
    scene.environment = new T.PMREMGenerator(render).fromScene(
      new RoomEnvironment(),
      0.04,
    ).texture
    scene.environmentIntensity = 0.78
    const light = new T.DirectionalLight(0xffe3ce, 2.2)
    light.position.set(-6, 5, -2)
    scene.add(light)
    const floor = new T.Mesh(
      new T.PlaneGeometry(50, 50),
      new T.MeshStandardMaterial({ color: 0x979ca1 }),
    )
    floor.rotation.x = -Math.PI / 2
    scene.add(floor)
    const { chargingLead } = await import('/src/charger.js')
    const lead = chargingLead(scene, () => ({ x: -14.9, z: -1.6, angle: 0 }))
    const data = []
    const shots = {
      side: [
        [-5.6, 1.75, 1.7],
        [0, 0.9, 0],
      ],
      boarding: [
        [-3.7, 1.9, 1.87],
        [-0.68, 0.86, -0.13],
      ],
      rain: [
        [-3.03, 1.87, -4.2],
        [0, 1, -0.84],
      ],
      charging: [
        [-2.94, 1.46, 3.46],
        [-0.66, 0.96, 1.8],
      ],
      reverse: [
        [1.89, 1.24, 5.81],
        [0, 0.92, 1.43],
      ],
    }
    for (const [key, [eye, target]] of Object.entries(shots)) {
      const state = {
        tanks: [0, 0, 0, 46],
        rain: key === 'rain' ? 1 : 0,
        driveGear: key === 'reverse' ? 'R' : 'P',
        charging: key === 'charging' ? {} : null,
        bladeAngle: key === 'rain' ? 1.17 : 0.054,
      }
      for (let i = 0; i < 55; i++)
        vehicle.update(false, key === 'reverse' ? -0.73 : 0, 0, state, 0.02)
      vehicle.doors(
        key === 'boarding' ? -1 : 0,
        key === 'boarding' ? 1 : 0,
        key === 'boarding' ? 0.5 : 0,
      )
      lead(state.charging, { x: 0, z: 0, angle: 0, s: 1044 }, vehicle)
      if (key === 'charging' && !vehicle.root.userData.port?.coupled)
        throw Error('coupling failed')
      camera.position.set(...eye)
      camera.lookAt(...target)
      render.render(scene, camera)
      const { calls, triangles } = render.info.render
      data.push({
        key,
        calls,
        triangles,
        frame: render.domElement.toDataURL('image/jpeg', 0.93).split(',')[1],
      })
    }
    window.vehicle = vehicle
    return data
  })
  for (const entry of result) {
    writeFileSync(
      output + '/' + entry.key + '.jpg',
      Buffer.from(entry.frame, 'base64'),
    )
    delete entry.frame
  }
  console.table(result)
  writeFileSync(output + '/render.json', JSON.stringify(result, null, 2) + '\n')
  assert.deepEqual(errors, [])
  const bounds = await page.evaluate(async () => {
    const T = await import('/node_modules/three/build/three.module.js')
    const v = window.vehicle
    v.doors()
    const dimension = new T.Box3().makeEmpty()
    v.root.updateMatrixWorld()
    v.root.traverseVisible((mesh) => {
      if (
        !mesh.isMesh ||
        mesh.isInstancedMesh ||
        mesh.material?.depthWrite === false
      )
        return
      mesh.geometry.computeBoundingBox()
      dimension.union(
        mesh.geometry.boundingBox.clone().applyMatrix4(mesh.matrixWorld),
      )
    })
    return [dimension.min.toArray(), dimension.max.toArray()]
  })
  console.log('Closed vehicle bounds', bounds)
  assert(Math.abs(bounds[1][2] - bounds[0][2] - 4.796) < 0.025)
  assert(Math.abs(bounds[1][0] - bounds[0][0] - 2.129) < 0.016)
  assert(Math.abs(bounds[1][1] - 1.611) < 0.015)
  if (process.env.EXPORT_GLB) {
    const encoded = await page.evaluate(async () => {
      const { GLTFExporter } =
        await import('/node_modules/three/examples/jsm/exporters/GLTFExporter.js')
      const vehicle = window.vehicle
      vehicle.update(false, 0, 0, { tanks: [0, 0, 0, 92], driveGear: 'P' }, 1)
      const root = vehicle.root.clone()
      const shadows = []
      root.traverse((m) => {
        if (m.isMesh && m.material?.depthWrite === false) shadows.push(m)
      })
      for (const m of shadows) m.removeFromParent()
      const bytes = new Uint8Array(
        await new GLTFExporter().parseAsync(root, {
          binary: true,
          onlyVisible: false,
        }),
      )
      const chunks = []
      for (let i = 0; i < bytes.length; i += 32766)
        chunks.push(btoa(String.fromCharCode(...bytes.subarray(i, i + 32766))))
      return chunks.join('')
    })
    writeFileSync(process.env.EXPORT_GLB, Buffer.from(encoded, 'base64'))
  }
} finally {
  await browser.close()
  await server.close()
}
