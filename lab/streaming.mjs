// Exercise the real builders with the standalone edition's inline sectors.
// No draw or simulation clock is needed to inspect a tile at activation.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'

const server = await createServer({
  server: { host: '127.0.0.1', port: 5782, hmr: false },
  logLevel: 'error',
})
let browser
try {
  await server.listen()
  browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
    channel: process.env.CHROMIUM_PATH ? undefined : 'chromium',
  })
  const page = await browser.newPage()
  const errors = []
  page.on('pageerror', (error) => errors.push(error.message))
  page.on('request', (r) => {
    if (r.url().includes('/geo/')) errors.push(r.url())
  })
  const inline = Array.from({ length: 9 }, (_, i) => i + 24)
    .map(
      (k) =>
        `<script type="application/json" id="block-${k}">${readFileSync('public/geo/' + k + '.json', 'utf8')}</script>`,
    )
    .join('')
  await page.route('**/fixture', (r) =>
    r.fulfill({ body: inline, contentType: 'text/html' }),
  )
  await page.goto(server.resolvedUrls.local[0] + 'fixture')
  const result = await page.evaluate(async () => {
    const { highwayWorld, along } = await import('/src/coast.js')
    const { facadeBlocked } = await import('/src/architecture.js')
    const world = highwayWorld()
    const step = (s) => world.update(along(s))
    const pier = () => world.group.children.find((o) => o.userData.pier)
    const sector = () => world.group.userData.sectors.get(27)
    function size(root) {
      let vertices = 0
      root.traverse((o) => {
        vertices += o.geometry?.attributes.position.count || 0
      })
      return vertices
    }
    const rows = JSON.parse(document.getElementById('block-27').textContent)
    const blocked = () =>
      rows.map(([x, z, , , , , s]) => facadeBlocked(x, z, 0.27, s))
    // Cross with a prepared tile, jump away, then approach in reverse.
    const runs = []
    for (const [boundary, dir] of [
      [15600, 1],
      [17400, -1],
    ]) {
      step(boundary - dir * 130)
      await Promise.resolve()
      const before = blocked()
      step(boundary - dir * 110)
      await Promise.resolve()
      for (let i = 109; i > 0; i--) step(boundary - dir * i)
      if (sector() || JSON.stringify(blocked()) !== JSON.stringify(before))
        throw Error('Future sector or facade active early')
      step(boundary + dir)
      const at = blocked()
      if (!at.some((value, i) => value && !before[i]))
        throw Error('Missing facade contacts')
      runs.push({
        vertices: size(sector().node),
        contacts: at.filter(Boolean).length,
      })
    }
    const piers = []
    for (const [boundary, dir] of [
      [16704, 1],
      [18720, -1],
    ]) {
      step(boundary - dir * 130)
      for (let i = 110; i > 0; i--) step(boundary - dir * i)
      if (pier() || !world.preparing?.userData.pier) throw Error('Pier staging')
      const prepared = world.preparing
      step(boundary + dir)
      if (pier() !== prepared) throw Error('Rebuilt prepared pier')
      piers.push(size(pier()))
    }
    step(16580)
    step(16590)
    // Cross without time to finish, then enter cold from a distant jump.
    step(16705)
    piers.push(size(pier()))
    step(15444)
    step(17698)
    piers.push(size(pier()))
    return { runs, piers }
  })
  assert.deepEqual(errors, [])
  assert.deepEqual(result.runs[0], result.runs[1])
  assert(result.piers[0] > 0 && new Set(result.piers).size === 1)
  console.log(result)
} finally {
  await browser?.close()
  await server.close()
}
