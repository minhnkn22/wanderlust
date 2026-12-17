// Sweep all ramps from their upper landings, from the water and across
// the pile grid, committing each step in the same order as the controller.
import assert from 'node:assert/strict'
import {
  beaches,
  strandAt,
  strandOut,
  strandRoute,
  strandState,
  strandSurface,
  strandSync,
} from '../src/strandWalk.js'
import { worldAt, localAt } from '../src/boarding.js'
import { datum, planStrand } from '../src/builder/strand.js'
import { wharfWidth } from '../src/builder/wharf.js'
import { swellAt } from '../src/swell.js'

const near = (a, b) =>
  assert(Math.abs(a - b) < 1e-6, 'Expected ' + a + ' near ' + b)
let routes = 0,
  steps = 0
function sweep(start, route, b) {
  const { site } = b
  const p = { ...start }
  strandSync(p)
  for (const dest of route) {
    const x0 = p.x,
      z0 = p.z
    const n = Math.ceil(Math.hypot(x0 - dest.x, z0 - dest.z) / 0.19)
    for (let j = 1; j <= n; j++) {
      const x = x0 + ((dest.x - x0) * j) / n,
        z = z0 + ((dest.z - z0) * j) / n
      const hit = strandAt(p, x, z) ?? site.at({ x, z })
      assert(
        hit?.pass(0.27),
        site.id + ' blocked at ' + localAt(site.street, { x, z }),
      )
      Object.assign(p, { x, z })
      strandSync(p)
      steps++
    }
  }
  routes++
  return p
}

for (const b of beaches) {
  const { site } = b
  assert(b.props.some((p) => p.tower) && b.props.some((p) => !p.tower))
  assert.deepEqual(planStrand(site).props, b.props)
  if (site.beach.inland) {
    const [west, east, north] = site.beach.inland
    const shelf = site.point((east + west) / 2, -100)
    assert(b.inland(shelf.x, shelf.z).height > 1)
    for (const [u, v] of site.beach.river ?? []) {
      if (u < west || u > east || v < north || v > 0) continue
      const q = site.point(u, v)
      const creek = b.inland(q.x, q.z)
      near(creek.channel, 0)
      assert(creek.height < datum)
    }
  }
  for (const g of b.gates) {
    near(g.rise(0), site.level)
    near(g.rise(g.depth), b.base(g.a, g.b))
    assert(!b.props.some((p) => Math.hypot(p.x - g.a, p.z - g.b) < 6))
    const start = site.point(g.x, g.z - 5)
    const end = sweep(start, strandOut(site, start), b)
    assert.equal(end.strand, site.id)
    near(strandAt(end).offset, -5)
    const back = sweep(end, strandRoute(strandAt(end), end), b)
    assert(!back.strand)
    near(Math.hypot(back.x - site.walk[0].x, back.z - site.walk[0].z), 0)
    for (const q of [-5, 0, 3, 10, 34]) {
      const p = b.point(g.a, b.shore(g.a) + q)
      const hit = strandAt(p)
      assert(hit?.sand)
      const shore = strandSurface(p.x, p.z)
      near(shore.water, q)
      near(shore.weight, 1)
      const y = -27
      const area = { height: () => y + shore.base, group: { position: { y } } }
      const contact = strandState(hit, p, area, 3.17, 0.68)
      near(contact.surface, datum + y + swellAt(p.x, p.z, q, 3.17, 0.68).height)
      assert.equal(contact.swim, q > 3.3)
      if (q > 9) assert(contact.depth > 1)
    }
  }
  sweep(site.walk[0], strandOut(site, site.walk[0]), b)
  // Identical horizontal coordinates above and below. Only the lower
  // state hits the posts. An under-deck save still returns to the street.
  for (const z of [22.5, 37.5, 62.5, 87.5]) {
    const deck = site.pier(-1.5, z)
    assert(!strandAt(deck))
    const saved = JSON.parse(JSON.stringify({ ...deck, strand: site.id }))
    const foot = strandAt(saved)
    assert(foot.under && foot.sand && foot.pass(0.27))
    const post = site.pier(0, z - 2.5)
    assert.equal(strandAt(saved, post.x, post.z).pass(0.27), false)
    assert(site.at(post).wood)
    const back = sweep(saved, strandRoute(foot, saved), b)
    assert(!back.strand)
  }
  for (const x of [
    b.left + 3,
    b.left * 0.3,
    20,
    100,
    b.right * 0.5,
    b.right - 4,
  ]) {
    for (const m of [-15, 5]) {
      const start = b.point(x, b.shore(x) + m)
      if (!b.free(x, b.shore(x) + m)) continue
      start.strand = site.id
      sweep(start, strandRoute(strandAt(start), start), b)
    }
  }
  // The receiving deep shelf overlaps the intertidal mask at both sites.
  for (let z = 0; z < site.spec.length; z += 3) {
    const half = wharfWidth(site.spec, z) / 2
    for (const a of [-half, 0, half]) {
      const p = site.pier(a, z)
      const [x, v] = localAt(b.frame, p)
      if (v - b.shore(x) < 0) continue
      const probe = strandSurface(p.x, p.z)
      assert(probe.base < 0 && probe.weight > 0.99)
    }
  }

  // Move and turn the source frames, then reverse independent ramp data.
  const pivot = { x: 328, z: -413, angle: 0.47 }
  const move = (f) => ({
    ...worldAt(pivot, f.x, f.z),
    angle: f.angle + pivot.angle,
  })
  const fixture = planStrand({
    ...site,
    street: move(site.street),
    deck: move(site.deck),
    beach: { ...site.beach, ramps: [...site.beach.ramps].reverse() },
  })
  assert.deepEqual(fixture.props, b.props)
  for (const g of fixture.gates)
    near(g.base, b.gates.find((h) => g.x === h.x).base)
  assert.throws(() =>
    planStrand({
      ...site,
      beach: {
        ...site.beach,
        line: [
          [0, 0],
          [0, 31],
        ],
      },
    }),
  )
  assert.throws(() =>
    planStrand({ ...site, beach: { ...site.beach, ramps: [0, 2] } }),
  )
}
assert(beaches.length >= 2)
console.log(
  'Walked ' +
    routes +
    ' routes and ' +
    steps +
    ' steps across ' +
    beaches.length +
    ' beaches and verified contact, navigation, sea levels, moved layouts and under-deck state.',
)
