import { chromium } from 'playwright'
import { createServer } from 'vite'
import { existsSync, writeFileSync, mkdirSync } from 'node:fs'
const dir = process.argv[2]
mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1' },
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
  const page = await browser.newPage({ viewport: { width: 960, height: 640 } })
  page.on('pageerror', console.error)
  page.on('console', (m) => {
    if (['log', 'error'].includes(m.type()))
      console.log(m.text().slice(0, 3000))
  })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text()).replace(
        'renderer.setAnimationLoop(frame)',
        `
present=()=>{}
for(let i=0;i<8;i++)frame(previous+100)
window.fixture={T,model:models[model],scene,area,avatar,car:ride.root,v:area.plan.venues.find(v=>v.architecture==='twin-bay')}
`,
      ),
    })
  })
  await page.route('**/bake/*', async (r) => {
    const name = new URL(r.request().url()).pathname.split('/').pop()
    if (!/^[\w-]+\.(glb|json)$/.test(name)) throw Error(name)
    writeFileSync(dir + '/' + name, r.request().postDataBuffer())
    await r.fulfill({ body: 'ok' })
  })
  await page.goto(
    server.resolvedUrls.local[0] + '?district=sf&stop=golden-gate',
    { waitUntil: 'commit', timeout: 150000 },
  )
  await page.waitForFunction(() => window.fixture, null, { timeout: 225000 })
  await page.waitForTimeout(1300)
  await page.evaluate(async () => {
    window.fixture.scene.updateMatrixWorld(true)
    await (await import('/lab/engines/bake.js')).bake(window.fixture)
  })
} finally {
  await browser.close()
  await server.close()
}
