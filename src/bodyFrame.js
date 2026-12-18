// Measurements in metres from art/frames.py. A pattern supplies ease and
// fold detail. Silhouette, arm spacing and forward projection belong to the body.
import profiles from './data/frames.json' with { type: 'json' }
import figure from './data/figure.json' with { type: 'json' }
import { measured } from './measured.js'
// Half width, front and back depth of the measured hips and seat in pattern
// space. A jacket skirt has to clear them, including the nearby rows that a
// stride or a seat brings forward.
function seat(y) {
  const rows = figure.hips,
    i = Math.round((y - rows[0][0]) / 0.02),
    out = [0, 0, 0]
  for (let j = i - 2; j <= i + 2; j++) {
    const r = rows[Math.max(0, Math.min(rows.length - 1, j))]
    for (let k = 0; k < 3; k++) out[k] = Math.max(out[k], r[k + 1])
  }
  return out
}
const peak = Math.max(...figure.hips.map((r) => r[3]))
const mix = (a, b, t) => a + (b - a) * t
const smooth = (x, a, b) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)))
  return t * t * (3 - 2 * t)
}
export function bodyFrame(gender, fit) {
  const m = gender === 2 ? 1 : gender === 1 ? 0 : 0.5
  const rows = profiles.female.map(([y, w, d], i) => {
    const [, mw, md] = profiles.male[i]
    const taper = smooth(y, 1.06, 1.27)
    // Shift the top of the armscye toward the sleeve seam.
    return [y, mix(w, mw, m) + 0.006 * m * (1 - taper), mix(d, md, m)]
  })
  rows.push(
    [1.298, 0.126 + 0.041 * m, 0.067],
    [1.32, 0.089 + 0.041 * m, 0.056],
    [1.343, 0.048 + 0.006 * m, 0.043],
  )
  const shoulder = (0.125 + 0.019 * m) * fit.w
  function section(y) {
    let j = 1
    while (j < rows.length - 1 && rows[j][0] < y) j++
    const a = rows[j - 1],
      b = rows[j]
    const t = Math.max(0, Math.min(1, (y - a[0]) / (b[0] - a[0])))
    const size = mix(
      mix(fit.x, fit.y, smooth(y, 0.92, 1.08)),
      mix(fit.z, fit.w, smooth(y, 1.19, 1.28)),
      smooth(y, 1.08, 1.19),
    )
    const width = mix(a[1], b[1], t) * mix(size, 1, smooth(y, 1.28, 1.34))
    const depth =
      mix(a[2], b[2], t) * mix(1, size, 0.68 * (1 - smooth(y, 1.23, 1.33)))
    return [width, depth]
  }
  function panel(y, s, c, style) {
    const [width, depth] = section(y)
    const sport = style === 5,
      jacket = style === 4
    const ease = sport ? 0.002 : jacket ? 0.012 : 0.016
    const hem = 1 - smooth(y, 0.98, 1.04)
    const w =
      width +
      ease +
      (jacket ? 0.003 : 0) * hem +
      0.012 * smooth(y, 1.245, 1.3) * (1 - smooth(y, 1.305, 1.34))
    const full = (1 - m) * Math.exp(-(((y - 1.194) / 0.052) ** 2))
    const broad = m * smooth(y, 1.05, 1.21) * (1 - smooth(y, 1.26, 1.33))
    const front = Math.max(0, c)
    const x = s * w
    // Flatten the front of woven menswear and carry the fabric vertically
    // over the abdomen. Fit the tank along the collarbones.
    const facing =
      (0.017 + 0.008 * Number(sport)) *
        full *
        front *
        (1 - 0.23 * Math.exp(-((s * s) / 0.038))) +
      0.009 * broad * front * s * s +
      0.008 * m * front * (1 - smooth(y, 1.09, 1.24))
    let z =
      (depth + ease + hem * 0.008) * c + facing - 0.006 * smooth(y, 1.2, 1.34)
    let wide = x
    if (measured && y < 1.16) {
      const [hw, front, back] = seat(y),
        k = 1 - smooth(y, 1.02, 1.08)
      wide = s * (w + k * Math.max(0, hw + 0.014 - w))
      if (c > 0) z = Math.max(z, mix(z, (front + 0.014) * c, k))
      // The back drapes from the shoulder blades over the seat.
      else z = Math.min(z, mix(z, (back + 0.016) * c, 1 - smooth(y, 1, 1.16)))
    }
    // A jacket back hangs straight from the shoulder blades to the seat
    // instead of following the hollow of the waist.
    if (measured && jacket && c < 0 && y < 1.27) {
      const blades = section(1.27)[1] + ease
      z = Math.min(z, mix(peak + 0.016, blades, smooth(y, 0.94, 1.27)) * c)
    }
    // Close the neckline under the actual head, including side view.
    const seam = smooth(y, 1.305, style === 5 ? 1.332 : 1.339)
    return [mix(wide, 0.038 * s, seam), mix(z, 0.033 * c - 0.016, seam)]
  }
  return { m, shoulder, panel }
}

// Refit once per change in bind space, so color, shadows and normals all see
// the same shape. Uniform meshes used by employees are never modified here.
const cuts = new WeakMap()
export function fitGarment(geo, style, frame, fit) {
  const { position: p, uv, piece } = geo.attributes
  let state = cuts.get(geo)
  if (!state) cuts.set(geo, (state = { base: p.array.slice() }))
  const key = [frame.m, ...fit.toArray()].join('/')
  if (state.key === key) return
  state.key = key
  for (let i = 0; i < p.count; i++) {
    let x = state.base[3 * i],
      y = state.base[3 * i + 1],
      z = state.base[3 * i + 2]
    const part = piece.getX(i)
    if (part === 0) {
      const angle = (uv.getX(i) - (style >= 4 ? 0.5 : 0)) * 2 * Math.PI
      const [a, b] = frame.panel(y, Math.sin(angle), Math.cos(angle), style)
      const fold =
        (style === 5 ? 0.003 : 0.012) *
        (Math.sin(76 * y + Math.sin(angle * 3) * 3) +
          0.4 * Math.sin(15 * angle + y * 19)) *
        (1 - smooth(y, 1.14, 1.28))
      x = a * (1 + fold)
      z = b * (1 + fold)
      if (style === 4) {
        const lapel =
          Math.abs(uv.getX(i) - 0.5) - 0.18 * Math.max(0, uv.getY(i) - 0.421)
        z += 0.007 * Math.exp(-((lapel / 0.027) ** 2)) * smooth(y, 1.03, 1.1)
      }
      if (style === 5) y += 0.01 * smooth(y, 1.225, 1.315)
    } else if (part === 1) {
      const f =
        1 +
        (frame.m * (style === 5 ? 0.22 : 0.055) + (fit.z - 1) * 0.45) *
          (1 - smooth(Math.abs(x), 0.2, 0.52))
      y = 1.272 + (y - 1.272) * f
      z *= f
      // Rounded sleeve cap and a gentle slope from the neck to the acromion.
      x += Math.sign(x) * 0.014 * (1 - smooth(Math.abs(x), 0.09, 0.172))
    } else if (part === 2 || part === 3) {
      const w = mix(1, fit.x, smooth(y, 0.33, 0.87))
      x *= w
      z *= w
    }
    p.setXYZ(i, x, y, z)
  }
  p.needsUpdate = true
  geo.computeVertexNormals()
  geo.computeBoundingSphere()
}
