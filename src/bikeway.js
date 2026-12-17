import * as T from 'three'
import { Batch } from './geometry'
import { cycleRuns } from './builder/bikeway.js'
import { pavement } from './environment'

// The posts are flexible lane markers, not hard vehicle barriers.
export function bikeway(group, plan, roads) {
  const runs = cycleRuns(plan.bikeway, roads)
  if (!runs.length) return
  const paint = new Batch(),
    metal = new Batch()
  const ivory = 0xe6e2ca
  for (const { at, length, width } of runs) {
    const band = (a, b, left, right, y, color) =>
      paint.quad(
        at(a, left, y),
        at(b, left, y),
        at(b, right, y),
        at(a, right, y),
        color,
      )
    const start = 0.15,
      end = width - 0.28
    for (let j = 0; j < length; j += 3) {
      const k = Math.min(j + 3, length)
      band(j, k, -0.04, start, -0.006, ivory)
      band(j, k, start, end, -0.009, 0x739b4e)
      band(j, k, end, width, -0.009, 0x837f76)
      // Low bevel and flush curb. Keep the access ramp at each end.
      band(
        j,
        k,
        width,
        width + 0.15,
        -0.006,
        j < 9 || length - k < 6 ? 0x9c4437 : 0xbeb29d,
      )
      for (const v of [0.47, 0.74])
        band(j, k, v - 0.021, v + 0.021, -0.005, 0x698d49)
    }
    for (let j = 1; j < length - 1; j += 6.3) {
      const lean = 0.024 * Math.sin(j + length)
      const post = (a, b, r, s, color) =>
        metal.pole(
          at(j, 0.05 + a * lean, a),
          at(j, 0.05 + b * lean, b),
          r,
          s,
          color,
          7,
        )
      post(-0.01, 0.043, 0.115, 0.093, 0x3e4040)
      post(0.043, 0.61, 0.045, 0.038, 0xdad7c9)
      post(0.61, 0.665, 0.039, 0.038, 0x747f79)
      post(0.665, 0.82, 0.038, 0.034, 0xf4f1e4)
      post(0.82, 0.84, 0.034, 0, 0xd4d5cc)
    }
    const center = (start + end) / 2
    for (let j = 5; j < length - 2; j += 32) {
      function line(a, b, c, d, w) {
        const t = (w * 0.5) / Math.hypot(a - c, b - d)
        const u = (d - b) * t,
          v = (a - c) * t
        const p = (x, y) => at(j + x, center + y, -0.002)
        paint.quad(
          p(a - u, b - v),
          p(c - u, d - v),
          p(c + u, d + v),
          p(a + u, b + v),
          ivory,
        )
      }
      line(-0.46, 0, 0.45, 0, 0.12)
      for (const side of [-1, 1]) line(0.05, side * 0.31, 0.54, 0, 0.13)
      for (const x of [-1.91, -1.03])
        for (let i = 0; i < 16; i++) {
          const q = (i * Math.PI) / 8,
            r = ((i + 1) * Math.PI) / 8
          line(
            x + 0.22 * Math.sin(q),
            0.22 * Math.cos(q),
            x + 0.22 * Math.sin(r),
            0.22 * Math.cos(r),
            0.045,
          )
        }
      line(-1.91, 0, -1.64, -0.24, 0.055)
      line(-1.64, -0.24, -1.31, 0.05, 0.055)
      line(-1.31, 0.05, -1.03, 0, 0.055)
      line(-1.64, -0.24, -1.17, -0.22, 0.055)
      line(-1.17, -0.22, -1.03, 0, 0.055)
      line(-1.79, -0.24, -1.53, -0.24, 0.064)
    }
  }
  const finish = new T.MeshLambertMaterial({
    vertexColors: true,
    map: pavement.map,
    side: T.DoubleSide,
  })
  finish.onBeforeCompile = (shader) => {
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <map_fragment>',
      `
      float abrasion=texture2D(map,vMapUv*3.4).g;
      float mottling=texture2D(map,vMapUv*.69).g;
      diffuseColor.rgb*=clamp(.43+2.05*abrasion+1.5*mottling,.43,1.23);
      diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.086,.08,.074),.65*(1.-smoothstep(.017,.068,abrasion)));`,
    )
  }
  const road = paint.mesh(group, finish, false),
    v = road.geometry.attributes.position
  const uv = new Float32Array(v.count * 2)
  for (let i = 0; i < v.count; i++) {
    uv[2 * i] = v.getX(i)
    uv[2 * i + 1] = v.getZ(i)
  }
  road.geometry.setAttribute('uv', new T.BufferAttribute(uv, 2))
  metal.mesh(group)
}
