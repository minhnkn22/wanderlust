import { createServer } from 'vite'
import { chromium } from 'playwright'
import assert from 'node:assert/strict'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
const dir = process.env.REVIEW
if (dir) mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { host: '127.0.0.1', port: 5774, hmr: false },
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
    console.log(e.message)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') {
      errors.push(m.text())
      console.log(m.text())
    }
  })
  await page.route('**/arch.html', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<link rel="icon" href="data:,"><body></body>',
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'arch.html')
  await page.evaluate(async () => {
    const [{ viaduct }, { ridge }, T, { default: region }] = await Promise.all([
      import('/src/viaduct.js'),
      import('/src/highland.js'),
      import('/node_modules/three/build/three.module.js'),
      import('/src/builder/passage.json'),
    ])
    const r = new T.WebGLRenderer({
      antialias: true,
      preserveDrawingBuffer: true,
    })
    r.setSize(830, 438)
    document.body.appendChild(r.domElement)
    window.inspectArch = (k, far, close) => {
      const { center, span, rise } = region.arches[k]
      const along = (s) => ({ x: 0, z: center - s, angle: 0 })
      const root = new T.Group()
      const lod = viaduct(root, center - 1, center + 1, along)
      lod(center + (far ? 580 : 0), false)
      const scene = new T.Scene()
      scene.background = new T.Color(0x7b98ac)
      scene.add(root)
      root.position.y = -ridge.height(center)
      scene.add(new T.HemisphereLight(0xddeeff, 0xe2cca1, 1.7))
      const sun = new T.DirectionalLight(0xffecd8, 2.1)
      sun.position.set(-10, 12, -8)
      scene.add(sun)
      const camera = new T.PerspectiveCamera(40, 830 / 438, 0.1, 540)
      camera.position.set(-span, 6, -span * 0.61)
      camera.lookAt(0, -rise * 0.51, 0)
      if (close) {
        camera.position.set(-8, 1.75, span * 0.5 - 8.4)
        camera.lookAt(-4.7, -0.41, span * 0.5 - 2.5)
      }
      r.render(scene, camera)
      const out = {
        calls: r.info.render.calls,
        triangles: r.info.render.triangles,
        error: r.getContext().getError(),
        image: r.domElement.toDataURL('image/webp', 0.94),
      }
      root.traverse((n) => n.geometry?.dispose())
      return out
    }
  })
  await page.waitForTimeout(400)
  for (const [k, name] of [
    [0, 'bixby'],
    [1, 'rocky'],
  ]) {
    for (const view of ['side', 'rail', 'far']) {
      const { image, ...stats } = await page.evaluate(
        ([k, view]) => window.inspectArch(k, view === 'far', view === 'rail'),
        [k, view],
      )
      console.log(name, view, stats)
      assert.deepEqual(errors, [])
      assert.equal(stats.error, 0)
      assert.equal(stats.calls, 1)
      if (dir)
        writeFileSync(
          dir + '/' + name + '-' + view + '.webp',
          Buffer.from(image.split(',')[1], 'base64'),
        )
    }
  }
} finally {
  await browser.close()
  await server.close()
}
