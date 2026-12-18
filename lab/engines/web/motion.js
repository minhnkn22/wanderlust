import { corner, rackInput } from '../../../src/handling.js'
const { sin, cos, atan2, atan, PI, hypot } = Math
const clamp = (v, a, b) => Math.max(a, Math.min(b, v))
const face = (x, z) => atan2(-x, -z)
export function createMotion(scene) {
  const {
    grade,
    axis,
    extent,
    curb,
    parking: [px, pz],
    model,
    bays,
    trees,
  } = scene
  if (
    scene.version !== 1 ||
    !(
      axis > curb &&
      curb > 0 &&
      Math.abs(grade) < 0.2 &&
      extent > 30 &&
      model.axle > 0
    )
  )
    throw Error('Invalid block dimensions')
  const player = {},
    car = {}
  const start = (index = 0) => {
    Object.assign(car, {
      x: px,
      z: pz,
      angle: 0,
      heading: 0,
      rack: 0,
      speed: 0,
    })
    Object.assign(player, {
      view: index,
      drive: index === 2,
      x: -9.2,
      z: 0,
      yaw: -PI / 2,
      pitch: 0,
      phase: 0,
      walking: false,
      dir: -PI / 2,
      lift: 0,
      vy: 0,
      orbit: 0,
    })
    if (index === 1) Object.assign(player, { x: -8, z: 0 })
    if (index === 2) Object.assign(car, { x: -axis + 1.85, z: 32 })
    if (index === 3) Object.assign(player, { x: 1.2, z: 0 })
    if (index === 4)
      Object.assign(player, {
        x: -9.7,
        z: -19,
        yaw: face(3.7, 28),
        pitch: 0.02,
      })
  }
  start()
  function ground(x, z) {
    if (x >= -0.42 && Math.abs(z) < 1.2) return 0.13
    return grade * z + (x > -curb || x < curb - axis * 2 ? 0.113 : -0.018)
  }
  function overlap(x, z, o, r) {
    const dx = x - o.x,
      dz = z - o.z,
      s = sin(o.angle),
      c = cos(o.angle)
    return (
      Math.abs(dx * c - dz * s) < 1.02 + r &&
      Math.abs(dz * c + dx * s) < 2.39 + r
    )
  }
  function blocked(x, z, r, foot) {
    if (Math.abs(z) > extent - r || x < -axis * 2 + (foot ? 1 : curb) + r)
      return true
    if (foot) {
      if (
        (x > -1 - r && Math.abs(z) > 0.92 - r && x < 0.5 + r) ||
        x > 7.56 - r ||
        (x > 0 && Math.abs(z) > 2.58 - r)
      )
        return true
      if (overlap(x, z, car, r)) return true
      if (trees.some((t) => hypot(x + curb - 0.68, z - t) < r + 0.23))
        return true
    } else if (x > -curb - r) return true
    return bays.some((b) => overlap(x, z, { x: px, z: b, angle: 0 }, r))
  }
  const nearby = () => hypot(car.x - player.x, car.z - player.z) < 4
  function board() {
    if (player.drive) {
      if (Math.abs(car.speed) > 0.8) return 'Brake to a stop first'
      for (const d of [-1.65, 1.65, -2.4, 2.4]) {
        const x = car.x + d * cos(car.angle),
          z = car.z - d * sin(car.angle)
        if (!blocked(x, z, 0.24, true)) {
          Object.assign(player, {
            drive: false,
            view: 1,
            x,
            z,
            yaw: car.angle,
            pitch: 0,
            dir: car.angle,
          })
          car.speed = 0
          return
        }
      }
      return 'Move clear of the curb'
    }
    if (!nearby()) return 'Walk up to the white Model Y or press 3 to drive'
    Object.assign(player, {
      drive: true,
      view: 2,
      orbit: 0,
      pitch: 0,
      lift: 0,
      vy: 0,
    })
  }
  function look(dx, dy) {
    const key = player.drive ? 'orbit' : 'yaw'
    player[key] += dx
    player.pitch = clamp(player.pitch + dy, -1.14, 1.14)
  }
  function tick(dt, keys) {
    const down = (k) => +keys.has(k)
    look(
      dt * 1.55 * (down('ArrowLeft') - down('ArrowRight')),
      dt * (down('ArrowUp') - down('ArrowDown')),
    )
    const f = down('KeyW') - down('KeyS'),
      side = down('KeyA') - down('KeyD')
    if (player.drive) {
      const hand = keys.has('Space')
      const a = hand ? 0 : f * car.speed < 0 ? 8 : f < 0 ? 3.2 : 5
      const coast = hand ? 10 : f ? 0 : 1.7
      const v = clamp(
        Math.sign(car.speed) * Math.max(0, Math.abs(car.speed) - coast * dt) +
          f * a * dt,
        -7,
        18,
      )
      car.rack = rackInput(car.rack, side, dt, 'arcade')
      const m = corner(
        model,
        'arcade',
        dt,
        v,
        car.angle,
        car.heading,
        car.rack,
        hand,
        false,
        0,
      )
      let x = car.x - sin(m.heading) * m.speed * dt,
        z = car.z - cos(m.heading) * m.speed * dt
      if (
        [-1.49, 0, 1.49].some((d) =>
          blocked(x + d * sin(m.angle), z + d * cos(m.angle), 0.97, false),
        )
      ) {
        car.speed = 0
        return 'Reverse or use R to reset'
      }
      Object.assign(car, {
        x,
        z,
        angle: m.angle,
        heading: m.heading,
        speed: m.speed,
      })
      return
    }
    if (player.view === 0 && (f || side)) player.view = 1
    if (keys.has('Space') && player.lift === 0) player.vy = 3.8
    player.vy -= dt * 9.81
    player.lift = Math.max(0, player.lift + player.vy * dt)
    if (!player.lift) player.vy = 0
    const speed = down('ShiftLeft') ? 3.8 : 1.78,
      d = (dt * speed) / Math.max(1, hypot(f, side))
    const s = sin(player.yaw),
      c = cos(player.yaw)
    let dx = (-s * f - c * side) * d,
      dz = (-c * f + s * side) * d
    if (blocked(player.x + dx, player.z, 0.24, true)) dx = 0
    if (blocked(player.x, player.z + dz, 0.24, true)) dz = 0
    player.x += dx
    player.z += dz
    player.walking = !!(dx || dz)
    if (player.walking) {
      player.dir = face(dx, dz)
      player.phase = (player.phase + hypot(dx, dz) / 1.52) % 1
    }
  }
  function frame(light) {
    const { x, z, yaw, pitch, drive, view, lift } = player
    const h = ground(x, z) + lift
    const aim = drive ? car.angle + player.orbit : yaw
    const dx = -sin(aim) * cos(pitch),
      dz = -cos(aim) * cos(pitch),
      dy = sin(pitch)
    let camera
    const first = view === 3 || view === 4 || (!drive && x > -2.4)
    if (view === 0) {
      const eye = [-16.65, 4.45, -5.8]
      const angle = aim - 0.415
      camera = [
        ...eye,
        eye[0] - sin(angle) * cos(pitch),
        eye[1] + sin(pitch + 0.131),
        eye[2] - cos(angle) * cos(pitch),
        62,
      ]
    } else if (first)
      camera = [x, h + 1.63, z, x + dx, h + 1.63 + dy, z + dz, 66]
    else {
      const a = drive ? car.x : x,
        b = drive ? car.z : z,
        y = drive ? grade * b + 1.02 : h + 1.12
      const distance = drive ? 6.88 : 3.45
      const eyeX = clamp(a - dx * distance, -axis * 2 + 1.15, -1.05),
        eyeZ = b - dz * distance
      camera = [
        eyeX,
        Math.max(
          ground(eyeX, eyeZ) + 0.46,
          y + (drive ? 1.86 : 0.86) - dy * distance,
        ),
        eyeZ,
        a + dx * 1.35,
        y + dy,
        b + dz * 1.35,
        drive ? 61 : 59,
      ]
    }
    return [
      ...camera,
      car.x,
      car.z * grade - 0.018,
      car.z,
      -atan(grade * cos(car.angle)),
      car.angle,
      -atan(grade * sin(car.angle)),
      light,
      x,
      h,
      z,
      player.dir + PI,
      +(view !== 0 && !first && !drive),
      player.walking ? player.phase : -1,
    ]
  }
  return { player, car, nearby, start, tick, look, board, frame, ground }
}
