import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { coverWeights } from '../src/terrainRelief.js'
for (const [id, expected] of [
  [1, [0, 1, 0]],
  [4, [1, 0, 0]],
  [5, [0, -1, 0]],
  [7, [0, 0, 1]],
  [9, [0, 0, -1]],
  [10, [0, 1, 0]],
  [0, [0, 0, 0]],
]) {
  const out = []
  coverWeights(out, 0.8, id)
  assert.deepEqual(out, [0.8, ...expected])
}
const output = process.env.TERRAIN_LAB || 'lab/ground/review'
mkdirSync(output, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5464, hmr: false },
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
  const p = await browser.newPage()
  const errors = []
  p.on('pageerror', (err) => errors.push(err.message))
  p.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await p.route('**/terrain', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<link rel="icon" href="data:,">',
    }),
  )
  await p.goto(
    'http://127.0.0.1:' + server.httpServer.address().port + '/terrain',
  )
  const result = await p.evaluate(async () => {
    const T = await import('/node_modules/three/build/three.module.js')
    const { landscape, shoreSun } = await import('/src/environment.js')
    const { wet } = await import('/src/weather.js')
    const { surveyGrid } = await import('/src/mileGround.js')
    const { terrainTile } = await import('/src/terrain.js')
    const rig = new T.WebGLRenderer({ preserveDrawingBuffer: true })
    rig.setSize(800, 440)
    const scene = new T.Scene()
    scene.background = new T.Color(0xcaddf3)
    scene.fog = new T.FogExp2(0xd3e5f8, 0.004)
    const camera = new T.PerspectiveCamera(52, 800 / 440, 0.02, 1024)
    const sun = new T.DirectionalLight(0xffe2c4, 2.06)
    shoreSun.set(0.94, 0.58, 0.18).normalize()
    sun.position.copy(shoreSun)
    scene.add(sun, new T.HemisphereLight(0xe4edf9, 0xcba681, 1.25))
    function sampleLight() {
      const gl = rig.getContext()
      const pixels = new Uint8Array(420 * 158 * 4)
      gl.readPixels(152, 20, 420, 158, gl.RGBA, gl.UNSIGNED_BYTE, pixels)
      let sum = 0,
        square = 0
      for (let i = 1; i < pixels.length; i += 4) {
        sum += pixels[i]
        square += pixels[i] ** 2
      }
      const mean = (sum * 4) / pixels.length
      return {
        light: mean,
        contrast: Math.sqrt((square * 4) / pixels.length - mean * mean),
      }
    }
    const out = []
    const data = (await import('/src/data/coastal.json')).default
    const candidate = data.cells.find(
      ([x, z]) =>
        x < -452 &&
        z < -284 &&
        [1, 2, 3].includes(surveyGrid.cover(x * 640 + 80, z * 640 + 60)),
    )
    for (const [name, ox, oz, type] of [
      ['bluff', 0, 0, 0],
      ['shore', -15840, -2800, 1],
      ['survey', candidate[0] * 640, candidate[1] * 640, 2],
    ]) {
      const xyz = [],
        maps = [],
        weights = [],
        coast = [],
        uv = [],
        n = 40
      const g = new T.BufferGeometry()
      const tileUV = surveyGrid.frame(ox, oz)
      for (let i = 0; i <= n; i++)
        for (let j = 0; j <= n; j++) {
          const x = i * 4,
            z = j * 4
          const wave =
            Math.sin(x * 0.16) + Math.sin(x * 0.41 + z * 0.035) * 0.91
          const y =
            type === 1
              ? -2.4 +
                Math.max(0, z - 48) * 0.041 +
                Math.cos(x * 0.38 + z * 0.31) * 0.13
              : Math.max(0, 97 - z + wave * 1.7) *
                (0.71 + 0.24 * Math.cos(x * 0.096)) *
                (0.96 + 0.14 * Math.cos(z * 0.16))
          xyz.push(x + ox, y, z + oz)
          weights.push(
            type === 1 ? -50 : z - 134 < 0 ? 134 - z : 0,
            type === 1 ? 1 : 0,
          )
          maps.push(
            type === 2 ? 1 : 0,
            0,
            type === 2 ? 0.49 : 0,
            type === 1 ? 1 : 0,
          )
          coast.push(150, 32, 0)
          uv.push(
            type === 2 ? tileUV[0] + x * tileUV[2] : 0,
            type === 2 ? tileUV[1] + z * tileUV[3] : 0,
          )
        }
      const tile = terrainTile(ox, oz, n, xyz, weights, [])
      g.setAttribute('position', new T.BufferAttribute(tile.points, 3))
      g.setAttribute('region', new T.Float32BufferAttribute(weights, 2))
      g.setAttribute('mapping', new T.Float32BufferAttribute(maps, 4))
      g.setAttribute('park', new T.Float32BufferAttribute(coast, 3))
      g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
      g.setIndex(tile.index)
      g.computeVertexNormals()
      const m = new T.Mesh(g, landscape)
      scene.add(m)
      if (type === 1) {
        camera.position.set(ox + 71, 1.45, oz + 102)
        camera.lookAt(ox + 75, -1.5, oz + 95)
      } else {
        camera.position.set(ox + 54, 3.3, oz + 125)
        camera.lookAt(ox + 76, 10.5, oz + 86)
      }
      rig.render(scene, camera)
      for (let j = 0; j < 2; j++)
        await new Promise((r) => requestAnimationFrame(r))
      rig.render(scene, camera)
      const { calls, triangles } = rig.info.render
      const { light, contrast } = sampleLight()
      const frame = rig.domElement.toDataURL('image/jpeg', 0.96).split(',')[1]
      wet.value = 1
      rig.render(scene, camera)
      const rainLight = sampleLight().light
      wet.value = 0
      out.push({
        name,
        calls,
        triangles,
        ox,
        oz,
        light,
        contrast,
        rainLight,
        frame,
      })
      scene.remove(m)
    }
    return out
  })
  assert.deepEqual(errors, [])
  for (const item of result) {
    assert.equal(item.calls, 1)
    assert.equal(item.triangles, 3200)
    assert(item.contrast > 2 && item.light > 20 && item.light < 230)
    assert(item.rainLight < item.light - 2)
    writeFileSync(
      output + '/' + item.name + '.jpg',
      Buffer.from(item.frame, 'base64'),
    )
    delete item.frame
  }
  console.table(result)
} finally {
  await browser.close()
  await server.close()
}
