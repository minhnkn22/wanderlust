// node lab/handsView.mjs <out dir> [cabin|foot] [pf|pm] : fixed views of the
// player's arms and hands from the real game, for each default character.
// Images are evidence for lab/people.md, not a test; lab/hands.test.mjs is.
// EXTRA='&cabin=classic' (the built cabin body), '&hold=off' (the bridged
// holding pose) or '&steady=off' (world-space skinning) shows what each replaced.
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'
const out = process.argv[2] || 'dist/review/hands',
  only = process.argv[3],
  people = process.argv[4] ? [process.argv[4]] : ['pf', 'pm']
mkdirSync(out, { recursive: true })
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1', port: 5463 },
  logLevel: 'error',
})
await server.listen()
const base = server.resolvedUrls.local[0]
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || undefined,
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const errors = []
// The game with its frame loop held, so a view is the same on every run.
// Nothing in src/play.js changes: the hooks are added to the served copy.
async function game(query, who) {
  const page = await browser.newPage({ viewport: { width: 1200, height: 760 } })
  page.setDefaultTimeout(120000)
  page.on('pageerror', (e) => errors.push(e.message))
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text())
        .replace(
          'const wheelTurn = 1.28 * Math.tanh(roadAngle * 10)',
          'const wheelTurn = window.labTurn ?? 1.28 * Math.tanh(roadAngle * 10)',
        )
        .replace(
          'renderer.setAnimationLoop(frame)',
          `window.labEval=(c)=>eval(c)
           window.labStep=(n=1,ms=33)=>{for(let i=0;i<n;i++)frame(previous+ms)}
           // The player from a camera on a circle around them.
           window.labLook=(yaw,far,high,aim)=>{
             const o=avatar.root,a=o.rotation.y+yaw*Math.PI/180
             camera.position.set(o.position.x+Math.sin(a)*far,o.position.y+high,o.position.z+Math.cos(a)*far)
             camera.lookAt(o.position.x,o.position.y+aim,o.position.z)
             camera.fov=40
             camera.updateProjectionMatrix()
             renderView()
           }
           frame(previous+33)`,
        ),
    })
  })
  await page.goto(base + query + (process.env.EXTRA || ''), { timeout: 120000 })
  await page.waitForFunction(() => window.labEval, null, { timeout: 120000 })
  await page.evaluate(
    (who) =>
      window.labEval(
        `customize.restore({...customize.snapshot(),characterName:'Lab',character:'${who}'})`,
      ),
    who,
  )
  // The avatar and its clips arrive after the first frames.
  await page.waitForTimeout(2500)
  await page.addStyleTag({ content: '#toast,.toast,#hint,#hints{display:none!important}' })
  return page
}
const run = (page, code) => page.evaluate((c) => window.labEval(c), code)
const step = (page, n = 1, ms = 33) =>
  page.evaluate(([n, ms]) => window.labStep(n, ms), [n, ms])
const shot = async (page, name, clip) => {
  await page.screenshot({ path: `${out}/${name}.png`, ...(clip ? { clip } : {}) })
}
const hands = { x: 250, y: 330, width: 700, height: 430 }
try {
  for (const who of people) {
    if (!only || only === 'cabin') {
      const page = await game('?mile=314.55&hour=11&view=driver', who)
      for (const [name, turn, pitch, orbit] of [
        ['straight', 0, 0, 0],
        ['left', 0.75, 0, 0],
        ['right', -0.75, 0, 0],
        ['lock', 1.28, 0, 0],
        ['down', 0, -0.62, 0],
        ['down-left', 0.75, -0.62, 0],
        ['side', 0, -0.35, 0.8],
      ]) {
        await page.evaluate((t) => (window.labTurn = t), turn)
        await run(page, `pitchView=${pitch};orbit=${orbit};0`)
        await step(page, 30)
        await shot(page, `cabin-${who}-${name}`, pitch || orbit ? undefined : hands)
      }
      await page.evaluate(() => (window.labTurn = 0))
      await run(page, 'pitchView=0;orbit=0;trip.windowOpen=true;trip.arm=true;0')
      await step(page, 60)
      await run(page, 'orbit=0.9;pitchView=-0.2;0')
      await step(page, 2)
      await shot(page, `cabin-${who}-window`)
      await run(page, 'trip.windowOpen=false;trip.arm=false;orbit=0;pitchView=0;0')
      await step(page, 40)
      for (const kind of ['coffee', 'water']) {
        await run(
          page,
          `pack.${kind}=2;${kind === 'coffee' ? 'pack.sips=2' : 'pack.ml=375'};pack.held='${kind}';store.use('${kind}');0`,
        )
        for (const [name, pct] of [['hold', 0.16], ['sip', 0.52]]) {
          for (let i = 0; i < 400; i++) {
            if ((await run(page, 'store.action?.pct ?? 1')) >= pct) break
            await step(page, 1)
          }
          await shot(page, `cabin-${who}-${kind}-${name}`)
        }
        for (let i = 0; i < 400 && (await run(page, '!!store.action')); i++) await step(page, 4, 100)
      }
      await page.close()
    }
    if (!only || only === 'foot') {
      const page = await game('?district=sm&stop=bubueys&light=morning', who)
      const views = async (name) => {
        await step(page, 1)
        await shot(page, `foot-${who}-${name}-play`)
        for (const [view, yaw, far, high, aim] of [
          ['front', 12, 2.3, 1.25, 1.12],
          ['side', -78, 2.3, 1.25, 1.12],
          ['hand', -50, 1.15, 1.3, 1.15],
        ]) {
          await page.evaluate((a) => window.labLook(...a), [yaw, far, high, aim])
          await shot(page, `foot-${who}-${name}-${view}`, { x: 300, y: 80, width: 600, height: 600 })
        }
      }
      for (const kind of ['coffee', 'water']) {
        await run(
          page,
          `pack.coffee=0;pack.sips=0;pack.water=0;pack.ml=0;pack.${kind}=2;${kind === 'coffee' ? 'pack.sips=2' : 'pack.ml=375'};pack.held='${kind}';0`,
        )
        await step(page, 20)
        await views(`${kind}-carry`)
        await page.keyboard.down('w')
        await step(page, 38)
        await views(`${kind}-walk`)
        await page.keyboard.up('w')
        await step(page, 40)
        await run(page, `store.use('${kind}');0`)
        for (const [name, pct] of [['raise', 0.3], ['sip', 0.52]]) {
          for (let i = 0; i < 400; i++) {
            if ((await run(page, 'store.action?.pct ?? 1')) >= pct) break
            await step(page, 1)
          }
          await views(`${kind}-${name}`)
        }
        for (let i = 0; i < 400 && (await run(page, '!!store.action')); i++) await step(page, 4, 100)
      }
      await page.close()
    }
  }
  console.log('errors', errors)
} finally {
  await browser.close()
  await server.close()
}
