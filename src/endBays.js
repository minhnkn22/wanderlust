// Cap the work on large halls and office blocks. The footprint can face
// either direction, so profile both short ends as well as the main frontage.
export function endBays(box, w, d, top, hall, detail) {
  if (w < 5 || d < 4) return
  const eave = top - 0.23
  const bays = Math.min(9, Math.max(2, Math.round(d / (hall ? 6.4 : 3.7))))
  const pitch = d / bays
  for (const side of [-1, 1]) {
    const u = (side * w) / 2
    if (hall) {
      box(u, eave, 0, 0.47, 0.26, d + 0.6, 0x4c5558)
      box(u, top - 1.1, 0, 0.2, 0.84, d * 0.83, 0x425766)
      box(u, 0, 0, 0.21, 0.97, d + 0.05, 0x807b70)
    }
    if (!detail) continue
    for (let i = 1; i < bays; i++) {
      const v = i * pitch - d * 0.5
      box(
        u + 0.11 * side,
        top * 0.5,
        v,
        hall ? 0.2 : 0.31,
        top,
        0.22,
        hall ? 0xb2aea3 : 0x807a71,
      )
    }
    if (hall) {
      for (const dir of [-1, 1]) {
        const pipe = dir * (d * 0.5 - 0.38)
        box(
          u + 0.19 * side,
          eave * 0.5,
          pipe,
          0.17,
          eave + 0.13,
          0.17,
          0x5a6364,
        )
      }
      box(u + 0.15 * side, 1.11, 0, 0.17, 2.3, 1.31, 0x474b49)
      box(u + 0.32 * side, 2.41, 0, 0.74, 0.12, 1.64, 0x556968)
      box(u + 0.25 * side, 1, 0.39, 0.1, 0.12, 0.18, 0xcfc9af)
    } else {
      box(u + 0.22 * side, 2.9, 0, 0.83, 0.18, d * 0.65, 0x404944)
      box(
        u + 0.17 * side,
        1.16,
        0,
        0.14,
        2.45,
        Math.min(d * 0.53, 3.8),
        0x2e3c40,
      )
      box(u + 0.29 * side, 1.23, 0, 0.1, 2.47, 0.13, 0xa8a49e)
    }
  }
  if (hall && detail) {
    for (let i = 0; i < 3; i++) {
      const u = w * 0.23,
        v = (i - 1) * d * 0.26
      box(u, top + 0.54, v, 1.31, 0.41, 1.28, 0x797a77)
      box(u, top + 0.85, v, 1.15, 0.22, 1.16, 0x3b4246)
      box(u, top + 0.99, v, 1.32, 0.13, 1.3, 0xe2ded1)
    }
  }
}
