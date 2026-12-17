import * as T from 'three'

// Horizontal sections [height, centre X, centre Z, half-width, half-depth].
// The shoulder supports, lumbar area and headrest each have a different
// radius. Upholstery seams follow the surface of those same sections.
export function sportSeat(
  x,
  z,
  { seats, insert, trim, group, item, pipe, stitchAlong, stitch, metal },
) {
  const count = 40
  function loft(material, profile, roundness = 0.61) {
    const splines = [1, 2, 3, 4].map(
      (index) =>
        new T.SplineCurve(profile.map((p) => new T.Vector2(p[0], p[index]))),
    )
    const power = (t) => Math.sign(t) * Math.pow(Math.abs(t), roundness)
    const section = (t, a) => {
      const [{ x: y, y: cx }, { y: cz }, { y: w }, { y: d }] = splines.map(
        (s) => s.getPoint(t),
      )
      return [
        x + cx + w * power(Math.sin(a)),
        y,
        z + cz - d * power(Math.cos(a)),
      ]
    }
    const data = [],
      uv = [],
      indices = [],
      rows = profile.length * 3
    for (let j = 0; j <= rows; j++)
      for (let i = 0; i <= count; i++) {
        const u = i / count,
          v = j / rows
        data.push(...section(v, u * Math.PI * 2 - Math.PI))
        uv.push(u * 2, v)
        if (j && i) {
          const a = j * (count + 1) + i
          indices.push(a - count - 2, a - 1, a, a, a - count - 1, a - count - 2)
        }
      }
    const g = new T.BufferGeometry()
    g.setIndex(indices)
    g.setAttribute('position', new T.Float32BufferAttribute(data, 3))
    g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
    g.computeVertexNormals()
    item(g, material, 0, 0, 0, group)
    return (a, lo = 0.1, hi = 0.9) =>
      Array.from({ length: 10 }, (_, i) => section(lo + ((hi - lo) * i) / 9, a))
  }
  loft(seats, [
    [0.481, 0, -0.076, 0.053, 0.012],
    [0.526, 0, -0.059, 0.231, 0.075],
    [0.657, 0, -0.028, 0.265, 0.086],
    [0.87, 0, 0.009, 0.254, 0.094],
    [1.055, 0, 0.034, 0.274, 0.092],
    [1.138, 0, 0.052, 0.271, 0.091],
    [1.202, 0, 0.065, 0.209, 0.087],
    [1.24, 0, 0.068, 0.137, 0.064],
    [1.249, 0, 0.071, 0.078, 0.002],
  ])
  const panel = loft(
    insert,
    [
      [0.53, 0, -0.137, 0.095, 0.005],
      [0.588, 0, -0.14, 0.173, 0.027],
      [0.692, 0, -0.115, 0.165, 0.036],
      [0.79, 0, -0.095, 0.156, 0.032],
      [0.937, 0, -0.063, 0.149, 0.03],
      [1.071, 0, -0.046, 0.17, 0.033],
      [1.113, 0, -0.033, 0.158, 0.029],
      [1.157, 0, -0.021, 0.091, 0.005],
    ],
    0.42,
  )
  const head = loft(seats, [
    [1.192, 0, 0.055, 0.044, 0.005],
    [1.209, 0, 0.053, 0.115, 0.076],
    [1.254, 0, 0.041, 0.159, 0.102],
    [1.38, 0, 0.054, 0.152, 0.105],
    [1.435, 0, 0.069, 0.127, 0.089],
    [1.461, 0, 0.073, 0.086, 0.054],
    [1.469, 0, 0.073, 0.003, 0.003],
  ])
  for (const d of [-1, 1]) {
    const wing = loft(
      seats,
      [
        [0.518, 0.21 * d, -0.117, 0.029, 0.02],
        [0.595, 0.212 * d, -0.142, 0.068, 0.092],
        [0.714, 0.213 * d, -0.106, 0.069, 0.104],
        [0.897, 0.211 * d, -0.06, 0.065, 0.098],
        [1.043, 0.22 * d, -0.022, 0.067, 0.095],
        [1.12, 0.208 * d, 0.002, 0.063, 0.074],
        [1.182, 0.158 * d, 0.024, 0.054, 0.056],
        [1.205, 0.129 * d, 0.036, 0.023, 0.008],
      ],
      0.72,
    )
    pipe(stitch, 0.0016, ...wing(0.16 * d))
    stitchAlong(...wing(0.245 * d))
    stitchAlong(...wing(0.085 * d))
    pipe(stitch, 0.0015, ...head(1.21 * d, 0.145, 0.78))
    stitchAlong(...head(1.16 * d, 0.15, 0.78))
    stitchAlong(...panel(0.81 * d, 0.12, 0.84))
  }
  // Inset performance badge beneath the head restraint.
  const plaque = (mat, y, offset, w, h, depth, r) => {
    const mesh = item(
      new T.BoxGeometry(w, h, depth),
      mat,
      x + offset,
      y,
      z - 0.028,
      group,
    )
    mesh.rotation.z = r
    mesh.rotation.x = 0.19
  }
  plaque(trim, 1.169, 0, 0.073, 0.018, 0.004, 0)
  for (let j = -3; j <= 3; j++)
    plaque(metal, 1.169, 0.007 * j, 0.002, 0.013, 0.005, 0.43)
}
