import assert from 'node:assert/strict'
import { existsSync, mkdirSync } from 'node:fs'
import { Group, MeshLambertMaterial } from 'three'
import { ridge } from '../src/highland.js'
import { elevation, streetTrim, gable } from '../src/facades.js'
import { WallBatch } from '../src/wallBatch.js'
import pack from '../src/builder/facades.json' with { type: 'json' }
import passage from '../src/builder/passage.json' with { type: 'json' }
import photos from '../src/builder/pacificPhotos.json' with { type: 'json' }
import california from '../src/builder/regions/california.json' with { type: 'json' }

assert.equal(pack.version, 1)
for (const id in pack.chapters) assert.ok(photos[id]?.file)
for (const [, , land, id] of passage.chapters)
  assert.ok(pack.chapters[id] || pack.land[land])
for (const style of Object.values(california.styles))
  assert.ok(pack.district[style.facade])
for (const family of [
  ...Object.values(pack.chapters),
  ...Object.values(pack.land),
  ...Object.values(pack.district),
  'steel',
]) {
  const f = pack.families[family]
  assert.ok(f.pitch >= 2.5 && f.pitch <= 6)
  for (const options of [f.walls, f.caps, f.awnings]) {
    assert.ok(options.length)
    for (const c of options) assert.match(c, /^#[0-9a-f]{6}$/)
  }
}
const material = new MeshLambertMaterial()
const cases = Object.keys(pack.families)
const moved = structuredClone(pack)
moved.district = {
  ...moved.district,
  ...Object.fromEntries(cases.map((family, i) => ['elsewhere' + i, family])),
}
const outputs = new Map()
for (const angle of [0, 0.77, -1.2]) {
  for (const family of [...cases].reverse()) {
    const i = cases.indexOf(family)
    const finish = elevation(36 + i, -310, { district: 'elsewhere' + i }, moved)
    assert.equal(finish.family, family)
    const shell = new WallBatch()
    const point = (u, v, d) => [
      51 + u * 18 * Math.cos(angle) + d * Math.sin(angle),
      v,
      -150 + u * 18 * Math.sin(angle) - d * Math.cos(angle),
    ]
    shell.wall(
      point(0, 0, 0),
      point(0, 10, 0),
      point(1, 10, 0),
      point(1, 0, 0),
      finish,
      6,
      3,
      0,
    )
    streetTrim(shell, point, 18, 10, 3, finish)
    assert.ok(shell.p.every(Number.isFinite))
    for (let j = 19; j < shell.p.length; j += 3) assert.ok(shell.p[j] > 2.13)
    assert.ok(shell.p.length / 9 <= 75)
    const group = new Group()
    const geo = shell.mesh(group, material).geometry
    const { position, elevation: uv } = geo.attributes
    assert.equal(group.children.length, 1)
    assert.equal(position.count, uv.count)
    assert.ok(uv.getZ(0) > 0)
    if (outputs.has(family)) assert.deepEqual(uv.array, outputs.get(family))
    else outputs.set(family, uv.array)
  }
}
let fitted = 0
for (const [, x, z, h, ring] of ridge.buildings) {
  const roof = new WallBatch()
  const top = ring.map(([u, v]) => [u, h, v])
  if (gable(roof, top, elevation(x, z, { land: 'wood' }))) {
    assert.equal(roof.p.length / 9, 6)
    assert.equal(ring.length, 4)
    assert.ok(roof.p.every(Number.isFinite))
    for (let j = 1; j < roof.p.length; j += 3)
      assert.ok(roof.p[j] >= h && roof.p[j] <= h + 2.281)
    fitted++
  } else assert.equal(roof.p.length, 0)
}
assert.ok(fitted > 0 && fitted < ridge.buildings.length)
console.log(
  'Pitched cap candidates among survey rings',
  fitted,
  '/',
  ridge.buildings.length,
)
console.log(
  'Wall styles, layout and mixed batch invariants passed.',
  Object.fromEntries(
    [...outputs].map(([family, a]) => [family, a.length / 12]),
  ),
)
if (process.env.REVIEW) await review()

async function review() {
  const { chromium } = await import('playwright')
  const { createServer } = await import('vite')
  const server = await createServer({
    server: { hmr: false, host: '127.0.0.1', port: 5862 },
    logLevel: 'error',
    plugins: [
      {
        name: 'facade-lab',
        enforce: 'pre',
        transform(source, id) {
          if (id.endsWith('/src/architecture.js'))
            return source + '\nexport {frontage}\n'
        },
      },
    ],
  })
  await server.listen()
  const browser = await chromium.launch({
    executablePath:
      process.env.CHROMIUM_PATH ||
      (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
    args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
  })
  try {
    const page = await browser.newPage({
      viewport: { width: 1120, height: 560 },
    })
    const errors = []
    page.on('pageerror', (e) => errors.push(e.stack))
    page.on('console', (m) => {
      if (m.type() === 'error') errors.push(m.text())
    })
    await page.route('**/lab-entry', (route) =>
      route.fulfill({
        contentType: 'text/html',
        body: '<body style="margin:0"><link rel="icon" href="data:,">',
      }),
    )
    await page.goto(server.resolvedUrls.local[0] + 'lab-entry')
    await page.evaluate(async () => {
      const { Batch, rand } = await import('/src/geometry.js')
      const { WallBatch } = await import('/src/wallBatch.js')
      const { elevation } = await import('/src/facades.js')
      const { buildings, nighttime } = await import('/src/environment.js')
      const { frontage } = await import('/src/architecture.js')
      const { furnishBays } = await import('/src/glazing.js')
      const { addBuilding } = await import('/src/district.js')
      const T = await import('/node_modules/three/build/three.module.js')
      const renderer = new T.WebGLRenderer({
        antialias: true,
        preserveDrawingBuffer: true,
      })
      renderer.setSize(1120, 560)
      renderer.shadowMap.enabled = true
      document.body.append(renderer.domElement)
      window.renderView = (id, night) => {
        const scene = new T.Scene(),
          camera = new T.PerspectiveCamera(41, 2, 0.1, 800)
        camera.position.set(-12, 4.8, 28)
        camera.lookAt(0, 4.6, 0)
        scene.background = new T.Color(night ? 0x1c2c48 : 0xa4cae0)
        const sun = new T.DirectionalLight(0xffedce, night ? 0.08 : 2.7)
        sun.position.set(26, 38, 25)
        sun.castShadow = true
        Object.assign(sun.shadow.camera, {
          left: -38,
          right: 38,
          bottom: -38,
          top: 38,
          far: 110,
        })
        sun.shadow.camera.updateProjectionMatrix()
        sun.shadow.mapSize.set(1536, 1536)
        sun.shadow.normalBias = 0.045
        scene.add(
          sun,
          new T.HemisphereLight(0xe7f1ff, 0xc2a99e, night ? 0.19 : 1.52),
        )
        nighttime.value = night ? 1 : 0
        const g = new Batch(),
          s = new WallBatch(furnishBays),
          ground = new Batch()
        ground.box(0, -0.1, 0, 180, 0.2, 140, 0x9d9a8e)
        ground.box(0, 0.03, 0, 180, 0.1, 16, 0xc2beb3)
        ground.mesh(scene)
        for (const x of [-16, 0, 16]) {
          const opts = { x, y: 0.08, z: 0, w: 15, d: 10, angle: 0, h: 10.1 }
          const k = x / 16 + 1
          if (id === 'district') {
            const poly = [x - 7, -5, x - 7, 5, x + 7, 5, x + 7, -5, x - 7, -5]
            const district = ['balcony', 'bay', 'pergola'][k]
            addBuilding(
              s,
              poly,
              10.1,
              rand(508 + k),
              3,
              g,
              null,
              elevation(x, 0, { district }),
            )
          } else {
            const type = ['barbara', 'cruz', 'lompoc'][k]
            if (k === 2) opts.h = 5.6
            frontage(s, opts, [0, null, 'urban', type], k !== 2, k === 2, true)
          }
        }
        const geo = s.mesh(scene, buildings).geometry
        g.mesh(scene, buildings)
        renderer.render(scene, camera)
        return {
          tris: geo.attributes.position.count / 3,
          bytes: Object.values(geo.attributes).reduce(
            (sum, a) => sum + a.array.byteLength,
            0,
          ),
          error: renderer.getContext().getError(),
        }
      }
    })
    mkdirSync(process.env.REVIEW, { recursive: true })
    for (const name of ['district', 'road', 'night']) {
      const res = await page.evaluate(
        (name) =>
          window.renderView(
            name === 'night' ? 'district' : name,
            name === 'night',
          ),
        name,
      )
      console.log(name, res)
      await page.screenshot({
        path: process.env.REVIEW + '/' + name + '.jpg',
        quality: 89,
      })
      assert.equal(res.error, 0)
    }
    assert.deepEqual(errors, [])
  } finally {
    await browser.close()
    await server.close()
  }
}
