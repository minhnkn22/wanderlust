// Focused WebGL check for the offshore rig, separate from the trip camera.
// Usage REVIEW=scratch node lab/cliffLifeView.mjs
import { habitatView } from './habitatView.mjs'
import { mkdirSync } from 'node:fs'
import assert from 'node:assert/strict'
await habitatView(5747, async (page) => {
  await page.evaluate(async () => {
    const [T, { cliffLife }, { cliff: site }, { cliffCoast }, { initialized }] =
      await Promise.all([
        import('/node_modules/.vite/deps/three.js'),
        import('/src/cliffLife.js'),
        import('/src/cliffRoute.js'),
        import('/src/cliffCoast.js'),
        import('/src/crowdDetail.js'),
      ])
    await initialized
    const renderer = new T.WebGLRenderer({
      antialias: true,
      preserveDrawingBuffer: true,
    })
    document.body.appendChild(renderer.domElement)
    renderer.setSize(innerWidth, innerHeight)
    const camera = new T.PerspectiveCamera(
      42,
      innerWidth / innerHeight,
      0.1,
      650,
    )
    const scene = new T.Scene()
    scene.background = new T.Color(0xa4cbca)
    scene.add(new T.HemisphereLight(0xfff2d7, 0x9397bc, 2.4))
    const sun = new T.DirectionalLight(0xffe5c6, 2.8)
    sun.position.set(-2, 5, -6)
    const sea = new T.Mesh(
      new T.PlaneGeometry(3000, 3000),
      new T.MeshStandardMaterial({ color: 0x285962 }),
    )
    sea.position.set(site.points.steamer[0], -0.32, site.points.steamer[1])
    sea.rotation.x = -Math.PI / 2
    scene.add(sun, sea)
    const habitat = new T.Group()
    const coast = cliffCoast(habitat, site, true)
    const rigs = [false, true].map((low) => {
      const root = new T.Group()
      return { root, update: cliffLife(root, site, low) }
    })
    const { cliffPathLife } = await import('/src/cliffPathLife.js')
    window.passers = (low) => {
      const root = new T.Group()
      scene.add(root)
      const update = cliffPathLife(root, site, low)
      let count = 0
      for (let pass = 0; pass < 2; pass++) {
        for (const d of [961, 1314, 1590, 1848, 2435, 2967, 4160]) {
          const { x, z } = site.at(d, -5.8)
          for (let tick = 0; tick < 6; tick++) update(x, z, tick * 0.05, 0.12)
          const shown = root.children.filter((a) => a.visible)
          if (
            !shown.length ||
            shown.some((a) => !Number.isFinite(a.position.y + a.rotation.y))
          )
            throw Error('Missing path visitors')
        }
        if (!pass) count = root.children.length
        else if (root.children.length !== count)
          throw Error('Unbounded path visitor count')
      }
      const { x, z } = site.at(1330, -6.4),
        aim = site.at(1314, -6.15)
      camera.position.set(x, site.profile(1330) + 1.65, z)
      camera.lookAt(aim.x, site.profile(1314) + 1.05, aim.z)
      update(x, z, 1, 0.2)
      renderer.render(scene, camera)
      const { calls, triangles } = renderer.info.render
      update(x, z, 9, 1)
      if (root.children.some((o) => o.visible))
        throw Error('Night path should be empty')
      scene.remove(root)
      return {
        calls,
        triangles,
        count,
        error: renderer.getContext().getError(),
      }
    }
    let prev
    window.capture = (i, t, wide) => {
      if (prev) scene.remove(prev)
      scene.remove(habitat)
      const { root, update } = rigs[i]
      scene.add(root)
      prev = root
      const [x, z] = site.points.steamer
      update(x - 120, z, t, 0)
      const a = root.getObjectByName('Lineup 1').position
      if (wide) {
        camera.position.set(x - 117, 12, z - 21)
        camera.lookAt(x, 0.6, z)
      } else {
        camera.position.set(a.x + 1.7, a.y + 1.32, a.z + 3.5)
        camera.lookAt(a.x, a.y + 0.7, a.z)
      }
      renderer.render(scene, camera)
      const { calls, triangles } = renderer.info.render
      scene.add(habitat)
      coast(x - 120, z, t, 0)
      renderer.render(scene, camera)
      const riderCount = root.children[0].children.length
      const hullCount = root.userData.boats.length
      return {
        calls,
        triangles,
        riderCount,
        hullCount,
        error: renderer.getContext().getError(),
      }
    }
  })
  if (process.env.REVIEW) mkdirSync(process.env.REVIEW, { recursive: true })
  for (const low of [false, true]) {
    const r = await page.evaluate((o) => window.passers(o), low)
    assert.equal(r.error, 0)
    assert.ok(
      r.count <= 6 && r.calls > 0 && r.calls < 100 && r.triangles < 200000,
    )
    console.log('Path', low, r)
    if (process.env.REVIEW)
      await page.screenshot({
        path: process.env.REVIEW + '/path-' + low + '.png',
      })
  }
  for (const [label, i, t, wide] of [
    ['surf', 0, 15, false],
    ['paddle', 0, 33, false],
    ['break', 0, 15, true],
    ['small', 1, 15, true],
  ]) {
    const r = await page.evaluate(
      (args) => window.capture(...args),
      [i, t, wide],
    )
    assert.equal(r.error, 0)
    assert.equal(r.riderCount, i ? 2 : 4)
    assert.ok(r.hullCount >= 1 && r.hullCount <= 2)
    assert.ok(r.calls > 0 && r.calls < 21)
    assert.ok(r.triangles < 46000)
    console.log(label, r)
    if (process.env.REVIEW)
      await page.screenshot({ path: process.env.REVIEW + '/' + label + '.png' })
  }
})
