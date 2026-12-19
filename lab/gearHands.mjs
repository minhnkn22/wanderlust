// Stepped game scenes. Observe the actual streamed actors without exposing test hooks in play.
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { mkdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { inlet } from '../src/bayMotion.js'
import { bay } from '../src/bayRoute.js'
const out = process.env.REVIEW
if (out) mkdirSync(out, { recursive: true })
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5455 },
  logLevel: 'error',
  plugins: [
    {
      name: 'gear-probe',
      enforce: 'pre',
      transform(code, id) {
        if (id.endsWith('/src/wharfPeople.js'))
          return code.replace(
            'const sight =',
            'if(site.id==="pismo") window.locals=cast; const sight =',
          )
        if (id.endsWith('/src/inletKit.js'))
          return code.replace(
            "shaft.name = 'Double paddle'",
            "if(!index)window.boat=actor; shaft.name = 'Double paddle'",
          )
        if (id.endsWith('/src/play.js'))
          return code.replace(
            'renderer.setAnimationLoop(frame)',
            `
          const draw=present
          present=()=>{}
          window.T=T
          window.run=(c)=>eval(c)
          window.labTick=(n=1,ms=50)=>{while(n-->0)frame(previous+ms)}
          window.snap=(root,eye,aim)=>{
            renderer.info.autoReset=false;renderer.info.reset();quality=1;resize()
            const point=a=>root.localToWorld(new T.Vector3(...a))
            camera.position.copy(point(eye));camera.lookAt(point(aim))
            camera.fov=42;camera.updateProjectionMatrix();camera.updateMatrixWorld()
            draw(scene,camera,1)
            const {calls,triangles}=renderer.info.render
            return {data:renderer.domElement.toDataURL('image/webp',.94),calls,triangles}
          }
          trip.graphics=1;labTick(2)
        `,
          )
      },
    },
  ],
})
await server.listen()
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || undefined,
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const page = await browser.newPage({ viewport: { width: 960, height: 600 } })
page.setDefaultTimeout(60000)
const errors = []
page.on('pageerror', (e) => {
  console.error(e)
  errors.push(e.message)
})
const run = (code) => page.evaluate((c) => window.run(c), code)

// Use each drawn hand's palm point, transformed back into the actual prop
// mesh, so the test can detect a grip that is solving the wrong target.
async function sample(name, expr, eye, aim, frames = 26) {
  await run('window.actor=' + expr + ';0')
  await page.waitForFunction(() => window.actor?.worn())
  const result = await page.evaluate(
    async ({ name, frames }) => {
      const { reading } = await import('/src/hold.js')
      const { actor, T } = window
      const root = actor.root
      const mesh =
        name === 'surf'
          ? root.children.find((o) => o.userData.rail)
          : name === 'dog'
            ? root.getObjectByName('Dog lead')
            : name === 'angler'
              ? root.parent.getObjectByName('Wharf frame')
              : name === 'paddle'
                ? root.parent.getObjectByName('Double paddle')
                : root.getObjectByName('Fishing rod')

      if (!mesh) throw Error('Missing gear: ' + name)
      const tri = new T.Triangle(),
        near = new T.Vector3()
      const pos = mesh.geometry.attributes.position
      function distance(a) {
        const [x, y, z] = a.palm
        const p = a.fwd
          .clone()
          .multiplyScalar(x)
          .addScaledVector(a.across, y)
          .addScaledVector(a.normal, z)
        mesh.worldToLocal(a.hand.localToWorld(p.divideScalar(a.scale)))
        let best = Infinity
        for (let i = 0; i < pos.count; i += 3) {
          tri.a.fromBufferAttribute(pos, i)
          tri.b.fromBufferAttribute(pos, i + 1)
          tri.c.fromBufferAttribute(pos, i + 2)
          tri.closestPointToPoint(p, near)
          best = Math.min(best, p.distanceTo(near))
        }
        return best
      }
      const max = { miss: 0, surface: 0, bend: 0, side: 0 }
      for (let i = 0; i < frames; i++) {
        window.labTick()
        if (!mesh.visible || !root.visible) throw Error('Missing gear or actor: ' + name)
        for (const side of ['surf', 'dog'].includes(name) ? ['Right'] : ['Right', 'Left']) {
          const a = actor.worn().arms[side]
          if (!a.held) throw Error(name + ' missing ' + side + ' hand')
          const r = reading(a)
          max.miss = Math.max(max.miss, a.miss)
          max.surface = Math.max(max.surface, distance(a))
          max.bend = Math.max(max.bend, (r.bend * 180) / Math.PI)
          max.side = Math.max(max.side, Math.abs((r.deviation * 180) / Math.PI))
        }
      }
      return { key: actor.worn().key, ...max }
    },
    { name, frames },
  )
  console.log(name, result)
  if (out) {
    const { data, ...stats } = await page.evaluate(
      ([eye, aim]) => window.snap(window.actor.root, eye, aim),
      [eye, aim],
    )
    writeFileSync(out + '/' + name + '.webp', Buffer.from(data.split(',')[1], 'base64'))
    console.log(name, stats)
  }
  assert(result.miss < 0.012 && result.surface < 0.012, name + ' lost contact')
  assert(result.bend < 40 && result.side < 25, name + ' wrist')
}
try {
  await page.goto(server.resolvedUrls.local[0] + '?waterfront=pismo&hour=12')
  await page.waitForFunction(() => window.run)
  for (const kind of ['surf', 'dog', 'angler']) {
    // Stand nearby so the streaming and walking systems pose the actual local.
    await run(
      `window.member=locals.find(a=>${kind === 'angler' ? 'a.pole' : 'a.kind==="' + kind + '"'})
       const here=member.locate?.(member.meters??0)??member
       Object.assign(p,wharfStart.pier(here.x+4,here.z+3))
       labTick(2)`,
    )
    if (kind === 'angler') {
      // Measure the plateau of the angler's periodic reach to the crank.
      await run('time=26-member.seed%13+3')
      await sample(kind, 'member.actor', [1.32, 1.68, 0.79], [0, 1.18, 0.44])
    } else await sample(kind, 'member.actor', [-1.42, 1.06, 1.47], [-0.27, 0.91, 0.18])
  }
  // The road nearest the Gardens tour. Follow a complete paddle stroke.
  const gardens = inlet(bay).trails.find((q) => q.id === 'gardens')
  await run(`const bay=byways.find(b=>b.site.tour.query==="monterey")
    const {site}=bay
    visitDrive("lovers",12,bay)
    Object.assign(p,site.world(site.roadAt(${gardens.x},${gardens.z}).d))
    labTick(2)`)
  await sample('paddle', 'boat', [-0.75, 0.88, 1.67], [0, 0.55, 0.18], 58)
  await run('visitPier(cityPiers.find(c=>c.query==="pierday"),"fishing",12);labTick(2)')
  for (const who of ['pf', 'pm']) {
    await run(
      `customize.restore({...customize.snapshot(),characterName:"Lab",character:"${who}"});labTick(3)`,
    )
    await page.waitForFunction((who) => window.run('avatar.worn()?.key') === who, who)
    await page.keyboard.press('j')
    assert(await run('!!outing.cast'))
    await sample('rod-' + who, 'avatar', [-1.75, 1.51, 1.21], [0, 1.25, 0.47], 15)
    await page.keyboard.press('j')
    await run('labTick(3)')
    assert.equal(await run('!!outing.cast'), false)
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
