import { rowsForCell, cropBand, stations } from './cropRows.js'
export const bedStyle = {
  earth: { band: 0, rgb: [0.33, 0.209, 0.127], height: 0.22, width: 0.83 },
  berry: { band: 1, rgb: [0.175, 0.326, 0.068], height: 0.43, width: 0.84 },
  leaf: { band: 2, rgb: [0.217, 0.39, 0.082], height: 0.49, width: 0.82 },
  globe: { band: 3, rgb: [0.194, 0.36, 0.157], height: 0.81, width: 0.87 },
  vine: { band: 4, rgb: [0.159, 0.302, 0.057], height: 1.65, width: 0.53 },
}

// All row surfaces, irrigation hardware, posts and trellises share a single
// draw per cultivated cell. Coordinates are relative to its survey origin.
export function cropBeds(data, i, j, ground, safe, treeAt) {
  const X = i * data.size,
    Z = j * data.size
  const positions = [],
    tints = [],
    indices = [],
    uv = []
  const height = (x, z) => ground(X + x, Z + z)
  const inset = (v) => Math.min(data.size - 0.002, Math.max(0.002, v))
  const add = (x, y, z, rgb, b, u = 0, v = 0.125) => {
    positions.push(x, y, z)
    tints.push(rgb[0] * b, rgb[1] * b, rgb[2] * b)
    uv.push(u, v)
  }
  const join = (a, b) => {
    indices.push(a, a + 1, b, b, a + 1, b + 1)
  }
  const wood = [0.33, 0.25, 0.17],
    steel = [0.49, 0.54, 0.54],
    hose = [0.053, 0.047, 0.043]
  rowsForCell(data, i, j, (p, line, lo, hi, cross) => {
    const { c, s, plan } = p
    const origin = X * c + Z * s
    const bed = cropBand(plan, line)
    const vine = bed === 'vine',
      tree = bed === 'tree',
      globe = bed === 'globe'
    const style = bedStyle[bed]
    const supply = !vine && !tree && !plan.fallow && line % 8 === 0
    const pipeOffset = 0.96
    const step = tree ? 5.3 : vine ? 5.8 : 8
    const light =
      p.light *
      (0.92 + 0.08 * Math.cos(line * 2.71)) *
      (0.98 + 0.14 * Math.sin(Math.floor((line + plan.offset) / 5) * 1.13))
    let last = -1
    stations(lo, hi, origin, step, (t, k) => {
      if (tree && k === null) return
      const x = inset(t * c - cross * s),
        z = inset(t * s + cross * c),
        y = height(x, z)
      if (y < 0.08 || !safe(X + x, Z + z)) {
        last = -1
        return
      }
      const px = inset(x - s * pipeOffset),
        pz = inset(z + c * pipeOffset)
      const pipeY = supply ? height(px, pz) : y
      if (supply && (pipeY < 0.08 || !safe(X + px, Z + pz))) {
        last = -1
        return
      }
      const stem = (w, b, h, col, along = false) => {
        const base = positions.length / 3
        const dx = (along ? c : -s) * w,
          dz = (along ? s : c) * w
        for (const sign of [-1, 1]) {
          const a = inset((supply ? px : x) + sign * dx),
            d = inset((supply ? pz : z) + sign * dz)
          add(a, pipeY + b, d, col, 0.47)
          add(a, pipeY + h, d, col, 1.08)
        }
        join(base, base + 2)
      }
      if (tree) {
        treeAt(
          X + x,
          y - 0.38,
          Z + z,
          p.light * 0.91,
          plan.seed ^ Math.imul(line, 19543) ^ Math.imul(k, 252533),
        )
        stem(0.116, -0.06, 1.61, wood)
        stem(0.09, -0.06, 1.61, wood, true)
        return
      }
      const { rgb, width, band } = style
      const h =
        style.height *
        (0.89 +
          0.16 * p.green +
          0.11 * Math.cos((origin + t) * 0.41 + line * 2.1))
      const index = positions.length / 3
      const repeat = (t + (origin % 4)) / 4 + (line % 13) * 0.31
      const vertex = (off, high, v, b, strip = band) => {
        const a = inset(x - s * width * off),
          d = inset(z + c * width * off)
        add(a, high, d, rgb, b * light, repeat, 1 - (strip + v) / 8)
      }
      const skirt = vine ? 0.52 : -0.063
      const crest = vine ? 0.46 : bed === 'earth' ? 0.46 : 0.61
      const shade = vine ? 0.33 : bed === 'berry' ? 0.39 : 0.57
      vertex(
        -1,
        height(inset(x + s * width), inset(z - c * width)) + skirt,
        0.047,
        shade,
      )
      vertex(-crest, y + h, 0.22, 1.42)
      vertex(crest, y + h * 0.97, 0.78, 1.27)
      vertex(
        1,
        height(inset(x - s * width), inset(z + c * width)) + skirt,
        0.953,
        shade,
      )
      if (vine || globe) {
        vertex(-0.22, y + h * 0.76, 0.91, 0.79, 5)
        vertex(0.17, y + h + (vine ? 0.38 : 0.39), 0.018, 1.39, 5)
      }
      if (vine) {
        add(x, y + 0.41, z, hose, 0.45)
        add(x, y + 0.44, z, hose, 1.42)
      }
      const pipeIndex = globe ? 6 : 4
      if (supply) {
        // Shallow folded surface keeps the narrow aluminum line legible at speed.
        add(
          inset(px + s * 0.06),
          pipeY + 0.055,
          inset(pz - c * 0.06),
          steel,
          0.37,
        )
        add(px, pipeY + 0.143, pz, steel, 1.38)
        add(
          inset(px - s * 0.06),
          pipeY + 0.055,
          inset(pz + c * 0.06),
          steel,
          0.49,
        )
      }
      if (last !== -1) {
        if (supply) {
          join(last + pipeIndex, index + pipeIndex)
          join(last + pipeIndex + 1, index + pipeIndex + 1)
        }
        for (let q = 0; q < 3; q++) join(last + q, index + q)
        if (vine || globe) join(last + 4, index + 4)
        if (vine) join(last + 6, index + 6)
      }
      // Close the exposed cross-section at a parcel headland. Duplicate
      // vertices to avoid rounding the top edge into the end face.
      if (k === null) {
        const cap = positions.length / 3
        for (let a = 0; a < 4; a++) {
          const j = (index + a) * 3
          const tint = vine ? rgb : [0.21, 0.116, 0.061]
          add(
            positions[j],
            positions[j + 1],
            positions[j + 2],
            tint,
            a === 1 || a === 2 ? 0.93 : 0.31,
            [0, 0.11, 0.23, 0.34][a],
            1 - ((vine ? 4 : 0) + (a === 1 || a === 2 ? 0.14 : 0.79)) / 8,
          )
        }
        indices.push(cap, cap + 1, cap + 2, cap, cap + 2, cap + 3)
      }
      last = index
      if (k === null) return
      if (vine) {
        stem(0.055, -0.14, 2.01, wood)
        stem(0.049, -0.14, 2.01, wood, true)
        stem(0.41, 1.76, 1.81, steel)
        // Short grape trunks meet the suspended canopy and irrigation tape.
        stem(0.082, -0.1, 0.69, hose, true)
      } else if (supply && k % 2 === 0) {
        const top = globe ? 1.36 : 1.08
        stem(0.032, -0.05, top, steel)
        stem(0.032, -0.05, top, steel, true)
        stem(0.14, top - 0.08, top, wood, true)
        stem(0.12, top, top + 0.039, steel)
      }
    })
  })
  return { positions, indices, uv, tints }
}
