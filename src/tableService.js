import * as T from 'three'
import { Batch } from './geometry'
import { walker } from './walker'
import { phaseRate } from './gait'
import { serverPose } from './dining'
import { drawProduct } from './stock'

// Transient mesh references stay outside the saved order and inventory.
import { cups } from './tableProps'
function plate(group, row) {
  const m = new Batch()
  let rim = 0
  const ring = (y, h, r, s, c) => m.pole([0, y, 0], [0, y + h, 0], r, s, c, 28)
  if (row.item === 'meal') {
    ring(0, 0.012, 0.106, 0.124, 0xd4c9aa)
    ring(0.012, 0.012, 0.124, 0, 0xfff6dc)
    const kind = row.presentation
    if (kind === 'bowl' || kind === 'fruit') {
      ring(0.016, 0.062, 0.061, 0.116, 0x86aaac)
      ring(0.078, 0.004, 0.116, 0.106, 0xe9f0e8)
      ring(0.078, 0.003, 0.106, 0, kind === 'fruit' ? 0x673752 : 0x768440)
      const shades =
        kind === 'fruit'
          ? [0x501d62, 0xb02d4a, 0xedb969, 0xeac99a, 0x436235]
          : [0xd19353, 0x81a34b, 0x4a652a, 0xeddabe, 0xad5247]
      for (let i = 0; i < 69; i++) {
        const t = i * 2.39996,
          d = 0.0116 * Math.sqrt(i)
        m.box(
          Math.cos(t) * d,
          0.092 - d * 0.068,
          Math.sin(t) * d,
          0.018,
          0.012,
          0.021,
          shades[i % shades.length],
          t,
        )
      }
    } else if (kind === 'wrap') {
      for (const s of [-1, 1]) {
        const a = [-0.057, 0.06, 0.039 * s],
          b = [0.058, 0.06, 0.039 * s]
        m.pole(a, b, 0.031, 0.035, 0xeabf87, 16)
        m.pole(b, [0.061, 0.06, 0.039 * s], 0.032, 0.029, 0x985a26, 16)
        for (let k = 0; k < 6; k++)
          m.box(
            0.062,
            0.06 + 0.017 * Math.sin(k),
            0.039 * s + 0.017 * Math.cos(k),
            0.004,
            0.014,
            0.012,
            [0xe4a232, 0xb33411, 0x688040][k % 3],
          )
      }
    } else if (['bun', 'chicken-bun', 'egg-bun'].includes(kind)) {
      ring(0.021, 0.029, 0.056, 0.072, 0xc17938)
      ring(
        0.05,
        0.013,
        0.072,
        0.071,
        kind === 'egg-bun'
          ? 0xffefd4
          : kind === 'chicken-bun'
            ? 0xcc803b
            : 0x673622,
      )
      m.box(
        0,
        0.066,
        0,
        0.114,
        0.009,
        0.118,
        kind === 'chicken-bun' ? 0xc2cf8f : 0xf7b93c,
        0.37,
      )
      for (const j of [-1, 0, 1])
        m.box(
          0,
          0.078,
          j * 0.032,
          0.147,
          0.012,
          0.025,
          kind === 'egg-bun' ? 0x923822 : 0x779646,
          j * 0.18,
        )
      ring(0.081, 0.019, 0.069, 0.07, 0xd18132)
      ring(0.1, 0.015, 0.07, 0.054, 0xe69942)
      ring(0.115, 0.006, 0.054, 0.036, 0xe69942)
      ring(0.121, 0.003, 0.036, 0, 0xd98535)
      for (let i = 0; i < 68; i++) {
        const r = Math.sqrt(i / 68) * 0.063,
          a = i * 2.39996
        const x = Math.cos(a) * r,
          z = Math.sin(a) * r,
          y = 0.1248 - r * r * 3.99
        m.pole(
          [x, y, z],
          [x + 0.003 * Math.cos(i), y, z + 0.003 * Math.sin(i)],
          0.0012,
          0.00065,
          i % 3 ? 0xffdfa2 : 0xeab573,
          5,
        )
      }
      for (let i = 0; i < 44; i++) {
        const tip = (j, r, y) => [
          Math.cos(j * 0.1428) * r,
          y,
          Math.sin(j * 0.1428) * r,
        ]
        m.quad(
          tip(i, 0.057, 0.072),
          tip(i + 1, 0.057, 0.072),
          tip(
            i + 1,
            0.082 + 0.006 * Math.cos(i),
            0.071 + 0.007 * Math.sin(i * 3),
          ),
          tip(
            i,
            0.082 + 0.006 * Math.cos(i - 1),
            0.071 + 0.007 * Math.sin((i - 1) * 3),
          ),
          i % 3 ? 0x82a742 : 0x9eb54f,
        )
      }
    } else if (kind === 'pancakes') {
      for (let i = 0; i < 3; i++)
        ring(0.023 + i * 0.018, 0.017, 0.09, 0.088, i % 2 ? 0xb4682c : 0xd69b56)
      for (let i = 0; i < 9; i++)
        m.box(
          0.054 * Math.cos(i * 2),
          0.081,
          0.043 * Math.sin(i * 2),
          0.017,
          0.014,
          0.018,
          [0x873649, 0x472848, 0x698b37][i % 3],
          i,
        )
    } else if (kind === 'toast' || kind === 'eggs' || kind === 'cheese-toast') {
      m.box(0, 0.034, 0, 0.153, 0.021, 0.129, 0xb5753c)
      m.box(
        0,
        0.049,
        0,
        0.145,
        0.011,
        0.12,
        kind !== 'eggs' ? 0x8ba646 : 0xedd09b,
      )
      for (const s of [-1, 1]) {
        if (kind === 'cheese-toast') {
          m.box(0.036 * s, 0.067, 0, 0.062, 0.023, 0.1, 0xffe1af)
          for (let j = -2; j <= 2; j++)
            m.box(
              0.036 * s,
              0.079,
              j * 0.016,
              0.06,
              0.002,
              0.004,
              0xb46b36,
              0.14,
            )
          continue
        }
        m.pole(
          [0.036 * s, 0.055, 0],
          [0.036 * s, 0.063, 0],
          0.039,
          0.039,
          0xfff2d9,
          13,
        )
        m.pole(
          [0.036 * s, 0.064, 0],
          [0.036 * s, 0.076, 0],
          0.021,
          0.016,
          0xffb11f,
          13,
        )
      }
    } else if (kind === 'bagel') {
      for (let i = 0; i < 18; i++) {
        const p = (j) => [
          0.056 * Math.cos((j * Math.PI) / 9),
          0.048,
          0.056 * Math.sin((j * Math.PI) / 9),
        ]
        m.pole(p(i), p(i + 1), 0.034, 0.034, i % 3 ? 0xb86622 : 0xe59244, 10)
        m.box(
          p(i)[0],
          0.081,
          p(i)[2],
          0.014,
          0.01,
          0.044,
          i % 2 ? 0x82943b : 0x647328,
          (i * Math.PI) / 9,
        )
      }
    } else
      for (const [i, c] of [
        0xd9a45e, 0x659743, 0xdfb195, 0xeab653, 0xb34e24, 0xf4c57b,
      ].entries())
        m.box(
          0,
          0.034 + i * 0.014,
          0,
          0.15 - i * 0.002,
          0.017,
          0.13,
          c,
          i * 0.047,
        )
  } else if (row.presentation === 'smoothie') {
    ring(0, 0.174, 0.04, 0.051, parseInt((row.color || '#b27643').slice(1), 16))
    ring(0.174, 0.003, 0.052, 0.048, 0xfff6e0)
    m.pole([0, 0.174, 0.01], [0.049, 0.252, 0.013], 0.004, 0.004, 0xf7e7c4, 9)
  } else if (row.item === 'water') drawProduct(m, 'water', 0, 0, 0)
  else {
    const iced = row.presentation === 'iced'
    const h = iced
      ? 0.156
      : row.presentation === 'demitasse'
        ? 0.063
        : row.selected?.Size === 'Large'
          ? 0.117
          : 0.091
    rim = h + 0.014
    // The origin is at the base of the vessel. Only the cup leaves the table.
    ring(0.001, 0.009, 0.031, 0.033, 0xddc9a9)
    ring(0.009, 0.002, 0.033, 0.033, 0xf4e5cb)
    ring(
      0.01,
      h,
      0.033,
      0.052,
      iced ? parseInt((row.color || '#b27643').slice(1), 16) : 0xfaf3dd,
    )
    ring(h + 0.01, 0.002, 0.052, 0.046, 0xfff5d6)
    ring(
      h + 0.012,
      0.001,
      0.046,
      0,
      iced ? 0x5d2523 : parseInt((row.color || '#b27643').slice(1), 16),
    )
    if (!iced) {
      const handle = (t) => [
        0.037 + 0.033 * Math.sin(t),
        0.009 + h * (0.51 - 0.288 * Math.cos(t)),
        0,
      ]
      for (let i = 0; i < 14; i++)
        m.pole(
          handle((Math.PI * i) / 14),
          handle((Math.PI * (i + 1)) / 14),
          0.0055,
          0.0055,
          0xfff3de,
          10,
        )
      // Nested milk leaves drawn just over the crema.
      for (let side of [-1, 1])
        for (let i = 0; i < 8; i++) {
          const leaf = (u, w) => [
            side * (0.032 - 0.0021 * i) * Math.sin(u * 2.5),
            h + 0.0136,
            0.024 -
              0.006 * i -
              0.011 * u +
              0.005 * Math.sin(u * 4.2) +
              w * 0.0038 * Math.sin(Math.PI * u),
          ]
          for (let j = 0; j < 10; j++)
            m.quad(
              leaf(j / 10, 0),
              leaf(j / 10, 1),
              leaf((j + 1) / 10, 1),
              leaf((j + 1) / 10, 0),
              0xffebc9,
            )
        }
      m.pole(
        [0, h + 0.014, -0.031],
        [0, h + 0.014, 0.028],
        0.0007,
        0.0018,
        0xffe5c1,
        6,
      )
    } else
      for (let i = -1; i <= 1; i++)
        m.box(i * 0.018, h + 0.015, 0.012 * i, 0.017, 0.013, 0.017, 0xd3bfb1, i)
  }
  const mesh = m.mesh(group)
  mesh.userData.rim = rim
  mesh.name = 'Table/' + row.id
  return mesh
}
export function diningRoom(parent) {
  const group = new T.Group()
  parent.add(group)
  let actor,
    tray,
    current,
    returning,
    items = []
  return (t, dt, action, seat, dishes) => {
    const job = action?.delivery
    const rows = job?.rows || seat?.order
    if (current !== rows) {
      items.forEach((m) => {
        group.remove(m)
        m.geometry.dispose()
      })
      items = (rows || []).map((row) => plate(group, row))
      current = rows
    }
    if (job && !actor) {
      actor = walker(0xffebdb, 0x20534c, false, 2, 'Table service')
      actor.root.name = 'Table server'
      group.add(actor.root)
      const m = new Batch()
      m.box(0, 0, 0, 0.58, 0.022, 0.48, 0x643c24)
      m.box(0, 0.013, 0, 0.56, 0.006, 0.46, 0xb48759)
      tray = m.mesh(group)
    }
    if (job) returning = { job, elapsed: 0 }
    if (!seat) clearServer()
    if (!rows && !returning) return
    let pose,
      place = 1
    if (returning) {
      const route = returning.job
      if (!job) returning.elapsed += dt
      const returnTime = Math.max(0, returning.elapsed - 0.52)
      const age = job ? action.age : route.prep + route.walk - returnTime
      pose = serverPose(route, age)
      const moving = age > route.prep && age < route.prep + route.walk
      // Turn toward the aisle before stepping away, then walk forward.
      const turn = Math.min(1, returning.elapsed / 0.55)
      const target =
        returnTime < 0.36
          ? serverPose(route, route.prep + route.walk - 0.36).yaw
          : pose.yaw
      const heading = route.heading ?? (-route.side * Math.PI) / 2
      const arc = target + Math.PI - heading
      const yaw = job
        ? pose.yaw
        : heading +
          Math.atan2(Math.sin(arc), Math.cos(arc)) *
            turn *
            turn *
            (3 - 2 * turn)
      // Smoothly cross the sill to the outdoor slab. A locked ankle
      // during stance keeps the foot in world space while rounding the corner.
      const door = route.threshold
      const outside = door
        ? T.MathUtils.smoothstep(
            (pose.x - door.x) * door.direction,
            -0.38,
            0.38,
          )
        : 0
      const floor = route.table.floor ?? 0.124 - 0.09 * outside
      actor.root.position.set(pose.x, floor, pose.z)
      actor.root.rotation.y = yaw
      actor.root.visible = age >= route.prep - 0.36
      actor.pose(
        t,
        phaseRate(0) * (job ? pose.d : route.walk * 1.5 - pose.d),
        moving ? 1 : 0,
        0,
        null,
        null,
        false,
        0,
        0,
        0,
        dt,
      )
      tray.visible = !!job && actor.root.visible
      place = job ? pose.place : 1
      if (job) {
        tray.position.set(
          pose.x + Math.sin(yaw) * 0.42,
          1.1 + floor - 0.12 * place,
          pose.z + Math.cos(yaw) * 0.42,
        )
        tray.rotation.y = yaw
        for (const side of [-1, 1])
          actor.grip(
            new T.Vector3(0.229 * side, 0.995 - 0.12 * place, 0.388),
            side < 0 ? 'Right' : 'Left',
            1,
            'cup',
            // Fingers under the tray's edge, thumb over it.
            {
              // Near its side, at the height it is drawn.
              at: new T.Vector3(0.265 * side, 1.1 - 0.12 * place, 0.38),
              up: new T.Vector3(0, 1, 0),
              pinch: 0.022,
              rim: 0.01,
              face: new T.Vector3(-side, 0, 0.9).normalize(),
              facing: 0.8,
            },
          )
      }
      if (!job && age < route.prep - 0.4) clearServer()
    }
    items.forEach((mesh, i) => {
      const dish = rows[i],
        table = seat.table
      const selected = action?.serial != null && action.serial === dish.serial
      mesh.visible = job
        ? tray.visible
        : dishes.some((d) => d.serial === dish.serial) &&
          !(
            selected &&
            !mesh.userData.rim &&
            dish.item !== 'meal' &&
            action.pct > 0.08 &&
            action.pct < 0.9
          )
      if (!mesh.visible) return
      const u = i % 2 ? -1 : 1,
        v = i >= 2 ? -1 : 1
      const angle = seat.angle,
        c = Math.cos(angle),
        s = Math.sin(angle)
      const reach = table.aisle ? 0.29 : 0.186
      const target = new T.Vector3(
        table.x - u * 0.149 * c + v * reach * s,
        table.y,
        table.z + u * 0.149 * s + v * reach * c,
      )
      mesh.rotation.set(0, angle, 0)
      if (selected && dish.item === 'coffee' && mesh.userData.rim)
        cups.set(action, mesh)
      if (job) {
        const from = new T.Vector3(u * 0.134, 0.018, v * 0.113)
          .applyQuaternion(tray.quaternion)
          .add(tray.position)
        target.lerp(from, 1 - place)
      }
      mesh.position.copy(target)
    })
    function clearServer() {
      returning = null
      if (actor) actor.root.visible = tray.visible = false
    }
  }
}
