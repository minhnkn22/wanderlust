import { localEnd } from './mileGround'
import { seaWind } from './weather'
import * as T from 'three'
import { Batch, rand } from './geometry'
import { sign } from './world'

// Timber lifeguard stands with walk-up steps, a flag and beach equipment.
export function hasStand(start, along) {
  if (
    start > localEnd ||
    start === 16416 ||
    start === 17568 ||
    (start % 1152 !== 288 && start !== 15264)
  )
    return false
  return along(start + 113).coast <= 105
}
export function strand(group, start, along, height) {
  if (!hasStand(start, along)) return
  const a = along(start + 113)

  const r = rand(start + 77)
  const stand = new T.Group(),
    m = new Batch()
  stand.position.set(
    a.x - 17.9 * Math.cos(a.angle),
    -0.09,
    a.z + 17.9 * Math.sin(a.angle),
  )
  stand.rotation.y = a.angle - 0.12
  group.add(stand)
  // The sand falls away from the road, so each umbrella stands on its own spot.
  const c = Math.cos(stand.rotation.y),
    s = Math.sin(stand.rotation.y)
  const { x: ox, y: oy, z: oz } = stand.position
  const on = (sand) => (x, z) =>
    sand(ox + x * c + z * s, oz - x * s + z * c) - oy
  const towels = furnishStand(stand, m, r, on(height))
  // The drawn sand is known once its tiles are, and lies some centimetres off.
  let laid = false
  const fit = (p, drawn) => {
    if (laid || Math.hypot(p.x - ox, p.z - oz) > 110) return
    laid = true
    layTowels(stand, towels, on(drawn))
  }
  fit.at = stand.position
  fit.stands = true
  ;(group.userData.canopies ??= []).push(fit)
  group.userData.breeze = stand.userData.breeze
}
// `ground` gives the sand's height at a place beside the stand, for umbrellas
// around it. Without it there are none. Returns where their towels go.
export function furnishStand(stand, m, r, ground = null) {
  const ice = 0x9dc4cb,
    slate = 0x55737b,
    sand = 0xead9b6,
    chalk = 0xf3f2e9
  for (const s of [-1, 1]) {
    for (const k of [-1, 1])
      m.box(s * 1.45, 0.95, k * 1.37, 0.206, 2.52, 0.206, slate)
    m.pole([-1.45, 0.23, s * 1.37], [1.45, 1.88, s * 1.37], 0.068, 0.068, sand)
    m.pole([1.45, 0.23, s * 1.37], [-1.45, 1.88, s * 1.37], 0.068, 0.068, sand)
  }
  for (let i = 0; i < 24; i++)
    m.box(0, 2.04, -2.07 + i * 0.18, 4.5, 0.159, 0.168, ice)
  m.box(0.45, 3.33, 0, 2.86, 2.4, 2.91, ice)
  m.box(0.45, 3.77, 0, 2.89, 1.084, 2.94, 0x284758)
  m.box(0.45, 3.22, 0, 3, 0.076, 3.05, chalk)
  for (let i = 0; i < 6; i++)
    m.box(0.45, 2.2 + i * 0.17, 0, 2.88, 0.025, 2.94, 0x7fa9b7)
  for (const s of [-1, 1]) {
    for (let k = 0; k < 4; k++) {
      m.box(-0.94 + 0.926 * k, 3.79, s * 1.48, 0.072, 1.17, 0.065, chalk)
      m.box(0.45 + s * 1.46, 3.79, -1.43 + 0.94 * k, 0.068, 1.16, 0.068, chalk)
      m.box(-2.19 + k * 1.45, 2.57, s * 2.04, 0.087, 1, 0.087, chalk)
    }
    for (let j = 0; j < 2; j++)
      m.box(0, 2.59 + j * 0.43, s * 2.04, 4.5, 0.068, 0.067, chalk)
    m.box(-2.19, 2.59 + s * 0.25, 0, 0.07, 0.072, 4.14, chalk)
  }
  for (let i = 0; i < 10; i++)
    m.box(2.29 + 0.26 * i, 1.94 - i * 0.21, 0, 0.29, 0.109, 1.07, sand)
  for (const k of [-1, 1]) {
    m.pole([2.16, 2.09, k * 0.54], [4.85, -0.08, k * 0.54], 0.064, 0.064, slate)
    m.pole([2.16, 3.03, k * 0.54], [4.85, 0.87, k * 0.54], 0.043, 0.043, ice)
    m.box(4.72, 0.47, k * 0.54, 0.08, 1.04, 0.08, slate)
  }
  m.box(0.29, 4.55, 0, 3.96, 0.145, 3.69, slate)
  m.box(0.29, 4.66, 0, 4, 0.087, 3.76, chalk)
  m.pole([1.27, 4.6, -1], [1.27, 6.46, -1], 0.037, 0.017, slate)
  const cloth = new T.PlaneGeometry(1.18, 0.63, 12, 2)
  const mat = new T.MeshLambertMaterial({ side: T.DoubleSide, color: 0xff5427 })
  mat.userData.local = true
  const flag = new T.Mesh(cloth, mat)
  flag.position.set(1.855, 6.04, -1)
  stand.add(flag)
  stand.userData.breeze = (t) => {
    const a = cloth.attributes.position
    for (let i = 0; i < a.count; i++)
      a.setZ(
        i,
        (a.getX(i) + 0.59) *
          (0.108 + 0.17 * seaWind.value) *
          Math.sin(a.getX(i) * 6.4 - t * 5 + a.getY(i)),
      )
    a.needsUpdate = true
  }
  sign(
    stand,
    'LIFEGUARD',
    0.45,
    2.73,
    1.48,
    2.35,
    0.45,
    '#efe8d4',
    '#d72b24',
    0,
  )
  sign(
    stand,
    'LIFEGUARD',
    1.91,
    2.73,
    0,
    2.35,
    0.45,
    '#efe8d4',
    '#d72b24',
    1.57,
  )
  const towels = []
  if (ground)
    for (let i = 0; i < 5; i++) {
      const x = r() * 6 - 3,
        z = (i % 2 ? -1 : 1) * (10 + r() * 26)
      const col = [0xe9582f, 0x127c99, 0xffb436, 0xf37757, 0x279888][i]
      const y = ground(x, z)
      m.pole([x, y - 0.3, z], [x, y + 2.34, z], 0.03, 0.024, sand)
      const pt = (t, j) => [
        x + t * Math.cos((j * Math.PI) / 8),
        y + 2.405 - 0.28 * t * t,
        z + t * Math.sin((j * Math.PI) / 8),
      ]
      for (let j = 0; j < 16; j++) {
        m.tri(pt(0, j), pt(0.81, j), pt(0.81, j + 1), j % 2 ? chalk : col)
        m.quad(
          pt(0.81, j),
          pt(1.44, j),
          pt(1.44, j + 1),
          pt(0.81, j + 1),
          j % 2 ? chalk : col,
        )
      }
      towels.push({ x, z, col })
    }
  m.mesh(stand)
  return towels
}

// Two towels under each umbrella, laid on the sand as it is drawn.
function layTowels(stand, towels, ground) {
  const m = new Batch(),
    chalk = 0xf3f2e9,
    thick = 0.02
  for (const { x, z, col } of towels)
    for (const s of [-1, 1]) {
      const paint = s === 1 ? col : chalk
      const side = (u, v, lift) => [x + u, ground(x + u, z + v) + lift, z + v]
      const near = 0.66 * s - 0.47,
        far = near + 0.94
      // Short lengths, so that a towel lies on the slope.
      const ends = [-1.15, -0.77, -0.38, 0, 0.38, 0.786, 0.854, 1.15]
      for (let j = 1; j < ends.length; j++) {
        const a = ends[j - 1],
          b = ends[j]
        m.quad(
          side(a, near, thick),
          side(a, far, thick),
          side(b, far, thick),
          side(b, near, thick),
          j === 6 ? (s === 1 ? chalk : col) : paint,
        )
        m.quad(
          side(a, far, thick),
          side(a, far, 0),
          side(b, far, 0),
          side(b, far, thick),
          paint,
        )
        m.quad(
          side(b, near, thick),
          side(b, near, 0),
          side(a, near, 0),
          side(a, near, thick),
          paint,
        )
      }
      for (const [u, a, b] of [
        [-1.15, near, far],
        [1.15, far, near],
      ])
        m.quad(
          side(u, a, thick),
          side(u, a, 0),
          side(u, b, 0),
          side(u, b, thick),
          paint,
        )
    }
  m.mesh(stand)
}

export {
  strandAt,
  strandLayout,
  strandGates,
  strandState,
  strandRoute,
  strandOut,
} from './strandWalk.js'
