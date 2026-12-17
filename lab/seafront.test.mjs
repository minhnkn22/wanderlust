import assert from 'node:assert/strict'
import { waterfronts } from '../src/waterfronts.js'
import { layoutSeafront } from '../src/builder/seafront.js'
import catalog from '../src/builder/seafront.json' with { type: 'json' }
import { validMenu } from '../src/cafe.js'
import { localAt, worldAt } from '../src/boarding.js'
import { paintTown } from '../src/townChart.js'
import { strandLayout } from '../src/strandWalk.js'

let checks = 0,
  entries = 0
function walk(site, a, b) {
  const n = Math.ceil(Math.hypot(a.x - b.x, a.z - b.z) / 0.14)
  for (let j = 0; j <= n; j++) {
    const p = { x: a.x + (j / n) * (b.x - a.x), z: a.z + (j / n) * (b.z - a.z) }
    assert(
      site.at(p)?.pass(0.34),
      site.id + ' path blocked at ' + localAt(site.street, p),
    )
  }
}
function phone(site, position, name) {
  for (const angle of [site.street.angle, Math.PI, -1.9, 1])
    for (const scale of [1.4, 3.3]) {
      const labels = [],
        points = []
      let path,
        depth = 0
      const c = new Proxy(
        {
          beginPath() {
            path = []
          },
          lineTo(x, z) {
            path.push([x, z])
          },
          stroke() {
            points.push(path)
          },
          fillText(label) {
            labels.push(label)
          },
          save() {
            depth++
          },
          restore() {
            depth--
          },
        },
        { get: (obj, k) => obj[k] ?? (() => {}) },
      )
      paintTown(c, {
        x: position.x,
        z: position.z,
        cx: 165,
        cy: 250,
        w: 330,
        h: 465,
        scale,
        angle,
        reach: 360 / scale,
        day: scale > 2,
      })
      assert.equal(depth, 0)
      assert(
        labels.includes(name),
        name + ' missing at ' + scale + 'x, ' + angle,
      )
      for (const p of points.flat()) assert(p.every(Number.isFinite))
      checks++
    }
}
for (const site of waterfronts) {
  if (!catalog.sites[site.id]) continue
  const { shops } = site
  assert.deepEqual(shops.map((v) => v.kind).sort(), [
    'hotel',
    'kitchen',
    'surf',
  ])
  for (const v of shops) {
    entries++
    const from = v.at(0, 4)
    for (const p of [v.door, v.interior, v.desk, v.bed, v.table, v.shop].filter(
      Boolean,
    )) {
      assert(site.at(p)?.pass(0.34))
      if (p !== v.door) assert.equal(site.at(p).shop.uid, v.uid)
    }
    walk(site, from, v.desk)
    walk(site, v.desk, from)
    assert.equal(v.pass(v.at(-3, 0.05), 0.33), false)
    assert.equal(v.pass(v.clerk, 0.33), false)
    phone(site, v.door, v.name)
    if (v.kind === 'kitchen') {
      assert(validMenu(v.menu))
      assert.equal(v.seats.length, v.room.tables.length * 2)
      for (const seat of v.seats) {
        const [x, z] = v.local(seat)
        const beside = v.at(x - 0.99 * Math.sign(x), z)
        assert(site.at(beside).pass(0.34))
        assert.equal(site.at(beside).seat(), seat)
      }
      for (const g of v.room.galley) assert(!v.pass(v.at(g[0], g[1]), 0.34))
    } else if (v.kind === 'surf') {
      assert(
        v.inventory.every((i) => i.id && i.name && i.detail && i.price > 0),
      )
      walk(site, v.interior, v.shop)
    } else {
      const hall = v.at(3.4, -3.3)
      walk(site, v.interior, hall)
      walk(site, hall, v.bed)
      assert(!v.pass(v.pillow))
    }
  }
  for (const q of strandLayout(site).gates) phone(site, q.toe, 'Beach ramp')
  if (site.park) {
    phone(site, site.boardwalk, site.park.config.marquee)
    for (const r of site.park.rides) phone(site, r, r.name)
  }
  const street = { x: 912, z: 145, angle: 1.2 }
  const shifted = layoutSeafront(
    { id: site.id, street, level: 1, point: (x, z) => worldAt(street, x, z) },
    catalog.sites[site.id].toReversed(),
  )
  for (const venue of shifted) {
    const original = shops.find((v) => v.uid === venue.uid)
    assert(original)
    const [x, z] = venue.local(venue.desk)
    const [u, v] = original.local(original.desk)
    assert(Math.hypot(x - u, z - v) < 1e-7)
    assert(venue.pass(venue.desk, 0.34))
  }
}
console.log(entries + ' promenade venues and ' + checks + ' phone views')
