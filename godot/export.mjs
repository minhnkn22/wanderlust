// Run through dev-server from the repository root. Export existing game geometry,
// never the player's browser profile. The generated project stays outside git.
import { id, measuredCoast } from './coast.mjs'
import { clearing, id as lot } from './lot.mjs'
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
  await measuredCoast(page, {
    '**/src/coast.js*': (source) => {
      if (!source.includes('get preparing()')) throw Error('Missing terrain hook')
      return source.replace('get preparing()', 'get exportTiles(){return cache}, get preparing()')
    },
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
  // The browser's box pumps and chargers. The native game stands Atum World's
  // own there (godot/malibu/forecourt.gd). Islands, bollards and the canopy
  // stay, and the chargers' plinths are cut down to the height of a kerb.
  const cleared = new Set()
  const without = (path, spans) =>
    page.route(path, async (r) => {
      const res = await r.fetch()
      let source = await res.text()
      for (const [from, to, instead = ''] of spans) {
        const start = source.indexOf(from),
          end = source.indexOf(to, start)
        if (start < 0 || end < 0 || source.indexOf(from, start + 1) >= 0)
          throw Error('Missing hook ' + from)
        source = source.slice(0, start) + instead + source.slice(end)
      }
      await r.fulfill({ response: res, body: source })
      cleared.add(path)
    })
  await without('**/src/roadside.js*', [
    [
      '// Twin fast chargers with red returns',
      '  }\n}\n',
      `m.box(11, 0.115, s * chargerZ, 0.82, 0.19, 1.18, 0x887e76)
    m.box(11, 0.055, s * chargerZ, 0.85, 0.095, 1.21, 0x504b44)
`,
    ],
  ])
  await without('**/src/services.js*', [
    ['m.box(10.97, 0.312, z,', 'for (let s of [-1, 1]) {\n      const post'],
    ['m.pole(\n        [10.9, 1.8, z', '}\n    m.box(pumpLampX'],
    ["for (const z of [-pumpZ, pumpZ]) {\n    sign(shop, '87", 'for (let j = -3; j < 4; j++) {\n    m.box(11.76'],
  ])
  // One stretched reef every sixty metres, where Carbon Beach has clean sand.
  // The native game lays the coast's real boulders (godot/malibu/boulders.gd).
  // Its arguments are still read, so what is placed by chance after it stays.
  await without('**/src/headlands.js*', [
    // Whatever would still place model 2, the reef's scan, stops the bake.
    [
      'function add(type, s, x, y, z, angle, w, h, d, tone = 1) {',
      '\n    const bucket',
      "function add(type, s, x, y, z, angle, w, h, d, tone = 1) {\n    if (type === 2) throw Error('A reef is still placed')",
    ],
    ['add(\n        2,', '\n        s,\n        x,\n        -0.78', 'void ((...reef) => reef)(\n        2,'],
  ])
  // Tufts of spikes stood on the dunes. The native game has the plants that
  // are really found there (godot/malibu/flora.gd), in the same places.
  await without('**/src/sandscape.js*', [
    [
      'for (let j = 0; j < 52; j++) {',
      '\n    }\n  }\n  const obj',
      `{
        window.sandPlants ??= new Map()
        window.sandPlants.set(Math.round(x * 20) + ':' + Math.round(z * 20), [x, tile.height(x, z), z, size])
        // The spikes drew six numbers each. Without them every later tuft
        // of the bank would stand elsewhere than in the browser game.
        for (let i = 0; i < 52 * 6; i++) r()
      }`,
    ],
  ])
  await page.goto(server.resolvedUrls.local[0] + 'fixture')
  await page.evaluate(async (room) => {
    await (await import('/malibu-export.js')).bake(room)
  }, clearing)
  if (errors.length) throw Error(errors.join('\n'))
  if (cleared.size !== 4) throw Error('The box pumps, the reefs or the tufts are still in the scenery')
  // build.mjs takes no scenery without this mark.
  const world = JSON.parse(readFileSync(join(dir, 'world.json')))
  writeFileSync(
    join(dir, 'world.json'),
    JSON.stringify({ ...world, excludesForecourt: true, excludesReefs: true, measuredCoast: id, roomForLot: lot }),
  )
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
