import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import {
  roadParcel,
  roadDistricts,
  priority,
  fitGrade,
} from '../src/builder/roadFronts.js'
import { routeContext } from '../src/roadContext.js'
import { districts, roadGrid } from '../src/roadSurvey.js'
import { align } from '../src/alignment.js'
import { Batch } from '../src/geometry.js'
import { WallBatch } from '../src/wallBatch.js'
import { Lettering } from '../src/shopfront.js'
import { frontage } from '../src/roadFront.js'
import road from '../src/data/road.json' with { type: 'json' }
import refined from '../src/data/refined.json' with { type: 'json' }
import table from '../src/builder/roadFronts.json' with { type: 'json' }
import source from '../src/data/roadbook.json' with { type: 'json' }
import profile from '../src/data/coastal.json' with { type: 'json' }
import region from '../src/builder/passage.json' with { type: 'json' }
import keys from '../src/data/sectorKeys.json' with { type: 'json' }
import styles from '../src/builder/facades.json' with { type: 'json' }

const plan = roadDistricts(source.markers)
const book = routeContext(source, profile.length)
const section = districts(region.chapters, profile.length)
assert.equal(table.version, 1)
const names = new Set()
for (const [id, list] of Object.entries(table.streets)) {
  const style = table.districts[id]
  for (const id of style.families) assert.ok(styles.families[id])
  for (const n of [style.trade, style.studio, style.upper])
    assert.ok(n >= 0 && n <= 1)
  for (const name of list) {
    assert.ok(!names.has(name) && source.spans.some((r) => r[3] === name), name)
    names.add(name)
    assert.equal(plan(0, name, 0), style)
  }
}
for (const [id, list] of Object.entries(table.centers)) {
  assert.ok(table.districts[id])
  for (const [name, reach] of Object.entries(list)) {
    assert.ok(
      source.markers.some((r) => r[1] === 'place' && r[2] === name) &&
        reach > 0,
      name,
    )
  }
}
const moved = {
  ...table,
  streets: { mission: ['Via Norte'] },
  centers: { terrace: { Bayview: 1000 }, valley: { Hills: 1380 } },
}
const markers = [
  [100, 'place', 'Bayview'],
  [1730, 'place', 'Hills'],
]
const fixture = roadDistricts(markers, moved)
const reversed = roadDistricts([...markers].reverse(), moved)
assert.equal(fixture(450, 'Via Norte', 0), table.districts.mission)
for (let i = 200; i < 3500; i += 5)
  assert.equal(fixture(i, '', 0.65), reversed(i, '', 0.65))
assert.equal(fixture(100, '', 0), table.districts.terrace)
assert.equal(fixture(1730, '', 0), table.districts.valley)
assert.equal(fixture(4500, '', 0), undefined)

const mock = Array.from({ length: 70 }, (_, i) => ({
  x: i,
  z: 12,
  gap: 17 + i / 3,
  w: 8,
  d: 9,
  shops: {},
  face: {},
}))
const draw = priority(mock)
assert.deepEqual(draw, priority([...mock].reverse()))
assert.equal(draw.filter((q) => q.detail).length, 52)
assert.equal(draw.filter((q) => q.shops).length, 18)
const site = {
  x: 0,
  z: 0,
  y: 2,
  w: 8,
  d: 6,
  gap: 24,
  face: { x: 1, z: 0, c: 1, s: 0 },
  shops: {},
}
const threshold = fitGrade(structuredClone(site), () => 0.73)
assert.ok(
  threshold.apron && threshold.shops && Math.abs(threshold.y - 0.8) < 1e-7,
)
assert.equal(threshold.face.y, threshold.y)
const hill = fitGrade(structuredClone(site), (x, z) => x + z)
assert.equal(hill.shops, null)
assert.ok(hill.foundation > 9 && !hill.apron)

let largest = 0,
  signCount = 0
function geometry(parcel) {
  const s = new WallBatch(),
    g = new Batch(),
    l = new Lettering()
  frontage(s, parcel, null, parcel.town, parcel.warehouse, true, g, l)
  const tris = (s.p.length + g.p.length + l.p.length) / 9
  largest = Math.max(largest, tris)
  assert.ok(tris < 2900)
  for (const b of [s, g, l]) {
    assert.ok(b.p.every(Number.isFinite))
    for (let i = 0; i < b.p.length; i += 3) {
      const x = b.p[i] - parcel.x,
        z = b.p[i + 2] - parcel.z,
        y = b.p[i + 1] - parcel.y
      const c = Math.cos(parcel.angle),
        a = Math.sin(parcel.angle)
      const overhang = Math.max(
        Math.abs(x * c - z * a) - parcel.w * 0.5,
        Math.abs(x * a + z * c) - parcel.d * 0.5,
      )
      if (parcel.apron && y < 0 && overhang > 1.41) {
        assert.ok(overhang <= 1.921 && parcel.shops)
        continue
      }
      assert.ok(overhang <= 1.41)
      if (y < 2.21) assert.ok(overhang < 0.32)
    }
  }
  if (parcel.shops) {
    signCount++
    assert.ok(l.p.length > 0 && g.p.length > 0)
    for (let j = 1; j < l.p.length; j += 3)
      assert.ok(l.p[j] >= parcel.y && l.p[j] < parcel.y + parcel.top)
  }
  return tris
}
for (const side of [-1, 1]) {
  for (let i = 0; i < 50; i++) {
    const x = 400000 + i,
      angle = i * 0.172
    const p = { s: 599940, d: 36, side }
    const plot = { x, z: -171248, y: 80, w: 22, d: 9, h: 5, angle }
    const frame = roadParcel(plot, p, 0, section(p.s), book.road(p.s), 5, plan)
    assert.equal(frame.w * frame.d, plot.w * plot.d)
    assert.ok((x - frame.face.x) * side > 0)
    geometry(frame)
    const freeway = roadParcel(
      plot,
      p,
      0,
      section(p.s),
      [0, 'motorway', '1', 'Mission Street'],
      6,
      plan,
    )
    assert.ok(!freeway.shops)
  }
}
assert.ok(signCount > 12)

const local = align(road.points, refined)
const bytes = (key) => inflateSync(readFileSync('src/assets/' + key + '.bin'))
const ground = bytes('coastal')
const grid = roadGrid(
  profile,
  new Int16Array(ground.buffer, ground.byteOffset, ground.length / 2),
  bytes('cover'),
)
// Approximate station check before game grade, sea and reservation filtering.
// Apply the projected footprint with data-supplied chainage and heading.
const reports = {},
  costs = []
let shops = 0,
  total = 0
for (const k of keys) {
  const items = JSON.parse(readFileSync('public/geo/' + k + '.json'))
  let tris = 0
  const places = []
  for (const [x, z, w, d, angle, h, at, measured] of items) {
    if (at <= region.localEnd) continue
    let lo = 0,
      hi = local.length - 1
    while (lo + 1 < hi) {
      const mid = (lo + hi) >> 1
      if (local[mid][3] > at) hi = mid
      else lo = mid
    }
    const a = local[lo],
      b = local[hi],
      u = (at - a[3]) / (b[3] - a[3])
    const heading = Math.atan2(a[0] - b[0], a[1] - b[1])
    const dx = x - a[0] - (b[0] - a[0]) * u,
      dz = z - a[1] - (b[1] - a[1]) * u
    const p = {
      s: at,
      d: Math.hypot(dx, dz),
      side: Math.sign(dx * Math.cos(heading) - dz * Math.sin(heading)),
    }
    if (p.d < Math.hypot(w, d) * 0.47 + 14 || p.d > 135) continue
    const span = book.road(at)
    const parcel = roadParcel(
      { x, z, y: 30, w, d, angle, h, measured },
      p,
      heading,
      section(at),
      span,
      grid.cover(x, z),
      plan,
    )
    if (!parcel.town || parcel.gap > 69 || parcel.w <= 5.5 || parcel.d <= 4.5)
      continue
    total++
    if (parcel.shops) shops++
    if (!names.has(span[3])) continue
    const log = (reports[span[3]] ??= { fronts: 0, signed: 0, faces: 0 })
    log.fronts++
    if (parcel.shops) log.signed++
    places.push({ ...parcel, roadName: span[3] })
  }
  for (const parcel of priority(places)) {
    if (!parcel.detail) continue
    const sample = geometry(fitGrade(parcel, () => 30))
    tris += sample
    reports[parcel.roadName].faces += sample
  }
  if (tris) costs.push(tris)
}
assert.ok(total > 1500 && shops > 140)
assert.ok(Object.keys(reports).length >= 15)
console.table(reports)
console.log({ total, shops, largest, maxSector: Math.max(...costs) })

const edgePlan = roadDistricts(source.markers)
const avenue = source.spans.find((r) => r[3] === 'East Ocean Avenue')
assert(edgePlan.street(220813, avenue))
assert(!edgePlan.street(218820, avenue))
assert(edgePlan.street(218820, avenue, true))
assert(!edgePlan.street(220813, [0, 'motorway', '', avenue[3]], true))
assert(!edgePlan.street(220813, [0, 'trunk', '', 'Test field']))
const relocated = roadDistricts([[5000, 'place', 'Lompoc']])
assert(relocated.street(5020, avenue))
assert(!relocated.street(220813, avenue))
