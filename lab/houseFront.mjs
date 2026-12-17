import assert from 'node:assert/strict'
import { Batch } from '../src/geometry.js'
import { WallBatch } from '../src/wallBatch.js'
import { townLots } from '../src/townBlocks.js'
import { project } from '../src/drivePath.js'
import { roadDistricts } from '../src/builder/roadFronts.js'
import { planBlockFace } from '../src/builder/blockFaces.js'
import { planHouseFront } from '../src/builder/houseFront.js'
import { houseFront } from '../src/houseFront.js'
import book from '../src/data/roadbook.json' with { type: 'json' }
import tenants from '../src/data/townTenants.json' with { type: 'json' }

import rules from '../src/builder/houseFront.json' with { type: 'json' }

assert.equal(rules.version, 1)
assert(rules.minimumRouteDistance > 0 && rules.clearPath >= 2.6)
for (const profile of Object.values(rules.districts))
  assert(rules.profiles[profile])
for (const { trim, doors, diamond, shutters } of Object.values(
  rules.profiles,
)) {
  assert(trim.length && doors.length)
  for (const hex of [...trim, ...doors]) assert.match(hex, /^#[0-9a-f]{6}$/i)
  for (const probability of [diamond, shutters])
    assert(probability >= 0 && probability <= 1)
}
const classify = roadDistricts(book.markers)
const counts = {},
  profiles = new Set(),
  shapes = new Set()
let peak = 0,
  total = 0,
  n = 0,
  example
// Check frontage dimensions in the builder's local metre coordinate frame.
function draw(context) {
  const shell = new WallBatch(),
    glass = new Batch()
  const axes = {
    at: (u, y, d = 0) => [u, y, d],
    w: context.plan.face?.w,
    y: 0,
    box: (...args) => shell.box(...args),
    flat: (u, y, d, w, h, tone) =>
      shell.quad(
        [u - w / 2, y - h / 2, d],
        [u + w / 2, y - h / 2, d],
        [u + w / 2, y + h / 2, d],
        [u - w / 2, y + h / 2, d],
        tone,
      ),
  }
  const rendered = houseFront({ ...context, axes, shell, glass })
  return { rendered, shell, glass }
}
for (const lot of townLots) {
  const style = classify(
    lot.s,
    book.spans.findLast((span) => span[0] <= lot.s)?.[3],
    0.5,
  )
  const plan = planBlockFace({ lot, street: lot.street, style })
  const context = {
    lot,
    style,
    plan,
    routeDistance: project(lot.x, lot.z, lot.s, 550).d,
  }
  const h = planHouseFront(context)
  const { rendered, shell, glass } = draw(context)
  assert.equal(rendered, !!h)
  if (!h) {
    assert.equal(shell.p.length + glass.p.length, 0)
    continue
  }
  example ??= context
  counts[lot.town] = (counts[lot.town] ?? 0) + 1
  profiles.add(h.profile)
  shapes.add(h.portico)
  assert(
    !plan.shops && !plan.motif && !plan.accent && !tenants.byId[lot.id]?.length,
  )
  assert(Math.abs(h.door) + h.half <= plan.face.w / 2)
  assert(h.reach <= lot.gap - 7.4 - 2.6 + 1e-6)
  const windows = shell.ranges.reduce(
    (sum, row) => sum + row.n * (row.top - row.base),
    0,
  )
  assert.equal(windows, h.count * plan.levels - 1)
  assert(shell.ranges.every((row) => row.base >= 1))
  assert(glass.p.length > 0)
  for (const { p, c } of [shell, glass]) {
    assert.equal(p.length, c.length)
    assert(c.every(Number.isFinite))
    for (let j = 0; j < p.length; j += 3) {
      assert(Math.abs(p[j]) <= plan.face.w * 0.5 + 1e-5)
      assert(p[j + 1] >= -1e-5 && p[j + 1] <= plan.top + 1e-5)
      assert(p[j + 2] >= -1e-5 && p[j + 2] <= h.reach + 1e-5)
    }
  }
  const triangles = (shell.p.length + glass.p.length) / 9
  peak = Math.max(peak, triangles)
  total += triangles
  n++
}
assert(peak <= 800)
assert(
  profiles.size >= 2 && shapes.size === 2 && Object.keys(counts).length >= 3,
)
const { lot, plan } = example
const original = planHouseFront(example)
for (const variant of [
  { routeDistance: 14 },
  { lot: { ...lot, gap: 9 } },
  { lot: { ...lot, id: Object.keys(tenants.byId)[0] } },
  ...[
    { accent: {} },
    { shops: {} },
    { roof: null },
    { finish: { ...plan.finish, family: 'steel' } },
  ].map((change) => ({ plan: { ...plan, ...change } })),
])
  assert.equal(planHouseFront({ ...example, ...variant }), null)
// Moving the parcel and changing the start vertex must preserve the entry.
const moved = {
  ...lot,
  x: lot.x - 28,
  z: lot.z + 18,
  ring: [...lot.ring.slice(1), lot.ring[0]],
}
const street = { ...lot.street, x: lot.street.x - 28, z: lot.street.z + 18 }
const other = planBlockFace({ lot: moved, street, style: example.style })
assert.deepEqual(
  planHouseFront({ ...example, lot: moved, plan: other }),
  original,
)
console.log({ counts, n, peak, mean: Math.round(total / n) })
