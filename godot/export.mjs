// Run through dev-server from the repository root. Export existing game geometry,
// never the player's browser profile. The generated project stays outside git.
import { createRequire } from 'node:module'
import { mkdirSync, readFileSync, writeFileSync, copyFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
const require = createRequire(resolve('package.json'))
const { chromium } = require('playwright')
const { createServer } = await import(require.resolve('vite'))
const dir = resolve(process.argv[2])
mkdirSync(dir, { recursive: true })
const server = await createServer({
  server: { hmr: false, host: '127.0.0.1' },
  logLevel: 'error',
  plugins: [
    {
      name: 'malibu-native-export',
      resolveId(id) {
        if (id === '/malibu-export.js') return resolve('malibu-export.js')
      },
      load(id) {
        if (id === resolve('malibu-export.js'))
          return readFileSync(new URL('./bake.js', import.meta.url), 'utf8')
      },
    },
  ],
})
let browser
try {
  await server.listen()
  browser = await chromium.launch({
    channel: 'chromium',
    executablePath: process.env.CHROMIUM_PATH,
  })
  const page = await browser.newPage()
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.error(e)
  })
  page.on('console', (m) => {
    if (['log', 'error'].includes(m.type())) console.log(m.text().slice(0, 200))
  })
  const fixtures = JSON.parse(readFileSync('src/data/sectorKeys.json'))
    .filter((k) => k >= 22 && k <= 33)
    .map(
      (k) =>
        '<script type="application/json" id="block-' +
        k +
        '">' +
        readFileSync('public/geo/' + k + '.json') +
        '</script>',
    )
    .join('')
  await page.route('**/fixture', (r) =>
    r.fulfill({
      body: '<body>' + fixtures + '</body>',
      contentType: 'text/html',
    }),
  )
  await page.route('**/src/coast.js*', async (r) => {
    const res = await r.fetch(),
      source = await res.text()
    if (!source.includes('get preparing()')) throw Error('Missing terrain hook')
    await r.fulfill({
      response: res,
      body: source.replace(
        'get preparing()',
        'get exportTiles(){return cache}, get preparing()',
      ),
    })
  })
  await page.route('**/bake/*', async (r) => {
    const name = new URL(r.request().url()).pathname.split('/').pop()
    if (!/^[\w-]+\.(glb|json|webp|png)$/.test(name)) throw Error(name)
    writeFileSync(join(dir, name), r.request().postDataBuffer())
    await r.fulfill({ body: 'ok' })
  })
  await page.route('**/src/storefront.js*', async (r) => {
    const res = await r.fetch(),
      source = await res.text()
    if (!source.includes('leaves.push(leaf)')) throw Error('Missing leaf hook')
    await r.fulfill({
      response: res,
      body: source.replace(
        'leaves.push(leaf)',
        'leaf.userData.nativeLeaf=[s,center,w]; leaves.push(leaf)',
      ),
    })
  })
  if (!process.env.CABIN_ONLY) {
    await page.goto(server.resolvedUrls.local[0] + 'fixture')
    await page.evaluate(async () => {
      await (await import('/malibu-export.js')).bake()
    })
  }
  await page.route('**/src/play.js*', async (r) => {
    const response = await r.fetch()
    const body = (await response.text()).replace(
      'renderer.setAnimationLoop(frame)',
      `
      present=()=>{}
      window.cabinReady=async()=>{
        view=3;trip.hour=14;trip.density=0;time=5
        for(let i=0;i<8;i++)frame(previous+100)
        inside.root.updateMatrixWorld(true)
        await (await import("/malibu-export.js")).cockpit(inside)
      }`,
    )
    await r.fulfill({ response, body })
  })
  await page.goto(server.resolvedUrls.local[0] + '?mile=9.6&view=driver', {
    waitUntil: 'domcontentloaded',
    timeout: 120000,
  })
  await page.waitForFunction(() => window.cabinReady, null, { timeout: 120000 })
  await page.evaluate(() => window.cabinReady())
  if (errors.length) throw Error(errors.join('\n'))
  for (const file of [
    'coast_sand_02',
    'rocky_terrain_02',
    'aerial_rocks_02',
    'asphalt',
    'worn_asphalt',
  ])
    copyFileSync('src/assets/' + file + '.webp', join(dir, file + '.webp'))
} finally {
  await browser?.close()
  await server.close()
}
