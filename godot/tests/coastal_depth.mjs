// Read the actual generated PAC1, then compare coincident vertices against
// Three's moving patches at both ends of the native drive.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { bed, coast as level, shore } from '../coast.mjs'
import { along } from '../../src/drivePath.js'
import { rangeGrid, rangePatch } from '../../src/rangeGrid.js'
import { roadGrid } from '../../src/roadSurvey.js'
import ranges from '../../src/data/ranges.json' with { type: 'json' }
import coast from '../../src/data/coastal.json' with { type: 'json' }

const pack = readFileSync(process.argv[2])
assert.equal(pack.toString('ascii', 0, 4), 'PAC1')
let offset = 4
function size() {
  const n = pack.readUInt32LE(offset)
  offset += 4
  return n
}
function chunk() {
  const bytes = size()
  offset += bytes
  return pack.subarray(offset - bytes, offset)
}
function array(Type) {
  const expected = size()
  const data = inflateSync(chunk())
  assert.equal(data.length, expected)
  return new Type(
    data.buffer,
    data.byteOffset,
    expected / Type.BYTES_PER_ELEMENT,
  )
}
const asset = (name) => inflateSync(readFileSync('src/assets/' + name + '.bin'))
for (let i = 0; i < 2; i++) chunk() // metadata, sky
// The packed bytes mean nothing if the water reads them another way.
const water = chunk().toString()
for (const [part, times] of [
  ['.xy,vec2(255.,65280.)/65535.)', 4],
  [`return ${(-0.32 - level.sea).toFixed(4)}*smoothstep(`, 1],
  [`return ${level.verge.toFixed(4)}-${(level.verge - level.deepest).toFixed(4)}*h;`, 1],
  ['crestHeight = shoalWave(crestHeight, w.y-beachFloor(w.xz), q);', 1],
])
  assert.equal(water.split(part).length - 1, times, 'The water shader lacks ' + part)
// Never deepEqual on whole maps. When they differ it writes out every byte of
// both, which took 11 GB and the computer with it.
const same = (bytes, name) => assert(chunk().equals(bytes), name + ' is not what was packed')
same(shore, 'The distance to the water')
same(bed, 'The bed')
same(asset('horizon'), 'The horizon')
for (let i = 0; i < 7; i++) chunk() // panoramas, ripples and bottom
const shader = chunk().toString()
const browser = readFileSync('src/rangeScene.js', 'utf8')
const body = browser.slice(
  browser.indexOf('float d=length(ray);'),
  browser.indexOf('gl_FragColor='),
)
assert(body.length > 1000 && shader.includes(body))
const positions = array(Float32Array),
  normals = array(Float32Array)
const uv = array(Float32Array),
  indices = array(Int32Array)
assert.equal(offset, pack.length)
const count = positions.length / 3
assert.equal(normals.length, count * 3)
assert.equal(uv.length, count * 2)
assert(indices.length && indices.length % 6 === 0)
const points = new Map()
for (let i = 0; i < count; ++i) {
  const [x, y, z] = positions.subarray(3 * i, 3 * i + 3)
  points.set(x + ',' + z, i)
  assert(Number.isFinite(y) && Number.isFinite(uv[2 * i]))
  assert(Math.abs(uv[2 * i + 1]) <= 128, 'Invalid road clearance')
  assert(Math.abs(Math.hypot(...normals.subarray(3 * i, 3 * i + 3)) - 1) < 1e-6)
  assert(normals[3 * i + 1] > 0)
}
assert.equal(points.size, count)
const used = new Set(indices)
assert.equal(used.size, count, 'Unused vertices in the baked ridge mesh')
for (let k = 0; k < indices.length; k += 6) {
  const cell = indices.subarray(k, k + 6)
  assert(cell.every((i) => i >= 0 && i < count))
  assert(
    cell.some((i) => positions[3 * i + 1] > 0 || uv[2 * i] > 0),
    'submerged quad',
  )
}

const grid = rangeGrid(ranges, asset('ranges'))
const bytes = asset('coastal')
const local = roadGrid(
  coast,
  new Int16Array(bytes.buffer, bytes.byteOffset, bytes.length / 2),
  asset('cover'),
)
for (const s of [15444, 17698]) {
  const { x, z } = along(s)
  // On the interior of a straight survey segment the cross product gives
  // signed distance directly. Check both sides, avoiding the corner joins.
  const station = Math.floor(s / 100) * 100
  const a = along(station)
  const b = along(station + 100)
  const length = Math.hypot(b.x - a.x, b.z - a.z)
  const east = (b.x - a.x) / length
  const south = (b.z - a.z) / length
  const sides = new Set()
  for (let i = 0; i < count; ++i) {
    const dx = positions[3 * i] - a.x
    const dz = positions[3 * i + 2] - a.z
    const alongM = east * dx + south * dz
    const acrossM = east * dz - south * dx
    if (alongM < 12 || alongM > length - 12 || Math.abs(acrossM) > 80) continue
    assert(Math.abs(uv[2 * i + 1] - acrossM) < 0.00001, 'Road offset mismatch')
    sides.add(Math.sign(acrossM))
  }
  assert(sides.has(1) && sides.has(-1), 'Check both sides of the road')
  const cx = Math.round(x / 320) * 320,
    cz = Math.round(z / 320) * 320
  for (const near of [true, false]) {
    const patch = rangePatch(grid, local.shoreGround, cx, cz, near)
    let checked = 0
    for (const i of new Set(patch.indices)) {
      const [dx, y, dz] = patch.points.subarray(3 * i, 3 * i + 3)
      if (dx % grid.spacing || dz % grid.spacing) continue
      const k = points.get(cx + dx + ',' + (cz + dz))
      assert.equal(positions[3 * k + 1], y)
      if (y > 0 || uv[2 * k] > 0) assert(used.has(k))
      if (near && Math.max(Math.abs(dx), Math.abs(dz)) < 942)
        assert.equal(uv[2 * k], patch.fine[i])
      checked++
    }
    assert(checked > 100)
    console.log(s, near ? 'foothills' : 'ranges', checked, 'matched vertices')
  }
}
console.log(count, 'vertices', indices.length / 3, 'triangles')
