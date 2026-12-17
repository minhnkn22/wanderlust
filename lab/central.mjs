import assert from 'node:assert/strict'
import { Batch } from '../src/geometry.js'
import {
  sites,
  routeSites,
  headroom,
  portalEdge,
} from '../src/corridorSites.js'
import { countryEdge } from '../src/countryArt.js'
import { tunnelBatch } from '../src/gorge.js'
import data from '../src/builder/central.json' with { type: 'json' }
import roads from '../src/data/roadbook.json' with { type: 'json' }
import { along, project } from '../src/drivePath.js'
import * as T from 'three'

const d = 6000
const copy = structuredClone(data)
for (const q of copy.tunnels) {
  q.start += d
  q.end += d
  q.side *= -1
}
for (const r of copy.reaches.reverse()) {
  r[1] += d
  r[2] += d
}
const other = sites(copy)
assert.throws(() =>
  sites({ ...data, tunnels: [...data.tunnels, ...data.tunnels] }),
)
assert.throws(() =>
  sites({ ...data, reaches: [...data.reaches, ['bad', 1, 12, 'corn', 2, 1]] }),
)
const row = (s) => (x, h) => [x, h, -s]
let samples = 0
for (const [id, start, end, kind] of data.reaches) {
  for (let s = Math.ceil(start / 6) * 6; s < end; s += 6) {
    const a = routeSites.reach(s),
      b = other.reach(s + d)
    assert.equal(a.id, id)
    assert.equal(b.kind, kind)
    for (const side of [-1, 1]) {
      function generate(item, t) {
        const hits = [],
          plants = [],
          m = new Batch()
        const trees = {
          at(...q) {
            plants.push(q)
          },
          stand(...q) {
            plants.push(q)
          },
        }
        countryEdge(item, t, side, m, row(s), 0, trees, hits)
        assert(m.p.every(Number.isFinite))
        assert(hits.every((h) => Math.abs(h.x) - (h.w ?? h.radius) > 7.62))
        return [hits, plants, m.p]
      }
      assert.deepEqual(generate(a, s), generate(b, s + d))
      samples++
    }
  }
}
const real = data.tunnels[0]
assert.equal(
  roads.spans.find((x) => x[0] === real.start)[3],
  'Gaviota Gorge Tunnel',
)
assert.equal(roads.spans.find((x) => x[0] > real.start)[0], real.end)
for (const q of [real, ...copy.tunnels]) {
  const group = new T.Group(),
    m = new Batch(),
    arch = tunnelBatch()
  for (let s = q.start; s < q.end; s += 6) {
    arch.slice(m, q, s, row, { at() {} })
    for (let j = 0; j < m.p.length; j += 3) {
      const u = m.p[j] * q.side,
        h = m.p[j + 1]
      if (u > 0.32 && u < 6.35) assert(h > 3.62)
    }
    m.p.length = m.c.length = 0
  }
  arch.flush(group)
  assert.equal(group.children.length, 2)
  for (const { geometry } of group.children) {
    const v = geometry.attributes.position
    assert(v.count > 120 && v.array.every(Number.isFinite))
    if (geometry.attributes.uv)
      assert.equal(geometry.attributes.uv.count, v.count)
  }
}
for (let s = real.start; s < real.end; s += 1) {
  const a = along(s)
  for (const w of [-4.5, -1.5, 1.5, 4.5]) {
    const q = project(
      a.x + w * Math.cos(a.angle),
      a.z - w * Math.sin(a.angle),
      s,
    )
    assert.equal(portalEdge(q, 1.09), null)
    if (w > 0) assert(headroom(real, w) > 4.9)
  }
  for (const side of [-1, 1]) {
    assert(portalEdge({ s, d: 0.2, side }, 0.3))
    assert.equal(!!portalEdge({ s, d: 7.18, side }, 0.32), side === 1)
  }
}
console.log({ samples, tunnelMetres: real.end - real.start })
