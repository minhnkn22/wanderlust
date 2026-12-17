import { Batch, rand } from './geometry'
import { sign, paving, concrete } from './world'
import { palmGrove } from './headlands'
import { grove } from './chaparral'
import { turf } from './neighborhood'

export function bluffScenery(group, plan, grade, solids) {
  const { center, height, edge, x, z, top, bz, width } = grade
  const random = rand(plan.seed + 404),
    palms = palmGrove(group, random),
    bushes = grove(group, random)
  const earth = new Batch(),
    concreteWork = new Batch(),
    trim = new Batch()
  const point = (u, v, y = 0) => [u, height(u, v) + y, v]
  const line = (a, b, w, c) => trim.pole(a, b, w, w, c, 6)
  // Stitch the verge to the same cross-section used by tyres and footsteps.
  function row(v) {
    const e = edge(v)
    return [
      e - 13,
      e - 10,
      e - 7,
      e - 4,
      e - 2,
      e,
      x - 6,
      x + 45,
      x + 110,
      x + 205,
      x + 350,
    ].map((u) => point(u, v, -0.066))
  }
  let prev = row(top)
  for (let v = top - 2; v > bz + 29; v -= 2) {
    const next = row(v)
    for (let i = 1; i < next.length; i++) {
      earth.quad(
        prev[i - 1],
        prev[i],
        next[i],
        next[i - 1],
        i <= 5 ? 0xcdbc92 : 0xbabc88,
      )
    }
    prev = next
  }
  paving(earth, group, turf)
  function strip(m, u, v, a, b, y, c) {
    m.quad(
      point(center(u) + a, u, y),
      point(center(v) + a, v, y),
      point(center(v) + b, v, y),
      point(center(u) + b, u, y),
      c,
    )
  }
  for (let v = z - 31, i = 0; v > bz + 37; v -= 2, i++) {
    const t = v - 2,
      w = width * 0.5
    for (const side of [-1, 1]) {
      const a = side * w,
        b = a + side * (side < 0 ? 3.3 : 1.05)
      strip(concreteWork, v, t, a, b, 0.104, 0xe3d9c9)
      strip(trim, v, t, a, a + 0.16 * side, 0.11, 0xf8e7cd)
      trim.quad(
        point(center(v) + a, v, -0.06),
        point(center(t) + a, t, -0.06),
        point(center(t) + a, t, 0.106),
        point(center(v) + a, v, 0.106),
        0xb1a693,
      )
      line(
        point(center(v) + b, v, 0.1),
        point(center(v) + b, v, 1.29),
        0.057,
        0x606469,
      )
      for (const h of [0.45, 0.8, 1.26])
        line(
          point(center(v) + b, v, h),
          point(center(t) + b, t, h),
          h > 1 ? 0.053 : 0.026,
          0x858682,
        )
      const u = center(v) + b
      solids.push([u, v, 0.1, 1.02])
      if (i % 3 === 0)
        line(point(center(v) + a, v, 0.11), point(u, v, 0.11), 0.009, 0x918b83)
      if (i % 6 === 0)
        trim.box(
          center(v) + a,
          height(u, v) + 0.23,
          v,
          0.09,
          0.18,
          0.085,
          0xf9ad38,
        )
      if (side < 0) {
        strip(trim, v, t, -6.72, -6.59, 0.016, 0xfdf6df)
        if (i % 4 === 0) strip(trim, v, t, -5.83, -5.74, 0.016, 0xfdf6df)
        // Low pale concrete divider on the cycle track, with slender steel rails.
        line(
          point(center(v) + a, v, 0.54),
          point(center(t) + a, t, 0.54),
          0.077,
          0xc9c5c0,
        )
        trim.box(
          center(v) + a,
          height(center(v) + a, v) + 0.29,
          v,
          0.13,
          0.55,
          0.14,
          0xe8ddcc,
        )
      } else {
        const j = u + 1.7 + random() * 4
        bushes.at(
          j,
          height(j, v) - 0.12,
          v,
          1.4 + random() * 3,
          0.56 + random() * 0.38,
          4,
        )
        if (i % 4 === 0)
          bushes.at(
            j + 4,
            height(j + 4, v) - 0.14,
            v,
            6 + random() * 5,
            0.6,
            i % 3,
          )
      }
    }
    if (i % 2 === 0)
      trim.box(
        center(v),
        height(center(v), v) + 0.018,
        v,
        0.12,
        0.028,
        0.105,
        0xe6a51c,
      )
  }
  // Return the outside rail around the crest. Keep it behind the full
  // swept width of the turning lanes, including the outer corners.
  const radius = width / 2 + 3.7
  let post
  for (let i = 0; i <= 15; i++) {
    const a = (i * Math.PI) / 30
    const u = center(z - 31) - radius + 22 * (1 - Math.cos(a)),
      v = z - 31 + 41 * Math.sin(a)
    line(point(u, v), point(u, v, 1.2), 0.058, 0x61666a)
    if (post)
      for (const y of [0.4, 0.85, 1.19])
        line(point(...post, y), point(u, v, y), 0.04, 0x747980)
    post = [u, v]
  }
  // Ocean Avenue. Leave each intersecting street and accessible turnout clear.
  for (let v = z + 20; v < top; v += 3) {
    const u = x - 16 - random() * 6
    if (random() < 0.145) palms.palm(u, v, 10 + random() * 9, height(u, v))
    if (random() < 0.3)
      bushes.at(u, height(u, v) - 0.25, v, 5 + random() * 6, 0.69, 2)
    const left = x - 10.3
    bushes.at(left, height(left, v) - 0.1, v, 1.22 + random() * 0.7, 0.82, 4)
    if (v + 3 < top)
      strip(concreteWork, v, v + 3, -9.82, -8.47, 0.044, 0xeae7d6)
  }
  for (let v = z - 50; v > bz + 62; v -= 31) {
    const u = center(v) + width / 2 + 0.62
    const y = height(u, v)
    line([u, y, v], [u, y + 7.65, v], 0.075, 0x606b70)
    line([u, y + 7.65, v], [u - 1.22, y + 8.15, v], 0.068, 0x606b70)
    trim.box(u - 1.46, y + 8.1, v, 0.73, 0.14, 0.32, 0x62696e)
    trim.box(u - 1.46, y + 8, v, 0.66, 0.05, 0.29, 0xfff1c4)
  }
  // Planted setbacks, low fencing and pull-offs along the coastal promenade.
  for (let v = z + 16; v < top - 6; v += 4) {
    const e = x - 23
    trim.box(e, height(e, v) + 0.47, v, 0.116, 0.97, 0.116, 0xbda789)
    for (const h of [0.44, 0.91])
      line(point(e, v, h), point(e, v + 4, h), 0.056, 0x9d876d)
    if (
      v < z + 54 ||
      (v > z + 88 && v < z + 170) ||
      (v > z + 268 && v < z + 336)
    ) {
      const a = x + 12
      if (v % 16 === -9) palms.palm(a, v, 13 + random() * 7, height(a, v))
      bushes.at(a, height(a, v) - 0.1, v, 1.92 + random(), 0.78, 4)
      bushes.at(a + 5, height(a + 5, v) - 0.14, v, 5 + random() * 5, 0.58, 2)
    }
  }
  // A surface change at the bridge ends and recessed drain grates.
  for (let v = z - 34; v > bz + 47; v -= 24) {
    for (const s of [-1, 1]) {
      const a = width * 0.5 * s
      for (let k = 0; k < 8; k++)
        strip(
          trim,
          v - k * 0.095,
          v - k * 0.095 - 0.061,
          a - s * 0.38,
          a - s * 0.06,
          0.013,
          0x383b38,
        )
    }
    for (let k = 0; k < 4; k++)
      trim.box(
        center(v - k * 6),
        height(center(v - k * 6), v - k * 6) + 0.019,
        v - k * 6,
        0.098,
        0.023,
        0.159,
        0xeac17c,
      )
  }
  for (const side of [-1, 1])
    for (let k = 0; k < 11; k++) {
      const u = x + side * (1 + k * 0.62)
      trim.quad(
        point(u, z + 11, 0.017),
        point(u + 0.35, z + 11, 0.017),
        point(u + 0.35, z + 14, 0.017),
        point(u, z + 14, 0.017),
        0xeee9d1,
      )
    }
  const marker = (label, u, v, angle, w) => {
    const y = height(u, v)
    trim.pole([u, y - 0.16, v], [u, y + 3.58, v], 0.072, 0.066, 0x858b88, 9)
    sign(group, label, u, y + 3.34, v, w, 0.82, '#165d50', '#fffeed', angle)
  }
  marker('←  ' + plan.bluff.name, x + 9, z + 31, 0, 5.8)
  marker('↑  ' + plan.bluff.direction, center(bz + 62) + 9.6, bz + 62, 0.2, 4.3)
  if (plan.parking) {
    const {
      start: [x, z],
      end: [u, v],
      width,
    } = plan.parking
    const len = Math.hypot(u - x, v - z)
    for (let j = 11; j < len - 4; j += 22) {
      const a = x + ((u - x) * j) / len + ((v - z) * width) / len,
        b = z + ((v - z) * j) / len - ((u - x) * width) / len,
        y = height(a, b)
      trim.pole([a, y, b], [a, y + 1.16, b], 0.055, 0.052, 0x555c65, 8)
      trim.box(a, y + 1.25, b, 0.24, 0.34, 0.19, 0x36444b)
      trim.box(a, y + 1.31, b + 0.099, 0.165, 0.074, 0.012, 0x99bfab)
      trim.box(a, y + 1.43, b, 0.21, 0.031, 0.16, 0x3b987e)
    }
  }
  paving(concreteWork, group, concrete)
  trim.mesh(group)
  bushes.build()
  palms.build()
}
