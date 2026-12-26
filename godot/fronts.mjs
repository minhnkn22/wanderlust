// The houses on both sides of the highway, as they were measured: regions/malibu_fronts by the beach, regions/malibu_hillside inland. The browser put blocks of its own there, by the footprints of a
// map alone. This takes them out of the baked sections, with their gardens, and gives road.gd the walls of the real ones.
import { readFileSync, writeFileSync, readdirSync, copyFileSync, mkdirSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { open, parts, road, middle, crest, sits, PALM } from './highway.mjs'

// Where the records of each side lie, and where the game finds them.
export const SIDES = [
  { from: new URL('./regions/malibu_fronts/', import.meta.url), to: 'fronts', on: (u) => u < -8 },
  { from: new URL('./regions/malibu_hillside/', import.meta.url), to: 'hillside', on: (u) => u > 8 },
]
// The surveyed stretch, in the game's stations.
export const FROM = 15085, TO = 18003

// The boxes of a file as the game collides with them: [[x, 0, z], yaw, half its width, half its depth].
export function walls({ houses, edges = [] }) {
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

// The stations where a shop or an inn of the hill side looks at the road over nothing but its own yard.
export function yards({ houses }, place, near = 45) {
  const out = []
  for (const { use, at, yaw, parts } of houses) {
    if (use !== 'road') continue
    const c = Math.cos(yaw), s = Math.sin(yaw)
    const rows = parts.flatMap(({ box: [x0, z0, x1, z1] }) => [[x0, z0], [x1, z0], [x1, z1], [x0, z1]].map(([x, z]) => place(at[0] + x * c + z * s, at[1] - x * s + z * c)))
    if (Math.min(...rows.map((q) => q.u)) < near) out.push([Math.min(...rows.map((q) => q.s)) - 3, Math.max(...rows.map((q) => q.s)) + 3])
  }
  return out
}

// Whether x, z lies in a yard before the shops, or within `more` of one: regions/malibu_yards. A pit round a tree is none.
export function paved(folder = new URL('./regions/malibu_yards/', import.meta.url)) {
  const { ground } = JSON.parse(readFileSync(new URL('lot.json', folder)))
  const rings = ground.map((ring) => ({ ring, box: [0, 1].flatMap((k) => [Math.min(...ring.map((p) => p[k])), Math.max(...ring.map((p) => p[k]))]) }))
  const on = (x, z) => rings.reduce((odd, { ring, box }) => (x < box[0] || x > box[1] || z < box[2] || z > box[3] ? odd : odd !== within(ring, x, z)), false)
  return (x, z, more = 0) => on(x, z) || (more > 0 && [0, 1, 2, 3, 4, 5, 6, 7].some((i) => on(x + more * Math.cos((i * Math.PI) / 4), z + more * Math.sin((i * Math.PI) / 4))))
}

export function within(ring, x, z) {
  let odd = false
  for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    const [ax, az] = ring[i], [bx, bz] = ring[j]
    if (az > z !== bz > z && x < ((bx - ax) * (z - az)) / (bz - az) + ax) odd = !odd
  }
  return odd
}

const SIDE = /^r\d+\.glb\.bin$/
const HILL = /^-?\d+_-?\d+\.glb\.bin$/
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

// How far each separate thing of a section reaches, how many corners it has and where its top is: [{ low, high, x, z, material, corners, top }].
export function things(file) {
  const { model, read } = open(file), out = []
  for (const { primitives } of model.meshes) for (const primitive of primitives) {
    const at = read(primitive.attributes.POSITION)
    for (const points of parts(at, primitive.indices === undefined ? null : read(primitive.indices))) {
      const low = [Infinity, Infinity, Infinity], high = [-Infinity, -Infinity, -Infinity]
      for (const i of points) for (let k = 0; k < 3; k++) {
        low[k] = Math.min(low[k], at[3 * i + k])
        high[k] = Math.max(high[k], at[3 * i + k])
      }
      // Where it stands, and half as thick as it is there.
      const base = points.filter((i) => at[3 * i + 1] < low[1] + 0.4)
      const [x0, z0, x1, z1] = [0, 2].flatMap((k) => [Math.min(...base.map((i) => at[3 * i + k]))]).concat([0, 2].map((k) => Math.max(...base.map((i) => at[3 * i + k]))))
      out.push({ foot: [(x0 + x1) / 2, (z0 + z1) / 2], thick: Math.min(Math.max(x1 - x0, z1 - z0) / 2, 0.4), top: crest(at, points), low, high, x: (low[0] + high[0]) / 2, z: (low[2] + high[2]) / 2, material: model.materials[primitive.material].name, corners: points.length })
    }
  }
  return out
}

// How high the bare hills are at x, z, or -Infinity where none are drawn.
export function hills(files, specs) {
  const cells = new Map(), size = 8
  for (const file of files) {
    const { model, read } = open(file)
    for (const { primitives } of model.meshes) for (const primitive of primitives) {
      if (specs[model.materials[primitive.material].name].kind !== 'terrain') continue
      const at = read(primitive.attributes.POSITION), index = primitive.indices === undefined ? null : read(primitive.indices)
      for (let i = 0; i < (index ?? at).length / (index ? 1 : 3); i += 3) {
        const [a, b, c] = [0, 1, 2].map((k) => 3 * (index ? index[i + k] : i + k)).map((k) => [at[k], at[k + 1], at[k + 2]])
        const xs = [a[0], b[0], c[0]], zs = [a[2], b[2], c[2]]
        for (let x = Math.floor(Math.min(...xs) / size); x <= Math.floor(Math.max(...xs) / size); x++)
          for (let z = Math.floor(Math.min(...zs) / size); z <= Math.floor(Math.max(...zs) / size); z++) {
            const key = x + ' ' + z
            cells.has(key) ? cells.get(key).push([a, b, c]) : cells.set(key, [[a, b, c]])
          }
      }
    }
  }
  return (x, z) => {
    let high = -Infinity
    for (const [a, b, c] of cells.get(Math.floor(x / size) + ' ' + Math.floor(z / size)) ?? []) {
      const d = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
      if (Math.abs(d) < 1e-9) continue
      const u = ((b[2] - c[2]) * (x - c[0]) + (c[0] - b[0]) * (z - c[2])) / d, v = ((c[2] - a[2]) * (x - c[0]) + (a[0] - c[0]) * (z - c[2])) / d
      if (u >= -1e-6 && v >= -1e-6 && u + v <= 1 + 1e-6) high = Math.max(high, u * a[1] + v * b[1] + (1 - u - v) * c[1])
    }
    return high
  }
}

// Where no hill is drawn there is the road's own bed, at 0.
export const soil = (high) => (Number.isFinite(high) ? high : 0)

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
      // Corners that no face uses are nothing by themselves.
      if ((!n || (index && !index.some((i) => keep[i]))) && !grow) return false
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
  const [beach, hill] = SIDES.map(({ from }) => JSON.parse(readFileSync(new URL('houses.json', from))))
  const place = road(middle(14300, 19400))
  const there = (x, z) => {
    const q = place(x, z)
    return SIDES.some(({ on }) => on(q.u)) && q.s > FROM && q.s < TO
  }
  // Nobody gets further up the hill than the first houses: whatever comes nearer than 90 m with a corner is solid.
  const near = (one) => walls({ houses: [one] }).some(([[x, , z], , w, d]) => place(x, z).u - Math.hypot(w, d) < 90)
  const made = [...walls(beach), ...walls({ houses: hill.houses.filter(near) })]
  const cells = new Map()
  for (const [[x, , z], yaw, w, d] of [...made, ...walls({ houses: hill.houses.filter((one) => !near(one)) })]) {
    const row = [x, z, Math.cos(yaw), Math.sin(yaw), w, d], r = Math.hypot(w, d) + 1
    for (let i = Math.floor((x - r) / 32); i <= Math.floor((x + r) / 32); i++) cells.set(i, [...(cells.get(i) ?? []), row])
  }
  const inside = (x, z, more) => (cells.get(Math.floor(x / 32)) ?? []).some(([a, b, c, s, w, d]) => {
    const dx = x - a, dz = z - b
    return Math.abs(dx * c - dz * s) < w + more && Math.abs(dx * s + dz * c) < d + more
  })
  const { specs } = JSON.parse(readFileSync(join(data, 'world.json')))
  const canopy = (material) => specs[material].kind === 'canopy'
  const open_ = yards(hill, place)
  // The browser's fence: slats in bays of six metres on a low wall, with posts. Nobody hides a shop behind one.
  const fence = ({ x, z, low, high, material }) => {
    if (canopy(material) || high[1] > 2.7) return false
    const q = place(x, z), long = Math.hypot(high[0] - low[0], high[2] - low[2])
    if (q.u < 15.3 || q.u > 19.2 || !open_.some(([a, b]) => q.s > a && q.s < b)) return false
    return specs[material].map === 'map39.png' || (long > 3 && long < 7 && high[1] > 1 && high[1] < 1.4) || (long < 1 && Math.abs(high[1] - 2.5) < 0.08)
  }
  const yard = paved()
  const count = { blocks: 0, garden: 0, wild: 0, leaves: 0 }
  const hedges = leaves(beach.edges)
  // What the browser planted between its houses on the hill side goes on growing, but for what would grow in one.
  // What stood in a pot on a balcony or on a terrace of theirs would hang in the air.
  const ground = hills(readdirSync(data).filter((name) => HILL.test(name)).map((name) => join(data, name)), specs)
  const garden = ({ x, z, low, material }) => canopy(material) && place(x, z).u > 8 && !inside(x, z, 0.4) && !yard(x, z, 0.5) && low[1] < soil(ground(x, z)) + 1
  count.leaves = hedges.length
  // Palms and poles: what hangs high in the air goes or stays with what carries it, wherever it reaches itself.
  const roadside = readdirSync(data).filter((name) => SIDE.test(name))
  const long = ({ low, high }) => Math.hypot(high[0] - low[0], high[2] - low[2])
  // One that carries the wires stands at the back of the pavement, whatever lies behind it.
  const pole = ({ low, high, material }) => low[1] < 1 && high[1] > 4 && specs[material].map !== PALM.trunk
  const posts = roadside.flatMap((name) => things(join(data, name))).filter((one) => one.low[1] < 1 && one.high[1] > 4 && long(one) < 4)
    .map(({ x, z, top, material }) => ({ top, palm: specs[material].map === PALM.trunk, felled: there(x, z) && (inside(x, z, 0.1) || (specs[material].map === PALM.trunk && yard(x, z, 0.2))) }))
  const carrier = ({ x, z, material }) => {
    const crown = specs[material].map === PALM.crown
    return sits([x, 0, z], posts.filter(({ palm }) => palm === crown))
  }
  const stays = (part) => {
    if (fence(part)) return false
    if (part.high[1] < 0.12 || long(part) > 12) return true
    const own = part.low[1] > 3 && carrier(part)
    if (!own && pole(part)) return !there(part.x, part.z) || !inside(part.x, part.z, 0.1)
    return own ? !own.felled : !there(part.x, part.z) || !(inside(part.x, part.z, 0.1) || yard(part.x, part.z, 0.2))
  }
  for (const name of readdirSync(data)) {
    const block = /^sector\d+\.glb\.bin$/.test(name)
    // Whatever the browser built or planted there goes with its houses. Beside the road only what would stand in a real one does.
    if (block) {
      // Six hundred metres each, by station.
      const n = Number(/\d+/.exec(name)[0])
      const mine = hedges.filter(([x, z]) => Math.floor(place(x, z).s / 600) === n)
      count.blocks += sift(join(data, name), (part) => !there(part.x, part.z) || garden(part), mine, canopy)
      count.leaves -= mine.length
    }
    else if (SIDE.test(name)) count.garden += sift(join(data, name), stays)
    // The hills and what grows on them.
    else if (HILL.test(name)) count.wild += sift(join(data, name), ({ x, z, material }) => !canopy(material) || !there(x, z) || !(inside(x, z, 0.4) || yard(x, z, 0.5)))
  }
  const before = route.walls.length
  // Where one walks from the pavement into a yard, the poles between are in the way.
  const poles = roadside.flatMap((name) => things(join(data, name))).filter((one) => pole(one) && long(one) < 4 && there(one.x, one.z) && !inside(one.x, one.z, 0.1) && yard(...one.foot, 0.6))
    .map(({ foot: [x, z], thick }) => [[+x.toFixed(2), 0, +z.toFixed(2)], 0, +thick.toFixed(2), +thick.toFixed(2)])
  count.poles = poles.length
  route.walls = route.walls.filter(([[x, , z]]) => !there(x, z)).concat(made, poles)
  route.fronts = true
  assert.equal(count.leaves, 0, 'Hedges beyond the sections')
  count.leaves = hedges.length
  writeFileSync(file, JSON.stringify(route))
  assert(count.blocks > 5000, 'The baked houses changed')
  count.felled = posts.filter(({ felled }) => felled).length
  console.log('Fronts', beach.houses.length, 'and', hill.houses.length, 'houses,', before, '->', route.walls.length, 'walls,', JSON.stringify(count))
}

if (process.argv[1]?.endsWith('fronts.mjs')) {
  const data = process.argv[2]
  replace(data)
  for (const { from, to } of SIDES) {
    mkdirSync(join(data, to), { recursive: true })
    for (const file of ['index.json', 'styles.json', 'houses.json', 'doors.json', 'records.bin', 'roofs.bin', 'boxes.bin']) copyFileSync(new URL(file, from), join(data, to, file))
  }
}
