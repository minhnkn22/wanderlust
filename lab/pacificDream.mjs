import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { heightField } from '../src/terrainGrid.js'
import { composition } from '../src/director.js'
import { delivery, serverPose } from '../src/dining.js'
import {
  atStand,
  serviceAisle,
  furniture,
  tables,
  terraceSeat,
} from '../src/terrace.js'
import { buyKit, fitted } from '../src/outfitters.js'
import { validMenu } from '../src/cafe.js'
import region from '../src/builder/malibu.json' with { type: 'json' }
import meta from '../src/data/palisades.json' with { type: 'json' }
const { drive, terrace, outfitter } = region
assert.ok(validMenu(terrace.menu))
assert.ok(drive.hour >= 0 && drive.hour < 24)
for (const [i, [x, z]] of drive.promenade.entries()) {
  if (i === 0) continue
  const [a, b] = drive.promenade[i - 1]
  const length = Math.hypot(x - a, z - b)
  assert.ok(length < 50 && length > 0)
  for (let k = 0; k <= 1; k += 0.01) {
    const u = a + (x - a) * k,
      v = b + (z - b) * k
    if (v > 180) assert.ok(!furniture(u, v, 0.27))
    if (v > 22 && v < 180) assert.ok(Math.abs(u) < 4)
  }
}
const [u, v] = drive.promenade.at(-1)
assert.ok(terraceSeat(u, v)?.table)
for (const [x, z, phase] of region.lineup) {
  assert.ok([x, z, phase].every(Number.isFinite))
  assert.ok(Math.abs(x) > 38 && z > 30)
}
assert.ok(
  region.stops.some(
    (stop) =>
      stop.id === drive.stop && stop.station > drive.start && stop.pullout < 0,
  ),
)
assert.equal(
  new Set(region.locals.map((a) => a.name)).size,
  region.locals.length,
)
for (const a of region.locals)
  assert.ok(
    a.face >= 0 && a.face <= 3 && a.tip && /^#[a-f0-9]{6}$/.test(a.coat),
  )
const data = inflateSync(readFileSync('src/assets/palisades.bin'))
const heights = new Int16Array(data.buffer, data.byteOffset, data.length / 2)
const grid = heightField(meta, heights)
assert.ok(heights.every((n) => n >= 0 && n < 1600))
assert.ok(grid(-118.55, 34.044, 0) > 10)
assert.equal(grid(-120, 34, 7), 7)
assert.equal(
  heightField(
    { origin: [126, 126], size: [4, 4], zoom: 0, unit: 0.5 },
    new Int16Array(16).fill(14),
  )(0, 0, 0, 1),
  7,
)
for (const side of [-1, 1]) {
  for (let t = 0; t < 106; t += 0.11) {
    const a = composition(t, 32, side)
    assert.ok(
      a.radius <= 18 &&
        a.radius >= 7 &&
        Math.abs(a.pan) < 1.2 &&
        a.tilt >= 0.04,
    )
    assert.equal(a.pan, -composition(t, 32, -side).pan)
    assert.ok(
      Math.abs(composition(t + 0.033, 32, side).radius - a.radius) < 0.03,
    )
  }
}
for (const shop of [
  outfitter,
  { ...outfitter, x: 31, z: -8, stock: [...outfitter.stock].reverse() },
]) {
  assert.ok(atStand(shop, shop.x - 1, shop.z))
  assert.ok(!atStand(shop, shop.x + 1, shop.z))
  const pack = { cash: 5000 }
  assert.equal(new Set(shop.stock.map((q) => q.id)).size, shop.stock.length)
  for (const row of shop.stock) {
    assert.ok(!buyKit({ cash: 0 }, row))
    assert.ok(buyKit(pack, row))
    assert.ok(!buyKit(pack, row))
    assert.equal(fitted(structuredClone(pack), shop, row.effect), row.value)
  }
  assert.equal(pack.cash, 5000 - shop.stock.reduce((s, r) => s + r.price, 0))
}
for (const table of tables) {
  const { x, z } = table
  assert.equal(terraceSeat(x - 0.9, z + 1.12).table, table)
  assert.ok(!furniture(x - 0.9, z + 1.12, 0.26))
  for (const angle of [0, 0.505, -2.32]) {
    const p = (u, v) => ({
      x: u * Math.cos(angle) + v * Math.sin(angle) + 501,
      z: v * Math.cos(angle) - u * Math.sin(angle) - 901,
    })
    const aisle = serviceAisle(table, p)
    const job = delivery(
      terrace,
      { table: { ...p(x, z), aisle } },
      terrace.menu.slice(0, 2),
    )
    let prev = aisle[0]
    for (let t = 0; t < job.duration; t += 0.04) {
      const pt = serverPose(job, t)
      assert.ok(
        Number.isFinite(pt.yaw) &&
          Math.hypot(pt.x - prev.x, pt.z - prev.z) < 0.061,
      )
      const u = (pt.x - 501) * Math.cos(angle) - (pt.z + 901) * Math.sin(angle)
      const v = (pt.z + 901) * Math.cos(angle) + (pt.x - 501) * Math.sin(angle)
      assert.ok(!furniture(u, v, 0.21), JSON.stringify({ u, v }))
      prev = pt
    }
    assert.ok(
      Math.hypot(prev.x - aisle.at(-1).x, prev.z - aisle.at(-1).z) < 1e-6,
    )
  }
}
console.log(
  'Pacific Dream · terrain, camera, 6 tables × 3 transforms, relocated shop and purchase ledger passed',
)
