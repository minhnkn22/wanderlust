import { gardenBeds } from './gardenBeds'
import { patio, shopLights } from './patio'
import * as T from 'three'
import { Batch, rand, paint, plane } from './geometry'
import { surfaces } from './surfaces'
import { planting } from './planting'
import { palmGrove } from './headlands'
import { hydrant } from './hydrant'
import { fixture, streetLights } from './illumination'
import { nighttime } from './environment'
import { lamp } from './world'

const contactMap = paint(128, 128, (c) => {
  const g = c.createRadialGradient(64, 64, 1, 64, 64, 64)
  for (const [k, a] of [
    [0, 0.72],
    [0.24, 0.52],
    [0.56, 0.17],
    [1, 0],
  ])
    g.addColorStop(k, 'rgba(34,21,16,' + a + ')')
  c.fillStyle = g
  c.fillRect(0, 0, 128, 128)
})
const contact = new T.MeshBasicMaterial({
  map: contactMap,
  transparent: true,
  depthWrite: false,
})
// Surface and curb share edge vertices. Build separate slabs so the expansion
// joints and ramp follow the mapped bend without stretching the grain.
function slab(m, a, b, u, v, c) {
  const k = m.p.length
  m.box(0, 0, 0, 1, 0.21, b.z - a.z - 0.014, c)
  for (let j = k; j < m.p.length; j += 3) {
    const p = m.p[j + 2] < 0 ? a : b
    const x = p.edge + (p.back - p.edge) * (m.p[j] < 0 ? u : v)
    m.p[j] = x
    m.p[j + 1] += p.y - 0.105
    m.p[j + 2] += (a.z + b.z) / 2
    m.uv[(j * 2) / 3] = x / 2.5
    m.uv[(j * 2) / 3 + 1] = m.p[j + 2] / 2.5
  }
}
export function boulevard(group, plan, solids) {
  const street = plan.street
  if (!street) return
  const r = rand(plan.seed + 47)
  const materials = surfaces(),
    m = new Batch(),
    paving = materials.concrete
  const palms = palmGrove(group, r),
    plants = planting(group, plan.seed + 5)
  const shade = (x, z, w, d, y) => {
    const mesh = plane(group, contact, x, y + 0.008, z, w, d)
    mesh.rotation.x = -Math.PI / 2
  }
  for (const { a, b, back } of street.bays) {
    const start = { ...a, back },
      end = { ...b, back }
    const count = Math.max(2, Math.round((back - a.edge) / 1.6))
    for (let i = 0; i < count; i++) {
      const light = 0.81 + r() * 0.11
      slab(
        paving,
        start,
        end,
        (i + 0.004) / count,
        (i + 0.996) / count,
        new T.Color(light, light * 0.94, light * 0.85),
      )
    }
    const curb = new Batch(),
      red = Math.abs((a.z + b.z) / 2 - street.crossing) < 4.2
    curb.box(0, 0, 0, 0.193, 0.18, b.z - a.z - 0.012, red ? 0x9d392b : 0xb2aa9d)
    for (let k = 0; k < curb.p.length; k += 3) {
      const p = curb.p[k + 2] < 0 ? a : b
      curb.p[k] += p.edge - 0.062
      curb.p[k + 1] += p.y - 0.085
      curb.p[k + 2] += (a.z + b.z) / 2
    }
    m.p.push(...curb.p)
    m.c.push(...curb.c)
    const angle = Math.atan2(b.edge - a.edge, b.z - a.z)
    m.box(
      (a.edge + b.edge) / 2 - 0.26,
      0.005,
      (a.z + b.z) / 2,
      0.21,
      0.01,
      Math.hypot(b.edge - a.edge, b.z - a.z),
      0x716d68,
      angle,
    )
  }
  const { edge, opposite, z: cz } = street.across
  const stripes = Math.round((edge - opposite - 0.8) / 1.12)
  const slope =
    (street.section(cz + 1).center - street.section(cz - 1).center) * 0.5
  for (let j = 0; j < stripes; j++) {
    const x = opposite + 0.42 + ((j + 0.5) * (edge - opposite - 0.84)) / stripes
    m.box(x, 0.019, cz, 0.49, 0.008, 2.62, 0xd4cebd, Math.atan(slope))
  }
  for (const side of [-1, 1]) {
    const z = cz + side * 2.58
    const s = street.section(z),
      x = (s.center + (side > 0 ? s.edge : s.opposite)) / 2
    m.box(x, 0.019, z, s.edge - s.center - 0.89, 0.009, 0.27, 0xe1d9c7)
  }
  // Rumble dots on the dropped curb, storm drain and cover.
  const section = street.section(cz)
  for (let row = 0; row < 6; row++)
    for (let col = -8; col <= 8; col++) {
      const z = cz + col * 0.115,
        x = street.section(z).edge + 0.23 + 0.095 * row
      m.box(x, 0.025, z, 0.053, 0.018, 0.053, 0xc7974e)
    }
  const dz = cz + 3.6,
    drain = street.section(dz).edge - 0.36
  m.box(drain, 0.018, dz, 0.34, 0.014, 0.72, 0x343332, Math.atan(slope))
  for (let k = -4; k <= 4; k++)
    m.box(
      drain + 0.077 * k * slope,
      0.028,
      dz + 0.077 * k,
      0.31,
      0.018,
      0.024,
      0x787572,
      Math.atan(slope),
    )
  const cx = section.center + 1.23
  m.pole([cx, 0.01, cz + 6], [cx, 0.019, cz + 6], 0.344, 0.34, 0x30302f, 26)
  m.pole([cx, 0.02, cz + 6], [cx, 0.024, cz + 6], 0.302, 0.302, 0x665e54, 26)
  for (let i = -4; i <= 4; i++)
    m.box(
      cx,
      0.025,
      cz + 6 + i * 0.054,
      0.47 - 0.012 * i * i,
      0.005,
      0.019,
      0x433f3c,
    )
  for (const { type, x, z, y, radius, seed } of street.furniture) {
    solids.push([x, z, radius, type === 'garden' ? 1 : radius])
    shade(x, z, 2.14, 3.08, y)
    if (type === 'lamp') {
      lamp(m, x, z, -1)
      fixture(group, [x - 2.9, 8.12, z], 0, false)
    } else if (type === 'hydrant') hydrant(group, [x, y, z], 0)
    else {
      const w = type === 'garden' ? 1.84 : 1.35
      m.box(x, y + 0.017, z, 1.05, 0.03, w, 0x44322a)
      if (type === 'palm') {
        palms.palm(x, z, 8.25 + (seed % 45) / 10)
        for (const d of [-1, 1]) {
          m.box(x + 0.53 * d, y + 0.042, z, 0.061, 0.042, w + 0.12, 0x675d50)
          m.box(
            x,
            y + 0.042,
            z + d * (w / 2 + 0.03),
            1.05,
            0.042,
            0.061,
            0x675d50,
          )
        }
      } else materials.stone.box(x, y + 0.195, z, 0.91, 0.39, w)
      for (let i = 0; i < 10; i++)
        plants.at(
          x + (r() - 0.5) * 0.8,
          y + (type === 'garden' ? 0.36 : 0),
          z + (r() - 0.5) * w,
          0.31 + r() * 0.58,
          0.72,
          4,
        )
    }
  }
  gardenBeds(group, plan, m, materials, plants, shade)
  for (const table of street.patios) {
    patio(m, solids, table, group)
    shade(table.x, table.z, 2.96, 4.31, table.y)
  }
  for (const v of plan.venues) {
    if (v.parking) continue
    // Recessed foundation and a strip of soft occlusion at the threshold.
    shade(v.x, v.z, 2, 15.4, street.ground(v.x - 0.3, v.z))
    if (plan.style.facade !== 'bay')
      for (let floor = 0; floor < Math.min(v.levels, 3); floor++) {
        for (let j = -2; j <= 2; j++) {
          plants.cascade(
            [v.x - 1.67, 4.91 + 3.3 * floor, v.z + j * 3.22 + 0.31],
            -Math.PI / 2,
            1.55,
            0.48 + 0.59 * r(),
            (v.seed + j + 3 + floor) % 3,
          )
        }
      }
  }
  // The district already owns terrain. Trim vegetation at paths, roads,
  // doors and existing structures before creating any of the instances.
  const free = (x, z) => {
    if (plan.excludes(x - 1.6, x + 1.6, z - 1.6, z + 1.6)) return false
    if (street.ground(x, z) > 0) return false
    if (
      solids.some(
        ([u, v, w, d]) => Math.abs(x - u) < w + 2 && Math.abs(z - v) < d + 2,
      )
    )
      return false
    return true
  }
  for (const [x, z, h] of plan.gardenSites || []) {
    if (!free(x, z)) continue
    palms.palm(x, z, h)
    solids.push([x, z, 0.22, 0.22])
    for (let i = 0; i < 13; i++) {
      const dx = x + (r() - 0.5) * 2.6,
        dz = z + (r() - 0.5) * 2.6
      plants.at(dx, -0.05, dz, 0.36 + r() * 0.99, 0.8, 4)
    }
  }
  palms.build()
  plants.build()
  materials.build(group)
  m.mesh(group)
  const light = streetLights(group),
    chunks = [group]
  const interior = shopLights(group, plan)
  return (p) => {
    light(chunks, p, nighttime.value)
    interior(p)
  }
}
