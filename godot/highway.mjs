// The browser draws the highway 12.8 m wide. The real one is 25 m from kerb to kerb (regions/malibu_highway). This moves what was baked beside the narrow
// road out beside the true one: whole things, not points, so that a pole stays a pole. Houses already stand where they do. Then it paints the road anew and
// lays out the cars that park along it. The ground there is a flat shelf and stays as it is.
import { readFileSync, writeFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { ShapeUtils, Vector2 } from 'three'
import { along } from '../src/drivePath.js'
import { fixtures, flows, toys } from './signals.mjs'
import { GUTTER, STEP, forbidden, kerbed, lay } from './kerbs.mjs'

export const plan = JSON.parse(readFileSync(new URL('./regions/malibu_highway/road.json', import.meta.url)))
export const markings = JSON.parse(readFileSync(new URL('./regions/malibu_highway/markings.json', import.meta.url)))
// What the browser has: its kerb, the back of its pavement, its rail.
const OLD = plan.before
export const out = plan.kerb - OLD.kerb

const COUNT = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }
const ARRAY = { 5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array }

export function open(file) {
  const bytes = Buffer.from(readFileSync(file))
  const long = bytes.readUInt32LE(12)
  const model = JSON.parse(bytes.toString('utf8', 20, 20 + long))
  const start = 28 + long
  const read = (i) => {
    const row = model.accessors[i]
    const view = model.bufferViews[row.bufferView]
    if (view.byteStride && view.byteStride !== COUNT[row.type] * ARRAY[row.componentType].BYTES_PER_ELEMENT) throw Error('Interleaved ' + file)
    const at = start + (view.byteOffset ?? 0) + (row.byteOffset ?? 0)
    const kind = ARRAY[row.componentType]
    const n = row.count * COUNT[row.type]
    return new kind(new Uint8Array(bytes.subarray(at, at + n * kind.BYTES_PER_ELEMENT)).buffer)
  }
  const write = (i, values) => {
    const row = model.accessors[i]
    const at = start + (model.bufferViews[row.bufferView].byteOffset ?? 0) + (row.byteOffset ?? 0)
    Buffer.from(values.buffer).copy(bytes, at)
    write.limits(row, values, COUNT[row.type])
  }
  write.limits = (row, values, n) => {
    row.min = Array.from({ length: n }, (_, k) => values.reduce((a, v, m) => (m % n === k ? Math.min(a, v) : a), Infinity))
    row.max = Array.from({ length: n }, (_, k) => values.reduce((a, v, m) => (m % n === k ? Math.max(a, v) : a), -Infinity))
  }
  // Other corners than there were, floats all of them.
  const more = []
  let size = bytes.length - start
  const replace = (primitive, attributes) => {
    delete primitive.indices
    primitive.attributes = {}
    for (const [name, { type, values }] of Object.entries(attributes)) {
      const data = Buffer.from(Float32Array.from(values).buffer)
      const n = COUNT[type]
      model.bufferViews.push({ buffer: 0, byteOffset: size, byteLength: data.length })
      model.accessors.push({ bufferView: model.bufferViews.length - 1, componentType: 5126, count: values.length / n, type })
      primitive.attributes[name] = model.accessors.length - 1
      more.push(data)
      size += data.length
      if (name === 'POSITION') write.limits(model.accessors.at(-1), Float32Array.from(values), n)
    }
    model.buffers[0].byteLength = size
  }
  const save = (to) => {
    let text = Buffer.from(JSON.stringify(model))
    text = Buffer.concat([text, Buffer.alloc((4 - (text.length % 4)) % 4, 32)])
    const head = Buffer.alloc(20)
    const tail = Buffer.concat([bytes.subarray(20 + long), ...more])
    tail.writeUInt32LE(tail.length - 8, 0)
    head.write('glTF', 0, 'ascii')
    head.writeUInt32LE(2, 4)
    head.writeUInt32LE(20 + text.length + tail.length, 8)
    head.writeUInt32LE(text.length, 12)
    head.write('JSON', 16, 'ascii')
    writeFileSync(to, Buffer.concat([head, text, tail]))
  }
  return { model, read, write, replace, save }
}

// Which points hang together: by an index, or by lying in the same place.
export function parts(at, index) {
  const n = at.length / 3
  const up = Uint32Array.from({ length: n }, (_, i) => i)
  const top = (i) => {
    while (up[i] !== i) i = up[i] = up[up[i]]
    return i
  }
  const seen = new Map()
  for (let i = 0; i < n; i++) {
    const key = Math.round(at[3 * i] * 500) + ',' + Math.round(at[3 * i + 1] * 500) + ',' + Math.round(at[3 * i + 2] * 500)
    if (seen.has(key)) up[top(i)] = top(seen.get(key))
    else seen.set(key, i)
  }
  const m = index ? index.length : n
  for (let i = 0; i < m; i += 3) {
    const [a, b, c] = index ? [index[i], index[i + 1], index[i + 2]] : [i, i + 1, i + 2]
    up[top(b)] = top(a)
    up[top(c)] = top(a)
  }
  const out = new Map()
  for (let i = 0; i < n; i++) {
    const t = top(i)
    if (!out.has(t)) out.set(t, [])
    out.get(t).push(i)
  }
  return [...out.values()]
}

// Metres along the road and out from its middle, + inland.
export function road(route) {
  const { samples, start } = route
  const cells = new Map()
  samples.forEach(([x, z], i) => {
    const key = Math.floor(x / 40) + ',' + Math.floor(z / 40)
    if (!cells.has(key)) cells.set(key, [])
    cells.get(key).push(i)
  })
  const place = (x, z) => {
    let near = Infinity, i = -1
    for (let r = 1; i < 0 && r < 40; r *= 3)
      for (let a = -r; a <= r; a++)
        for (let b = -r; b <= r; b++)
          for (const k of cells.get(Math.floor(x / 40) + a + ',' + (Math.floor(z / 40) + b)) ?? []) {
            const d = (samples[k][0] - x) ** 2 + (samples[k][1] - z) ** 2
            if (d < near) [near, i] = [d, k]
          }
    const [cx, cz, yaw] = samples[i]
    const dx = x - cx, dz = z - cz
    return { s: start + i - (dx * Math.sin(yaw) + dz * Math.cos(yaw)), u: dx * Math.cos(yaw) - dz * Math.sin(yaw), yaw }
  }
  return place
}

// The road's middle, a metre apart, further than the game goes.
export function middle(from, to) {
  const samples = []
  for (let s = from; s <= to; s++) {
    const { x, z, angle } = along(s)
    samples.push([x + 15000, z + 3000, angle])
  }
  return { samples, start: from }
}

// The picture of its pavement and kerbs.
const SLAB = 'map41.png'

// The browser's palms are two things each, by the picture they wear: a trunk, which may lean, and a crown.
export const PALM = { trunk: 'map4.png', crown: 'map5.png' }

// The middle of the highest corners of some points.
export function crest(at, points) {
  const most = points.reduce((high, i) => Math.max(high, at[3 * i + 1]), -Infinity), top = points.filter((i) => at[3 * i + 1] > most - 0.3)
  return [0, 1, 2].map((k) => top.reduce((sum, i) => sum + at[3 * i + k], 0) / top.length)
}

// Which of the trunks, each with its `top`, a crown sits on, or null. Two may stand foot to foot and lean apart.
export function sits([x, , z], trunks, most = 3) {
  let best = null
  for (const one of trunks) {
    const far = Math.hypot(one.top[0] - x, one.top[2] - z)
    if (far < most) [best, most] = [one, far]
  }
  return best
}

// How far out a thing goes that stood `u` from the middle.
export function shift(u) {
  const far = Math.abs(u)
  if (far < 5) return 0
  if (far <= OLD.walk) return Math.sign(u) * out
  // Behind the pavement there is less room than there was: what stood before `deep` stands closer now.
  const back = OLD.walk + out, deep = plan.deep
  if (far >= deep) return 0
  const t = (far - OLD.walk) / (deep - OLD.walk)
  return Math.sign(u) * (back + t * (deep - back) - far)
}

export function widen(data, route) {
  const file = join(data, 'world.json')
  const world = JSON.parse(readFileSync(file))
  assert(!world.widened, 'This road is wide already')
  const place = road(middle(14300, 19400))
  const shop = route.destinations.shop.s
  const cells = new Map()
  for (const [[x, , z], yaw, w, d] of route.walls) {
    const r = Math.hypot(w, d) + 3
    for (let a = Math.floor((x - r) / 32); a <= Math.floor((x + r) / 32); a++) {
      if (!cells.has(a)) cells.set(a, [])
      cells.get(a).push([x, z, Math.cos(yaw), Math.sin(yaw), w, d])
    }
  }
  // Within so many metres of a building.
  const built = (x, z, near) =>
    (cells.get(Math.floor(x / 32)) ?? []).some(([a, b, c, s, w, d]) => {
      const dx = x - a, dz = z - b
      return Math.abs(dx * c - dz * s) < w + near && Math.abs(dx * s + dz * c) < d + near
    })
  const pier = route.deck
  const boards = (x, z) => {
    const dx = x - pier.origin[0], dz = z - pier.origin[2], c = Math.cos(pier.yaw), s = Math.sin(pier.yaw)
    return dx * s + dz * c > -7.5 && Math.abs(dx * c - dz * s) < 19.2
  }
  const count = { moved: 0, rails: 0, covered: 0, stripes: 0, ground: 0, trodden: 0, slabs: 0, drains: 0, crossing: 0, poles: 0, lamps: 0, pools: 0, light: 0 }
  for (const file of readdirSync(data).filter((name) => /^(r\d+|-?\d+_-?\d+)\.glb\.bin$/.test(name))) {
    const glb = open(join(data, file))
    const groups = []
    let changed = false
    for (const node of glb.model.nodes) {
      if (node.mesh === undefined) continue
      assert(!node.translation && !node.matrix && !node.rotation, 'A baked thing with a place of its own: ' + node.name)
      for (const primitive of glb.model.meshes[node.mesh].primitives) {
        const { kind } = world.specs[glb.model.materials[primitive.material].name]
        if (kind === 'terrain') {
          // The forecourt goes back into the foot of the hill, which has to make room.
          const at = glb.read(primitive.attributes.POSITION)
          let cut = 0
          for (let i = 0; i < at.length; i += 3) {
            if (at[i + 1] <= -0.11) continue
            const q = place(at[i], at[i + 2])
            if (Math.abs(q.s - shop) > 18 || q.u < 6 || q.u > 21.6 + out + 1.2) continue
            at[i + 1] = -0.11
            cut++
          }
          if (cut) glb.write(primitive.attributes.POSITION, at)
          count.ground += cut
          changed ||= cut > 0
          continue
        }
        if (!file.startsWith('r')) {
          // What grew where cars drive and people walk now.
          if (kind !== 'canopy') continue
          const at = glb.read(primitive.attributes.POSITION)
          let trodden = 0
          for (const points of parts(at, primitive.indices === undefined ? null : glb.read(primitive.indices))) {
            const [x, z] = [0, 2].map((k) => points.reduce((sum, i) => sum + at[3 * i + k], 0) / points.length)
            if (Math.abs(place(x, z).u) > plan.kerb + plan.pavement + 0.25 || boards(x, z)) continue
            for (const i of points) for (let k = 0; k < 3; k++) at[3 * i + k] = at[3 * points[0] + k]
            trodden++
          }
          if (trodden) glb.write(primitive.attributes.POSITION, at)
          count.trodden += trodden
          changed ||= trodden > 0
          continue
        }
        const at = glb.read(primitive.attributes.POSITION)
        const group = { primitive, kind, name: glb.model.materials[primitive.material].name, at, pieces: [] }
        groups.push(group)
        if (kind === 'road' || kind === 'stripe') continue
        for (const points of parts(at, primitive.indices === undefined ? null : glb.read(primitive.indices))) {
          const low = [Infinity, Infinity, Infinity], high = [-Infinity, -Infinity, -Infinity]
          for (const i of points)
            for (let k = 0; k < 3; k++) {
              low[k] = Math.min(low[k], at[3 * i + k])
              high[k] = Math.max(high[k], at[3 * i + k])
            }
          const middle = [0, 1, 2].map((k) => (low[k] + high[k]) / 2)
          const piece = { points, low, high, middle, name: group.name, picture: world.specs[group.name].map, glows: world.specs[group.name].additive, ...place(middle[0], middle[2]) }
          if (piece.picture === PALM.trunk && high[1] - low[1] > 2.3) piece.top = crest(at, points)
          // What is long follows the bends, and the middle of its box may lie beside it.
          if (Math.hypot(high[0] - low[0], high[2] - low[2]) > 10) {
            piece.bent = points.map((i) => place(at[3 * i], at[3 * i + 2]))
            piece.u = piece.bent.map((q) => q.u).sort((a, b) => a - b)[points.length >> 1]
          }
          group.pieces.push(piece)
        }
      }
    }
    if (!file.startsWith('r')) {
      if (changed) glb.save(join(data, file))
      continue
    }
    const pieces = groups.flatMap((group) => group.pieces)
    const station = (p) => Math.abs(p.s - shop) < 17.5 && p.u > 5.5 && p.u < 21.6
    // A trunk, a mast, a post: whatever hangs in the air near one goes with it.
    const posts = pieces.filter((p) => !station(p) && p.low[1] < 1 && p.high[1] - p.low[1] > 2.3 && p.high[0] - p.low[0] < 1.3 && p.high[2] - p.low[2] < 1.3 && Math.abs(p.u) > 5 && Math.abs(p.u) < plan.deep && !built(p.middle[0], p.middle[2], 0.4))
    const palms = pieces.filter((p) => p.top)
    count.poles += toys(pieces, route.posts[0].station, count)
    for (const piece of pieces) {
      if (piece.gone) continue
      const [x, , z] = piece.middle
      // The browser's crossing is made of slabs, not of paint. The real one is painted with the rest.
      if (Math.abs(piece.s - route.posts[0].station) < 1 && Math.abs(piece.u) < OLD.kerb && piece.low[1] > 0 && piece.high[1] < 0.08 && Math.abs(Math.hypot(piece.high[0] - piece.low[0], piece.high[2] - piece.low[2]) - 3.8) < 0.6) {
        piece.gone = true
        piece.more = 0
        count.crossing++
        continue
      }
      // The kerb and the pavement are laid anew by kerbs.mjs, with the drains that the browser put into them.
      const flat = piece.high[1] < 0.13 && kerbed(piece.s, piece.u) && Math.hypot(piece.high[0] - piece.low[0], piece.high[2] - piece.low[2]) < 4.6
      if (flat && Math.abs(piece.u) > OLD.kerb - 0.4 && Math.abs(piece.u) < OLD.walk && (piece.picture === SLAB || world.specs[piece.name].kind === 'wall')) {
        piece.gone = true
        piece.more = 0
        count[piece.picture === SLAB ? 'slabs' : 'drains']++
        continue
      }
      if (station(piece)) {
        piece.more = out
        continue
      }
      if (boards(x, z)) {
        piece.more = 0
        continue
      }
      let more = built(x, z, 1.1) ? 0 : shift(piece.u)
      if (piece.low[1] > 1.4) {
        const near = posts
          .map((post) => [Math.hypot(post.middle[0] - x, post.middle[2] - z), post])
          .filter(([d]) => d < 7)
          .sort((a, b) => a[0] - b[0])[0]
        if (near && !(built(x, z, 1.1) && near[0] > 2.5)) more = shift(near[1].u)
        else if (Math.abs(piece.u) > 2 && Math.abs(piece.u) <= 5) more = Math.sign(piece.u) * out
      }
      const palm = piece.picture === PALM.crown && piece.low[1] > 1.4 && sits(piece.middle, palms)
      if (palm) more = built(palm.middle[0], palm.middle[2], 1.1) ? 0 : shift(palm.u)
      // Pools of lamplight lie across the road and belong to the lamp.
      const wide = Math.max(piece.high[0] - piece.low[0], piece.high[2] - piece.low[2])
      if (piece.high[1] < 0.2 && wide > 15 && Math.abs(piece.u) > 2) more = Math.sign(piece.u) * out
      piece.more = more
      // A bush whose bed a house or the forecourt has taken.
      const there = [x + Math.cos(piece.yaw) * more, z - Math.sin(piece.yaw) * more]
      if (piece.high[1] < 3 && more && built(...there, -0.2) && !built(x, z, -0.2)) piece.gone = true
      if (Math.abs(piece.s - shop) < 15 && piece.u + more > 13 && piece.u + more < 21.6 + out + 0.6) piece.gone = true
      if (piece.gone) count.covered++
    }
    for (const { primitive, kind, name, at, pieces } of groups) {
      if (kind === 'stripe') {
        const { from, to } = section(file)
        const sheet = paint(from, to)
        count.stripes += sheet.POSITION.values.length / 9
        glb.replace(primitive, sheet)
        continue
      }
      if (kind === 'road') {
        // Metres along the road and to the left of who drives up it, towards the sea, for the photograph of its surface.
        const lay = glb.read(primitive.attributes.TEXCOORD_0)
        for (let i = 0; i < at.length; i += 3) {
          const { s, u, yaw } = place(at[i], at[i + 2])
          // As far as the gutter, where there is one from the slab before to the slab behind.
          const more = Math.sign(u) * (kerbed(s, u, 0.5 - STEP) ? plan.kerb - GUTTER : plan.kerb + 0.1) - u
          at[i] += Math.cos(yaw) * more
          at[i + 2] -= Math.sin(yaw) * more
          lay[(i / 3) * 2] = s - markings.first
          lay[(i / 3) * 2 + 1] = -(u + more)
        }
        glb.write(primitive.attributes.TEXCOORD_0, lay)
      }
      for (const { points, more, yaw, gone, u, low, high, bent } of pieces) {
        // The browser's guard rail. Cars park there, and people walk across to their doors.
        const rail = world.specs[name].vertex && !world.specs[name].map && u < -OLD.rail[0] && u > -OLD.rail[1] && low[1] > -0.4 && high[1] < 1.2 && high[1] > 0.45
        if (gone || rail) {
          count.rails += +rail
          for (const i of points) for (let k = 0; k < 3; k++) at[3 * i + k] = at[3 * points[0] + k]
          continue
        }
        if (!more) continue
        count.moved++
        points.forEach((i, k) => {
          const way = bent ? bent[k].yaw : yaw
          at[3 * i] += Math.cos(way) * more
          at[3 * i + 2] -= Math.sin(way) * more
        })
      }
      glb.write(primitive.attributes.POSITION, at)
    }
    glb.save(join(data, file))
  }
  for (const thing of [...world.stations, ...Object.values(world.rig).filter((part) => part.role === 'slider')]) {
    thing.position[0] += Math.cos(thing.angle) * out
    thing.position[2] -= Math.sin(thing.angle) * out
  }
  world.widened = true
  writeFileSync(file, JSON.stringify(world))
  console.log('Highway', plan.kerb * 2, 'm wide', JSON.stringify(count))
  assert(count.slabs === 4901 && count.drains === 1224, 'The browser has another pavement')
  assert.equal(count.crossing, 15, 'The crossing at the pier has other stripes')
  assert(count.poles === 84 && count.lamps > 5 * count.poles && count.pools === 84 && count.light === 14, 'The browser has other lamps')
  assert(count.rails > 400 && count.ground > 20 && count.moved > 5000, 'The baked roadside changed')
}

const section = (file) => {
  const n = Number(/^r(\d+)/.exec(file)[1])
  return { from: n * 288, to: (n + 1) * 288 }
}

// Paint, a little over the road, older and newer by the stretch as the browser has it. Only what lies between two stations.
const YELLOW = [[0.913, 0.503, 0.034], [0.761, 0.418, 0.054]]
const WHITE = [[0.863, 0.823, 0.701], [0.716, 0.687, 0.591]]
export function paint(from, to) {
  const at = [], colour = [], lay = []
  const first = markings.first
  const point = (s, u) => {
    // On the road's own six-metre slabs, whose sides are straight.
    const a = Math.floor(s / 6) * 6, t = (s - a) / 6
    const [p, q] = [along(a), along(a + 6)].map(({ x, z, angle }) => [x + 15000 + Math.cos(angle) * u, z + 3000 - Math.sin(angle) * u])
    return [p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t]
  }
  const triangle = (points, dye, s) => {
    const corners = points.map(([a, u]) => [...point(a, u), a, u])
    const [[ax, az], [bx, bz], [cx, cz]] = corners
    if ((bx - ax) * (cz - az) - (bz - az) * (cx - ax) > 0) corners.reverse()
    for (const [x, z, a, u] of corners) {
      at.push(x, 0.02, z)
      lay.push(a - first, -u)
      colour.push(...dye[+(Math.floor(s / 144) % 3 === 1)])
    }
  }
  const quad = (a, b, c, d, dye) => {
    const s = (a[0] + c[0]) / 2
    if (s < from || s >= to) return
    triangle([a, b, c], dye, s)
    triangle([a, c, d], dye, s)
  }
  // A stripe from a to b, in stations, that may lean from u to v.
  const stripe = (a, b, u, v, wide, dye) => {
    const lean = (s) => u + ((v - u) * (s - a)) / (b - a)
    for (let s = a; s < b - 1e-6; ) {
      const next = Math.min(b, Math.floor(s / 6 + 1 + 1e-9) * 6)
      const h = wide / 2
      quad([s, lean(s) - h], [next, lean(next) - h], [next, lean(next) + h], [s, lean(s) + h], dye)
      s = next
    }
  }
  const [long, every] = markings.stripe
  // From crossing to crossing the painters began anew.
  const dashes = (a, b, starts, make) => {
    starts.forEach(([open, start], i) => {
      const from = Math.max(a, first + open), to = Math.min(b, first + (starts[i + 1]?.[0] ?? Infinity))
      for (let s = first + start + Math.floor((from - first - start) / every) * every; s < to; s += every)
        if (s + long > from) make(Math.max(from, s), Math.min(to, s + long))
    })
  }
  for (const { kind, at: u, runs } of markings.lines)
    for (const [a, b] of runs.map((run) => run.map((s) => s + first))) {
      if (b < from || a > to) continue
      const cut = [Math.max(a, from), Math.min(b, to)]
      const side = Math.sign(u)
      if (kind === 'white') stripe(...cut, u, u, 0.15, WHITE)
      else if (kind === 'lane') dashes(...cut, markings.dashes[u], (p, q) => stripe(p, q, u, u, 0.12, WHITE))
      else {
        // Solid towards the lanes, broken towards the lane between them.
        stripe(...cut, u + side * 0.11, u + side * 0.11, 0.12, YELLOW)
        if (kind === 'double') stripe(...cut, u - side * 0.11, u - side * 0.11, 0.12, YELLOW)
        else dashes(...cut, markings.dashes.yellow, (p, q) => stripe(p, q, u - side * 0.11, u - side * 0.11, 0.12, YELLOW))
      }
    }
  for (const { kind, from: [a, u], to: [b, v] } of markings.bends)
    for (const off of kind === 'double' ? [-0.11, 0.11] : [0])
      for (let i = 0; i < 12; i++) {
        const ease = (t) => t * t * (3 - 2 * t)
        const [p, q] = [i / 12, (i + 1) / 12]
        stripe(first + a + (b - a) * p, first + a + (b - a) * q, u + (v - u) * ease(p) + off, u + (v - u) * ease(q) + off, kind === 'double' ? 0.12 : 0.15, kind === 'double' ? YELLOW : WHITE)
      }
  const bar = ([a, u], [b, v], wide) => {
    const h = wide / 2
    // Cut across the lanes, so that it follows a bend.
    for (let i = 0; i < 4; i++) {
      const [p, q] = [i / 4, (i + 1) / 4].map((t) => [first + a + (b - a) * t, u + (v - u) * t])
      quad([p[0] - h, p[1]], [p[0] + h, p[1]], [q[0] + h, q[1]], [q[0] - h, q[1]], WHITE)
    }
  }
  // The painters stopped where the asphalt does, at the gutter.
  const kept = ([s, u], [t, v]) => {
    const most = plan.kerb - GUTTER, edge = Math.abs(u) > most && kerbed(first + s, u) ? Math.sign(u) * most : u
    return [s + ((t - s) * (edge - u)) / (v - u), edge]
  }
  // Stop lines, stripes and the words before them are there for the lights.
  const stops = new Set(['WAIT', 'HERE', 'SIGNAL', 'AHEAD', 'PED', 'XING'])
  const { bars, teeth, ladders, words } = flows
    ? { bars: markings.bars.filter(({ wide }) => wide !== 0.4), teeth: [], ladders: [], words: markings.words.filter(({ text }) => !stops.has(text)) }
    : markings
  for (const row of bars) bar(kept(row.from, row.to), kept(row.to, row.from), row.wide)
  // 0.6 m broad, 0.9 m long, 0.3 m apart, and the point towards whoever has to stop.
  for (const { at: s, out: [a, b], way } of teeth)
    for (let u = a + 0.3; u + 0.6 <= b + 1e-6; u += 0.9)
      if (first + s >= from && first + s < to) triangle([[first + s + way * 0.45, u], [first + s + way * 0.45, u + 0.6], [first + s - way * 0.45, u + 0.3]], WHITE, first + s)
  for (const { from: near, to: far, wide, rung, every: gap } of ladders) {
    const [a, b] = [kept(near, far), kept(far, near)]
    for (const side of [-1, 1]) bar([a[0] + (side * wide) / 2, a[1]], [b[0] + (side * wide) / 2, b[1]], 0.3)
    for (let u = near[1] + gap / 2; u < b[1]; u += gap) {
      if (u - rung / 2 < a[1] || u + rung / 2 > b[1]) continue
      const s = first + a[0] + ((b[0] - a[0]) * (u - a[1])) / (b[1] - a[1])
      quad([s - wide / 2, u - rung / 2], [s + wide / 2, u - rung / 2], [s + wide / 2, u + rung / 2], [s - wide / 2, u + rung / 2], WHITE)
    }
  }
  const faces = ShapeUtils.triangulateShape(ARROW.map(([x, y]) => new Vector2(x, y)), [])
  for (const { at: [s, u], way, turn } of markings.arrows) {
    if (first + s < from || first + s >= to) continue
    // Ahead is along the road for who drives up it, and their left is towards the sea.
    const set = ([x, y]) => [first + s + way * (y - 1.2), u + way * (turn === 'left' ? x : -x)]
    for (const face of faces) triangle(face.map((i) => set(ARROW[i])), WHITE, first + s)
  }
  for (const { text, at: s, lanes, way } of words) {
    if (first + s < from || first + s >= to) continue
    const { wide, long: tall, pitch, thin, thick, letters } = LETTERS
    for (const lane of lanes)
      [...text].forEach((letter, i) => {
        const off = (i - (text.length - 1) / 2) * pitch - wide / 2
        // Read by who drives `way`: their right is inland on the way up the coast.
        const set = (x, y) => [first + s + way * (y - tall / 2), lane + way * (off + x)]
        for (const [x0, y0, x1, y1] of letters[letter]) {
          const [a, b, c, d] = [(x0 / 4) * wide, (y0 / 6) * tall, (x1 / 4) * wide, (y1 / 6) * tall]
          const [h, k] = Math.abs(d - b) < 0.05 ? [0, thick / 2] : [thin / 2, 0]
          quad(set(a - h, b - k), set(c - h, d - k), set(c + h, d + k), set(a + h, b + k), WHITE)
        }
      })
  }
  const n = at.length / 3
  return {
    POSITION: { type: 'VEC3', values: at },
    NORMAL: { type: 'VEC3', values: Array.from({ length: n }, () => [0, 1, 0]).flat() },
    COLOR_0: { type: 'VEC3', values: colour },
    TEXCOORD_0: { type: 'VEC2', values: lay },
  }
}
const LETTERS = JSON.parse(readFileSync(new URL('./malibu/addons/anka_world/streets/letters.json', import.meta.url)))
// The turn arrow of California's highways, eight feet long, about its foot. X to the right.
const ARROW = [[0.62, 0], [0.62, 1.3], [0.46, 1.72], [0.12, 1.94], [-0.12, 1.97], [-0.12, 2.42], [-0.78, 1.77], [-0.12, 1.12], [-0.12, 1.56], [0.16, 1.5], [0.36, 1.3], [0.4, 1.0], [0.4, 0]]

// Who parks there, on their own ground: not on a crossing, nor where the game's own stops need room.
export function parked(place) {
  const region = new URL('./regions/malibu_highway/', import.meta.url)
  const rows = JSON.parse(readFileSync(new URL('parked.json', region)))
  const { cars } = JSON.parse(readFileSync(new URL('models.json', region)))
  const taken = {}
  // Along the road, whatever order they come in, and each known by where it stood.
  const stand = rows
    .map((row) => ({ s: markings.first + row.s, side: row.side === 'left' ? 'sea' : 'inland', long: row.long, turn: row.turn, colour: row.colour, seed: 2 * Math.round(10 * row.s) + (row.side === 'left' ? 1 : 0) }))
    .sort((a, b) => a.seed - b.seed)
    .filter((row) => !plan.own.some(([a, b, side, at]) => side === row.side && row.s > at + a && row.s < at + b))
    .map((row) => {
      // The model nearest in length of those that are not used up.
      const fits = cars
        .map((car) => ({ ...car, off: Math.abs(car.long - row.long) / 1.2 + (3 * (taken[car.car] ?? 0)) / car.share }))
        .sort((a, b) => a.off - b.off)[0]
      taken[fits.car] = (taken[fits.car] ?? 0) + 1
      return { ...row, car: fits.car, long: fits.long }
    })
  // Ours are sometimes longer than what stood there. Who has no room moves up.
  for (const side of ['sea', 'inland']) {
    const row = stand.filter((one) => one.side === side).sort((a, b) => a.s - b.s)
    for (let n = 0; n < 200; n++)
      row.slice(1).forEach((next, i) => {
        const short = (row[i].long + next.long) / 2 + 0.4 - (next.s - row[i].s)
        if (short <= 0) return
        row[i].s -= short / 2
        next.s += short / 2
      })
  }
  // Some crossings are newer than the photograph with the cars. Nobody stands on one, or within a metre of it.
  const crossed = ({ s, side, long }) =>
    markings.ladders.some(({ from: [a, u], to: [b, v], wide }) => {
      const at = markings.first + a + ((b - a) * ((side === 'sea' ? -1 : 1) * plan.parked - u)) / (v - u)
      return Math.abs(s - at) < (long + wide) / 2 + 1
    })
  const never = forbidden(place)
  return stand.filter((one) => !crossed(one) && !never(one)).map(({ s, side, turn, colour, seed, car }) => {
    const u = (side === 'sea' ? -1 : 1) * plan.parked
    const { x, z, angle } = along(s)
    return { at: [+(x + 15000 + Math.cos(angle) * u).toFixed(2), +(z + 3000 - Math.sin(angle) * u).toFixed(2)], yaw: +(angle + (turn ? Math.PI : 0)).toFixed(4), car, paint: colour ?? '#8d9093', s: +s.toFixed(1), stall: seed }
  })
}

if (process.argv[1]?.endsWith('highway.mjs')) {
  const data = process.argv[2]
  const route = JSON.parse(readFileSync(join(data, 'route.json')))
  widen(data, route)
  const { posts, ...lights } = fixtures(plan.kerb)
  writeFileSync(join(data, 'lights.json'), JSON.stringify(lights))
  writeFileSync(join(data, 'route.json'), JSON.stringify({ ...route, posts }))
  const place = road(middle(14300, 19400))
  writeFileSync(join(data, 'kerb.json'), JSON.stringify(lay(place)))
  const rows = parked(place)
  writeFileSync(join(data, 'highway.json'), JSON.stringify({ kerb: plan.kerb, parked: rows, crossings: markings.ladders.map(({ from, to }) => [from, to].map(([s, u]) => [+(markings.first + s).toFixed(1), u])) }))
  console.log(rows.length, 'cars parked', JSON.stringify(rows.reduce((n, { car }) => ({ ...n, [car]: (n[car] ?? 0) + 1 }), {})))
}
