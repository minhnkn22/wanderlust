import { chromium } from 'playwright'
import { createServer } from 'node:http'
import { existsSync, readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { projectRoute, footpoint, sightlines } from './sightlines.mjs'
const moved = projectRoute(
  [
    [0, 0],
    [100, 0],
    [100, -50],
  ],
  [-74, 42],
)
assert.deepEqual(
  footpoint(moved, [42, -74 + 50 / (111320 * Math.cos((42 * Math.PI) / 180))]),
  { s: 50, offset: 0 },
)
assert.deepEqual(footpoint(moved, moved.at(-1).slice(3)), { s: 150, offset: 0 })
const field = sightlines()
const { media } = field
assert.equal(media.length, 39)
assert.equal(media.filter((v) => v.gps).length, 19)
assert.equal(media.find((v) => v.id === 'hwy').gps, null)
const tiles = new Set(field.cells.map((c) => c.join(',')))
for (const [x, z] of field.points) {
  for (
    let i = Math.floor((x - 640) / field.size);
    i <= (x + 640) / field.size;
    i++
  )
    for (
      let j = Math.floor((z - 640) / field.size);
      j <= (z + 640) / field.size;
      j++
    )
      assert(tiles.has(i + ',' + j))
}
const report = readFileSync('dist/coast.html')
const server = createServer((req, res) => {
  res.setHeader('Content-Type', 'text/html; charset=UTF-8')
  res.end(report)
})
await new Promise((r) => server.listen(0, '127.0.0.1', r))
const b = await chromium.launch({
  executablePath:
    process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--disable-dev-shm-usage'],
})
try {
  const p = await b.newPage({ viewport: { width: 960, height: 850 } })
  const errors = []
  p.on('pageerror', (error) => errors.push(error.message))
  await p.goto('http://127.0.0.1:' + server.address().port + '/coast.html')
  for (const i of ['0', '313', '451']) {
    await p.locator('#mile').fill(i)
    console.log(i, await p.locator('#road').textContent())
    assert.match(
      await p.locator('#drive').getAttribute('href'),
      new RegExp('mile=' + i + '$'),
    )
    assert.match(await p.locator('#street').getAttribute('href'), /heading=\d+/)
  }
  await p.locator('#audit').selectOption('Road mismatch')
  await p.reload()
  await p.locator('#mile').fill('451')
  assert.equal(await p.locator('#audit').inputValue(), 'Road mismatch')
  assert.deepEqual(errors, [])
  if (process.env.REVIEW)
    await p
      .locator('section')
      .screenshot({ path: process.env.REVIEW + '/audit.png' })
  const url = 'http://127.0.0.1:' + server.address().port + '/coast.html'
  await p.goto(url + '?station=503824.625&heading=306.145')
  assert.equal(await p.locator('#bearing').inputValue(), '306.145')
  assert.equal(await p.locator('#station').inputValue(), '503824.625')
  assert.match(await p.locator('#earth').getAttribute('href'), /306\.145h/)
  assert.match(
    await p.locator('#street').getAttribute('href'),
    /heading=306\.145/,
  )
  assert.match(
    await p.locator('#share').getAttribute('href'),
    /station=503824\.625&heading=306.145/,
  )
  assert.equal(
    await p.locator('#cameraTag').getAttribute('visibility'),
    'visible',
  )
  assert.equal(await p.locator('#deck').inputValue(), 'bixby')
  assert.equal(await p.locator('#cards img').count(), 2)
  const photo = p.locator('#cards article').last()
  assert.match(await photo.textContent(), /Diliff/)
  await p.locator('#frame').setInputFiles('lab/miles/new/arch.png')
  assert.match(
    await p.locator('#cards article').first().textContent(),
    /arch.png/,
  )
  await p.locator('#cards button').first().click()
  const stats = await p.evaluate(async () => {
    const all = await Promise.all(
      field.media.map(async (m) => {
        const pic = new Image()
        pic.src = m.src
        await pic.decode()
        return pic.naturalWidth
      }),
    )
    let places = 0,
      maxError = 0
    const centers = []
    for (const [m, , y, x] of route) {
      const [, , s, lat, lon] = point(m * unit)
      maxError = Math.max(
        maxError,
        Math.hypot((lat - y) * 110980, (lon - x) * 94000),
      )
      places += Number(field.media.some((v) => Math.abs(s - v.s) <= v.radius))
    }
    for (const station of [0, 200705, 503824.625, field.length]) {
      locationAt(station)
      const pixel = Array.from(ctx.getImageData(121, 121, 1, 1).data)
      centers.push(pixel.join(','))
    }
    return { maxError, places, centers, minWidth: Math.min(...all) }
  })
  console.log(stats)
  assert(stats.maxError < 2 && stats.minWidth > 200)
  assert.equal(stats.places, 99) // Registered centreline, using each photo’s local radius.
  assert.equal(new Set(stats.centers).size, 4)
  await p.locator('#deck').selectOption('tunnel')
  assert.equal(await p.locator('#station').inputValue(), '187268')
  await p.locator('#station').fill('44112')
  await p.locator('#station').blur()
  assert.match(await p.locator('#localLabel').textContent(), /No local/)
  assert.equal(await p.locator('#cards img').count(), 0)
  await p.goto(url + '?mile=313.125')
  assert.equal(await p.locator('#fraction').inputValue(), '313.125')
  await p.setViewportSize({ width: 360, height: 750 })
  assert(await p.evaluate(() => document.documentElement.scrollWidth <= 360))
  assert.deepEqual(errors, [])
} finally {
  await b.close()
  server.close()
}
