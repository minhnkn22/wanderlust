import { composition } from './director'
import { MathUtils } from 'three'

const { damp, clamp } = MathUtils
// Stabilized tracking rig in vehicle space. Keep the camera off the ground
// and let the player hold a composition through bends without holding the mouse.
export function trackingRig() {
  let elapsed = 0,
    cinema = false
  let pan, tilt, radius, target, heading
  function reset(auto = false) {
    cinema = auto
    elapsed = 0
    pan = 0.68
    tilt = 0.128
    target = radius = 5.72
    heading = null
  }
  reset()
  return {
    reset,
    get cinema() {
      return cinema
    },
    rotate(dx, dy) {
      cinema = false
      pan -= dx * 0.005
      tilt = clamp(tilt + dy * 0.004, -1.56, 1.56)
    },
    zoom(amount) {
      cinema = false
      target = clamp(
        target * Math.exp(clamp(amount, -250, 250) * 0.0014),
        3.15,
        16,
      )
    },
    place(camera, car, dt, obstructed, side, ground, floor = 0) {
      const shot = composition(elapsed, car.speed, side)
      if (cinema) {
        elapsed += dt
        pan = damp(pan, shot.pan, 2.4, dt)
        tilt = damp(tilt, shot.tilt, 2.4, dt)
        target = shot.radius
      }
      radius = damp(radius, target, 9, dt)
      if (heading === null) heading = car.angle
      const change = car.angle - heading
      heading +=
        Math.atan2(Math.sin(change), Math.cos(change)) *
        (1 - Math.exp(-13 * dt))
      const a = heading + pan
      const slope = Math.max(tilt, -0.21)
      const sx = Math.sin(a) * Math.cos(slope),
        sz = Math.cos(a) * Math.cos(slope)
      let distance = radius
      if (obstructed)
        for (let k = 2.8; k < radius; k += 0.32) {
          if (obstructed(car.x + sx * k, car.z + sz * k, 0.13)) {
            distance = Math.max(2.8, k - 0.27)
            break
          }
        }
      camera.position.set(
        car.x + sx * distance,
        floor + Math.max(0.25, 0.85 + Math.sin(tilt) * distance),
        car.z + sz * distance,
      )
      camera.rotation.set(-tilt, a, 0, 'YXZ')
      if (cinema) {
        const pos = camera.position
        if (ground) pos.y = Math.max(pos.y, ground(pos.x, pos.z) + 0.45)
        camera.lookAt(car.x, floor + 0.85 + 0.046 * distance, car.z)
      }
      camera.fov = cinema ? shot.fov : 35
    },
  }
}

// Read the canvas immediately after presentation so the normal rendering
// loop never needs preserveDrawingBuffer or a second full-size target.
export function photograph(canvas, toast) {
  canvas.toBlob((blob) => {
    if (!blob) {
      toast('Could not save photo')
      return
    }
    const link = document.createElement('a')
    link.href = URL.createObjectURL(blob)
    link.download =
      'Wanderlust-' + new Date().toISOString().replaceAll(':', '-') + '.png'
    link.click()
    setTimeout(() => URL.revokeObjectURL(link.href), 30000)
    toast('Photo captured')
  })
}
