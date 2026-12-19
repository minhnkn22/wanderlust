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
  const inline = Array.from({ length: 10 }, (_, i) => i + 23)
    .map(
      (k) =>
        `<script type="application/json" id="block-${k}">${readFileSync('public/geo/' + k + '.json', 'utf8')}</script>`,
    )
    .join('')
  await page.route('**/fixture', (r) =>
    r.fulfill({ body: inline, contentType: 'text/html' }),
  )
  await page.route('**/src/coast.js*', async (route) => {
    const response = await route.fetch()
    const body = (await response.text()).replace(
      'get preparing()',
      'get terrainFringe(){return fringe}, get preparing()',
    )
    await route.fulfill({ response, body })
  })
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
    // Bring the same deformable dune into the ring from opposite sides.
    // In the walking case, station stays fixed while the player moves.
    const x = -14015.5,
      z = -3008.5
    const cells = () => world.group.children.filter((o) => o.userData.press)
    const surface = (cell) => cell.getObjectByName('Terrain surface')
    const dune = () =>
      cells().find((cell) => {
        const { position } = surface(cell)
        return Math.abs(position.x - x) < 80 && Math.abs(position.z - z) < 80
      })
    step(15360)
    const original = surface(dune()).geometry
    const heights = dune().userData.height
    const terrain = []
    for (const [edge, s, dir, walking] of [
      [-13440, 14780, -1, false],
      [-14560, 15918, 1, true],
    ]) {
      const move = (d) =>
        world.update(
          { ...along(s), x: edge + d * dir, s: walking ? s : s + d },
          walking,
        )
      move(-66)
      move(-50)
      const first = world.terrainFringe.get('-88:-19')
      if (!first) throw Error('No approach row')
      move(-51)
      if (world.terrainFringe.size || first.group.parent)
        throw Error('Stale row on reversal')
      // Enter after just one preparation step. There must already be a
      // complete, deformable surface on the crossing update.
      move(-1)
      move(1)
      if (!dune()?.userData.press || cells().length !== 49)
        throw Error('Partial terrain')
      move(-60)
      for (let n = 0; n < 120; n++) move(-59 + n * 0.45)
      const ready = world.terrainFringe.get('-88:-19')?.ready
      if (!ready || ready.parent || dune() || cells().length !== 49)
        throw Error('Terrain staging')
      let bytes = 0
      for (const { group } of world.terrainFringe.values()) {
        if (group.parent) throw Error('Future terrain visible')
        group.traverse(({ geometry }) => {
          if (!geometry) return
          for (const attr of Object.values(geometry.attributes))
            bytes += attr.array.byteLength
          bytes += geometry.index?.array.byteLength || 0
        })
      }
      move(1)
      if (dune() !== ready || cells().length !== 49)
        throw Error('Terrain rebuilt')
      const g = surface(ready).geometry
      for (const [name, attr] of Object.entries(original.attributes)) {
        const other = g.attributes[name].array
        if (
          other.length !== attr.array.length ||
          attr.array.some((v, i) => v !== other[i])
        )
          throw Error('Dune attribute mismatch: ' + name)
      }
      if (
        g.index.count !== original.index.count ||
        g.index.array.some((v, i) => v !== original.index.array[i])
      )
        throw Error('Dune index mismatch')
      const rest = heights(x, z)
      if (world.height(x, z) !== rest + world.group.position.y)
        throw Error('Wrong contact')
      const pos = g.attributes.position
      const origin = surface(ready).position
      const id =
        pos.array.findIndex(
          (v, i) =>
            i % 3 === 0 &&
            v === x - origin.x &&
            pos.array[i + 2] === z - origin.z,
        ) / 3
      for (const tire of [false, true]) {
        world.press(x, z, 0, tire)
        const y = ready.userData.height(x, z)
        if (
          Math.abs(rest - y - (tire ? 0.032 : 0.014)) > 1e-5 ||
          pos.getY(id) !== y ||
          world.height(x, z) !== y + world.group.position.y
        )
          throw Error('Drawing and contact diverged')
      }
      move(2)
      move(1)
      if (dune() !== ready || ready.userData.height(x, z) !== pos.getY(id))
        throw Error('Lost pressure on reversal')
      terrain.push({
        walking,
        preparedGeometryBytes: bytes,
        vertices: pos.count,
        rest,
        pressed: pos.getY(id),
      })
    }
    return { runs, piers, terrain }
  })
  assert.deepEqual(errors, [])
  assert.deepEqual(result.runs[0], result.runs[1])
  assert(result.piers[0] > 0 && new Set(result.piers).size === 1)
  console.log(result)
} finally {
  await browser?.close()
  await server.close()
}
