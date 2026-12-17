import { habitatView } from './habitatView.mjs'
import { mkdirSync } from 'node:fs'
import assert from 'node:assert/strict'
if (process.env.REVIEW) mkdirSync(process.env.REVIEW, { recursive: true })

await habitatView(5754, async (page) => {
  await page.evaluate(async () => {
    const { acoustics } = await import('/src/acoustics.js')
    window.listen = async ([side, closed, hour, lap, room]) => {
      const ctx = new OfflineAudioContext(2, 32000, 16000)
      const noise = ctx.createBuffer(1, 48000, 16000)
      const input = noise.getChannelData(0)
      for (let i = 0; i < input.length; i++) input[i] = Math.sin(i * i * 0.02)
      const f = acoustics(ctx, ctx.destination, noise)
      f.tick(
        0.01,
        {
          seaPan: side,
          surf: { calls: 1, lapping: lap, fizz: 0.72, crash: 0.45 },
          room,
          hour,
        },
        !closed,
        closed,
      )
      const out = await ctx.startRendering()
      return [0, 1].map((i) =>
        out.getChannelData(i).reduce((sum, y) => sum + y * y, 0),
      )
    }
    const [T, { bayLife }, { bay: site }, { initialized }, { inlet }] =
      await Promise.all([
        import('/node_modules/.vite/deps/three.js'),
        import('/src/bayLife.js'),
        import('/src/bayRoute.js'),
        import('/src/crowdDetail.js'),
        import('/src/bayMotion.js'),
      ])
    await initialized
    const render = new T.WebGLRenderer({
      antialias: true,
      preserveDrawingBuffer: true,
    })
    document.body.appendChild(render.domElement)
    render.setSize(innerWidth, innerHeight)
    const camera = new T.PerspectiveCamera(
      43,
      innerWidth / innerHeight,
      0.05,
      1100,
    )
    const scene = new T.Scene(),
      sun = new T.DirectionalLight(0xffefdc, 2.9)
    scene.background = new T.Color(0xb8d9e9)
    sun.position.set(-3, 7, -4)
    const sea = new T.Mesh(
      new T.PlaneGeometry(1800, 1800),
      new T.MeshStandardMaterial({ color: 0x366773 }),
    )
    sea.rotation.x = -Math.PI / 2
    scene.add(sun, sea, new T.HemisphereLight(0xfff7e8, 0xc5c7e3, 1.95))
    const spec = inlet(site)
    const rigs = [false, true].map((low) => {
      const root = new T.Group()
      return { root, tick: bayLife(root, site, low) }
    })
    window.frame = ([low, l, t]) => {
      const { root, tick } = rigs[+low]
      scene.add(root)
      const ledge = root.getObjectByName('Harbor seals')
      const boats = root.getObjectByName('Paddling tour')
      const marker =
        l === 'seal'
          ? spec.rocks[4]
          : l === 'walk'
            ? site.at(7915, 5.84)
            : spec.trails[4]
      tick(marker.x, marker.z, t, 0.15)
      let aim, offset
      if (l === 'seal') {
        aim = ledge.position.clone()
        offset = [-4.73, 3.15, -3.41]
      } else if (l === 'walk') {
        const q = site.at(7928, 6.45)
        aim = new T.Vector3(q.x, site.profile(7928) + 1.11, q.z)
        offset = [marker.x - q.x, 0.76, marker.z - q.z]
      } else {
        const boat = boats.children[0]
        aim = boat.position.clone()
        aim.y += 0.42
        offset = [-2.72, 0.87, 0.94]
      }
      camera.position.copy(aim).add(new T.Vector3(...offset))
      camera.lookAt(aim)
      sea.position.set(
        aim.x,
        l === 'walk' ? site.profile(7915) : l === 'seal' ? -0.32 : aim.y - 0.42,
        aim.z,
      )
      render.render(scene, camera)
      const { calls, triangles } = render.info.render
      const out = {
        calls,
        triangles,
        rocks: ledge.children.length,
        kayaks: boats.children.filter((v) => v.isGroup).length,
        gl: render.getContext().getError(),
      }
      scene.remove(root)
      return out
    }
    window.counts = (low) => {
      const { root, tick } = rigs[+low],
        results = []
      for (let i = 0; i < 2; i++) {
        for (const [, d] of spec.walks) {
          const p = site.at(d, 3)
          tick(p.x, p.z, 3, 0.1)
        }
        for (const q of [...spec.rocks, ...spec.trails]) tick(q.x, q.z, 9, 0.1)
        tick(0, 0, 4, 1)
        let n = 0
        root.traverse(() => n++)
        results.push(n)
      }
      return results
    }
  })
  const sample = (...args) => page.evaluate((args) => window.listen(args), args)
  const right = await sample(1, 0, 11, 1, false)
  const left = await sample(-1, 0, 11, 1, false)
  const cabin = await sample(-1, 1, 11, 1, false)
  const inlet = await sample(-1, 0, 22, 1, false)
  assert(
    right[1] > right[0] &&
      left[0] > left[1] &&
      left[0] > cabin[0] &&
      inlet[0] > 0,
  )
  assert.deepEqual(await sample(1, 0, 22, 0, false), [0, 0])
  assert.deepEqual(await sample(1, 0, 11, 1, true), [0, 0])
  console.log('Stereo, cabin, lap, night and room checks passed')
  for (const low of [false, true]) {
    for (const [label, t] of [
      ['seal', 16],
      ['paddle', 11],
      ['walk', 4],
    ]) {
      const r = await page.evaluate(
        (args) => window.frame(args),
        [low, label, t],
      )
      console.log(low, label, r)
      if (process.env.REVIEW)
        await page.screenshot({
          path: process.env.REVIEW + '/' + label + low + '.png',
        })
      assert.equal(r.gl, 0)
      if (label === 'seal') assert.equal(r.rocks, low ? 3 : 6)
      if (label === 'paddle') assert.equal(r.kayaks, low ? 1 : 2)
      assert(r.calls > 0 && r.calls < 100 && r.triangles < 200000)
    }
    const c = await page.evaluate((low) => window.counts(low), low)
    console.log('Pool', c)
    assert.equal(c[0], c[1])
  }
})
