import { ankle, phaseRate, stanceWidth } from './gait'
import * as T from 'three'
import { surf } from './tide'
import { swellAt } from './swell'
import { paint } from './geometry'

// One reusable draw for the last steps. Sample each corner on the terrain
// triangles so the sole stays flat against the actual sloping beach.
export function footprints(scene) {
  const size = 48,
    marks = []
  const sole = paint(128, 256, (c) => {
    c.fillStyle = '#574234'
    c.beginPath()
    c.moveTo(29, 196)
    c.bezierCurveTo(34, 144, 4, 68, 40, 27)
    c.bezierCurveTo(70, -5, 118, 45, 95, 105)
    c.bezierCurveTo(69, 169, 105, 194, 91, 227)
    c.bezierCurveTo(72, 253, 22, 246, 29, 196)
    c.fill()
    c.globalCompositeOperation = 'destination-out'
    c.strokeStyle = '#0009'
    c.lineWidth = 6
    for (let i = 34; i < 239; i += 14) {
      c.beginPath()
      c.moveTo(12, i - 10)
      c.lineTo(63, i)
      c.lineTo(117, i - 10)
      c.stroke()
    }
    c.lineWidth = 17
    c.beginPath()
    c.moveTo(2, 165)
    c.lineTo(120, 151)
    c.stroke()
  })
  const geo = new T.BufferGeometry()
  const coords = new T.Float32BufferAttribute(new Float32Array(size * 18), 3)
  const uv = new T.Float32BufferAttribute(new Float32Array(size * 12), 2)
  const colors = new T.Float32BufferAttribute(new Float32Array(size * 24), 4)
  geo.setAttribute('position', coords)
  geo.setAttribute('color', colors)
  geo.setAttribute('uv', uv)
  const obj = new T.Mesh(
    geo,
    new T.MeshBasicMaterial({
      map: sole,
      vertexColors: true,
      transparent: true,
      depthWrite: false,
      side: T.DoubleSide,
      polygonOffset: true,
      polygonOffsetFactor: -1,
      polygonOffsetUnits: -1,
    }),
  )
  obj.frustumCulled = false
  obj.visible = false
  obj.name = 'Sand tracks'
  scene.add(obj)
  let last = 0,
    slot = 0
  function update(
    time,
    foot,
    p,
    yaw,
    phase,
    wind,
    run,
    stride,
    landed = false,
  ) {
    const step = Math.floor(phase / Math.PI)
    if (foot && (landed || step !== last) && foot.depth < -0.01) {
      const f = step % 2 === 0 ? 1 : -1
      const c = Math.cos(yaw),
        s = Math.sin(yaw)
      const toe =
        ankle(0, -1, run, stride).z + 0.055 - (phase % Math.PI) / phaseRate(run)
      const x = p.x + f * stanceWidth(run, stride) * c - toe * s,
        z = p.z - f * stanceWidth(run, stride) * s - toe * c
      foot.press?.(x, z, yaw)
      marks[slot] = {
        x,
        z,
        q: surf(x, z),
        floor: foot.height(x, z),
        born: time,
        ink: landed ? 0.69 : 0.48,
      }
      const order = [0, 2, 1, 2, 3, 1]
      for (let k = 0; k < 6; k++) {
        const u = order[k] % 2,
          v = order[k] >> 1
        const px = x + c * (u - 0.5) * 0.186 - s * (v - 0.5) * 0.341
        const pz = z - s * (u - 0.5) * 0.186 - c * (v - 0.5) * 0.341
        coords.setXYZ(6 * slot + k, px, foot.height(px, pz) + 0.004, pz)
        uv.setXY(6 * slot + k, f > 0 ? u : 1 - u, v)
      }
      coords.needsUpdate = uv.needsUpdate = true
      slot = (slot + 1) % size
    }
    last = step
    let live = false
    marks.forEach((m, i) => {
      if (!m.ink) return
      const h = swellAt(m.x, m.z, m.q, time, wind).height - 2.4
      if (h >= m.floor || time - m.born >= 90) m.ink = 0
      const strength = m.ink * Math.min(1, (90 - (time - m.born)) * 0.05)
      for (let k = 0; k < 6; k++) colors.setXYZW(i * 6 + k, 1, 1, 1, strength)
      if (strength > 0 && Math.hypot(m.x - p.x, m.z - p.z) < 30) live = true
    })
    obj.visible = live
    if (live) colors.needsUpdate = true
  }
  return { update }
}
