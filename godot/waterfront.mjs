// Takes the browser's stand-in boats, benches and rail lamps out of the
// baked sections. The native game builds these from dimensions instead
// (malibu/waterfront.gd). Everything else in a section stays as baked.
import assert from 'node:assert/strict'
import { copyFileSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const data = process.argv[2]
if (!data) throw Error('Usage: node godot/waterfront.mjs <data directory>')
const spec = JSON.parse(readFileSync('godot/regions/malibu_waterfront.json'))
const { deck } = JSON.parse(readFileSync(join(data, 'route.json')))
// The game blocks and seats by one number and draws by the other.
const bench = /BENCH_OFFSET := ([\d.]+)/.exec(readFileSync('godot/malibu/road.gd', 'utf8'))
assert.equal(Number(bench[1]), spec.rows.offset, 'road.gd and the region place the benches apart')
copyFileSync('godot/regions/malibu_waterfront.json', join(data, 'waterfront.json'))

const c = Math.cos(deck.yaw),
  s = Math.sin(deck.yaw)
// Pier metres: u across, y up, v out to sea.
const local = (x, y, z) => {
  const dx = x - deck.origin[0],
    dz = z - deck.origin[2]
  return [dx * c - dz * s, y - deck.origin[1], dx * s + dz * c]
}
const lamps = []
for (const { from, to, half } of spec.lamp.runs)
  for (let v = from; v < to; v += spec.lamp.every)
    for (const side of [-1, 1]) lamps.push([side, half - 0.15, v])
// src/pierKit.js railLight hangs between 0.09 and 0.24 m inside its post.
const onLamp = ([u, y, v]) =>
  y > 0.54 && y < 0.91 &&
  lamps.some(([side, x, z]) => {
    const inward = x - side * u
    return inward > 0.09 && inward < 0.24 && Math.abs(v - z) < 0.19
  })

const world = JSON.parse(readFileSync(join(data, 'world.json')))
const timber = {}
const taken = { boats: 0, benches: 0, lampTriangles: 0 }
for (const file of readdirSync(data).filter((f) => /^r\d+\.glb\.bin$/.test(f))) {
  const bytes = readFileSync(join(data, file))
  const size = bytes.readUInt32LE(12)
  const model = JSON.parse(bytes.toString('utf8', 20, 20 + size))
  const start = 20 + size + 8
  let edited = false
  for (const node of model.nodes) {
    if (node.mesh == null) continue
    const [part] = model.meshes[node.mesh].primitives
    const at = model.accessors[part.attributes.POSITION]
    // The deck is the one flat, mapped surface as long as the pier.
    const [u0, y0] = local(...at.min)
    if (world.specs[node.name]?.map && part.attributes.COLOR_0 != null && Math.abs(y0) < 0.4 &&
        at.max[1] - at.min[1] < 0.6 && Math.hypot(at.max[0] - at.min[0], at.max[2] - at.min[2]) > 150) {
      const paint = model.accessors[part.attributes.COLOR_0]
      const view = model.bufferViews[paint.bufferView]
      assert(paint.componentType === 5126, 'Deck colours are floats')
      const from = start + (view.byteOffset ?? 0) + (paint.byteOffset ?? 0)
      const step = view.byteStride ?? (paint.type === 'VEC4' ? 16 : 12)
      timber[node.name] = [0, 1, 2].map((k) => {
        let sum = 0
        for (let i = 0; i < paint.count; i++) sum += bytes.readFloatLE(from + i * step + k * 4)
        return +(spec.timber.reflectance[k] / spec.timber.scan[k] / (sum / paint.count)).toFixed(3)
      })
    }
    // src/headlands.js sloop() is the only mesh of this size and height.
    if (at.count === 1308 && at.max[1] - at.min[1] > 11 && at.min[1] < -0.6) {
      delete node.mesh
      taken.boats++
      edited = true
    } else if (node.name.startsWith('pier-seat')) {
      delete node.mesh
      taken.benches++
      edited = true
    } else if (part.indices == null && !node.translation && !node.matrix) {
      const view = model.bufferViews[at.bufferView]
      const from = start + (view.byteOffset ?? 0) + (at.byteOffset ?? 0)
      const step = view.byteStride ?? 12
      const [lo, hi] = [at.min, at.max]
      const near = deck.origin[0] + 111
      if (hi[0] < near - 200 || lo[0] > near + 200 || hi[1] < 0.5) continue
      for (let i = 0; i < at.count; i += 3) {
        const face = [0, 1, 2].map((k) => {
          const o = from + (i + k) * step
          return local(bytes.readFloatLE(o), bytes.readFloatLE(o + 4), bytes.readFloatLE(o + 8))
        })
        if (!face.every(onLamp)) continue
        // Fold the triangle into its first corner.
        for (const k of [1, 2]) bytes.copy(bytes, from + (i + k) * step, from + i * step, from + i * step + 12)
        taken.lampTriangles++
        edited = true
      }
    }
  }
  if (!edited) continue
  const text = Buffer.from(JSON.stringify(model))
  assert(text.length <= size)
  bytes.fill(0x20, 20, 20 + size)
  text.copy(bytes, 20)
  writeFileSync(join(data, file), bytes)
}
for (const key in timber) world.specs[key].tone = timber[key]
writeFileSync(join(data, 'world.json'), JSON.stringify(world))
console.log('Waterfront stand-ins removed', taken, 'deck timber', timber)
assert.equal(Object.keys(timber).length, 1, 'One pier deck')
assert(taken.boats === 20 && taken.benches === 39, 'The baked waterfront changed')
assert.equal(taken.lampTriangles % lamps.length, 0, 'A rail lamp was only partly removed')
assert(taken.lampTriangles > 0)
