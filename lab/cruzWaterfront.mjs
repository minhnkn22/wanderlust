// Run from the repository root with node lab/cruzWaterfront.mjs.
import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import * as T from 'three'
import {
  waterfronts,
  waterfrontAt,
  waterfrontShore,
} from '../src/waterfronts.js'
import { wharfOffset, wharfWidth, wharfSections } from '../src/builder/wharf.js'
import { localAt, worldAt } from '../src/boarding.js'
import { nodes, blockAt } from '../src/blockGraph.js'
import { layoutWaterfront } from '../src/builder/waterfront.js'
import { strandLayout, strandSurface } from '../src/strandWalk.js'
import data from '../src/builder/cruzWaterfront.json' with { type: 'json' }
import menus from '../src/builder/malibu.json' with { type: 'json' }

const near = (a, b, e = 1e-6) =>
  assert(Math.abs(a - b) < e, a + ' differs from ' + b)
const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const site = waterfronts.find((s) => s.id === data.id)
const { link, parkPath, street, boardwalk, deck, spec, point, walk, level } =
  site
const anchor = nodes.find((n) => n.id === data.anchor)
near(distance(anchor, walk[0]), 0)
near(distance(deck, point(0, 206)), 0, 0.01)
near(distance(boardwalk, point(590, 82)), 0)
assert(link.points.at(-1).s > 1400 && link.points.at(-1).s < 1700)
assert.equal(new Set(link.segments.map((s) => s.name)).size, 4)
assert(link.near(anchor, 1) && !link.near(deck, 30))
assert(!waterfrontAt(street.x + 5000, street.z))

function testPath(layout, start, route, end, live) {
  near(distance(route.at(-1), end), 0)
  let a = start,
    count = 0
  for (const b of route) {
    const n = Math.ceil(distance(a, b) / 0.2 - 1e-8)
    for (let i = 1; i <= n; i++) {
      const p = {
        x: a.x + ((b.x - a.x) * i) / n,
        z: a.z + ((b.z - a.z) * i) / n,
      }
      const hit = live ? waterfrontAt(p.x, p.z) : layout.at(p)
      assert(
        hit?.pass(0.27),
        'Blocked at ' + JSON.stringify(localAt(layout.street, p)),
      )
      assert(hit.site === layout)
      if (live && hit.lane) {
        const shore = waterfrontShore(p.x, p.z)
        assert(shore?.grade && shore.base < hit.height)
        near(shore.weight, 1)
      }
      count++
    }
    a = b
  }
  return count
}
function paths(layout, live) {
  const a = layout.walk[0],
    b = layout.walk.at(-1),
    c = layout.point(boardwalk.u, boardwalk.path[0][1])
  const ends = [
    [a, b, false],
    [b, a, true],
    [a, c, 'park'],
    [c, a, true],
    [c, b, false],
    [b, c, 'park'],
  ]
  return ends.reduce(
    (count, [start, end, back]) =>
      count + testPath(layout, start, layout.route(start, back), end, live),
    0,
  )
}
// The portal overlaps a mapped street. The town player can enter from
// either side of the street without catching a body-radius lip at station 0.
const portal = site.point(-897.037, -676.865)
assert(blockAt(portal.x, portal.z, 1.98))
near(distance(anchor, portal), link.half, 0.001)
assert.equal(site.at(portal)?.lane?.station, 0)
assert(site.at(portal)?.pass(0.27))
const approach = nodes.find((n) => n.id === 'cruz-24')
for (const side of [-3, 0, 3]) {
  const d = distance(anchor, approach),
    dx = (approach.x - anchor.x) / d,
    dz = (approach.z - anchor.z) / d
  for (let step = 0; step <= 250; step++) {
    const along = (250 - step) * 0.04
    const x = anchor.x + dx * along - dz * side,
      z = anchor.z + dz * along + dx * side
    const q = waterfrontAt(x, z)
    assert(q ? q.pass(0.27) : blockAt(x, z, 1.98))
  }
}
const samples = paths(site, true)
assert.equal(parkPath.length > 10, true)
for (const q of site.park.rides) {
  assert(site.at(q)?.pass(0.27) && site.park.rideAt(q) === q)
  const [x] = localAt(street, q)
  testPath(site, point(x, 139), [q], q, true)
}
for (const g of strandLayout(site).gates) {
  testPath(
    site,
    point(g.x, 139),
    [point(g.x, g.z - 0.51)],
    point(g.x, g.z - 0.51),
    true,
  )
}
for (const z of [0, 46, 275, 460, 715]) {
  const p = site.pier(0, z),
    patch = strandSurface(p.x, p.z)
  assert(patch && patch.base < level)
  if (z >= 275) assert(patch.base < 0)
}
for (const h of spec.halls) {
  assert.equal(site.at(site.pier(h.x, h.z))?.pass(0.27), false)
  for (const side of [-1, 1]) {
    const x = h.x + side * (h.width * 0.5 + 0.8)
    const a = site.pier(x, h.z - h.length * 0.5),
      b = site.pier(x, h.z + h.length * 0.5)
    testPath(site, a, [b], b, true)
  }
}
assert(wharfOffset(spec, 730) < -55)
assert.throws(
  () => wharfSections({ ...spec, profile: spec.profile.toReversed() }),
  /profile/,
)
const movedAnchor = { x: 262130, z: -458925, s: 1220, angle: -1.24, y: 4 }
const moved = layoutWaterfront(
  { ...structuredClone(data), id: 'test-site' },
  movedAnchor,
  menus.terrace.menu,
)
assert.equal(paths(moved, false), samples)
for (const [i, q] of walk.entries()) {
  const delta = localAt({ ...anchor, angle: 0 }, q)
  near(distance(moved.walk[i], worldAt(movedAnchor, ...delta)), 0)
}

// Stub asset loading only. Raycast the actual boards and the graded street
// mesh against the source profile, including the dogleg on the outer wharf.
const three = JSON.stringify(import.meta.resolve('three'))
const hooks = registerHooks({
  resolve(id, context, next) {
    const stub = (code) => ({
      url:
        'data:text/javascript,' +
        encodeURIComponent('import * as T from ' + three + ';' + code),
      shortCircuit: true,
    })
    if (id === './coastProps.js')
      return stub(
        'export const surface=()=>new T.MeshStandardMaterial({map:new T.Texture(),vertexColors:true})',
      )
    if (id === './environment' || id === './environment.js')
      return stub(
        'export const nighttime={value:0},buildings=new T.MeshLambertMaterial({side:T.DoubleSide})',
      )
    if (id === './weather')
      return stub('export const seaWind={value:0},seconds={value:0}')
    if (id === './leafTint') return stub('export const leafTint=()=>27')
    if (id.includes('chaparral.webp'))
      return stub('export default "tree atlas"')
    if (id === './glazing.js') return stub('export const furnishBays=()=>{}')
    if (id === './textiles.js')
      return stub('export const milled=()=>new T.MeshStandardMaterial()')
    if (id.startsWith('./') && !id.endsWith('.js') && !id.endsWith('.json'))
      return next(id + '.js', context)
    return next(id, context)
  },
})
const load = T.TextureLoader.prototype.load
T.TextureLoader.prototype.load = () => new T.Texture()
const { waterfrontApproach } = await import('../src/waterfrontApproach.js')
const { publicWharf } = await import('../src/publicWharf.js')
hooks.deregister()
T.TextureLoader.prototype.load = load
for (const low of [true, false]) {
  const deckGroup = new T.Group(),
    approach = new T.Group()
  waterfrontApproach(approach, site, low)
  publicWharf(deckGroup, spec, low)
  let triangles = 0,
    bytes = 0
  for (const m of [...approach.children, ...deckGroup.children]) {
    triangles +=
      (m.geometry.index?.count ?? m.geometry.attributes.position.count) / 3
    bytes += m.geometry.index?.array.byteLength ?? 0
    for (const a of Object.values(m.geometry.attributes)) {
      assert(a.array.every(Number.isFinite))
      bytes += a.array.byteLength
    }
  }
  const ray = (x, z, target) =>
    new T.Raycaster(
      new T.Vector3(x, 40, z),
      new T.Vector3(0, -1, 0),
    ).intersectObject(target, false)
  for (const { a, b } of link.segments) {
    const [x, z] = localAt(street, { x: (a.x + b.x) / 2, z: (a.z + b.z) / 2 })
    const hit = ray(x, z, approach.children[0])[0]
    assert(hit)
    near(hit.point.y, (a.y + b.y) / 2 - level, 0.025)
  }
  const halls = deckGroup.getObjectByName('Wharf halls')
  for (const { x, z, height } of spec.halls)
    assert(ray(x, z, halls)[0]?.point.y > height)
  // A fixed pedestrian camera looks along the retail stretch. Check
  // the shop-lined pedestrian sightline and the clear centre of the lane.
  const camera = new T.PerspectiveCamera(53, 16 / 9, 0.06, 650)
  camera.position.set(0, 1.65, 360)
  camera.lookAt(-7, 1.65, 394)
  camera.updateMatrixWorld()
  const view = new T.Raycaster()
  view.setFromCamera(new T.Vector2(0, 0), camera)
  const front = view.intersectObject(deckGroup)[0]
  assert(front?.object === halls && front.distance > 20 && front.distance < 60)
  for (const x of [-1, 0, 1]) {
    view.set(new T.Vector3(x, 1.65, 360), new T.Vector3(0, 0, 1))
    assert(!view.intersectObject(halls).length)
  }
  const deckPlanks = deckGroup.getObjectByName('Wharf boards')
  for (const z of [
    6.04, 147.11, 320.07, 510.27, 614.29, 666.16, 704.57, 729.15,
  ]) {
    const center = wharfOffset(spec, z),
      edge = wharfWidth(spec, z) / 2
    assert(ray(center, z, deckPlanks).length)
    for (const side of [-1, 1]) {
      assert(ray(center + side * (edge - 0.36), z, deckPlanks).length)
      assert(!ray(center + side * (edge + 0.15), z, deckPlanks).length)
    }
  }
  console.log({
    low,
    samples,
    triangles,
    bytes,
    meshes: approach.children.length + deckGroup.children.length,
  })
}
