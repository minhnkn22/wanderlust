import { landingCafe, pierTimber } from './landingCafe'
import region from './builder/malibu.json'
import { furniture, terraceSeat, atWindow, serviceAisle } from './terrace'
import { panes } from './glazing'
import * as T from 'three'
import { Batch, rand } from './geometry'
import { dressLocal } from './regulars'
import { crowdDetail } from './crowdDetail'
import { atStand } from './terrace'
import { lineup } from './lineup'
import { walker } from './walker'
import { phaseRate } from './gait'
import {
  buildPierFronts,
  pierBench,
  buildBents,
  railLight,
  pierPaint,
} from './pierKit'
import { pierBlocked } from './pierLayout'
import { placeProps, surface } from './coastProps'
import { advanceBuild } from './streaming.js'

// Axis from the two end platforms in the OSM pier outline.
const x0 = -16281.63,
  z0 = -2922.66,
  yaw = Math.atan2(107.41, 194.59)
const sn = Math.sin(yaw),
  cs = Math.cos(yaw)
export const pierStation = 17698
export const approach = (s) => Math.abs(s - pierStation) < 24
export function pierPoint(u, v) {
  return {
    x: x0 + u * cs + v * sn,
    z: z0 - u * sn + v * cs,
    angle: yaw + Math.PI,
    s: pierStation,
    speed: 0,
  }
}
export const promenade = region.drive.promenade.map(([u, v]) => pierPoint(u, v))
export function angling(p) {
  const u = (p.x - x0) * cs - (p.z - z0) * sn,
    v = (p.x - x0) * sn + (p.z - z0) * cs
  return v > 58 && v < 180 && Math.abs(u) < 5.6
    ? yaw - ((u > 0 ? 1 : -1) * Math.PI) / 2
    : null
}
export function byStand({ x, z }) {
  return atStand(
    region.outfitter,
    (x - x0) * cs - (z - z0) * sn,
    (x - x0) * sn + (z - z0) * cs,
  )
}
export function byCafe({ x, z }) {
  return atWindow((x - x0) * cs - (z - z0) * sn, (x - x0) * sn + (z - z0) * cs)
}
export function onPier(x, z, r) {
  const u = Math.abs((x - x0) * cs - (z - z0) * sn),
    v = (x - x0) * sn + (z - z0) * cs
  if (v < -7 || v > 227 || u > 19) return null
  const edge = v < 22 ? 16 : v > 180 ? 17 : 5.6
  if (v > 222 - r || u > edge - r - 0.19) return false
  const stand = region.outfitter
  if (
    Math.abs((x - x0) * cs - (z - z0) * sn - stand.x) < 0.52 + r &&
    Math.abs(v - stand.z) < 2.7 + r
  )
    return false
  if (v > 180 && furniture((x - x0) * cs - (z - z0) * sn, v, r)) return false
  if (r > 0.5 && v > -4) return false
  if (pierBlocked((x - x0) * cs - (z - z0) * sn, v, r)) return false
  if (
    v > 22 &&
    v < 180 &&
    u > 4.36 - r &&
    Math.abs(((v + 4) % 20) - 10) < 1.62 + r
  )
    return false
  return true
}
// Bench placement, collision and seating all share the same local metre grid.
const benchRows = Array.from({ length: 8 }, (_, i) => 26 + i * 20)
const halves = [-0.61, 0.61]
function deckTable({ x, z, side }) {
  const at = (u, v) => {
    const { x, z } = pierPoint(u, v)
    return { x, z }
  }
  return {
    ...at(x, z),
    y: 0.806,
    uid: region.terrace.uid,
    aisle: serviceAisle({ x, z, side }, at),
    floor: 0.015,
  }
}
export function pierSeat(x, z) {
  const u = (x - x0) * cs - (z - z0) * sn
  const v = (x - x0) * sn + (z - z0) * cs
  if (v > 180) {
    const target = terraceSeat(u, v)
    return target
      ? {
          ...pierPoint(target.x, target.z),
          angle: yaw + target.angle,
          cam: yaw + target.cam,
          table: target.table && deckTable(target.table),
          pier: true,
          sunset: target.sunset,
        }
      : null
  }
  if (Math.abs(u) < 3.28 || Math.abs(u) > 4.4) return null
  const side = Math.sign(u)
  for (const row of benchRows) {
    if (Math.abs(v - row) > 1.61) continue
    const d = row + (v > row ? halves[1] : halves[0])
    const offset = side * 4.94
    return {
      x: x0 + offset * cs + d * sn,
      z: z0 - offset * sn + d * cs,
      angle: yaw + (side * Math.PI) / 2,
      cam: yaw + Math.PI + side * 0.94,
      pier: true,
    }
  }
  return null
}
export function pier(group) {
  advanceBuild({ build: buildPier(group) }, true)
}
export function* buildPier(group) {
  const dock = new T.Group(),
    m = new Batch(),
    boards = new Batch(),
    glass = new Batch(),
    rng = rand(762),
    uv = [],
    seats = [],
    rings = []
  dock.position.set(x0, 0, z0)
  dock.rotation.y = yaw
  group.add(dock)
  const white = 0xf3eee1,
    rail = 0xeae9e0,
    navy = 0x1c374d,
    dark = 0x362d28
  for (const [lo, hi, w] of [
    [-7, 22, 16],
    [22, 180, 5.6],
    [180, 222, 17],
  ]) {
    yield
    const span = hi - lo,
      mid = (hi + lo) / 2
    m.box(0, -0.28, mid, w * 2, 0.48, span, dark)
    buildBents(m, lo, hi, w)
    const n = Math.ceil(span / 0.244)
    for (let k = 0; k < n; k++) {
      const z = lo + (k * span) / n
      // The scan has five vertical boards. Map each physical plank to one
      // strip and vary the longitudinal phase to break up repeated knots.
      const u0 = (Math.floor(rng() * 5) + 0.011) / 5,
        u1 = u0 + 0.978 / 5
      const phase = rng()
      const a = phase - w / 1.82,
        b = phase + w / 1.82
      uv.push(u0, a, u1, a, u1, b, u0, a, u1, b, u0, b)
      boards.quad(
        [-w, 0, z],
        [-w, 0, z + span / n - 0.007],
        [w, 0, z + span / n - 0.007],
        [w, 0, z],
        [0xfff4e7, 0xe6dcd0, 0xf3eee7, 0xe0d7d0][Math.floor(rng() * 4)],
      )
    }
    for (const side of [-1, 1]) {
      const x = side * (w - 0.15)
      for (let z = lo; z < hi; z += 2.5) {
        m.box(x, 0.528, z, 0.133, 1.12, 0.121, white)
        if ((z - lo) % 10 === 0) railLight(m, x, z, side)
        if ((z - lo) % 5 === 0) {
          m.pole([x, -9, z], [x, -0.15, z], 0.28, 0.23, dark, 8)
          m.box(x, -0.56, z, 0.63, 0.28, 0.66, 0x635d54)
          if (z + 5 < hi)
            m.pole([x, -0.5, z], [x, -3.55, z + 5], 0.11, 0.11, 0x55463c, 4)
        }
      }
      m.box(x, 0.107, mid, 0.229, 0.211, span, 0x64503f)
      for (const h of [0.363, 0.709, 1.04])
        m.box(
          x - side * 0.088,
          h,
          mid,
          0.068,
          0.158,
          span,
          h > 1 ? rail : white,
        )
      m.box(x, 1.136, mid, 0.254, 0.061, span, white)
      for (const z of [lo, hi])
        if (z === 22 || z === 180 || z === 222) {
          const gap = z === 222 ? 0 : 5.6
          for (const h of [0.34, 0.7, 1.04])
            m.box(side * (w + gap) * 0.5, h, z, w - gap, 0.113, 0.1, white)
          for (let v = gap; v < w; v += 2)
            m.box(side * v, 0.54, z, 0.14, 1.1, 0.14, rail)
        }
    }
  }
  const floor = boards.mesh(dock, pierTimber(surface('pier-deck')), false)
  floor.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  yield
  const wind = yield* buildPierFronts(dock, m, glass)
  yield
  for (const side of [-1, 1]) {
    for (const z of benchRows) {
      const x = side * 5
      const rot = (-side * Math.PI) / 2
      for (const half of halves) seats.push([x, 0, z + half, rot])
      // Leave the sea view open between the low rescue ring stands.
      if (z === 26 || z === 166) {
        m.box(x, 0.795, z - 2, 0.135, 1.59, 0.148, white)
        m.box(x, 0.052, z - 2, 0.258, 0.105, 0.264, navy)
        m.box(x - side * 0.095, 1.55, z - 2, 0.245, 0.035, 0.078, navy)
        rings.push([x - side * 0.16, 1.21, z - 2, rot])
      }
    }
  }
  pierBench(placeProps(dock, 'pier-seat', seats))
  placeProps(dock, 'pier-ring', rings)
  m.mesh(dock, pierPaint(surface('pier-deck')))
  glass.mesh(dock, panes, false)
  // Return along the other side of the boardwalk. Keep a clear centre lane
  // and leave room at the ends for people stopping to watch the water.
  yield
  const surfers = lineup(dock, region.lineup, pierPoint)
  yield
  const people = region.locals.map(({ name, face, coat, tip }, i) => {
    const actor = walker(0xffebdc, null, false, face)
    dressLocal(actor, face, 0x364967, coat, i % 2 === 0)
    actor.bones.Head.getObjectByName('Driver').userData.cut((i + 1) % 3)
    dock.add(actor.root)
    const d = (i * 49 + 5) % 380
    const dir = d > 190 ? -1 : 1
    const x = dir * (1.36 + 0.32 * (i % 3)),
      z = 9 + Math.min(d, 380 - d)
    actor.root.position.set(x, 0.019, z)
    actor.root.rotation.y = dir > 0 ? 0 : Math.PI
    actor.root.scale.setScalar(0.95 + 0.025 * (i % 5))
    return {
      ...actor,
      tip,
      detail: crowdDetail(actor),
      dir,
      phase: i,
      speed: 1.21 + 0.061 * (i % 4),
      wait: 0,
      chat: 0,
      name,
    }
  })
  yield
  const cafe = yield* landingCafe(dock)
  dock.updateMatrix()
  group.userData.pier = (t, p, dt, action, lamp) => {
    const u = (p.x - x0) * cs - (p.z - z0) * sn,
      v = (p.x - x0) * sn + (p.z - z0) * cs
    wind(t)
    cafe(t, u, v, action, lamp)
    surfers(t, v)
    let closest = 2.25,
      contact = null
    people.forEach((a, i) => {
      const { root } = a,
        pt = root.position
      const d = Math.hypot(u - pt.x, v - pt.z)
      const talking = t < a.chat && d < 3
      const aside = T.MathUtils.smoothstep(3 - Math.abs(v - pt.z), 0, 2.5)
      const lane = a.dir * (1.36 + 0.32 * (i % 3))
      const target =
        lane +
        (Math.abs(u - lane) < 0.86
          ? aside * Math.sign(lane - u || a.dir) * 1.02
          : 0)
      const wait = t < a.wait || talking
      const x = pt.x,
        z = pt.z
      if (!wait) {
        const pace = a.speed * dt
        pt.x += T.MathUtils.clamp(target - x, -pace, pace)
        pt.z += a.dir * Math.sqrt(Math.max(0, pace * pace - (pt.x - x) ** 2))
        if (pt.z > 199 || pt.z < 9) {
          pt.z = T.MathUtils.clamp(pt.z, 9, 199)
          a.dir *= -1
          a.wait = t + 4 + i * 0.56
        }
      }
      const angle = talking
        ? Math.atan2(u - x, v - z)
        : wait
          ? z > 90
            ? 0
            : Math.sign(x) * 1.44
          : Math.atan2(pt.x - x, pt.z - z)
      const delta = angle - root.rotation.y
      root.rotation.y +=
        Math.atan2(Math.sin(delta), Math.cos(delta)) * (1 - Math.exp(-dt * 6))
      root.visible = d < 110
      if (!root.visible) return
      if (d < closest) {
        closest = d
        contact = {
          name: a.name,
          reply: a.tip,
          face: yaw + Math.atan2(u - x, v - z),
          talk: () => {
            a.chat = t + 4.5
          },
        }
      }
      a.phase += (Math.hypot(pt.x - x, pt.z - z) * phaseRate(0)) / root.scale.x
      a.detail(d, false)
      a.pose(t, a.phase, wait ? 0 : 1, 0, null, null, false, 0, 0, 0, dt)
      if (talking) a.bones.Head.rotation.x += 0.073 * Math.sin(t * 4.2)
    })
    return contact
  }
}
