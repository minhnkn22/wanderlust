import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { createServer } from 'vite'
import { chromium } from 'playwright'
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5471 },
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
  const page = await browser.newPage({ viewport: { width: 650, height: 370 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  await page.route('**/fields.html', (r) =>
    r.fulfill({
      contentType: 'text/html',
      body: '<body style="margin:0"><link rel="icon" href="data:,"></body>',
    }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'fields.html')
  await page.evaluate(async () => {
    const { fieldLayer, cropland } = await import('/src/fields.js')
    const { rowsForCell, plots } = await import('/src/cropRows.js')
    const T = await import('/node_modules/three/build/three.module.js')
    const data = plots(cropland)
    const best = [0, 1, 2].map(() => ({ length: 0 }))
    for (const key of Object.keys(data.cells)) {
      const [i, j] = key.split(':').map(Number)
      const lengths = [0, 0, 0]
      rowsForCell(data, i, j, (p, line, a, b) => (lengths[p.kind] += b - a))
      lengths.forEach((length, k) => {
        if (length > best[k].length) best[k] = { i, j, length }
      })
    }
    // Suppress both crops and natural cover on the road and reserved pads.
    // A grass cell in economy gets no additional plants.
    const check = (i, j, distance, clear, low) => {
      const g = new T.Group()
      const weights = new Array(17 * 17 * 2).fill(distance)
      fieldLayer(
        g,
        i,
        j,
        { height: () => 3 },
        16,
        weights,
        () => 3,
        () => clear,
      )
      g.userData.updateFields(i * 160 + 80, j * 160 + 80, low)
      return g.children.length
    }
    const { i, j } = best[0]
    if (check(i, j, 5, true, false) || check(i, j, 50, false, false))
      throw Error('Clearance regression')
    if (check(0, 0, 55, true, true) || !check(0, 0, 55, true, false))
      throw Error('Economy regression')
    const renderer = new T.WebGLRenderer({
      antialias: true,
      preserveDrawingBuffer: true,
    })
    renderer.setSize(650, 370)
    document.body.appendChild(renderer.domElement)
    const camera = new T.PerspectiveCamera(50, 650 / 370, 0.1, 500)
    window.shot = (k, low) => {
      const { i, j } = best[k],
        X = i * 160 + 80,
        Z = j * 160 + 80
      const scene = new T.Scene()
      scene.background = new T.Color(0xb1cfe8)
      const ground = new T.Mesh(
        new T.PlaneGeometry(600, 600),
        new T.MeshLambertMaterial({ color: 0x706440 }),
      )
      ground.rotation.x = -Math.PI / 2
      ground.position.set(X, 3, Z)
      scene.add(ground)
      const sun = new T.DirectionalLight(0xfff5e6, 2.1)
      sun.position.set(1, 1, 0.5)
      scene.add(new T.HemisphereLight(0xd0edff, 0xffbb6a, 1.4), sun)
      const g = new T.Group()
      scene.add(g)
      const weights = new Array(17 * 17 * 2).fill(75)
      fieldLayer(
        g,
        i,
        j,
        { height: () => 3 },
        16,
        weights,
        () => 4,
        () => true,
      )
      g.userData.updateFields(X, Z, low)
      camera.position.set(X + 6, 14, Z + 56)
      camera.lookAt(X, 4, Z)
      renderer.render(scene, camera)
      const near = renderer.info.render.triangles
      const meshes = g.children.length
      g.userData.updateFields(X + 375, Z, low)
      renderer.render(scene, camera)
      const far = renderer.info.render.triangles
      g.userData.updateFields(X, Z, low)
      renderer.render(scene, camera)
      return {
        i,
        j,
        near,
        far,
        meshes,
        again: renderer.info.render.triangles,
        gl: renderer.getContext().getError(),
      }
    }
  })
  await page.waitForLoadState('networkidle')
  for (const [k, name] of ['crop', 'orchard', 'vineyard'].entries()) {
    const a = await page.evaluate((k) => window.shot(k, k === 0), k)
    console.log(name, a)
    assert.ok(a.near > 100 && a.near === a.again && a.far === 2 && a.gl === 0)
    if (process.env.REVIEW)
      await page.screenshot({ path: process.env.REVIEW + '/' + name + '.png' })
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
