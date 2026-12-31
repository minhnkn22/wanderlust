// Malibu Pier for the road through Malibu, out of the browser game's own pier: src/pier.js, src/pierKit.js, src/landingCafe.js.
//   node bake.mjs OUT WORK      OUT: pier.bin, palms.bin and place.json, WORK: art.json (what the signs' pictures are drawn from, see art.py)
// Metres of the pier's own frame: x across, y above the planks, z out to sea. NODE_ROOT is a folder whose node_modules hold three.
import { writeFileSync, mkdirSync, readFileSync } from 'node:fs'
import { deflateSync } from 'node:zlib'
import { join } from 'node:path'
import { ROOT, source } from './shims.mjs'

const [out, work] = process.argv.slice(2)
const T = await import('three')
const { pier } = await source('pier.js')
const { tape } = await source('stand/tape')
const { palmForm } = await source('canopyRecipe.js')
const { rand } = await source('geometry.js')
const shore = JSON.parse(readFileSync(join(ROOT, 'godot/regions/malibu_waterfront.json')))

export const KIND = { paint: 0, deck: 1, glass: 2, lamp: 3, sign: 4, flag: 5, leaf: 6, bark: 7 }
const BED = -11.5 // the source's piles end at -9, where its sea was shallower
const CHUNKS = [['landing', 22], ['span', 180], ['head', Infinity]]
const SHEET = 1024

// Where each picture lies in the one sheet of signs.
const shelf = [[0, 0, 1024, 304], [0, 308, 508, 115], [512, 308, 508, 115], [0, 428, 256, 135], [260, 428, 508, 79], [260, 512, 508, 79],
  [0, 596, 508, 62], [0, 664, 340, 319], [344, 664, 508, 66]]

class Mesh {
  p = []; n = []; c = []; t = []; i = []; #seen = new Map()
  vertex(p, n, colour, kind, uv = [0, 0]) {
    const row = [...p.map((v) => Math.round(v * 1024) / 1024), ...n.map((v) => Math.round(v * 127) || 0), ...colour, kind, ...uv.map((v) => Math.round(v * 8192) / 8192)]
    const key = row.join()
    let at = this.#seen.get(key)
    if (at === undefined) {
      at = this.p.length / 3
      this.#seen.set(key, at)
      this.p.push(row[0], row[1], row[2]); this.n.push(row[3], row[4], row[5], 0)
      this.c.push(row[6], row[7], row[8], row[9] * 32 + 16); this.t.push(row[10], row[11])
    }
    return at
  }
  // Godot's front faces run clockwise, three's the other way.
  face(a, b, c) { if (a !== b && b !== c && a !== c) this.i.push(a, c, b) }
}
const meshes = {}
for (const [name] of CHUNKS) for (const far of [false, true]) meshes[name + (far ? '_far' : '')] = new Mesh()
const chunkOf = (z) => CHUNKS.find(([, to]) => z < to)[0]

const tint = (() => { const c = new T.Color(); return (hex) => { c.set(hex); return [c.r, c.g, c.b].map((v) => Math.round(Math.sqrt(Math.min(1, v)) * 255)) } })() // linear, stored as its root
const v3 = (a) => new T.Vector3(...a)

/// One flat piece, by its corners in order.
function flat(mesh, points, colour, kind, uvs) {
  const n = new T.Vector3()
  const a = v3(points[0])
  for (let i = 1; i + 1 < points.length; i++) n.add(v3(points[i]).sub(a).cross(v3(points[i + 1]).sub(a)))
  if (n.lengthSq() < 1e-14) return
  n.normalize()
  const at = points.map((p, i) => mesh.vertex(p, n.toArray(), colour, kind, uvs?.[i]))
  for (let i = 1; i + 1 < at.length; i++) mesh.face(at[0], at[i], at[i + 1])
}

function pole(mesh, a, b, r, s, colour, kind, n) {
  // The same frame the source's Batch turns its poles in, with round normals.
  const u = v3(b).sub(v3(a)).normalize()
  const v = (Math.abs(u.x) < 0.8 ? new T.Vector3(1, 0, 0) : new T.Vector3(0, 0, 1)).cross(u).normalize()
  const w = u.clone().cross(v)
  const ring = []
  for (let i = 0; i < n; i++) {
    const t = (i * 2 * Math.PI) / n
    const d = v.clone().multiplyScalar(Math.cos(t)).addScaledVector(w, Math.sin(t))
    const lean = d.clone().addScaledVector(u, (r - s) / Math.max(1e-6, v3(b).distanceTo(v3(a)))).normalize()
    ring.push([[a, r], [b, s]].map(([p, k]) => mesh.vertex(v3(p).addScaledVector(d, k).toArray(), lean.toArray(), colour, kind)))
  }
  for (let i = 0; i < n; i++) {
    const [p, q] = ring[i], [e, f] = ring[(i + 1) % n]
    mesh.face(p, e, f); mesh.face(p, f, q)
  }
}
const cut = (n, r) => Math.min(n, r > 0.3 ? 16 : r > 0.15 ? 9 : r > 0.05 ? 7 : r > 0.022 ? 5 : 4)

/// A piece of the source, into the near copy and, if one can see it from the road or a beach away, into the far one.
function piece([what, args], at, kind, turn) {
  const put = (p) => { const q = v3(p).applyMatrix4(at); return q.toArray() }
  if (what === 'box') {
    const [x, y, z, w, h, d, hex, angle = 0] = args
    const m = at.clone().multiply(new T.Matrix4().makeRotationY(angle).setPosition(x, y, z))
    const mid = new T.Vector3(x, y, z).applyMatrix4(at)
    const corner = (a, b, c) => new T.Vector3((a * w) / 2, (b * h) / 2, (c * d) / 2).applyMatrix4(m).toArray()
    const size = [w, h, d].map(Math.abs).sort((a, b) => b - a)
    const faces = [[[-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]], [[1, -1, -1], [-1, -1, -1], [-1, 1, -1], [1, 1, -1]], [[-1, -1, -1], [-1, -1, 1], [-1, 1, 1], [-1, 1, -1]],
      [[1, -1, 1], [1, -1, -1], [1, 1, -1], [1, 1, 1]], [[-1, 1, 1], [1, 1, 1], [1, 1, -1], [-1, 1, -1]], [[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1]]]
    const areas = [w * h, w * h, d * h, d * h, w * d, w * d]
    const name = chunkOf(mid.z)
    faces.forEach((f, i) => flat(meshes[name], f.map((c) => corner(...c)), tint(hex), kind))
    if (size[0] >= 0.9 && size[1] >= 0.1) faces.forEach((f, i) => areas[i] >= 0.1 && flat(meshes[name + '_far'], f.map((c) => corner(...c)), tint(hex), kind))
  } else if (what === 'pole') {
    let [a, b, r, s, hex, n = 7] = args
    a = put(a); b = put(b)
    if (a[1] < -8.4) a[1] = BED
    const name = chunkOf((a[2] + b[2]) / 2), long = v3(a).distanceTo(v3(b)), wide = Math.max(r, s)
    pole(meshes[name], a, b, r, s, tint(hex), kind, cut(n, wide))
    if ((long >= 1 && wide >= 0.035) || (long >= 0.05 && wide >= 0.4)) pole(meshes[name + '_far'], a, b, r, s, tint(hex), kind, wide > 0.4 ? 8 : wide > 0.15 ? 5 : 3)
  } else {
    const count = what === 'tri' ? 3 : 4
    const points = args.slice(0, count).map(put), hex = args[count]
    const name = chunkOf(points.reduce((z, p) => z + p[2], 0) / count)
    flat(meshes[name], points, tint(hex), kind)
    let area = 0
    for (let i = 1; i + 1 < count; i++) area += v3(points[i]).sub(v3(points[0])).cross(v3(points[i + 1]).sub(v3(points[0]))).length() / 2
    if (area >= 0.12) flat(meshes[name + '_far'], points, tint(hex), kind)
  }
}

// The dock itself is turned into the world by its owner: take that back.
const world = new T.Group()
pier(world)
const dock = world.children[0]
dock.position.set(0, 0, 0); dock.rotation.set(0, 0, 0)
world.updateMatrixWorld(true)

const kinds = { paint: 'paint', glass: 'glass', MeshStandardMaterial: 'paint', MeshBasicMaterial: 'lamp' }
for (const b of tape.batches) {
  const name = b.mat?.name || b.mat?.type || 'paint'
  if (name === 'pier-deck') {
    // Planks: each a strip of the scan of five, as in the source, with its own shift along the grain.
    const rng = rand(762)
    for (const [, [p, q, r, s, hex]] of b.asked) {
      const strip = (Math.floor(rng() * 5) + 0.011) / 5, phase = rng(), w = r[0]; rng()
      const a = phase - w / 1.82, c = phase + w / 1.82, e = strip + 0.978 / 5
      flat(meshes[chunkOf(p[2] + 1e-6)], [p, q, r, s], tint(hex), KIND.deck, [[strip, a], [e, a], [e, c], [strip, c]])
    }
    for (const [lo, hi, w] of [[-7, 22, 16], [22, 180, 5.6], [180, 222, 17]])
      flat(meshes[chunkOf(lo) + '_far'], [[-w, 0, lo], [-w, 0, hi], [w, 0, hi], [w, 0, lo]], tint(0xf2e8df), KIND.deck, [[-1, 0], [-1, 1], [-1, 1], [-1, 0]])
    continue
  }
  b.mesh.updateWorldMatrix(true, false)
  // 0xdba475 is the glass of the rail's lamps and nothing else in the source.
  for (const asked of b.asked) piece(asked, b.mesh.matrixWorld, asked[0] === 'pole' && asked[1][4] === 0xdba475 ? KIND.lamp : KIND[kinds[name]])
}

// Signs, the flag and the strings of bulbs.
const bulbs = []
dock.traverse((o) => {
  if (o.isPoints) {
    const p = o.geometry.attributes.position
    for (let i = 0; i < p.count; i++) bulbs.push(new T.Vector3().fromBufferAttribute(p, i).applyMatrix4(o.matrixWorld).toArray())
  }
  const paper = o.isMesh && o.material.map?.userData.paper
  if (paper === undefined || paper === false) return
  const { width: w, height: h, widthSegments: nx, heightSegments: ny } = o.geometry.parameters
  const [sx, sy, sw, sh] = shelf[paper - 1]
  const uv = (u, v) => [(sx + 0.5 + u * (sw - 1)) / SHEET, (sy + 0.5 + v * (sh - 1)) / SHEET]
  const at = o.matrixWorld, z = at.elements[14], name = chunkOf(z), white = [255, 255, 255]
  const both = w > 2 ? ['', '_far'] : ['']
  if (nx > 1) {
    // The flag flies from its hoist at the mast, stars there, towards -x. The shader blows it: u is how far out, v how far down.
    for (const far of both) {
      const [n, k] = far ? [5, 1] : [nx, ny], mesh = meshes[name + far], id = []
      for (let j = 0; j <= k; j++) for (let i = 0; i <= n; i++) id.push(mesh.vertex([at.elements[12], at.elements[13] + h * (0.5 - j / k), z], [0, 0, 1], white, KIND.flag, uv(1 - i / n, j / k)))
      for (let j = 0; j < k; j++) for (let i = 0; i < n; i++) {
        const a = j * (n + 1) + i
        mesh.face(id[a], id[a + n + 1], id[a + n + 2]); mesh.face(id[a], id[a + n + 2], id[a + 1])
      }
    }
    return
  }
  let edge = [[0, 1], [1, 1], [1, 0], [0, 0]]
  if (paper === 1) {
    // The stepped cabinet over the gate, cut out as it is painted: 1536 by 456 with corners rolled by 70.
    const px = [[9, 447], [1527, 447], [1527, 153], [1247, 153], [1247, 79]]
    for (let i = 1; i <= 5; i++) px.push([1177 + 70 * Math.cos((i * Math.PI) / 10), 79 - 70 * Math.sin((i * Math.PI) / 10)])
    px.push([359, 9])
    for (let i = 1; i <= 5; i++) px.push([359 - 70 * Math.sin((i * Math.PI) / 10), 79 - 70 * Math.cos((i * Math.PI) / 10)])
    px.push([289, 153], [9, 153])
    edge = px.map(([x, y]) => [x / 1536, y / 456])
  }
  const middle = paper === 1 ? [[0.5, 0.65]] : []
  const lay = ([u, v]) => new T.Vector3((u - 0.5) * w, (0.5 - v) * h, 0).applyMatrix4(at).toArray()
  for (const far of both) {
    const mesh = meshes[name + far], ring = middle.length ? [...middle, ...edge, edge[0]] : edge
    flat(mesh, ring.map(lay), white, KIND.sign, ring.map(([u, v]) => uv(u, v)))
  }
})
for (const [x, y, z] of bulbs) for (const [far, r] of [['', 0.045], ['_far', 0.075]]) {
  const mesh = meshes[chunkOf(z) + far], c = tint(0xffc978)
  const top = [x, y + r, z], ring = [0, 1, 2].map((i) => [x + r * Math.cos(i * 2.094), y - r * 0.6, z + r * Math.sin(i * 2.094)])
  for (let i = 0; i < 3; i++) flat(mesh, [top, ring[(i + 1) % 3], ring[i]], c, KIND.lamp)
}

// Benches and rescue rings: the source sets scans there. The benches are the pier's own as measured for the native build
// (godot/regions/malibu_waterfront.json), cast ends as two legs and an arm.
const bench = shore.bench
const seats = tape.props.filter((p) => p.slot === 'pier-seat').flatMap((p) => p.poses)
const both = new Map() // two of the source's halves are one bench of two bays
for (const [x, , z, turn] of seats) {
  const key = Math.sign(x) + ':' + (Math.abs(x) > 10 ? 'end' : 'walk') + ':' + Math.round(Math.abs(x) > 10 ? (z - 208.6) / 5.4 : (z - 26) / 20)
  if (!both.has(key)) both.set(key, [])
  both.get(key).push([x, z, turn])
}
const benches = []
for (const pair of both.values()) {
  const z = pair.reduce((a, p) => a + p[1], 0) / pair.length, side = Math.sign(pair[0][0])
  const walk = Math.abs(pair[0][0]) < 10
  benches.push({ x: walk ? side * shore.rows.offset : pair[0][0], z, turn: walk ? (side * Math.PI) / 2 : Math.PI / 2 })
}
const hex = (s) => parseInt(s, 16)
for (const b of benches) {
  const at = new T.Matrix4().makeRotationY(b.turn).setPosition(b.x, 0, b.z), long = bench.bays * bench.bay
  const box = (...a) => piece(['box', a], at, KIND.paint)
  const pipe = (...a) => piece(['pole', a], at, KIND.paint)
  const blue = hex(bench.slat_color), stone = hex(bench.end_color)
  for (const z of bench.seat_slats.at) box(0, bench.seat_height - bench.seat_slats.thick / 2, z, long, bench.seat_slats.thick, bench.seat_slats.width, blue)
  const { foot, head } = bench.back_slats
  const lean = (y) => foot[0] + ((head[0] - foot[0]) * (y - foot[1])) / (head[1] - foot[1])
  for (const y of bench.back_slats.at) box(0, y, lean(y), long, bench.back_slats.width, bench.back_slats.thick, blue)
  for (let i = 0; i <= bench.bays; i++) {
    const x = (i - bench.bays / 2) * bench.bay * 0.97, w = bench.end_width * 0.5
    pipe([x, 0, 0.24], [x, 0.41, 0.31], w, w, stone, 6); pipe([x, 0, -0.24], [x, 0.44, -0.2], w, w, stone, 6)
    pipe([x, 0.4, -0.21], [x, 0.92, -0.29], w, w * 0.8, stone, 6); box(x, 0.385, 0.05, w * 1.6, 0.07, 0.56, stone)
  }
}
for (const { poses } of tape.props.filter((p) => p.slot === 'pier-ring')) for (const [x, y, z, turn] of poses) {
  const at = new T.Matrix4().makeRotationY(turn).setPosition(x, y, z)
  for (let i = 0; i < 12; i++) {
    const p = (k) => [0.3 * Math.cos((k * Math.PI) / 6), 0.3 * Math.sin((k * Math.PI) / 6), 0]
    piece(['pole', [p(i), p(i + 1), 0.055, 0.055, i % 3 ? 0xd9532c : 0xf4f0e6, 6]], at, KIND.paint)
  }
}

// Posts across the head of the landing keep cars off the planks. They are this place's own: no photograph was counted for them.
const site = JSON.parse(readFileSync(new URL('site.json', import.meta.url)))
const { bollards } = site
const posts = Array.from({ length: bollards.count }, (_, i) => -bollards.half + (2 * bollards.half * i) / (bollards.count - 1))
for (const x of posts) {
  const at = new T.Matrix4(), r = bollards.thick / 2, z = bollards.z
  piece(['pole', [[x, -0.5, z], [x, bollards.height, z], r, r * 0.94, 0xeae9e0, 9]], at, KIND.paint)
  piece(['pole', [[x, bollards.height - 0.16, z], [x, bollards.height - 0.08, z], r * 1.06, r * 1.06, 0x245590, 9]], at, KIND.paint)
  piece(['pole', [[x, bollards.height, z], [x, bollards.height + 0.03, z], r * 0.94, 0.01, 0xeae9e0, 9]], at, KIND.paint)
}

// What stops feet and wheels: the source's own layout, with the margin it keeps round its houses.
const { shore: shops, offshore, gatePosts, picnic } = await source('pierLayout.js')
const terrace = await source('terrace.js')
const region = JSON.parse(readFileSync(join(ROOT, 'src/builder/malibu.json')))
const round = (v) => +v.toFixed(3)
const boxes = []
const solid = (x, z, w, d, high) => boxes.push([x, z, w, d, high].map(round))
for (const a of [...shops, ...offshore]) solid(a.x, a.z, a.width + 0.42, a.depth + 0.42, a.type === 'pavilion' ? 7 : 4)
for (const a of gatePosts) solid(a.x, a.z, a.width, a.depth, 4)
for (const a of picnic) solid(a.x, a.z, a.width + 0.1, a.depth + 0.1, 1.2)
for (const b of benches) solid(b.x, b.z, ...(Math.abs(Math.sin(b.turn)) > 0.5 ? [0.7, long(b)] : [long(b), 0.7]), 0.95)
function long() { return shore.bench.bays * shore.bench.bay + 0.1 }
for (const a of terrace.tables) { solid(a.x, a.z, 1.54, 1.54, 2.2); solid(a.x, a.z, 0.8, 3.06, 1) }
const cafe = terrace.cafe
solid(cafe.x - 0.32, cafe.z, 1.36, 6, 3.4)
solid(region.outfitter.x, region.outfitter.z, 1.04, 5.4, 3.4)
for (const x of [-9, 9]) for (const s of [-1, 1]) {
  solid(x, cafe.z + s * 8.93, 5.06, 0.5, 0.9)
  for (const k of [-1, 1]) solid(x + k * 4.25, cafe.z + s * 9.12, 0.72, 0.72, 1.3)
}
const thin = posts.map((x) => [round(x), bollards.z, bollards.thick, bollards.height])
for (const x of [-13.85, 13.85]) for (const z of [181, 207, 220]) thin.push([x, z, 0.21, 4])
for (const x of [-5, 5]) for (const z of [24, 164]) thin.push([x, z, 0.27, 1.6])
// Rails: from, to, and whether they reach down to the sand. They stand near enough to the edge that no foot finds room outside of them. Nobody walks under the landing, where the beach meets the planks.
const rails = []
for (const s of [-1, 1]) for (const [a, b, c, d, deep] of [[15.9, -7, 15.9, 22, 1], [15.9, 22, 5.5, 22, 1], [5.5, 22, 5.5, 180, 0], [5.5, 180, 16.9, 180, 0], [16.9, 180, 16.9, 221.9, 0]])
  rails.push([s * a, b, s * c, d, deep])
rails.push([-16.9, 221.9, 16.9, 221.9, 0])

// Two palms of a metre's height, from the browser coast's own recipe, one of each kind: placed and stretched where the laser survey has them.
const palms = {}
for (let seed = 1; Object.keys(palms).length < 2 && seed < 99; seed++) {
  const H = 10, form = palmForm(H, rand(seed * 7919)), name = form.fan ? 'fan' : 'date'
  if (palms[name] || Math.abs(form.dx) > 0.5 || Math.abs(form.dz) > 0.6) continue
  const m = (palms[name] = new Mesh())
  const top = [form.dx * 0.33, H, form.dz * 0.33]
  const at = (t) => [top[0] * t * t, H * t, top[2] * t * t]
  const bark = form.fan ? 0x7d6852 : 0x6d5440
  for (let i = 0; i < 5; i++) pole(m, at(i / 5).map((v, k) => (k === 1 && !i ? -0.4 : v)), at((i + 1) / 5), form.girth * (1.35 - 0.09 * i), form.girth * (1.26 - 0.09 * i), tint(bark), KIND.bark, 7)
  pole(m, [top[0] * 0.8, H - 0.9, top[2] * 0.8], top, form.girth * 1.05, form.girth * 2.1, tint(0x5d4a31), KIND.bark, 7)
  for (const f of form.fronds) {
    const a = Math.cos(f.yaw), b = Math.sin(f.yaw)
    // As in src/blockLandscape.js: a keeled blade that rises, spreads and hangs.
    const leaf = (t, w, bend) => [top[0] + t * f.reach * a - w * b, top[1] + t * f.rise + bend, top[2] + t * f.reach * b + w * a]
    const live = [0x5b6d33, 0x4c6130, 0x6d7a3c][Math.floor(f.tone * 3)], colour = tint(f.dry ? 0x8c7248 : live)
    const steps = 6, wide = (t) => f.span * (form.fan ? (t < 0.45 ? 0.05 : Math.sin(((t - 0.45) / 0.55) * 2.6 + 0.35)) : Math.sin(Math.min(1, t * 1.6 + 0.08) * 1.571) * (1 - t * 0.85))
    const sag = (t) => -f.fold * t * t * t
    for (let i = 0; i < steps; i++) {
      const t = i / steps, u = (i + 1) / steps, c = colour.map((v) => Math.round(v * (0.82 + 0.3 * t)))
      for (const s of [-1, 1]) {
        // Leaflets are slits of light, not a sheet: every blade is cut to a saw's edge.
        flat(m, [leaf(t, 0, sag(t)), leaf(t, s * wide(t), sag(t) - wide(t) * 0.38), leaf(u - 0.05, s * wide(u) * 0.62, sag(u) - wide(u) * 0.3), leaf(u, 0, sag(u))], c, KIND.leaf)
      }
    }
  }
  for (let i = 0; i < m.p.length; i++) m.p[i] /= H
}

function pack(list, more = {}) {
  const told = { version: 1, ...more, meshes: [] }, parts = [], packed = []
  let at = 0
  for (const [name, m] of Object.entries(list)) {
    const row = { name, vertices: m.p.length / 3, indices: m.i.length, at }
    for (const a of [new Float32Array(m.p), new Int8Array(m.n), new Uint8Array(m.c), new Float32Array(m.t), new Int32Array(m.i)]) {
      parts.push(Buffer.from(a.buffer))
    }
    // Each mesh on its own, so that a page without threads unpacks them one by one.
    const plain = Buffer.concat(parts.splice(0)), tight = deflateSync(plain, { level: 9 })
    row.bytes = plain.length; row.packed = tight.length; at += tight.length; packed.push(tight)
    const box = [0, 1, 2].map((k) => { let lo = Infinity, hi = -Infinity; for (let i = k; i < m.p.length; i += 3) { lo = Math.min(lo, m.p[i]); hi = Math.max(hi, m.p[i]) } return [lo, hi] })
    row.low = box.map((b) => +b[0].toFixed(3)); row.high = box.map((b) => +b[1].toFixed(3))
    told.meshes.push(row)
  }
  told.bytes = at
  const head = Buffer.from(JSON.stringify(told)), size = Buffer.alloc(4)
  size.writeUInt32LE(head.length)
  return [Buffer.concat([Buffer.from('MLP1'), size, head, ...packed]), told]
}
mkdirSync(out, { recursive: true }); mkdirSync(work, { recursive: true })
const [pierBin, told] = pack(meshes)
writeFileSync(join(out, 'pier.bin'), pierBin)
const [palmBin, palmTold] = pack(palms)
writeFileSync(join(out, 'palms.bin'), palmBin)
writeFileSync(join(out, 'place.json'), JSON.stringify({ ...site, contact: { boxes, posts: thin, rails, rail_top: 1.17, rail_foot: 0.6 } }) + '\n')
writeFileSync(join(work, 'art.json'), JSON.stringify({ sheet: SHEET, papers: shelf.map((rect, i) => ({ rect, ...tape.papers[i + 1] })) }))
writeFileSync(join(work, 'made.json'), JSON.stringify({ benches, bulbs: bulbs.length, seats: seats.length, meshes: told.meshes, palms: palmTold.meshes }, null, 1))
for (const m of [...told.meshes, ...palmTold.meshes]) console.log(m.name.padEnd(12), m.vertices, 'vertices', m.indices / 3, 'triangles', m.low, m.high)
console.log('pier.bin', pierBin.length, 'palms.bin', palmBin.length)
