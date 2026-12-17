import { surfaces } from './surfaces'
import { grove } from './chaparral'
import { wetland } from './wetland'
import { ridge } from './highland'
import * as T from 'three'
import { Batch, rand } from './geometry'
import { branches } from './foliage'
import { walker } from './walker'
import { sign } from './world'
import { excursions, promenade } from './stops'
import { localAt } from './boarding'

function lodges(group, spot, anchor) {
  const { roofs, surface } = spot
  if (!roofs) return
  const body = new Batch(),
    trees = branches(group, true),
    r = rand(spot.s)
  for (const [height, ring] of roofs) {
    const pts = ring.map(([u, v]) => {
      const [x, z] = localAt(anchor, { x: surface.x + u, z: surface.z + v })
      return new T.Vector2(x, z)
    })
    const center = pts
      .reduce((a, b) => a.add(b), new T.Vector2())
      .multiplyScalar(1 / pts.length)
    if (center.x < -82 || center.x > -25) continue
    const h = Math.min(7, height * 0.79),
      wall = r() < 0.5 ? 0xa57551 : 0xe2c392
    for (const [i, p] of pts.entries()) {
      const q = pts[(i + 1) % pts.length],
        l = p.distanceTo(q)
      const angle = Math.atan2(p.y - q.y, q.x - p.x)
      if (l < 0.04) continue
      const strip = (y, t, w, d, col) =>
        body.box((p.x + q.x) * 0.5, y, (p.y + q.y) * 0.5, w, t, d, col, angle)
      strip((h - 1.8) * 0.5, h + 1.8, l, 0.22, wall)
      strip(h - 0.22, 0.22, l + 0.22, 0.42, 0x493932)
      strip(h + 0.04, 0.23, l + 0.72, 0.79, 0x644234)
      if (l > 3.7) {
        strip(3.04, 0.125, l - 0.61, 0.78, 0x503526)
        strip(3.12, 0.057, l - 0.54, 0.82, 0xc0845b)
        for (let k = 0; k < 3; k++)
          strip(2.52 + k * 0.13, 0.046, l - 0.91, 0.286, 0xa77b5b)
        strip(1.92, 1.85, l - 0.94, 0.25, 0x35444a)
        strip(0.97, 0.1, l - 0.82, 0.31, 0xf5dba5)
        for (let j = 0, n = Math.ceil(l / 2); j <= n; j++) {
          const a = p.clone().lerp(q, 0.5 + ((j / n - 0.5) * (l - 0.94)) / l)
          body.box(a.x, 1.94, a.y, 0.134, 1.99, 0.31, wall, angle)
        }
      }
    }
    for (const face of T.ShapeUtils.triangulateShape(pts, [])) {
      const xyz = face.map((i) => [pts[i].x, h + 0.14, pts[i].y])
      body.tri(...xyz, 0x734b38)
    }
  }
  for (let i = 0; i < 100; i++) {
    const x = i < 50 ? -22 - r() * 6 : -69 - r() * 19,
      z = (r() - 0.5) * 228
    if (Math.abs(z) < 13 || (spot.bluff && Math.abs(z - spot.bluff.z) < 4.3))
      continue
    trees.at(x, -0.52, z, 4.4 + r() * 9, 1.38)
  }
  body.mesh(group)
  trees.build()
}
export function lookouts(group, start, along) {
  for (const spot of excursions) {
    if (spot.s < start || spot.s >= start + 288) continue
    const anchor = along(spot.s)
    const g = new T.Group(),
      m = new Batch(),
      r = rand(spot.s),
      trees = branches(g)
    g.position.set(anchor.x, ridge.height(spot.s), anchor.z)
    g.rotation.y = anchor.angle
    group.add(g)
    lodges(g, spot, anchor)
    const water = spot.wetland && wetland(g, spot.wetland, spot.s, trees)
    const finishes = surfaces()
    const { cedar, concrete } = finishes
    // Recessed stopping bay, boardwalk, timber seat and low lookout rail.
    for (let k = 0; k < 7; k++) {
      concrete.box(
        -9.25,
        -0.104,
        (k - 3) * 4,
        6.46,
        0.14,
        3.987,
        k % 3 === 0 ? 0x888278 : 0x8e897f,
      )
    }
    for (const side of [-1, 1]) {
      m.tri(
        [-6, -0.034, side * 23],
        [-6, -0.034, side * 14],
        [-12.48, -0.034, side * 14],
        0x605c55,
      )
      for (let i = 0; i < 3; i++)
        m.box(
          -9.6,
          -0.018,
          side * (3.2 + i * 4.68),
          4.82,
          0.011,
          0.104,
          0xede0bb,
        )
      concrete.box(-10.93, 0.032, side * 3.84, 0.23, 0.146, 1.8, 0xdfd9c6)
    }
    for (let i = 0; i < 104; i++) {
      cedar.box(
        -15.18,
        -0.056,
        (i - 51.5) * 0.181,
        5.46,
        0.1,
        0.17,
        i % 3 ? 0xe1d1bc : 0xd0b99d,
      )
      // Countersunk fixings near the outer bearers.
      for (const x of [-17.67, -12.71]) {
        m.box(x, 0.0002, (i - 51.5) * 0.181, 0.024, 0.012, 0.022, 0x4b443d)
      }
    }
    for (let k = -5; k <= 5; k++)
      if (!spot.trail || k) {
        cedar.box(-17.47, 0.485, k * 1.81, 0.16, 1.22, 0.14, 0xb69c82)
        m.box(-17.47, 0.062, k * 1.81, 0.202, 0.134, 0.186, 0x423f3e)
        m.box(-17.47, 1.107, k * 1.81, 0.184, 0.026, 0.16, 0x64584b)
      }
    for (let k = 0; k < 4; k++)
      for (const side of spot.trail ? [-1, 1] : [0])
        m.box(
          -17.47,
          0.25 + k * 0.258,
          side * 5.45,
          0.11,
          k === 3 ? 0.106 : 0.028,
          spot.trail ? 7.3 : 18.2,
          0x674834,
        )
    function bench(x, z) {
      for (const d of [-1, 1]) {
        m.box(x, 0.18, z + d * 0.83, 0.52, 0.49, 0.112, 0x3e392c)
        m.box(x + 0.29, 0.55, z + d * 0.83, 0.082, 0.98, 0.103, 0x44312a)
      }
      for (let i = 0; i < 5; i++) {
        m.box(x - 0.26 + i * 0.112, 0.427, z, 0.1, 0.075, 2.32, 0xb6783f)
        m.box(x + 0.306, 0.563 + i * 0.107, z, 0.085, 0.097, 2.32, 0xa86a33)
      }
    }
    bench(-15.6, 4.8)
    if (spot.bluff) {
      const { end, z } = spot.bluff
      for (const [i, [a, b, c, d]] of promenade(spot).entries()) {
        const count = Math.ceil((i === 1 ? b - a : d - c) / 0.202)
        const size = (i === 1 ? b - a : d - c) / count
        for (let k = 0; k < count; k++)
          m.box(
            i === 1 ? a + size * (k + 0.5) : (a + b) / 2,
            -0.066 - i * 0.005,
            i === 1 ? (c + d) / 2 : c + size * (k + 0.5),
            i === 1 ? size - 0.007 : b - a,
            0.125,
            i === 1 ? d - c : size - 0.007,
            k % 3 ? 0xaa8052 : 0xbb956c,
          )
      }
      function rail(x, y, u, v) {
        const n = Math.ceil(Math.hypot(u - x, v - y) / 2.6)
        for (let j = 0; j <= n; j++) {
          const a = x + ((u - x) * j) / n,
            b = y + ((v - y) * j) / n
          m.box(a, 0.42, b, 0.142, 1.35, 0.142, 0x624636)
          if (a < -74) m.box(a, -6, b, 0.21, 12, 0.21, 0x473832)
          m.box(a, 1.103, b, 0.162, 0.048, 0.162, 0xb88c61)
        }
        for (const h of [0.26, 0.57, 0.82, 1.02])
          m.box(
            (x + u) / 2,
            h,
            (y + v) / 2,
            Math.abs(u - x) || 0.092,
            h > 1 ? 0.091 : 0.022,
            Math.abs(y - v) || 0.092,
            0x79513a,
          )
      }
      rail(-17, 9, -17, z - 1.5)
      rail(-14, 9, -14, z + 1.5)
      for (const d of [-1, 1]) {
        rail(end + 6, z + d * 1.5, d > 0 ? -14 : -17, z + d * 1.5)
        rail(end, z + d * 4, end + 6, z + d * 4)
        rail(end + 6, z + d * 4, end + 6, z + d * 1.5)
      }
      rail(end, z - 4, end, z + 4)
      bench(end + 2.53, z)
      m.box(-17, 0.6, 9.1, 0.12, 1.7, 0.12, 0x5b4437)
      sign(
        g,
        spot.wetland ? 'LAGOON WALK  ↑' : 'BLUFF WALK  ↑',
        -16.91,
        1.38,
        9.1,
        2.1,
        0.42,
        '#324832',
        '#fff1ce',
        Math.PI / 2,
      )
      for (let i = 0; i < (spot.wetland ? 0 : 108); i++) {
        const x = -21 - r() * 54,
          b = z + (i % 2 ? 1 : -1) * (2.1 + r() * 2)
        trees.at(x, -0.16, b, 0.46 + r() * 1.13, 1)
        for (let k = 0; k < 5; k++)
          m.box(
            x + r() * 0.57,
            0.38 + r() * 0.29,
            b + r() * 0.48,
            0.082,
            0.067,
            0.092,
            i % 3 ? 0xffb735 : 0xe38378,
          )
      }
    }
    for (const d of [-1, 1]) {
      m.box(-15.95, 0.98, -7.2 + d * 0.95, 0.155, 2.28, 0.16, 0x573c2c)
    }
    m.box(-15.95, 1.55, -7.2, 0.13, 1.05, 2.43, 0x453328)
    sign(
      g,
      spot.name.toUpperCase(),
      -15.861,
      1.682,
      -7.2,
      2.26,
      0.42,
      '#294735',
      '#fff1cc',
      Math.PI / 2,
    )
    sign(
      g,
      'PACIFIC COAST   /   HIGHWAY 1',
      -15.861,
      1.345,
      -7.2,
      2.24,
      0.22,
      '#e6c996',
      '#3b3726',
      Math.PI / 2,
    )
    for (const d of [-1, 1]) {
      for (const k of [-1, 1])
        m.box(-9.75 + k * 1.25, 1.46, d * 18, 0.112, 3.46, 0.115, 0x66554b)
      // The wooden uprights belong behind both plates. Facing a sheet
      // through the post centres used to cut letters out of every sign.
      m.box(-9.75, 2.916, d * 18.09, 4.81, 0.87, 0.055, 0x594735)
      m.box(-9.75, 2.21, d * 18.09, 2.98, 0.49, 0.055, 0x594735)
      sign(
        g,
        spot.name.split(' · ')[0].toUpperCase(),
        -9.75,
        2.916,
        d * 18.13,
        4.79,
        0.85,
        '#684432',
        '#ffeeda',
        d > 0 ? 0 : Math.PI,
      )
      sign(
        g,
        'SCENIC STOP',
        -9.75,
        2.21,
        d * 18.13,
        2.96,
        0.47,
        '#684432',
        '#ffeeda',
        d > 0 ? 0 : Math.PI,
      )
    }
    // Low wind-shaped groupings keep space between the shrubs and
    // preserve each signed access path. The deck and parking pads stay free.
    const shrub = grove(g, rand(spot.s + 471))
    for (let i = 0; i < 19; i++) {
      const center = r() * 52 - 26,
        depth = 19.5 + r() * 5.9
      for (let j = 0; j < 7; j++) {
        const x = -depth + (r() - 0.5) * 3.1,
          z = center + (r() - 0.5) * 5.6
        if (spot.trail && Math.abs(z) < 3.2) continue
        if (spot.bluff && Math.abs(z - spot.bluff.z) < 3.1) continue
        const h = (0.45 + r() * 0.9) * (Math.abs(z) < 11 ? 0.53 : 1)
        shrub.at(x, -0.24, z, h, 0.55 + r() * 0.37, r() < 0.45 ? 5 : 4)
      }
    }
    shrub.build()
    finishes.build(g)
    trees.build()
    m.mesh(g)
    const host = walker(0xffdec4, 0xb6532b, false, spot.s % 4, spot.guide)
    host.root.position.set(-14.4, 0, -3.4)
    g.add(host.root)
    group.userData.host = (p, t) => {
      water?.(t)
      host.root.visible = Math.abs(p.s - spot.s) < 45
      if (!host.root.visible) return
      const [x, z] = localAt(anchor, p)
      const talking = Math.hypot(x + 14.4, z + 3.4) < 4
      const yaw = talking ? Math.atan2(x + 14.4, z + 3.4) : -1.8
      const delta = yaw - host.root.rotation.y
      host.root.rotation.y +=
        0.12 * Math.atan2(Math.sin(delta), Math.cos(delta))
      host.pose(t, 0, 0)
      host.bones.Head.rotation.x += talking ? 0.081 * Math.sin(3.9 * t) : 0
    }
  }
}
