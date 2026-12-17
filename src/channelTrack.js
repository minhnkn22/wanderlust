// A rail cross section is owned by its highway tile. Cutting through a
// junction or guessing the other side of a missing tile is forbidden.
export function railBuilder(channel, row, ground, available) {
  const heights = new Map()
  function bank(q) {
    if (!heights.has(q.s)) {
      const [x, , z] = row(q.s)(q.x, 0)
      heights.set(q.s, ground(x, z, q.s))
    }
    return heights.get(q.s)
  }
  function section(q) {
    const r = row(q.s)
    let y = bank(q)
    if (q.span) {
      const [a, b] = q.span
      y = Math.max(
        y,
        bank(a) + ((bank(b) - bank(a)) * (q.s - a.s)) / (b.s - a.s),
      )
    }
    const base = r(0, 0)[1]
    return (dx, h) => r(q.x + dx, y - base + h)
  }
  return (m, s, colliders) => {
    const a = channel.track.get(s),
      b = channel.track.get(s + 12)
    if (
      !channel.link(a, b) ||
      !available(s + 6, Math.min(Math.abs(a.x), Math.abs(b.x)))
    )
      return
    const l = section(a),
      r = section(b)
    const point = (t, u, h) => {
      const p = l(u, h),
        q = r(u, h)
      return p.map((x, i) => x + t * (q[i] - x))
    }
    const bridge = !!(a.span || b.span)
    const strip = (u, h, v, k, color) =>
      m.quad(l(u, h), l(v, k), r(v, k), r(u, h), color)
    const width = bridge ? 2 : 1.54
    strip(-width, 0.135, width, 0.135, bridge ? 0x464643 : 0x71685e)
    for (const dir of [-1, 1]) {
      const u = dir * 0.75
      strip(u - 0.06, 0.209, u + 0.06, 0.209, 0xaaa293)
      strip(u - 0.06, 0.21, u - 0.06, 0.137, 0x51362c)
      strip(u + 0.06, 0.21, u + 0.06, 0.137, 0x553e33)
      if (!bridge) strip(dir * width, 0.135, dir * 2.35, -0.59, 0x867d6e)
      else {
        strip(dir * width, 0.135, dir * width, -1.41, 0x493e35)
        strip(dir * width, -1.41, dir * 1.68, -1.41, 0x312e29)
        m.pole(
          l(dir * 1.9, 1.13),
          r(dir * 1.9, 1.13),
          0.045,
          0.045,
          0x585250,
          4,
        )
        for (const t of [0, 0.25, 0.5, 0.75])
          m.pole(
            point(t, dir * 1.9, 0.115),
            point(t, dir * 1.9, 1.13),
            0.038,
            0.038,
            0x5e594d,
            4,
          )
        if (s % 24 === 0) {
          const h = Math.max(2, l(0, 0)[1] - bank(a) + 3)
          m.pole(l(dir * 1.29, -1), l(dir * 1.62, -h), 0.36, 0.48, 0x565045, 5)
          m.pole(l(-dir * 1.29, -1), l(dir * 1.62, -h), 0.12, 0.12, 0x463e33, 4)
        }
      }
    }
    for (let j = 0; j < 16; j++) {
      const t = j / 16,
        v = t + 0.021
      m.quad(
        point(t, -1.23, 0.157),
        point(t, 1.23, 0.157),
        point(v, 1.23, 0.157),
        point(v, -1.23, 0.157),
        0x493930,
      )
    }
    // Use the generated deck endpoints for walking contact too.
    colliders.push({ a: l(0, 0.18), b: r(0, 0.18), width })
  }
}
export function trackFloor({ a, b, width }, x, z) {
  const dx = b[0] - a[0],
    dz = b[2] - a[2]
  const t = Math.min(
    1,
    Math.max(0, ((x - a[0]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz)),
  )
  if ((x - a[0] - dx * t) ** 2 + (z - a[2] - dz * t) ** 2 <= width ** 2)
    return a[1] + (b[1] - a[1]) * t
}
