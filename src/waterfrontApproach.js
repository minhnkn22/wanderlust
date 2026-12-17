// Render the shared mitered downtown run in street-local metres.
import { Batch, rand } from './geometry.js'
import { localAt, worldAt } from './boarding.js'
import { plantStreets } from './blockLandscape.js'
import { grove } from './chaparral.js'
import { pennant } from './plazaLamps.js'
import { WallBatch } from './wallBatch.js'
import { buildings } from './environment.js'
import { furnishBays } from './glazing.js'
import { milled } from './textiles.js'
import { Float32BufferAttribute } from 'three'

// Adapt the promenade's survey segments to the same lamps, tree atlas,
// hydrants, flower boxes and regional palette as the driveable town blocks.
// Plant outside the existing pedestrian envelope, in a paved setback.
function dressEdges(street, site, trim, low) {
  const { link } = site
  const node = (q) => {
    const [x, z] = localAt(site.street, q)
    return { x, z, gate: true, s: site.s }
  }
  const edges = link.segments
    .filter((s) => s.a.s > 85 && s.len > 28)
    .map(({ a, b, len, name }) => {
      const from = node(a),
        to = node(b)
      return {
        id: site.id + '-walk-' + Math.round(a.s),
        name,
        length: len,
        from,
        to,
        dx: (to.x - from.x) / len,
        dz: (to.z - from.z) / len,
        width: link.half * 2,
      }
    })
  const trees = grove(street, rand(site.spec.seed ^ 3827))
  const contact = (x, z) => link.locate(worldAt(site.street, x, z), 2.2)
  plantStreets({
    edges,
    m: trim,
    grove: trees,
    solids: [],
    level: (x, z) => contact(x, z)?.height - site.level - 0.12,
    clear: (x, z, r) => contact(x, z)?.distance > link.half + r,
    lamp: ([x, y, z], e, base, heritage) => {
      if (!heritage || low) return
      const side = Math.sign((x - e.from.x) * e.dz - (z - e.from.z) * e.dx)
      pennant(
        trim,
        (u, h, v) => [
          x + e.dz * u * side + e.dx * v,
          base + 0.12 + h,
          z - e.dx * u * side + e.dz * v,
        ],
        true,
        2.39,
        0.83,
      )
    },
  })
  trees.build()
}

export function waterfrontApproach(street, site, low) {
  const { link, level } = site
  const ground = new Batch(),
    trim = new Batch(),
    walls = new WallBatch(furnishBays),
    random = rand(site.spec.seed)
  const h = link.half
  for (const { a, b, len } of link.segments) {
    const pt = (q, u, y = 0) => {
      const [x, z] = localAt(site.street, {
        x: q.x + q.nx * u,
        z: q.z + q.nz * u,
      })
      return [x, q.y - level + y, z]
    }
    const at = (s, u, y = 0) => {
      const p = pt(a, u, y),
        q = pt(b, u, y)
      return p.map((v, i) => v + ((q[i] - v) * s) / len)
    }
    const strip = (l, r, y, col, m = trim) =>
      m.quad(pt(a, l, y), pt(b, l, y), pt(b, r, y), pt(a, r, y), col)
    strip(-h - 1.2, -4.86, 0, 0xb8ae9e, ground)
    strip(4.86, h + 1.2, 0, 0xb8ae9e, ground)
    // Keep the road crown and tyre paths in the same stone material.
    const lanes = [
      -4.86, -3.33, -2.89, -1.3, -0.86, 0, 0.86, 1.3, 2.89, 3.33, 4.86,
    ]
    for (let i = 1; i < lanes.length; i++)
      strip(
        lanes[i - 1],
        lanes[i],
        0,
        [2, 4, 7, 9].includes(i) ? 0x777b82 : 0x82858b,
        ground,
      )
    if (len > 56) {
      // A ladder crossing and short red curbs at the end of the block.
      const tile = (s, t, u, v, col) =>
        trim.quad(
          at(s, u, 0.026),
          at(t, u, 0.026),
          at(t, v, 0.026),
          at(s, v, 0.026),
          col,
        )
      for (let i = -5; i <= 5; i++)
        tile(len - 6, len - 3.15, i * 0.84 - 0.22, i * 0.84 + 0.22, 0xd9d8cc)
      for (const side of [-1, 1]) {
        tile(len - 8.25, len, 4.86 * side, 5.12 * side, 0xb34838)
        tile(len - 7.51, len - 7.24, 0.22 * side, 4.39 * side, 0xd9d8cc)
      }
    }
    for (const side of [-1, 1]) {
      const u = side * 4.86
      strip(u, u + side * 0.25, 0.018, 0xe9decd)
      strip(side * 0.08, side * 0.15, 0.014, 0xf2be49)
      strip(side * 4.44, side * 4.52, 0.013, 0xece4ce)
      trim.quad(
        pt(a, (h + 1.2) * side),
        pt(b, (h + 1.2) * side),
        pt(b, (h + 1.2) * side, -10),
        pt(a, (h + 1.2) * side, -10),
        0x977b60,
      )
      for (let d = 1; d < len - 0.12; d += low ? 3.6 : 1.8)
        trim.quad(
          at(d, u, 0.011),
          at(d + 0.022, u, 0.011),
          at(d + 0.022, h * side, 0.011),
          at(d, h * side, 0.011),
          0x584b42,
        )
      // A matched pair of mitres bounds every building row. Keep the
      // corners open, and leave the mapped blocks by the entrance alone.
      if (a.s < 85 || len < 21) continue
      const n = Math.ceil((len - 9) / 21)
      const colors = [
        0xd6bda2, 0xe8dbba, 0x9b7765, 0xbcc4b5, 0xe4d8c3, 0xb79373,
      ]
      for (let i = 0; i < n; i++) {
        const start = 5 + ((len - 10) * i) / n,
          end = 5 + ((len - 10) * (i + 1)) / n - 0.46
        const atStreet = (s, u, y) => at(s, side * u, y)
        const floors = 1 + Math.floor(random() * 3),
          height = floors * 3.48 + 0.44
        const finish = {
          family: random() > 0.5 ? 'sash' : 'court',
          wall: colors[Math.floor(random() * colors.length)],
          seed: Math.floor(random() * 13000),
        }
        const front = h + 1.35 + random() * 1.4,
          back = front + 12
        const footprint = [
          [start, front],
          [end, front],
          [end, back],
          [start, back],
        ]
        for (let k = 0; k < 4; k++) {
          const p = footprint[k],
            q = footprint[(k + 1) % 4]
          const line = (y, offset, col) =>
            trim.quad(
              atStreet(...p, y),
              atStreet(...q, y),
              atStreet(...q, y + offset),
              atStreet(...p, y + offset),
              col,
            )
          walls.wall(
            atStreet(...p, 0),
            atStreet(...p, height),
            atStreet(...q, height),
            atStreet(...q, 0),
            finish,
            Math.max(2, Math.round((k % 2 ? 12 : end - start) / 3.82)),
            floors,
            k,
          )
          line(-8, 8, 0x756456)
          line(height, 0.26, 0xeadfc7)
        }
        trim.quad(
          ...footprint.map((p) => atStreet(...p, height + 0.22)),
          0x686965,
        )
        if ((i + side) % 3 === 0 && a.s > 100) {
          // Projecting blade signs clear even tall pedestrians.
          const p = (d, y, k = 0) => atStreet(start + 1.2 + k, h + d, y)
          trim.pole(p(front - h, 3.8), p(-1.4, 3.8), 0.043, 0.043, 0x353332, 5)
          for (const k of [-1.21, -0.56])
            trim.pole(p(k, 3.8), p(k, 3.49), 0.022, 0.022, 0x514128, 4)
          trim.quad(
            p(-1.39, 2.51),
            p(-1.39, 3.56),
            p(-0.38, 3.56),
            p(-0.38, 2.51),
            0xeadfc5,
          )
          const col = [0xa35134, 0x2a6057, 0x375170][i % 3]
          for (const k of [-0.018, 0.018]) {
            trim.quad(
              p(-1.34, 2.56, k),
              p(-1.34, 3.51, k),
              p(-0.43, 3.51, k),
              p(-0.43, 2.56, k),
              col,
            )
            trim.tri(
              p(-1.22, 2.76, k * 2),
              p(-0.91, 3.31, k * 2),
              p(-0.62, 2.76, k * 2),
              0xfbe4b5,
            )
          }
        }
        if (random() > 0.34) {
          const awning = [0x295753, 0x98543a, 0xa9894d, 0x39526a][i % 4]
          trim.quad(
            atStreet(start, front, 3.2),
            atStreet(end, front, 3.2),
            atStreet(end, h, 2.88),
            atStreet(start, h, 2.88),
            awning,
          )
          trim.quad(
            atStreet(start, h, 2.88),
            atStreet(end, h, 2.88),
            atStreet(end, h, 2.66),
            atStreet(start, h, 2.66),
            awning,
          )
        }
      }
    }
  }
  const uv = []
  for (let i = 0; i < ground.p.length; i += 3)
    uv.push(ground.p[i] / 4, ground.p[i + 2] / 4)
  const stone = milled('stone', 1, 1, 0xfff5e4, 0.84)
  stone.vertexColors = true
  const floor = ground.mesh(street, stone, false)
  floor.geometry.setAttribute('uv', new Float32BufferAttribute(uv, 2))
  walls.mesh(street, buildings)
  dressEdges(street, site, trim, low)
  trim.mesh(street)
}
