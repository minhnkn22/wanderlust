// Verify baked topology independently of movement, rendering and path search.
import assert from 'node:assert/strict'
import pack from '../src/data/blockNetwork.json' with { type: 'json' }
import { townNodes } from '../src/townNetwork.js'

const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
function foot(p, a, b) {
  const x = b.x - a.x,
    z = b.z - a.z
  const t = Math.max(
    0,
    Math.min(1, ((p.x - a.x) * x + (p.z - a.z) * z) / (x * x + z * z)),
  )
  return distance(p, { x: a.x + t * x, z: a.z + t * z })
}
const side = (a, b, p) => (b.x - a.x) * (p.z - a.z) - (b.z - a.z) * (p.x - a.x)
function separation({ a, b }, { a: c, b: d }) {
  if (side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0)
    return 0
  return Math.min(foot(c, a, b), foot(d, a, b), foot(a, c, d), foot(b, c, d))
}
function verify({ nodes, edges }, junctions) {
  const byID = new Map(nodes.map((n) => [n.id, n]))
  assert.equal(byID.size, nodes.length)
  assert.equal(new Set(edges.map((e) => e.id)).size, edges.length)
  const tips = new Map(),
    adj = new Map(nodes.map((n) => [n, new Set()]))
  const legs = []
  for (const n of nodes) {
    assert([n.x, n.z, n.s].every(Number.isFinite))
    if (!n.crossing) continue
    const key = n.crossing + '/' + n.arm
    assert(!tips.has(key), key)
    tips.set(key, n)
  }
  for (const a of junctions) {
    for (const [i, arm] of a.arms.entries()) {
      const p = { x: a.x + arm.length * arm.dx, z: a.z + arm.length * arm.dz }
      const b = tips.get(a.id + '/' + i)
      if (b) {
        assert(arm.length >= 23)
        assert(distance(p, b) < 0.01, 'Disconnected street ' + b.id)
        if (b.length != null) assert.equal(arm.length, b.length)
        tips.delete(a.id + '/' + i)
      }
      legs.push({ a, b: b || p, width: arm.width })
    }
  }
  assert.equal(tips.size, 0)
  const roads = edges.map((e) => {
    const a = byID.get(e.from),
      b = byID.get(e.to)
    assert(e.name && e.width > 0 && e.width < 16)
    assert(a && b && distance(a, b) >= 19 && !adj.get(a).has(b), e.id)
    adj.get(a).add(b)
    adj.get(b).add(a)
    return { a, b, width: e.width }
  })
  for (const [i, road] of roads.entries()) {
    for (const leg of [...roads.slice(i + 1), ...legs]) {
      if ([leg.a, leg.b].some((n) => n === road.a || n === road.b)) continue
      assert(
        separation(road, leg) > (road.width + leg.width) / 2,
        'Overlapping nonincident roads at ' + road.a.id + ' and ' + leg.a.id,
      )
    }
  }
  const seen = new Set()
  let components = 0,
    gates = 0
  for (const n of nodes) {
    if (seen.has(n)) continue
    const group = new Set([n])
    let count = 0
    for (const p of group) {
      seen.add(p)
      if (p.crossing) count++
      assert(adj.get(p).size + (p.crossing ? 1 : 0) >= 2, 'Dead end ' + p.id)
      for (const q of adj.get(p)) group.add(q)
    }
    assert(count >= 2, 'Isolated block ' + n.id)
    gates += count
    components++
  }
  return {
    components,
    gates,
    cycles: edges.length - nodes.length + components,
    metres: Math.round(
      roads.reduce((total, r) => total + distance(r.a, r.b), 0),
    ),
  }
}
assert.equal(pack.version, 1)
const totals = verify(pack, townNodes)
assert(totals.gates >= 60 && totals.metres >= 17000 && totals.cycles >= 18)
const moved = ({ x, z, ...rest }) => ({ ...rest, x: x + 1953, z: z - 783 })
const shuffled = {
  nodes: pack.nodes.map(moved).reverse(),
  edges: pack.edges.slice().reverse(),
}
assert.deepEqual(verify(shuffled, townNodes.map(moved)), totals)
shuffled.nodes.find((n) => n.crossing).x += 1
assert.throws(
  () => verify(shuffled, townNodes.map(moved)),
  /Disconnected street/,
)
console.log('Block survey verified', totals)
