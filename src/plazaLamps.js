import * as T from 'three'
import { Batch, tau } from './geometry.js'
import { nighttime } from './environment.js'

const iron = 0x27373a,
  patina = 0x476264,
  bronze = 0xa68b56
const frame = new T.MeshLambertMaterial({
  vertexColors: true,
  side: T.DoubleSide,
})
frame.onBeforeCompile = (shader) => {
  shader.uniforms.plazaDusk = nighttime
  shader.fragmentShader =
    'uniform float plazaDusk;\n' +
    shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
   float lens=step(.93,vColor.r)*step(.64,vColor.g);
   outgoingLight+=vec3(3.4,1.92,.68)*lens*plazaDusk;
   #include <opaque_fragment>
 `,
    )
}
const pools = new T.MeshBasicMaterial({
  vertexColors: true,
  side: T.DoubleSide,
  transparent: true,
  depthWrite: false,
  blending: T.AdditiveBlending,
  fog: false,
  opacity: 0.34,
  forceSinglePass: true,
})
pools.onBeforeCompile = (shader) => {
  shader.uniforms.plazaDusk = nighttime
  shader.fragmentShader =
    'uniform float plazaDusk;\n' +
    shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
   outgoingLight*=outgoingLight.r*4.8*plazaDusk*plazaDusk;
   #include <opaque_fragment>
 `,
    )
}

// Fold the whole graphic into the cloth so it is visible from both sides.
// The lower foamy band and the sunset are contiguous, texture-free panels.
export function pennant(m, origin, low, bottom = 2.39, scale = 1) {
  const at = (u, h, v = 0) =>
    origin(u * scale, bottom + (h - 2.39) * scale, v * scale)
  for (const h of [2.39, 4.09])
    m.pole(at(0, h), at(0.89, h), 0.016, 0.015, bronze, 5)
  const p = (t, h) =>
    at(
      0.109 + 0.752 * t,
      h,
      0.069 * Math.sin(Math.PI * t) * Math.sin((h - 2.39) * 1.848),
    )
  const count = low ? 6 : 14
  function edge(t) {
    const surf = 2.824 + 0.294 * t + 0.104 * Math.sin(t * tau)
    const sun = Math.sqrt(Math.max(0, 0.0767 - (t - 0.54) ** 2)) * 0.752
    return [
      2.4,
      surf - 0.067,
      surf,
      surf + 0.16,
      surf + 0.197,
      3.564 - sun,
      3.564 + sun,
      4.08,
    ]
  }
  const colors = [
    0x155264, 0x3faca2, 0x288792, 0xead8ac, 0x213d62, 0xf0a047, 0x213d62,
  ]
  for (let i = 0; i < count; i++) {
    const t = i / count,
      u = (i + 1) / count,
      a = edge(t),
      b = edge(u)
    for (let k = 0; k < colors.length; k++) {
      const l = p(t, a[k]),
        r = p(u, b[k])
      if (b[k] !== b[k + 1]) m.tri(l, r, p(u, b[k + 1]), colors[k])
      if (a[k] !== a[k + 1]) m.tri(l, p(u, b[k + 1]), p(t, a[k + 1]), colors[k])
    }
  }
}

// The local +X axis points along the arm. The plinth fits a .21 m radius.
// All posts share a pair of draw calls, independent of their orientation.
export function plazaLamps(group, positions, low = false, heightAt) {
  if (!positions.length) return
  const m = new Batch(),
    pool = new Batch()
  for (const { x, y = 0, z, angle = 0 } of positions) {
    const c = Math.cos(angle),
      s = Math.sin(angle)
    const at = (u, h, v = 0) => [x + c * u + s * v, y + h, z - s * u + c * v]
    const turn = (u, profile) => {
      for (let i = 1; i < profile.length; i++) {
        const [lo, r] = profile[i - 1],
          [hi, R, color = iron] = profile[i]
        m.pole(at(u, lo), at(u, hi), r, R, color, low ? 6 : 10)
      }
    }
    turn(0, [
      [0, 0.202],
      [0.086, 0.2],
      [0.148, 0.151, patina],
      [0.563, 0.124],
      [0.61, 0.133, bronze],
      [0.685, 0.074],
      [4.163, 0.058],
      [4.218, 0.071, patina],
      [4.271, 0.046],
      [5.02, 0.035],
    ])
    if (!low) {
      for (let k = 0; k < 4; k++) {
        const u = 0.174 * Math.sin((k * tau) / 4),
          v = 0.174 * Math.cos((k * tau) / 4)
        m.pole(at(u, 0.102, v), at(u, 0.137, v), 0.016, 0.016, bronze, 6)
      }
      m.box(...at(0.135, 0.338), 0.026, 0.232, 0.089, patina, angle)
    }
    const n = low ? 8 : 16,
      segments = low ? 4 : 6
    const bend = (i, j) => {
      const a = (Math.PI * i) / n,
        b = (tau * j) / segments,
        r = 0.52 + 0.034 * Math.cos(b)
      return at(
        0.52 - r * Math.cos(a),
        5.02 + r * Math.sin(a),
        0.034 * Math.sin(b),
      )
    }
    for (let i = 0; i < n; i++)
      for (let j = 0; j < segments; j++)
        m.quad(
          bend(i, j),
          bend(i, j + 1),
          bend(i + 1, j + 1),
          bend(i + 1, j),
          iron,
        )
    turn(1.04, [
      [4.562, 0.02],
      [4.58, 0.084, 0xffeacd],
      [4.696, 0.126, 0xffeacd],
      [4.697, 0.296, patina],
      [4.741, 0.288],
      [4.772, 0.214, patina],
      [4.884, 0.132],
      [4.914, 0.085],
      [4.946, 0.085, bronze],
      [4.97, 0.036],
      [5.024, 0.035],
    ])
    pennant(m, at, low)
    const paving = (u, v) => {
      const [px, , pz] = at(u, 0, v)
      return [px, (heightAt?.(px, pz) ?? y) + 0.024, pz]
    }
    const center = paving(1.04, 0),
      point = (i) =>
        paving(
          1.04 + 3.38 * Math.cos((i * tau) / 18),
          3.38 * Math.sin((i * tau) / 18),
        )
    for (let i = 0; i < 18; i++) {
      pool.tri(center, point(i + 1), point(i), 0x775532)
      pool.c.fill(0, pool.c.length - 6)
    }
  }
  m.mesh(group, frame).name = 'Promenade lamps'
  pool.mesh(group, pools, false).name = 'Promenade pools'
}
