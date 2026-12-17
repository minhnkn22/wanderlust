import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import * as T from 'three'
import { fairground } from '../src/builder/fairground.js'
import { waterfronts } from '../src/waterfronts.js'
import { worldAt, localAt } from '../src/boarding.js'
import data from '../src/builder/fairground.json' with { type: 'json' }

// Verify actual CPU mesh geometry without loading weather textures or fonts.
const hooks = registerHooks({
  resolve(id, ctx, next) {
    if (id === './environment.js')
      return {
        url: 'data:text/javascript,export const nighttime={value:0}',
        shortCircuit: true,
      }
    return next(id, ctx)
  },
})
const { boardwalk } = await import('../src/boardwalk.js')
hooks.deregister()
globalThis.document = {
  createElement: () => ({
    getContext: () => ({
      save() {},
      restore() {},
      translate() {},
      fillRect() {},
      strokeRect() {},
      fillText() {},
    }),
  }),
}
const site = waterfronts.find((v) => v.park)
assert(site)
for (const ride of site.park.rides) {
  assert.equal(site.park.rideAt(ride)?.id, ride.id)
  assert(site.park.blocks(worldAt(ride, 0, -2.5), 0.35))
  for (let i = 0; i < 29; i++)
    assert(site.at(worldAt(ride, 0, i))?.pass(0.35), ride.id + ' approach ' + i)
}

const origin = { x: 0, z: 0, angle: 0 }
const reordered = structuredClone(data)
reordered.arcades.reverse()
reordered.name = 'Second site'
const moved = fairground(
  { x: 90, z: 455, angle: 2.17, fairground: reordered },
  14.6,
)
assert.equal(moved.config.name, reordered.name)
for (const change of [
  (d) => {
    d.coaster.lanes[0] = 1
  },
  (d) => {
    d.coaster.heights[2][0][1] = 7.1
  },
  (d) => {
    d.cable.id = d.coaster.id
  },
  (d) => {
    d.coaster.length = 120
  },
  (d) => {
    d.entrance = 'missing'
  },
  (d) => {
    d.cable.bays = 0
  },
]) {
  const invalid = structuredClone(data)
  change(invalid)
  assert.throws(
    () => fairground(origin, 0, invalid),
    /track|height|ride|arcade|short/i,
  )
}
const park = fairground(origin, 0)
for (const q of park.rides) {
  const ride = moved.rides.find((v) => q.id === v.id)
  const point = localAt(moved.frame, ride)
  assert(Math.hypot(point[0] - q.x, point[1] - q.z) < 1e-5)
  assert(!moved.blocks(ride, 0.36))
  const [x, y, z] = park.camera(q.id, 13.7).eye
  const translated = moved.camera(q.id, 13.7).eye
  const expected = worldAt(moved.frame, x, z)
  assert(
    Math.hypot(
      translated[0] - expected.x,
      translated[1] - moved.level - y,
      translated[2] - expected.z,
    ) < 1e-5,
  )
  const loop = park.camera(q.id, q.duration).eye
  let previous = park.camera(q.id, 0).eye,
    previousSpeed = park.camera(q.id, 0).speed,
    peak = 0,
    highest = 0
  for (let i = 0; i <= q.duration * 24; i++) {
    const age = i / 24
    const { eye, target, up, speed } = park.camera(q.id, age)
    assert([...eye, ...target, ...up, speed].every(Number.isFinite))
    assert(Math.abs(Math.hypot(...up) - 1) < 0.0001)
    assert(Math.hypot(...previous.map((v, j) => v - eye[j])) < 1.2)
    assert(
      Math.abs(previousSpeed - speed) * 24 < 8.6,
      q.id + ' acceleration at ' + age,
    )
    previousSpeed = speed
    peak = Math.max(peak, speed)
    highest = Math.max(highest, eye[1])
    previous = eye
  }
  assert(
    Math.hypot(...park.camera(q.id, 0).eye.map((v, j) => v - loop[j])) < 0.01,
  )
  console.log(q.id, { duration: q.duration, peak, highest })
}
assert(Math.abs(park.line.length - data.coaster.length) < 0.01)
assert.equal(park.line.distance(0), park.line.distance(2))
assert.equal(park.camera('bad', 5), undefined)

function render(low) {
  const group = new T.Group(),
    update = boardwalk(group, park, low)
  group.updateMatrixWorld(true)
  const matrix = new T.Matrix4()
  let triangles = 0
  for (const m of group.children) {
    const g = m.geometry
    for (const { array } of Object.values(g.attributes))
      assert(array.every(Number.isFinite))
    triangles +=
      ((g.index?.count ?? g.attributes.position.count) / 3) * (m.count ?? 1)
  }
  console.log({ low, calls: group.children.length, triangles })
  for (const ride of park.rides) {
    const vehicle = group.children.find(
      (o) =>
        o.isInstancedMesh &&
        o.count ===
          (ride.id === data.coaster.id ? data.coaster.cars : data.cable.chairs),
    )
    const frame = new T.Vector3(),
      dir = new T.Vector3()
    for (let i = 0; i < 150; i++) {
      const age = (i * ride.duration) / 150
      update(792 + age, { id: ride.id, age })
      vehicle.getMatrixAt(0, matrix)
      const { eye, target } = park.camera(ride.id, age)
      const origin = new T.Vector3(...eye)
      frame.copy(origin).applyMatrix4(matrix.clone().invert())
      const caster = new T.Raycaster(
        origin,
        dir.fromArray(target).sub(origin).normalize(),
        0,
        0.42,
      )
      const seat = ride.id === data.coaster.id ? [0, 1.52, 0.71] : [0, -1.25, 0.12]
      assert(frame.distanceTo(new T.Vector3(...seat)) < 0.0001)
      const hits = caster.intersectObject(group)
      assert(
        !hits.length,
        ride.id + ' camera at ' + age + ' into ' + hits[0]?.object.name,
      )
    }
  }
  return triangles
}
assert(render(false) > render(true))
