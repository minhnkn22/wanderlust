// The houses between the highway and the beach, as they were measured: regions/malibu_fronts. The browser put blocks of its own there, by the footprints of a
// map alone. This takes them out of the baked sections, with their gardens, and gives road.gd the walls of the real ones.
import { readFileSync, writeFileSync, readdirSync, copyFileSync, mkdirSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { open, parts, road, middle } from './highway.mjs'

const region = new URL('./regions/malibu_fronts/', import.meta.url)
// The surveyed stretch, in the game's stations.
export const FROM = 15085, TO = 18003

// The boxes of a file as the game collides with them: [[x, 0, z], yaw, half its width, half its depth].
export function walls({ houses, edges }) {
  const out = []
  for (const { at, yaw, parts } of houses) {
    const c = Math.cos(yaw), s = Math.sin(yaw)
    for (const { box: [x0, z0, x1, z1] } of parts) {
      const x = (x0 + x1) / 2, z = (z0 + z1) / 2
      out.push([[+(at[0] + x * c + z * s).toFixed(2), 0, +(at[1] - x * s + z * c).toFixed(2)], yaw, +((x1 - x0) / 2).toFixed(2), +((z1 - z0) / 2).toFixed(2)])
    }
  }
  for (const { from, to } of edges) {
    const dx = to[0] - from[0], dz = to[1] - from[1]
    out.push([[+((from[0] + to[0]) / 2).toFixed(2), 0, +((from[1] + to[1]) / 2).toFixed(2)], +Math.atan2(-dz, dx).toFixed(5), +(Math.hypot(dx, dz) / 2).toFixed(2), 0.15])
  }
  return out
}

const TYPES = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }

// The leaves of a hedge: crossed cards as the browser's shrubs are, which flora.gd turns into branches near by. Each is [middle x, z, foot, height, width, yaw].
export function leaves(edges) {
  const out = []
  let dice = 7
  const next = () => (dice = (dice * 48271) % 2147483647) / 2147483647
  for (const { from, to, high, green } of edges) {
    if (!green) continue
    const dx = to[0] - from[0], dz = to[1] - from[1], long = Math.hypot(dx, dz)
    const wide = Math.min(1.1 * high, 2.1), n = Math.max(1, Math.round(long / 0.6))
    for (let i = 0; i < n; i++) {
      const t = (i + 0.2 + 0.6 * next()) / n, side = (next() - 0.5) * 0.3, yaw = next() * Math.PI
      const at = [from[0] + dx * t - (dz / long) * side, from[1] + dz * t + (dx / long) * side]
      const tall = high * (0.88 + 0.2 * next())
      for (const turn of [0, Math.PI / 2]) out.push([...at, -0.1, tall, wide * (0.85 + 0.3 * next()), yaw + turn])
    }
  }
  return out
}

// A section with only the corners that `stay` says yes to. Everything else in it, unused bytes included, is left behind.
// `plants` go into its first sheet of shrubs, shaped after one that grows there.
export function sift(file, stay, plants = [], shrubs = () => false) {
  const { model, read } = open(file)
  const chunks = [], accessors = [], views = []
  let size = 0, gone = 0, planted = !plants.length
  const add = (row, values) => {
    const data = Buffer.from(values.buffer, values.byteOffset, values.byteLength)
    const pad = Buffer.alloc((4 - (data.length % 4)) % 4)
    views.push({ buffer: 0, byteOffset: size, byteLength: data.length })
    chunks.push(data, pad)
    size += data.length + pad.length
    accessors.push({ ...row, bufferView: views.length - 1, byteOffset: 0, count: values.length / TYPES[row.type] })
    return accessors.length - 1
  }
  for (const node of model.nodes) {
    if (node.mesh === undefined) continue
    const mesh = model.meshes[node.mesh]
    mesh.primitives = mesh.primitives.filter((primitive) => {
      const at = read(primitive.attributes.POSITION)
      const index = primitive.indices === undefined ? null : read(primitive.indices)
      const keep = new Uint8Array(at.length / 3).fill(1)
      const pieces = parts(at, index)
      const grow = !planted && index && shrubs(model.materials[primitive.material].name) && pieces.find((points) => points.length === 4)
      for (const points of pieces) {
        const low = [Infinity, Infinity, Infinity], high = [-Infinity, -Infinity, -Infinity]
        for (const i of points)
          for (let k = 0; k < 3; k++) {
            low[k] = Math.min(low[k], at[3 * i + k])
            high[k] = Math.max(high[k], at[3 * i + k])
          }
        if (stay({ low, high, x: (low[0] + high[0]) / 2, z: (low[2] + high[2]) / 2, material: model.materials[primitive.material].name })) continue
        for (const i of points) keep[i] = 0
        gone++
      }
      const place = new Int32Array(keep.length).fill(-1)
      let n = 0
      for (let i = 0; i < keep.length; i++) if (keep[i]) place[i] = n++
      if (!n && !grow) return false
      const bed = grow ? cards(at, grow, plants) : null
      for (const [name, i] of Object.entries(primitive.attributes)) {
        const row = model.accessors[i], values = read(i), wide = TYPES[row.type]
        const left = new values.constructor((n + (grow ? 4 * plants.length : 0)) * wide)
        for (let k = 0; k < keep.length; k++) if (keep[k]) for (let c = 0; c < wide; c++) left[place[k] * wide + c] = values[k * wide + c]
        if (grow) plants.forEach((_, j) => grow.forEach((from, c) => {
          for (let k = 0; k < wide; k++) left[(n + 4 * j + c) * wide + k] = name === 'POSITION' ? bed[12 * j + 3 * c + k] : values[from * wide + k]
        }))
        const limits = name === 'POSITION' ? {
          min: [0, 1, 2].map((c) => left.reduce((a, v, k) => (k % 3 === c ? Math.min(a, v) : a), Infinity)),
          max: [0, 1, 2].map((c) => left.reduce((a, v, k) => (k % 3 === c ? Math.max(a, v) : a), -Infinity)),
        } : {}
        primitive.attributes[name] = add({ ...row, ...limits }, left)
      }
      if (index) {
        const left = []
        for (let k = 0; k < index.length; k += 3) if (keep[index[k]]) left.push(place[index[k]], place[index[k + 1]], place[index[k + 2]])
        if (grow) {
          const faces = []
          for (let k = 0; k < index.length; k += 3) if (grow.includes(index[k])) faces.push(...[0, 1, 2].map((c) => grow.indexOf(index[k + c])))
          plants.forEach((_, j) => left.push(...faces.map((c) => n + 4 * j + c)))
          planted = true
        }
        const { min, max, ...row } = model.accessors[primitive.indices]
        primitive.indices = add({ ...row, componentType: 5125 }, Uint32Array.from(left))
      }
      return true
    })
    if (!mesh.primitives.length) delete node.mesh
  }
  // Meshes that lost everything go, for an empty one is not allowed.
  const left = model.meshes.map((mesh, i) => [mesh, i]).filter(([mesh]) => mesh.primitives.length)
  const moved = new Map(left.map(([, i], k) => [i, k]))
  for (const node of model.nodes) if (node.mesh !== undefined) node.mesh = moved.get(node.mesh)
  Object.assign(model, { meshes: left.map(([mesh]) => mesh), accessors, bufferViews: views, buffers: [{ byteLength: size }] })
  assert(planted, 'No shrub to shape a hedge after in ' + file)
  if (gone || plants.length) {
    let text = Buffer.from(JSON.stringify(model))
    text = Buffer.concat([text, Buffer.alloc((4 - (text.length % 4)) % 4, 32)])
    const head = Buffer.alloc(20), second = Buffer.alloc(8)
    head.write('glTF', 0, 'ascii')
    head.writeUInt32LE(2, 4)
    head.writeUInt32LE(28 + text.length + size, 8)
    head.writeUInt32LE(text.length, 12)
    head.write('JSON', 16, 'ascii')
    second.writeUInt32LE(size, 0)
    second.write('BIN\0', 4, 'ascii')
    writeFileSync(file, Buffer.concat([head, text, second, ...chunks]))
  }
  return gone
}

// The corners of every plant, in the order of the four corners `from` of a card in `at`.
function cards(at, from, plants) {
  const p = from.map((i) => [at[3 * i], at[3 * i + 1], at[3 * i + 2]])
  const [x, z] = [0, 2].map((k) => p.reduce((sum, q) => sum + q[k], 0) / 4)
  const low = Math.min(...p.map((q) => q[1])), tall = Math.max(...p.map((q) => q[1])) - low
  const far = p.reduce((a, q) => (Math.hypot(q[0] - x, q[2] - z) > Math.hypot(a[0] - x, a[2] - z) ? q : a))
  const half = Math.hypot(far[0] - x, far[2] - z), way = [(far[0] - x) / half, (far[2] - z) / half]
  const out = new Float32Array(12 * plants.length)
  plants.forEach(([px, pz, foot, high, wide, yaw], j) => p.forEach((q, c) => {
    const u = (((q[0] - x) * way[0] + (q[2] - z) * way[1]) / half) * (wide / 2)
    out.set([px + Math.cos(yaw) * u, foot + ((q[1] - low) / tall) * high, pz - Math.sin(yaw) * u], 12 * j + 3 * c)
  }))
  return out
}

export function replace(data) {
  const file = join(data, 'route.json')
  const route = JSON.parse(readFileSync(file))
  assert(!route.fronts, 'These houses stand there already')
  const said = JSON.parse(readFileSync(new URL('houses.json', region)))
  const place = road(middle(14300, 19400))
  const there = (x, z) => {
    const q = place(x, z)
    return q.u < -8 && q.s > FROM && q.s < TO
  }
  const made = walls(said)
  const near = new Map()
  for (const [[x, , z], yaw, w, d] of made) {
    const row = [x, z, Math.cos(yaw), Math.sin(yaw), w, d], r = Math.hypot(w, d) + 1
    for (let i = Math.floor((x - r) / 32); i <= Math.floor((x + r) / 32); i++) near.set(i, [...(near.get(i) ?? []), row])
  }
  const inside = (x, z, more) => (near.get(Math.floor(x / 32)) ?? []).some(([a, b, c, s, w, d]) => {
    const dx = x - a, dz = z - b
    return Math.abs(dx * c - dz * s) < w + more && Math.abs(dx * s + dz * c) < d + more
  })
  const count = { blocks: 0, garden: 0, leaves: 0 }
  const { specs } = JSON.parse(readFileSync(join(data, 'world.json')))
  const hedges = leaves(said.edges)
  count.leaves = hedges.length
  for (const name of readdirSync(data)) {
    const block = /^sector\d+\.glb\.bin$/.test(name)
    // Whatever the browser built or planted there goes with its houses. Beside the road only what would stand in a real one does.
    if (block) {
      // Six hundred metres each, by station.
      const n = Number(/\d+/.exec(name)[0])
      const mine = hedges.filter(([x, z]) => Math.floor(place(x, z).s / 600) === n)
      count.blocks += sift(join(data, name), ({ x, z }) => !there(x, z), mine, (material) => specs[material].kind === 'canopy')
      count.leaves -= mine.length
    }
    else if (/^r\d+\.glb\.bin$/.test(name)) count.garden += sift(join(data, name), ({ x, z, low, high }) => high[1] < 0.12 || Math.hypot(high[0] - low[0], high[2] - low[2]) > 12 || !there(x, z) || !inside(x, z, 0.1))
  }
  const before = route.walls.length
  route.walls = route.walls.filter(([[x, , z]]) => !there(x, z)).concat(made)
  route.fronts = true
  assert.equal(count.leaves, 0, 'Hedges beyond the sections')
  count.leaves = hedges.length
  writeFileSync(file, JSON.stringify(route))
  assert(count.blocks > 5000, 'The baked houses changed')
  console.log('Fronts', said.houses.length, 'houses,', before, '->', route.walls.length, 'walls,', JSON.stringify(count))
}

if (process.argv[1]?.endsWith('fronts.mjs')) {
  const data = process.argv[2]
  replace(data)
  mkdirSync(join(data, 'fronts'), { recursive: true })
  for (const file of ['index.json', 'styles.json', 'houses.json', 'doors.json']) copyFileSync(new URL(file, region), join(data, 'fronts', file))
  for (const file of ['records.bin', 'roofs.bin', 'boxes.bin']) copyFileSync(new URL(file, region), join(data, 'fronts', file))
}
