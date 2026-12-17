import { tideWall } from './tideWall.js'
import { strandGates } from './strand.js'
import { boardwalk } from './boardwalk.js'
import { waterfrontApproach } from './waterfrontApproach.js'
import { seafront } from './seafront.js'
import { plazaPicnic } from './plazaPicnic.js'
import * as T from 'three'
import { Batch, tau, rand } from './geometry.js'
import { milled } from './textiles.js'
import { localAt } from './boarding.js'
import { waterfronts } from './waterfronts.js'
import { publicWharf } from './publicWharf.js'
import { plazaLetters } from './plazaLetters.js'
import { plazaShade } from './plazaShade.js'
import { plazaTrailer } from './plazaTrailer.js'
import { plazaGarden } from './plazaGarden.js'
import { plazaLamps } from './plazaLamps.js'
import { wharfPeople } from './wharfPeople.js'

// World anchors stay in double precision. Builders work in local metres, even
// for individual paver joints three hundred kilometres into the journey.
function placed(parent, base, target, y = 0) {
  const g = new T.Group()
  const [x, z] = base ? localAt(base, target) : [target.x, target.z]
  g.position.set(x, y, z)
  g.rotation.y = target.angle - (base?.angle || 0)
  parent.add(g)
  return g
}

function esplanade(root, site, low) {
  const {
    street,
    deck,
    alley,
    grade,
    level,
    landing: [half],
    plaza: [left, start, right, end],
  } = site
  const m = new Batch(),
    trim = new Batch(),
    rim = new Batch(),
    r = rand(20951)
  const y = (v) => grade(v) - level
  // Clip the angled head against the edge of the plaza. No overlapping
  // coplanar floors at the join. Both colliders share this intersection.
  const tip = (x) => localAt(street, site.pier(x, 0))
  const endAt = (x) =>
    tip(x)[0] + (end - tip(x)[1]) * Math.tan(deck.angle - street.angle)
  const a = endAt(-half),
    b = endAt(half)
  const front = tip(-half),
    back = tip(half)
  const pt = ([x, z], h = 0) => [x, y(z) + h, z]
  function wall(A, B, rail = false) {
    const p = pt(A),
      q = pt(B)
    const L = Math.hypot(B[0] - A[0], B[1] - A[1])
    const at = (t, h) => p.map((n, i) => n + (q[i] - n) * t + (i === 1 ? h : 0))
    m.quad(p, q, at(1, -9), at(0, -9), 0x998578)
    if (!rail) return
    for (const h of [0.16, 0.45, 0.74, 1.02])
      rim.pole(at(0, h), at(1, h), 0.034, 0.034, 0x3a4242, 6)
    const n = Math.ceil(L / 2.5)
    for (let j = 0; j <= n; j++)
      rim.pole(at(j / n, 0), at(j / n, 1.07), 0.06, 0.06, 0x293439, 6)
  }
  // Retaining wall and railing terminate at the same clear opening as
  // the slope and walking controller, on either side of the pier.
  const spans = []
  const span = (lo, hi) => {
    spans.push([lo, hi])
    wall([lo, end], [hi, end], true)
  }
  function seawall(lo, hi) {
    for (const g of strandGates(site).sort((l, r) => l.x - r.x)) {
      const start = g.x - g.width / 2,
        finish = g.x + g.width / 2
      if (finish <= lo || start >= hi) continue
      if (start > lo) span(lo, start)
      lo = finish
    }
    if (lo < hi) span(lo, hi)
  }
  seawall(left, a)
  seawall(b, right)
  if (site.beach?.mural) tideWall(root, spans, site, low)
  wall([a, end], front, true)
  wall(back, [b, end], true)
  wall(front, tip(-site.spec.width / 2), true)
  wall(tip(site.spec.width / 2), back, true)
  for (const side of [-1, 1]) {
    const e = side < 0 ? left : right,
      u = (side * alley) / 2
    wall([u, 2], [u, 10])
    wall([u, 10], [u, start])
    wall([u, start], [e, start])
    wall([e, start], [e, end], true)
  }
  m.quad(pt([a, end]), pt(front), pt(back), pt([b, end]), 0xf4e6d9)
  function tiles(x1, x2, z1, z2, step, avenue) {
    const nx = Math.ceil((x2 - x1) / step),
      nz = Math.ceil((z2 - z1) / step)
    for (let i = 0; i < nx; i++) {
      const x = x1 + ((x2 - x1) * i) / nx,
        u = x1 + ((x2 - x1) * (i + 1)) / nx
      for (let j = 0; j < nz; j++) {
        const z = z1 + ((z2 - z1) * j) / nz,
          v = z1 + ((z2 - z1) * (j + 1)) / nz
        const band = avenue
          ? Math.abs((x + u) * 0.5) > 4.9
          : j % 8 === 2 || i % 9 === 3
        const tint = new T.Color(
          band ? (avenue ? 0xba8674 : 0xe4cebc) : 0xfff3e2,
        ).multiplyScalar(0.9 + 0.105 * r())
        m.quad(pt([x, z]), pt([x, v]), pt([u, v]), pt([u, z]), tint)
      }
      trim.quad(
        pt([x, z1], 0.003),
        pt([x, z2], 0.003),
        pt([x + 0.017, z2], 0.003),
        pt([x + 0.017, z1], 0.003),
        0x907969,
      )
    }
    for (let j = 0; j < nz; j++) {
      const z = z1 + ((z2 - z1) * j) / nz
      trim.quad(
        pt([x1, z], 0.003),
        pt([x1, z + 0.018], 0.003),
        pt([x2, z + 0.018], 0.003),
        pt([x2, z], 0.003),
        0x947d6b,
      )
    }
  }
  tiles(-alley / 2, alley / 2, 2, 10, 1, true)
  // A full-height return across the entry hides the free edge of the
  // topping slab when viewed from the opposite side of Cypress.
  wall([-alley / 2, 2], [alley / 2, 2])
  // Fill the outside triangle of a turning junction under its rounded curb.
  // Stay beneath the intersecting asphalt and markings.
  const base = street.y - level + 0.008
  const w = alley / 2
  m.quad([-w, base, -10], [-w, base, 2], [w, base, 2], [w, base, -10], 0xcfbaaa)
  m.quad(
    [-w, base, -10],
    [-w, base - 1, -10],
    [-w, base - 1, 2],
    [-w, base, 2],
    0x827164,
  )
  m.quad(
    [w, base, -10],
    [w, base - 1, -10],
    [w, base - 1, 2],
    [w, base, 2],
    0x827164,
  )
  for (let i = -5; i <= 5; i++) {
    const x = i * 1.16
    trim.quad(
      pt([x - 0.49, 2.1], 0.008),
      pt([x - 0.49, 2.46], 0.008),
      pt([x + 0.49, 2.46], 0.008),
      pt([x + 0.49, 2.1], 0.008),
      0xdcb269,
    )
  }
  tiles(-alley / 2, alley / 2, 10, start, 1.1, true)
  tiles(left, right, start, end, low ? 2.7 : 1.55, false)
  // Continuous brass-edged surf inlay and an eight-point compass rose.
  const pointInlay = (a + b) / 2
  const ribbon = (A, B, C, D, col) =>
    trim.quad(pt(A, 0.012), pt(B, 0.012), pt(C, 0.012), pt(D, 0.012), col)
  for (const side of [-1, 1]) {
    for (let i = 0; i < 150; i++) {
      function edge(j, u) {
        const z = start + ((end - start) * j) / 150
        return [
          side * (3.46 + Math.sin(z * 0.29) * 1.17 + u) -
            0.7 * (z - end) * 0.23 +
            pointInlay,
          z,
        ]
      }
      for (const [w, d, c] of [
        [0, 0.14, 0x1f777b],
        [0.14, 0.22, 0x68aead],
        [0.37, 0.42, 0xad7638],
      ])
        ribbon(edge(i, w), edge(i + 1, w), edge(i + 1, d), edge(i, d), c)
    }
  }
  const [cx, cz] = localAt(street, site.pier(0, -23))
  function rose(j, d) {
    return [cx + Math.cos(tau * j) * d, cz + Math.sin(tau * j) * d]
  }
  for (let i = 0; i < 96; i++) {
    const j = i / 96,
      k = (i + 1) / 96
    ribbon(
      rose(j, 2.52),
      rose(k, 2.52),
      rose(k, 2.72),
      rose(j, 2.72),
      i % 3 ? 0x266974 : 0xb67841,
    )
  }
  for (let i = 0; i < 8; i++) {
    const j = i / 8
    for (const t of [-1, 1])
      trim.tri(
        pt(rose(j, 0), 0.014),
        pt(rose(j + t / 16, 0.56), 0.014),
        pt(rose(j, i % 2 ? 1.65 : 2.43), 0.014),
        t === 1 ? 0xc58b50 : 0x195465,
      )
  }
  const pavement = milled('stone', 1, 1, 0xfffcf8, 0.79)
  pavement.vertexColors = true
  pavement.side = T.DoubleSide
  const uv = []
  for (let i = 0; i < m.p.length; i += 3)
    uv.push(m.p[i] / 5, (m.p[i + 2] + m.p[i + 1]) / 5)
  const floor = m.mesh(root, pavement, false)
  floor.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  trim.mesh(root, undefined, false)
  rim.mesh(root)
}

function build(parent, site, low) {
  const root = new T.Group()
  parent.add(root)
  const street = placed(root, null, site.street, site.level)
  const head = placed(street, site.street, site.deck)
  esplanade(street, site, low)
  if (site.link) waterfrontApproach(street, site, low)
  const shops = seafront(root, site)
  const rides =
    site.park &&
    boardwalk(placed(root, null, site.boardwalk, site.level), site.park, low)
  plazaLamps(street, site.lamps, low, (_, z) => site.grade(z) - site.level)
  publicWharf(head, site.spec, low)
  for (const garden of site.gardens)
    plazaGarden(placed(street, site.street, garden), { ...garden, low })
  for (const q of site.shades) plazaShade(placed(head, site.deck, q))
  for (const q of site.vendors) plazaTrailer(placed(head, site.deck, q), q)
  for (const [seed, t] of (site.spec.picnics || []).entries()) {
    const g = new T.Group()
    head.add(g)
    g.position.set(t.x, 0, t.z)
    g.rotation.y = t.angle || 0
    plazaPicnic(g, seed, low)
  }
  const update = plazaLetters(
    placed(head, site.deck, site.letters),
    site.letters,
  )
  const crowd = wharfPeople(head, site, low)
  return { root, update, crowd, shops, rides }
}

export function waterfrontScene(parent) {
  const cache = new Map()
  return (p, time, dt, hour, low, pack, active) => {
    let local
    for (const site of waterfronts) {
      const near =
        Math.abs(p.s - site.s) < 800 &&
        (site.link?.near(p, 500) ||
          !!site.at(p) ||
          p.strand === site.id ||
          Math.hypot(p.x - site.deck.x, p.z - site.deck.z) <
            Math.max(site.spec.length + 120, low ? 505 : 705) ||
          (site.park &&
            Math.hypot(p.x - site.boardwalk.x, p.z - site.boardwalk.z) < 850))
      if (!near) {
        const prev = cache.get(site)
        if (prev) prev.root.visible = false
        continue
      }
      if (!cache.has(site)) cache.set(site, build(parent, site, low))
      const { root, update, crowd, shops, rides } = cache.get(site)
      root.visible = true
      update(hour)
      rides?.(time, active)
      shops(p, time, dt, hour, low)
      local = crowd(p, time, dt, hour, pack) || local
    }
    return local
  }
}
