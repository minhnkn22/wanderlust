import * as T from 'three'

// All contours, lamp lenses and panel gaps sample the same surface.
// Coordinates in metres. Negative Z faces the front of the vehicle.
export function sheetMetal({
  panels,
  handles,
  reverse,
  spec,
  grid,
  curve,
  box,
  coat,
  trim,
  seal,
  rim,
  led,
  brake,
  mat,
}) {
  const width = (z) =>
    0.927 +
    0.028 * Math.exp(-((z - 1.45) ** 2) / 0.58) +
    0.018 * Math.exp(-((z + 1.45) ** 2) / 0.49)
  const height = (z) =>
    1.003 +
    0.046 * z -
    0.143 * Math.max(0, -z - 1.31) ** 1.46 +
    0.028 * Math.exp(-((z - 1.47) ** 2) / 0.24)
  const ends = [-2.044, 2.002]
  const smooth = T.MathUtils.smoothstep
  const y0 = 0.189
  const profile = (z, y) => {
    const h = height(z)
    const sill = 0.052 * (1 - smooth(y, 0.207, 0.449))
    const waist =
      0.026 *
      Math.exp(-(((y - 0.594) / 0.172) ** 2)) *
      (1 - 0.83 * smooth(Math.abs(z), 0.65, 1.5))
    return (
      width(z) -
      sill -
      waist -
      0.013 * smooth(y, h - 0.166, h - 0.069) -
      0.043 * smooth(y, h - 0.066, h) -
      0.015 * Math.exp(-(((y - 0.372) / 0.048) ** 2))
    )
  }
  function flank(s, z, y, lift = 0) {
    let x = profile(z, y)
    const r = Math.hypot(y - 0.369, Math.abs(z) - 1.445)
    x += 0.018 * Math.exp(-(((r - 0.443) / 0.05) ** 2))
    x -= 0.24 * (1 - smooth(r, 0.335, 0.414))
    return [s * (x + lift), y, z]
  }
  const graphite = mat(0x2c3136, 0.52, 0.32)
  const optical = mat(0x140e12, 0.37, 0.127)
  const rubber = mat(0x151519, 0.04, 0.81)
  const pipe = (f, m, r) =>
    curve(
      Array.from({ length: 16 }, (_, i) => f(i / 15)),
      m,
      r,
    )
  const seam = (f, r = 0.0024) => pipe(f, seal, r)
  // A continuous shoulder, a crowned bonnet and a restrained flare at each arch.
  for (const s of [-1, 1]) {
    const door = panels[s]
    // Split the moving skin along the same two curves as the panel gaps.
    const gap = (edge, t) =>
      edge === 0
        ? ends[0]
        : edge === 3
          ? ends[1]
          : (edge === 1 ? -1.036 + 0.107 * t : 0.176 + 0.124 * t) +
            0.024 * Math.sin(t * 4.1)
    grid(coat, 132, 4, (a, b) =>
      flank(s, T.MathUtils.lerp(...ends, a), y0 + (0.277 - y0) * b),
    )
    for (let i = 0; i < 3; i++) {
      grid(
        coat,
        [34, 42, 58][i],
        31,
        (a, b) => {
          const z = T.MathUtils.lerp(gap(i, b), gap(i + 1, b), a)
          return flank(s, z, 0.277 + (height(z) - 0.277) * b)
        },
        i === 1 ? door : undefined,
      )
    }
    // Wrap the edge of the steel and seat the armrest against a molded door card.
    for (const edge of [1, 2])
      grid(
        trim,
        3,
        31,
        (u, t) => {
          const z = gap(edge, t)
          return flank(s, z, 0.277 + (height(z) - 0.277) * t, -0.09 * u)
        },
        door,
      )
    box(trim, s * 0.834, 0.635, -0.369, 0.104, 0.677, 1.115, 0.045, door)
    box(graphite, s * 0.779, 0.735, -0.364, 0.035, 0.301, 1.061, 0.017, door)
    box(trim, s * 0.75, 0.646, -0.322, 0.09, 0.069, 0.68, 0.03, door)
    box(rim, s * 0.755, 0.875, -0.37, 0.012, 0.012, 1.01, 0.004, door)
    box(rim, s * 0.737, 0.701, -0.352, 0.024, 0.023, 0.206, 0.01, door)
    box(trim, s * 0.76, 0.327, -0.396, 0.2, 0.098, 1.233, 0.026)
    box(graphite, s * 0.8, 0.372, -0.376, 0.064, 0.014, 0.81, 0.006)
    const deck = (z, u) => {
      const edge = flank(1, z, height(z))[0]
      const crown = (1 - u * u) * 0.034 + 0.011 * Math.sin(u * Math.PI) ** 2
      return [edge * s * u, height(z) + crown, z]
    }

    seam((t) => {
      const v = deck(-2.044 + 0.813 * t, 0.735 + 0.18 * t)
      v[1] += 0.001
      return v
    })
    for (const [bottom, top] of [
      [-1.036, -0.929],
      [0.176, 0.3],
      [0.954, 1.137],
    ]) {
      seam((t) => {
        const z = bottom + (top - bottom) * t + 0.024 * Math.sin(t * 4.1)
        return flank(s, z, 0.277 + t * (height(z) - 0.277), 0.001)
      })
    }
    for (const z of [0.064, 0.936]) {
      const y = 0.875 + 0.046 * z
      const parent = z < 0.5 ? handles[s] : undefined
      if (parent) parent.position.set(...flank(s, z + 0.06, y - 0.004, 0.004))
      const handle = box(
        trim,
        ...flank(s, z, y, 0.004),
        0.015,
        0.032,
        0.177,
        0.007,
        parent,
      )
      handle.rotation.x = -0.058
      const inlay = box(
        rim,
        ...flank(s, z - 0.054, y + 0.002, 0.013),
        0.003,
        0.003,
        0.038,
        0.001,
        parent,
      )
      if (parent)
        for (const piece of [handle, inlay]) piece.position.sub(parent.position)
    }
    grid(rubber, 54, 3, (a, b) =>
      flank(s, -1.123 + 2.25 * a, 0.172 + 0.128 * b, 0.014),
    )
    pipe(
      (t) =>
        flank(s, -1.085 + t * 2.16, 0.288 + 0.03 * Math.sin(3.14 * t), 0.016),
      graphite,
      0.007,
    )
    // Side camera housings, folded mirror stalks and repeater light.
    grid(optical, 7, 4, (u, v) =>
      flank(
        s,
        -1.225 + 0.166 * u,
        0.843 + 0.013 * u + (v - 0.5) * 0.066 * (1 - 0.75 * u),
        0.009,
      ),
    )
    const mx = s * (spec.dimensions.mirrors / 2 - 0.101)
    box(trim, s * 0.892, 1.018, -0.825, 0.149, 0.051, 0.13, 0.016, door)
    box(trim, mx, 1.069, -0.823, 0.202, 0.116, 0.175, 0.046, door)
    box(coat, mx, 1.087, -0.837, 0.199, 0.091, 0.163, 0.041, door)
    box(trim, mx, 1.071, -0.739, 0.191, 0.096, 0.035, 0.017, door).rotation.y =
      -s * 0.24
    box(rim, mx, 1.071, -0.725, 0.172, 0.076, 0.012, 0.006, door).rotation.y =
      -s * 0.24
    // Seal, soft-touch arm pad, switch bank, cubby and perforated grille
    // all travel with the same door card and do not add material batches.
    box(seal, s * 0.769, 0.431, -0.35, 0.058, 0.129, 0.783, 0.027, door)
    box(trim, s * 0.743, 0.428, -0.35, 0.021, 0.117, 0.767, 0.01, door)
    box(seal, s * 0.748, 0.688, -0.345, 0.094, 0.036, 0.592, 0.018, door)
    box(graphite, s * 0.744, 0.709, -0.532, 0.081, 0.015, 0.183, 0.007, door)
    for (const row of [-1, 1])
      for (const d of [-1, 1]) {
        box(
          trim,
          s * (0.743 + row * 0.017),
          0.719,
          -0.534 + 0.034 * d,
          0.027,
          0.01,
          0.051,
          0.004,
          door,
        )
        box(
          rim,
          s * (0.743 + row * 0.017),
          0.725,
          -0.521 + 0.034 * d,
          0.018,
          0.002,
          0.003,
          0.001,
          door,
        )
      }
    box(rim, s * 0.781, 0.547, 0.157, 0.014, 0.056, 0.048, 0.006, door)
    box(trim, s * 0.773, 0.549, 0.155, 0.008, 0.026, 0.025, 0.004, door)
    box(led, s * 0.772, 0.415, 0.094, 0.011, 0.016, 0.073, 0.005, door)
    box(graphite, s * 0.763, 0.428, -0.8, 0.046, 0.179, 0.176, 0.023, door)
    for (let i = -4; i <= 4; i++)
      box(
        seal,
        s * 0.739,
        0.423 + 0.014 * i,
        -0.803,
        0.006,
        0.006,
        0.139 - 0.003 * i * i,
        0.002,
        door,
      )
    box(rubber, s * 0.827, 0.91, -0.349, 0.105, 0.024, 1.115, 0.011, door)
    box(trim, s * 0.804, 0.665, 0.314, 0.114, 0.664, 0.102, 0.024)
    box(rubber, s * 0.792, 0.666, 0.252, 0.047, 0.625, 0.031, 0.015)
    box(trim, s * 0.827, 0.622, 0.766, 0.079, 0.658, 0.894, 0.035)
  }
  function face(z, x, y, extra = 0) {
    const front = z < 0,
      sign = Math.sign(z),
      limit = profile(z, y)
    const base = front ? 0.412 : 0.429
    const dip = front
      ? 0.048 * smooth(y, 0.615, 0.822)
      : 0.056 * Math.exp(-(((y - 0.875) / 0.084) ** 2))
    const rake =
      0.06 * (1 - smooth(y, 0.18, 0.386)) +
      0.012 * Math.exp(-(((y - 0.33) / 0.047) ** 2))
    const depth = base - dip - rake + extra
    return [
      x,
      y,
      z +
        sign *
          depth *
          Math.sqrt(Math.max(0, 1 - (Math.abs(x) / limit) ** 3.85)),
    ]
  }
  // Share normals across the entire bonnet. A single lattice removes
  // the transverse reflection seam where the end caps meet the shoulders.
  grid(coat, 68, 108, (u, v) => {
    const a = Math.sin((u - 0.5) * Math.PI)
    const q = (v * 108 - 12) / 84
    const z = T.MathUtils.lerp(...ends, T.MathUtils.clamp(q, 0, 1))
    const t = Math.max(-q, q - 1, 0) * 7
    const y = height(z)
    const p = face(z, a * profile(z, y), y)
    p[2] = T.MathUtils.lerp(z, p[2], t)
    p[1] +=
      (1 - t * t) * ((1 - a * a) * 0.034 + 0.011 * Math.sin(a * Math.PI) ** 2)
    if (q < 0) p[1] -= 0.024 * Math.sin(t * Math.PI) * (1 - a * a)
    const cabin = smooth(z, -1.3, -0.97) * (1 - smooth(z, 1.79, 2.0))
    const doorway = smooth(z, -1.049, -0.963) * (1 - smooth(z, 0.26, 0.38))
    p[1] -=
      0.59 * cabin * (1 - Math.abs(a) ** 18 * (1 - doorway)) + 0.16 * doorway
    return p
  })
  // The original solid bonnet continued under the windows as a white
  // shelf. Give the section below the belt line a shadowed cabin floor.
  grid(trim, 40, 60, (u, v) => {
    const z = -1.279 + 3.325 * v
    const a = (u - 0.5) * 2
    const cabin = smooth(z, -1.3, -0.97) * (1 - smooth(z, 1.79, 2.0))
    const doorway = smooth(z, -1.049, -0.963) * (1 - smooth(z, 0.26, 0.38))
    return [
      a * profile(z, height(z)),
      height(z) +
        0.004 +
        0.045 * (1 - a * a) -
        0.508 * cabin * (1 - Math.abs(a) ** 12 * (1 - doorway)) -
        0.17 * doorway,
      z,
    ]
  })
  for (const z of ends) {
    const top = height(z)
    grid(coat, 64, 38, (a, b) => {
      const y = y0 + (top - y0) * b
      return face(z, profile(z, y) * Math.sin((a - 0.5) * Math.PI), y)
    })
    const strip = (material, x1, x2, lower, upper, bias, n = 48) => {
      grid(material, n, 5, (t, v) => {
        const x = T.MathUtils.lerp(x1, x2, t),
          a = Math.abs(x)
        return face(z, x, T.MathUtils.lerp(lower(a, t), upper(a, t), v), bias)
      })
    }
    if (z < 0) {
      // Projector units and thin DRL, following the wrap of the front fascia.
      const line = (x) => 0.752 + 0.06 * x ** 4
      strip(
        optical,
        -0.864,
        0.864,
        (x) => line(x) - 0.026,
        (x) => line(x) + 0.021,
        0.011,
      )
      strip(
        led,
        -0.848,
        0.848,
        (x) => line(x) - 0.005 - 0.014 * smooth(x, 0.52, 0.81),
        (x) => line(x) + 0.007,
        0.016,
      )
      strip(
        trim,
        -0.869,
        0.869,
        (x) => 0.157 + 0.022 * x,
        (x) => 0.218 + 0.035 * x * x,
        0.021,
      )
      strip(
        rubber,
        -0.717,
        0.717,
        (x) => 0.219 + 0.016 * x,
        (x) => 0.362 - 0.119 * (x / 0.717) ** 10,
        0.032,
      )
      for (let i = 0; i < 4; i++)
        pipe(
          (t) =>
            face(z, (t - 0.5) * (1.289 - 0.04 * i), 0.238 + i * 0.029, 0.039),
          graphite,
          0.005,
        )
      for (const s of [-1, 1]) {
        strip(
          optical,
          s * 0.596,
          s * 0.895,
          (x) => 0.568 - 0.016 * x,
          (x) => 0.612 + 0.033 * x,
          0.018,
          16,
        )
        strip(
          trim,
          s * 0.818,
          s * 0.862,
          (x) => 0.245,
          (x) => 0.588,
          0.021,
          12,
        )
        strip(
          led,
          s * 0.666,
          s * 0.839,
          (x) => 0.592,
          (x) => 0.615,
          0.028,
          12,
        )
        pipe(
          (t) => face(z, s * (0.814 + 0.016 * t), 0.278 + 0.265 * t, 0.036),
          graphite,
          0.005,
        )
      }
      box(trim, 0, 0.387, -2.469, 0.084, 0.035, 0.018, 0.008)
    } else {
      // Wrap each lens around the fender. The left end contains the hinged port.
      for (const s of [-1, 1]) {
        const lens = (t, v, bias) => {
          const y = 0.893 + 0.151 * v + 0.008 * t
          if (t <= 0.54)
            return flank(s, 1.757 + ((z - 1.757) * t) / 0.54, y, 0.014 + bias)
          const a = (t - 0.54) / 0.46
          const edge = profile(z, y)
          const q = face(z, s * (edge - 0.069 * a * a), y, 0.022 + bias)
          q[0] += s * (0.014 + bias) * (1 - a)
          return q
        }
        grid(optical, 24, 6, (t, v) => lens(t, v, 0))
        grid(brake, 24, 2, (t, v) =>
          lens(0.4 + 0.6 * t, 0.746 + 0.059 * v, 0.005),
        )
      }
      const light = (x) => 1.018 + 0.017 * x ** 4
      strip(
        optical,
        -0.895,
        0.895,
        (x) => 0.921 - 0.046 * x * x,
        (x) => light(x) + 0.049,
        0.018,
      )
      strip(
        brake,
        -0.884,
        0.884,
        (x) => light(x) - 0.004,
        (x) => light(x) + 0.009,
        0.026,
      )
      strip(
        trim,
        -0.862,
        0.862,
        (x) => 1.064,
        (x) => 1.091,
        0.064,
      )
      strip(
        graphite,
        -0.853,
        0.853,
        (x) => 1.089,
        (x) => 1.096,
        0.072,
      )
      pipe((t) => face(z, 1.69 * (t - 0.5), 1.086, 0.069), trim, 0.014)
      // Bridge the top and underside of the lip spoiler.
      grid(graphite, 48, 6, (u, v) => {
        const x = (u - 0.5) * 1.706
        return face(z, x, 1.094 + 0.004 * Math.sin(v * Math.PI), 0.072 * v)
      })
      // Diffuser, returns and swept bumper reflectors.
      strip(
        trim,
        -0.871,
        0.871,
        (x) => 0.135 + 0.052 * x,
        (x) => 0.401 - 0.087 * smooth(x, 0.699, 0.885),
        0.032,
      )
      strip(
        graphite,
        -0.738,
        0.738,
        (x) => 0.183 + 0.016 * x,
        (x) => 0.223 + 0.018 * x,
        0.047,
      )
      // Tailgate camera lens and recessed diffuser directional ribs.
      box(trim, 0, 0.81, 2.444, 0.09, 0.036, 0.026, 0.013)
      box(optical, 0, 0.806, 2.461, 0.027, 0.022, 0.013, 0.006).rotation.x =
        0.28
      for (const s of [-1, 1]) {
        for (const x of [0.26, 0.42, 0.58]) {
          const [a, b, c] = face(z, s * x, 0.222, 0.032)
          box(trim, a, b, c, 0.015, 0.091, 0.075, 0.007).rotation.x = 0.36
        }
        strip(
          brake,
          s * 0.54,
          s * 0.894,
          (x) => 0.937 - 0.018 * x,
          (x) => 0.959 - 0.009 * x,
          0.035,
          18,
        )
        strip(
          reverse,
          s * 0.636,
          s * 0.806,
          (x) => 0.894,
          (x) => 0.914,
          0.048,
          14,
        )
        strip(
          brake,
          s * 0.681,
          s * 0.854,
          (x) => 0.387 - 0.046 * smooth(x, 0.68, 0.85),
          (x) => 0.415 - 0.046 * smooth(x, 0.68, 0.85),
          0.044,
          16,
        )
        seam(
          (t) =>
            face(
              z,
              s * (0.608 + 0.108 * t + 0.013 * Math.sin(t * Math.PI)),
              0.432 + 0.48 * t,
              0.006,
            ),
          0.0035,
        )
        seam((t) => face(z, s * 0.61 * t, 0.418 + 0.015 * t ** 6, 0.008))
        pipe(
          (t) => face(z, s * 0.71 * t, 0.812 + 0.025 * t * t, 0.01),
          coat,
          0.009,
        )
        box(led, s * 0.124, 0.704, 2.459, 0.041, 0.006, 0.012, 0.002)
        box(trim, s * 0.22, 0.583, 2.454, 0.013, 0.175, 0.018, 0.002)
      }
    }
  }
}
