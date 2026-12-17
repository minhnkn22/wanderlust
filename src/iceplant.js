// A single, wrapping 1.8 m patch for the crown and hanging lip of a bank.
// Generate once on first use. Divergent UV scales prevent regular rows where
// one tile bridges several mounds. No bitmap payload or Canvas dependency.
import * as T from 'three'
import { rand, tau } from './geometry.js'
import { scatterLeaves } from './leafLight.js'

let atlas
export function iceplant() {
  if (atlas) return atlas
  const n = 512,
    mask = n - 1,
    rgba = new Uint8Array(n * n * 4),
    r = rand(627453)
  function dab(x, z, angle, reach, width, color) {
    const a = Math.cos(angle),
      b = Math.sin(angle)
    const sx = Math.round(x),
      sy = Math.round(z)
    const wx = Math.ceil(Math.abs(a) * reach + width),
      wy = Math.ceil(Math.abs(b) * reach + width)
    const { 0: red, 1: green, 2: blue } = color
    for (let j = sy - wy; j <= sy + wy; j++)
      for (let i = sx - wx; i <= sx + wx; i++) {
        const u = ((i - x) * a + (j - z) * b) / reach
        const v = ((j - z) * a - (i - x) * b) / width
        if (u * u + v * v > 1) continue
        const p = 4 * ((i & mask) + (j & mask) * n)
        const l = 0.83 + 0.17 * u + 0.13 * (1 - Math.abs(v))
        rgba[p] = Math.min(255, red * l)
        rgba[p + 1] = Math.min(255, green * l)
        rgba[p + 2] = Math.min(255, blue * l)
        rgba[p + 3] = 255
      }
  }
  const colors = [
    [72, 85, 36],
    [78, 99, 47],
    [55, 64, 30],
    [109, 130, 46],
    [144, 119, 57],
    [171, 135, 60],
    [74, 124, 72],
    [57, 97, 56],
  ]
  for (let k = 0; k < 1800; k++) {
    const x = r() * n,
      z = r() * n,
      c = r() * tau
    for (let t = 0; t < 6; t++) {
      const angle = c + t * 2.399
      const radius = 2.5 + r() * 6
      dab(
        x + radius * Math.cos(angle),
        z + radius * Math.sin(angle),
        angle,
        radius,
        1.5 + 2 * r(),
        colors[Math.floor(r() * colors.length)],
      )
    }
  }
  // Pink-to-white ray florets and pollen hearts in scattered swathes.
  const pink = [
    [213, 48, 146],
    [245, 69, 181],
    [255, 151, 212],
    [255, 211, 232],
    [179, 33, 120],
  ]
  for (let k = 0; k < 760; k++) {
    const x = r() * n,
      z = r() * n
    const cloud =
      Math.sin(((x + z) * tau) / n) + Math.sin(((x * 3 - z) * tau) / n)
    if (cloud < -r() * 1.7) continue
    const angle = r() * tau,
      radius = 3 + r() * 8.6
    dab(x + 1, z + 2, angle, radius, radius, [58, 34, 44])
    const tone = Math.floor(r() * pink.length)
    for (let a = 0; a < 14; a++) {
      const f = angle + (a * tau) / 14
      const d = radius * (0.49 + 0.11 * r())
      dab(
        x + d * Math.cos(f),
        z + d * Math.sin(f),
        f,
        d,
        radius * 0.165,
        pink[r() < 0.76 ? tone : Math.floor(r() * pink.length)],
      )
    }
    dab(x, z, angle, radius * 0.27, radius * 0.24, [255, 214, 102])
  }
  const map = new T.DataTexture(rgba, n, n)
  map.colorSpace = T.SRGBColorSpace
  map.generateMipmaps = true
  map.minFilter = T.LinearMipmapLinearFilter
  map.magFilter = T.LinearFilter
  map.wrapS = map.wrapT = T.RepeatWrapping
  map.anisotropy = 4
  map.needsUpdate = true
  atlas = new T.MeshLambertMaterial({
    map,
    side: T.DoubleSide,
    vertexColors: true,
    alphaTest: 0.36,
  })
  atlas.onBeforeCompile = scatterLeaves
  return atlas
}

// A ring of small terraced humps forms a continuous but uneven flowering
// carpet. Ground probes around each rim keep the lower edge below the soil.
export function iceBanks(group, low, floor) {
  const positions = [],
    uv = [],
    colors = [],
    indices = []
  function mound({ x, z, angle, seed, bank }) {
    const r = rand(seed),
      n = low ? 6 : 9
    const height = 0.119 + 0.163 * r()
    const A = bank * (0.75 + 0.35 * r()),
      B = bank * (0.67 + 0.17 * r())
    const heading = angle + 0.22 * (r() - 0.5),
      cs = Math.cos(heading),
      sn = Math.sin(heading)
    const phase = tau * r(),
      c = Math.cos(phase),
      s = Math.sin(phase)
    const bright = 0.7 + 0.42 * r(),
      warm = 0.84 + 0.19 * r()
    const root = positions.length / 3
    function pt(u, v, l, tone) {
      const a = x + u * sn + v * cs,
        b = z + u * cs - v * sn
      positions.push(a, floor(a, b) + l, b)
      uv.push((u * c + v * s) * 0.63 + 0.5, (v * c - u * s) * 0.63 + 0.5)
      const f = tone * bright
      colors.push(f * 1.21, f * warm, f * 1.14)
    }
    pt(0.34 * A * (r() - 0.5), 0.4 * B * (r() - 0.5), height, 1.22)
    const layers = low ? 2 : 3
    for (let j = 1; j <= layers; j++) {
      const rim = j === layers
      const amp = rim ? 1 : low ? 0.68 : j === 1 ? 0.43 : 0.78
      for (let i = 0; i < n; i++) {
        const a = ((i + j * 0.09) * tau) / n
        const f =
          amp * (1 + 0.138 * Math.sin(a * 3 + phase) + 0.169 * (r() - 0.5))
        const l = rim ? -0.029 : height * ((1 - amp ** 2) * 0.92 + 0.29 * r())
        pt(
          A * f * Math.cos(a),
          B * Math.min(1.11, f) * Math.sin(a),
          l,
          rim ? 0.21 : 0.73 + (1 - amp) * 0.56 + 0.17 * r(),
        )
        const q = root + 1 + (j - 1) * n + i,
          u = i === n - 1 ? q - n + 1 : q + 1
        if (j === 1) indices.push(root, q, u)
        else indices.push(q - n, q, u, u, u - n, q - n)
      }
    }
  }
  function build() {
    if (!positions.length) return
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(positions, 3))
    g.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
    g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
    g.setIndex(indices)
    g.computeVertexNormals()
    const flowers = new T.Mesh(g, iceplant())
    flowers.receiveShadow = true
    group.add(flowers)
  }
  return { mound, build }
}
