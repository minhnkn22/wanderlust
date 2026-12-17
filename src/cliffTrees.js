import * as T from 'three'
import { rand, Batch, tau } from './geometry.js'
import { brush, grove } from './chaparral.js'
import { terrainFor } from './cliffGrade.js'
import { iceBanks } from './iceplant.js'
import { cliffTrunks, planVerge, plantingClear } from './cliffRoots.js'

// A crown occupies only the upper, branching part of the cypress plate.
// Bend each spray through the wind and vary the brightness from the trunk
// to the sunlit tips. Keep the slightly domed tops close to a common plane.
function crowns(root) {
  const xyz = [],
    rgb = [],
    uv = [],
    n = [],
    idx = []
  function spray([x, y, z], w, h, a, dir, shade) {
    const c = Math.cos(a),
      s = Math.sin(a),
      b = xyz.length / 3,
      flip = c < 0
    for (let j = 0; j < 3; j++) {
      const t = j * 0.5,
        shift = t * t * h * 0.45
      for (const l of [-1, 1]) {
        const span = ((flip ? -0.13 : 0.13) + l) * w
        const rise = span * 0.17 * (c * dir[0] + s * dir[1])
        const fold = span * t * 0.27
        xyz.push(
          x + c * span - s * fold + shift * dir[0],
          y + h * t + rise * (1.2 - t),
          z + s * span + c * fold + shift * dir[1],
        )
        uv.push((l < 0 !== flip ? 0.009 : 0.991) / 3, (0.454 + 0.54 * t) * 0.5)
        n.push(c * l * 0.68, 0.34 + 0.64 * t, s * l * 0.68)
        const k = (0.46 + t * 0.94) * shade
        rgb.push(k * 0.63, k * 0.74, k * 0.66)
      }
      if (j) {
        const i = b + 2 * j
        idx.push(i - 2, i - 1, i, i, i - 1, i + 1)
      }
    }
  }
  function build() {
    if (!xyz.length) return
    const g = new T.BufferGeometry()
    for (const [key, attr, size] of [
      ['position', xyz, 3],
      ['normal', n, 3],
      ['color', rgb, 3],
      ['uv', uv, 2],
    ])
      g.setAttribute(key, new T.Float32BufferAttribute(attr, size))
    g.setIndex(idx)
    const crown = new T.Mesh(g, brush)
    crown.castShadow = crown.receiveShadow = true
    root.add(crown)
  }
  return { spray, build }
}

function cypress(wood, leaf, { x, y, z, h, r, wind, seed, exposure }, low) {
  const random = rand(seed),
    windYaw = Math.atan2(wind[1], wind[0]) + (random() - 0.5) * 0.52
  const dx = Math.cos(windYaw),
    dz = Math.sin(windYaw),
    dir = [dx, dz]
  const lean = (0.16 + 0.21 * random()) * exposure,
    fork = 0.23 + 0.12 * random(),
    yaw = tau * random()
  const tip = (t, u = 0, v = 0) => [
    x + h * (dx * (lean * t * t + u) - dz * v),
    y + t * h,
    z + h * (dz * (lean * t * t + u) + dx * v),
  ]
  const p = tip(-0.03),
    a = tip(fork * 0.48, (random() - 0.5) * 0.052),
    b = tip(fork, 0.012, random() * 0.045)
  // Uneven flutes sweep from a flared root collar to the first crotches.
  const bark = 0x706257
  const blend = (p, q, t) => p.map((v, i) => v + t * (q[i] - v))
  const count = low ? 8 : 18,
    rings = [
      [p, 1.74],
      [tip(0.028), 1.12],
      [a, 1],
      [b, 0.87],
      [tip(fork + 0.105, 0.025, 0.015), 0.69],
      [tip(fork + 0.21, 0.012, 0.024), 0.39],
    ]
  const ridge = Array.from({ length: count }, (_, i) => {
    const bulge = random()
    const color = [0x695d50, 0x594f44, 0x786e63, 0x67584b, 0x8e7c70, 0x544b43][
      Math.floor(bulge * 6)
    ]
    const section = rings.map(([[x, y, z], k], j) => {
      const w = k * r * (0.79 + bulge * (j === 0 ? 0.69 : 0.35))
      const angle =
        (i * tau) / count + yaw + 0.15 * Math.sin(j) + 0.052 * random()
      return [x + w * Math.cos(angle), y, z + w * Math.sin(angle)]
    })
    return { section, color }
  })
  ridge.forEach(({ section, color }, i) => {
    const next = ridge[(i + 1) % count].section
    for (let j = 1; j < section.length; j++)
      wood.quad(section[j - 1], section[j], next[j], next[j - 1], color)
  })
  // Overlap adjoining limbs slightly so sharp changes in direction seal.
  function branch(start, end, from, to, color, sides = 5) {
    wood.pole(
      blend(start, end, -0.048),
      blend(start, end, 1.055),
      from * r,
      to * r,
      color,
      sides,
    )
  }
  const crest = tip(0.78, 0.015, 0.05)
  branch(rings.at(-1)[0], crest, 0.393, 0.038, bark)
  const shade = 0.89 + random() * 0.32
  leaf.spray(crest, h * 0.243, h * 0.165, yaw, dir, shade)
  const branches = low ? 5 : 8
  for (let j = 0; j < branches; j++) {
    const spin = yaw + j * 2.4
    const reach = 0.26 + 0.18 * random() - 0.21 * (j / (branches - 1)) ** 3
    const u = reach * Math.cos(spin),
      v = reach * Math.sin(spin)
    const top = 0.81 + 0.07 * random() - 0.12 * reach - 0.29 * reach ** 2
    const lift = ((j + random()) / (branches + 1)) * 2.95
    const index = 1 + Math.floor(lift)
    const start = blend(rings[index][0], rings[index + 1][0], lift % 1)
    const base = (start[1] - y) / h
    const knee = tip(base + 0.082 + 0.11 * random(), u * 0.42 - 0.018, v * 0.42)
    const elbow = tip(
      top - 0.093 - random() * 0.085,
      u * 0.89 + 0.044,
      v + 0.036,
    )
    const end = tip(top, u, v)
    const tone = j % 2 ? 0x64594e : bark
    const bend = blend(knee, elbow, 0.48)
    bend[0] += h * (random() - 0.5) * 0.066
    bend[2] += h * (random() - 0.5) * 0.067
    branch(start, knee, 0.54, 0.394, tone)
    if (low) branch(knee, elbow, 0.42, 0.164, tone)
    else {
      branch(knee, bend, 0.432, 0.296, tone)
      branch(bend, elbow, 0.305, 0.189, bark)
    }
    branch(elbow, end, 0.214, 0.047, 0x574739, 4)
    if (!low) {
      const twig = tip(
        top - 0.12,
        u + 0.151 * Math.cos(spin + 1),
        v - 0.164 * Math.sin(spin + 1),
      )
      const joint = blend(bend, twig, 0.65)
      joint[1] -= random() * 0.062 * h
      branch(bend, joint, 0.211, 0.112, 0x514637, 4)
      branch(joint, twig, 0.117, 0.038, 0x483729, 4)
      leaf.spray(twig, h * 0.19, h * 0.158, spin, dir, shade * 0.76)
      leaf.spray(twig, h * 0.16, h * 0.144, spin + 1.26, dir, shade * 0.72)
      if (j < 4) {
        const spur = tip(base + 0.15 + random() * 0.24, u * 1.22, v * 1.2)
        const mid = blend(knee, spur, 0.48)
        mid[2] += (random() - 0.5) * h * 0.101
        branch(knee, mid, 0.201, 0.117, tone, 4)
        branch(mid, spur, 0.121, 0.024, tone, 4)
        leaf.spray(spur, 0.173 * h, 0.124 * h, spin - 0.28, dir, shade * 0.78)
        leaf.spray(spur, 0.165 * h, 0.112 * h, spin + 1.05, dir, shade * 0.74)
      }
    }
    for (let i = 0; i < (low ? 2 : 3); i++)
      leaf.spray(
        end,
        h * (0.194 + 0.082 * random()),
        h * (0.142 + 0.078 * random()),
        spin + (i * Math.PI) / 3,
        dir,
        shade,
      )
  }
}

// The same grass and scrub plates as the Pacific hills. Flower heads sit
// just above a low pocket of succulent leaves, close to the footpath.
function verge({ x, z, angle, seed, flower }, atlas, m, low, floor) {
  const r = rand(seed)
  const width = flower ? 0.34 + 0.12 * r() : 0.49 + r() * 0.33
  const h = flower ? 0.22 + r() * 0.17 : 0.45 + r() ** 2 * 0.83
  const cnt = low ? 2 : flower ? 4 : 3
  for (let i = 0; i < cnt; i++) {
    const offset = (i - (cnt - 1) * 0.5) * width
    const u = x + Math.sin(angle) * offset,
      v = z + Math.cos(angle) * offset
    const y = floor(u, v)
    const s = h * (1 - 0.107 * i)
    atlas.at(
      u,
      y - 0.19 * s,
      v,
      s,
      (flower ? 1.55 : 1.01) + 0.35 * r(),
      flower || r() < 0.39 ? 5 : 4,
    )
    if (!flower) continue
    atlas.at(u, y - 0.21 * s, v, s * 1.18, 1.25, 4)
    const yellow = seed % 7 === 0
    for (let k = 0; k < (low ? 2 : 4); k++) {
      const a = tau * r(),
        size = 0.028 + r() * 0.04
      const xx = u + Math.cos(a) * s * 0.49,
        zz = v + Math.sin(a) * s * 0.49
      const level = y + s * (0.59 + 0.23 * r())
      const bloom = yellow ? 0xffbd38 : r() > 0.4 ? 0xf652a2 : 0xb70e56
      const at = (ang, amp, lift) => [
        xx + size * amp * Math.cos(ang),
        level + lift * size,
        zz + size * amp * Math.sin(ang),
      ]
      const heart = at(a, 0, 0)
      const petals = low ? 3 : 5
      for (let j = 0; j < petals; j++) {
        const f = a + (j * tau) / petals
        m.tri(heart, at(f, 1, 0.27), at(f + tau / petals, 1, 0.37), bloom)
      }
      if (!low)
        m.tri(at(0, 0.48, 0.22), at(2, 0.48, 0.22), at(4, 0.48, 0.22), 0xffd479)
    }
  }
}

export function cliffTrees(root, site, low) {
  const pieces = []
  const floor = terrainFor(site),
    clear = plantingClear(site)
  function tiles(data, size, range, draw) {
    const cells = new Map()
    for (const o of data) {
      const k = Math.floor(o.x / size) + ':' + Math.floor(o.z / size)
      if (!cells.has(k)) cells.set(k, [])
      cells.get(k).push(o)
    }
    for (const cell of cells.values()) {
      const group = new T.Group()
      root.add(group)
      draw(group, cell)
      const x = cell.reduce((a, p) => a + p.x, 0) / cell.length,
        z = cell.reduce((a, p) => a + p.z, 0) / cell.length
      const far =
        range + Math.max(...cell.map((p) => Math.hypot(x - p.x, z - p.z)))
      pieces.push({ group, x, z, limit: far * far })
    }
  }
  tiles(
    cliffTrunks(site).map((t) => ({ ...t, y: floor(t.x, t.z) })),
    224,
    low ? 397 : 632,
    (group, trees) => {
      const wood = new Batch(),
        leaf = crowns(group),
        back = grove(group, rand(7673))
      for (const p of trees) {
        // Small drifts of coarse meadow growing through the exposed roots.
        // Keep the inner ring thin to leave the flared bark visible.
        const under = rand(p.seed ^ 7719)
        const shoots = p.oak ? 0 : low ? 3 : p.dist < 95 ? 16 : 6
        for (let i = 0; i < shoots; i++) {
          const a = under() * tau,
            radius = 0.44 + under() ** 2 * 3.97
          const x = p.x + radius * Math.cos(a),
            z = p.z + radius * Math.sin(a)
          // Only repeat distance queries where an offset could cross the buffer.
          if (
            (p.dist < 9.9 + radius && site.roadAt(x, z).dist < 9.9) ||
            !clear(x, z) ||
            (p.shore < 1.9 + radius && site.shore(x, z) < 1.9)
          )
            continue
          const scrub = i % 4 === 1
          const h = scrub ? 0.43 + under() * 0.87 : 0.215 + under() * 0.39
          back.at(
            x,
            floor(x, z) - 0.2 * h,
            z,
            h,
            1.1 + under() * 0.45,
            scrub ? 4 : 5,
          )
        }
        if (!p.oak && p.dist < (low ? 24 : 36)) cypress(wood, leaf, p, low)
        else if (!p.oak && !low && p.dist < 56) cypress(wood, leaf, p, true)
        else {
          const r = rand(p.seed)
          back.stand(p.x, p.y, p.z, {
            form: p.oak ? 'oak' : 'cypress',
            height: p.h,
            seed: r(),
            wind: p.wind,
            yaw: tau * r(),
            detail: false,
          })
        }
      }
      wood.mesh(group)
      leaf.build()
      back.build()
    },
  )
  tiles(planVerge(site), 109, low ? 95 : 154, (group, patches) => {
    const heads = new Batch(),
      atlas = grove(group, rand(7492))
    const banks = iceBanks(group, low, floor)
    for (const p of patches) {
      if (p.bank) {
        banks.mound(p)
        // Small tufts lean over the mat edge and interrupt the silhouette.
        if (!low) {
          const r = rand(p.seed ^ 9116)
          for (let i = 0; i < 4; i++) {
            const a = tau * r(),
              rad = p.bank * (0.6 + r() * 0.35)
            const x = p.x + Math.cos(a) * rad,
              z = p.z + Math.sin(a) * rad
            const s = 0.22 + r() ** 2 * 0.33
            atlas.at(x, floor(x, z) - s * 0.16, z, s, 1.3, r() < 0.26 ? 4 : 5)
          }
        }
      } else if (!low || p.main || p.seed % 2 === 0)
        verge(p, atlas, heads, low, floor)
    }
    banks.build()
    heads.mesh(group, undefined, false)
    atlas.build()
  })
  return (x, z) => {
    for (const a of pieces)
      a.group.visible = (x - a.x) ** 2 + (z - a.z) ** 2 < a.limit
  }
}
