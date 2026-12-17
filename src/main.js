import { background } from './background.js'
import { gulls, tireTracks } from './effects'
import './style.css'
import * as T from 'three'
import { world, cross, road, width, last } from './world'
import { bend } from './geometry'
import { sky } from './sky'
import { car, streetCar, models } from './cars'
import { el, hud, nearest, toast } from './hud'
import { sound, toggle } from './sound'

export function classic() {
  const renderer = new T.WebGLRenderer({
    antialias: true,
    powerPreference: 'high-performance',
  })
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFShadowMap
  el('game').appendChild(renderer.domElement)
  let resolution = 1
  const scene = new T.Scene(),
    camera = new T.PerspectiveCamera(54, 1, 0.08, 1100)
  function resize() {
    renderer.setPixelRatio(resolution * Math.min(devicePixelRatio, 1.5))
    renderer.setSize(innerWidth, innerHeight)
    camera.aspect = innerWidth / innerHeight
    camera.updateProjectionMatrix()
  }
  resize()
  addEventListener('resize', resize)
  const light = sky(scene, renderer),
    terrain = world(scene)
  const birds = gulls(scene),
    tracks = tireTracks(scene)
  const player = { x: 2.08, z: 0, angle: 0, speed: 0 }
  const rides = models.map((_, i) => car(i))
  let selection = 0,
    ride = rides[0],
    model = models[0],
    paused = false,
    mode = 0
  scene.add(ride.root)
  const traffic = Array.from({ length: 22 }, (_, i) => {
    const vehicle = streetCar(
      i % 3,
      [0xebe7df, 0x294051, 0xf2ac4c, 0x4e8493, 0x7c3031, 0x858387][i % 6],
    )
    scene.add(vehicle.root)
    const side = i % 2 ? 1 : -1
    vehicle.root.position.z = i < 12 ? -249 + i * 47 : -252 + (i - 12) * 53
    return {
      ...vehicle,
      side,
      col: i < 12 ? 0 : 1 + Math.floor((i - 12) / 3),
      lane: i < 12 ? 6 : 3,
      velocity: side * (9 + (side === 1 ? 1 : 0)),
    }
  })
  function trafficStep(dt) {
    for (const t of traffic) {
      const p = t.root.position
      const dist = (p.z - player.z) * t.side
      if (Math.abs(p.x - player.x) > 2.2 || dist < 0 || dist > 7)
        p.z -= dt * t.velocity
      if (p.z > player.z + 285) p.z -= 570
      if (p.z < player.z - 285) p.z += 570
      p.x = road(t.col, p.z) + t.side * t.lane
      t.root.visible = Math.abs(p.x - player.x) + Math.abs(p.z - player.z) < 241
      t.animate(
        { speed: Math.abs(t.velocity) },
        dt,
        time,
        Math.hypot(p.x - player.x, p.z - player.z),
      )
      t.root.rotation.y = (t.side < 0 ? Math.PI : 0) + slope(t.col, p.z)
    }
  }
  function slope(j, z) {
    return Math.atan((road(j, z + 1) - road(j, z - 1)) / 2)
  }
  const keys = new Set()
  let intro = 0.14,
    steering = 0,
    heading = 0,
    pitch = 0,
    orbit = 0,
    dragging = false,
    camAngle = 0,
    time = 0
  function reset() {
    const { row, col, horizontal } = nearest(player.x, player.z)
    if (horizontal) {
      player.x = clamp(player.x, bend(cross(row)) + 2, last * width - 2)
      player.z = cross(row) + 2.9
      player.angle = player.x > width * last - 10 ? Math.PI / 2 : -Math.PI / 2
    } else {
      player.x = road(col, player.z) + 2
      player.angle = slope(col, player.z)
    }
    camAngle = heading = player.angle
    pitch = orbit = steering = player.speed = 0
    toast('Back on the road')
  }
  function changeCamera() {
    mode = (mode + 1) % 3
    pitch = orbit = 0
    toast(['Chase view', 'Wide view', 'Hood view'][mode])
  }
  function pause() {
    paused = !paused
    el('panel').hidden = !paused
    keys.clear()
    sound(0, paused, false)
    if (paused) el('resume').focus()
    else document.activeElement.blur()
  }
  el('resume').onclick = el('pause').onclick = pause
  el('camera').onclick = changeCamera
  el('audio').onclick = toggle
  addEventListener('keydown', (e) => {
    if (e.code === 'Space' || e.code.startsWith('Arrow')) e.preventDefault()
    if (e.repeat) return
    if (e.code === 'Escape' || e.code === 'KeyP') {
      pause()
      return
    }
    if (paused) return
    keys.add(e.code)
    if (e.code === 'Home') intro = orbit = pitch = 0
    if (e.code === 'KeyR') reset()
    if (e.code === 'KeyC') changeCamera()
    if (e.code === 'KeyV')
      toast('Visit Swell Rentals in California mode to change cars')
    if (e.code === 'KeyM') toggle()
    if (
      e.code === 'KeyH' &&
      el('audio').getAttribute('aria-pressed') === 'false'
    )
      toast('Horn muted · M for sound')
  })
  addEventListener('keyup', (e) => keys.delete(e.code))
  addEventListener('blur', () => {
    keys.clear()
    dragging = false
  })
  background(() => previous, frame)
  renderer.domElement.onpointerdown = (e) => {
    dragging = true
    renderer.domElement.setPointerCapture(e.pointerId)
  }
  addEventListener('pointermove', (e) => {
    if (dragging && !paused) {
      orbit -= e.movementX * 0.007
      pitch = clamp(pitch - e.movementY * 0.004, -1.55, 1.83)
    }
  })
  addEventListener('pointerup', () => (dragging = false))
  const held = (a) => Number(keys.has(a))
  const clamp = T.MathUtils.clamp,
    damp = T.MathUtils.damp
  function drive(dt) {
    const gas = held('KeyW'),
      reverse = held('KeyS')
    const turn = held('KeyA') - held('KeyD')
    const hand = keys.has('Space')
    let { speed, x, z, angle } = player
    const sand = x < bend(z) - 14
    steering = damp(steering, turn, turn ? 6 : 10, dt)
    const cap = sand ? (selection === 1 ? 24 : 14) : model.top
    let thrust = gas - reverse
    if (thrust * speed < 0) thrust *= 2.2
    speed += thrust * model.accel * dt
    const drag =
      (hand ? 15 : 1.15) +
      0.0019 * speed ** 2 +
      (Math.abs(speed) > cap ? 12 : 0)
    speed = Math.sign(speed) * Math.max(0, Math.abs(speed) - drag * dt)
    speed = clamp(speed, -12, model.top)
    angle +=
      ((steering * model.turn * speed) / (2.75 + 0.39 * Math.abs(speed))) *
      (hand ? 1.53 : 1) *
      dt
    heading = damp(heading, angle, hand ? 2 : sand ? 4 : model.grip, dt)
    let nx = x - Math.sin(heading) * speed * dt,
      nz = z - Math.cos(heading) * speed * dt
    const left = bend(nz) - 46,
      right = width * last + 5
    if (nx < left || nx > right) {
      nx = clamp(nx, left, right)
      speed *= 0.82
    }
    for (const [ox, oz, w, d] of terrain.obstacles(nz)) {
      const dx = nx - ox,
        dz = nz - oz
      const px = w + 1.09 - Math.abs(dx),
        pz = d + 1.09 - Math.abs(dz)
      if (px > 0 && pz > 0) {
        if (px < pz) {
          nx += Math.sign(dx) * px
          speed *= 1 - 0.87 * Math.abs(Math.sin(angle))
        } else {
          nz += Math.sign(dz) * pz
          speed *= 1 - 0.87 * Math.abs(Math.cos(angle))
        }
      }
    }
    for (const { root } of traffic) {
      const p = root.position
      if (Math.abs(nx - p.x) < 1.94 && Math.abs(nz - p.z) < 4.33) {
        const sign = Math.sign(nx - p.x) || 1
        nx = p.x + 1.96 * sign
        speed *= 0.66
      }
    }
    Object.assign(player, { x: nx, z: nz, angle, speed })
    ride.body.rotation.z = damp(
      ride.body.rotation.z,
      -steering * speed * 0.002,
      5,
      dt,
    )
    ride.brake.color.set(reverse || hand ? 0xff7154 : 0xff1222)
    ride.wheels.forEach((wheel, i) => {
      wheel.rotation.order = 'YXZ'
      wheel.rotation.x -= (speed * dt) / 0.35
      if (i % 2 === 0) wheel.rotation.y = steering * 0.39
    })
  }
  function updateCamera(dt) {
    const { x, z, angle, speed } = player
    if (Math.abs(speed) > 0.1 || dragging || mode)
      intro = damp(intro, 0, 3.4, dt)
    orbit += (held('ArrowLeft') - held('ArrowRight')) * dt * 2.12
    pitch = clamp(
      pitch + (held('ArrowUp') - held('ArrowDown')) * dt * 1.38,
      -1.55,
      1.83,
    )
    camAngle = damp(camAngle, angle, 6, dt)
    const a = (mode === 2 ? angle : camAngle) + orbit + intro
    const f = mode === 1 ? 9.7 : mode === 2 ? -0.56 : 7.59
    let d = f
    const h =
      mode === 1 ? 4.46 : mode === 2 ? (selection === 1 ? 1.72 : 1.34) : 2.96
    if (mode !== 2) {
      for (let k = 0.8; k < f; k += 0.4) {
        const xx = x + Math.sin(a) * k,
          zz = z + Math.cos(a) * k
        if (
          terrain
            .obstacles(zz)
            .some(
              ([ox, oz, w, l]) =>
                w > 2 &&
                Math.abs(xx - ox) < w + 0.3 &&
                Math.abs(zz - oz) < l + 0.3,
            )
        ) {
          d = k - 0.4
          break
        }
      }
    }
    ride.root.visible = d > 2.3 || (mode === 2 && Math.cos(orbit) > 0.825)
    camera.position.set(
      x + Math.sin(a) * d,
      h + ride.root.position.y,
      z + Math.cos(a) * d,
    )
    camera.rotation.order = 'YXZ'
    camera.rotation.set(
      clamp(
        pitch + (mode === 2 ? -0.117 : mode === 1 ? -0.245 : -0.144),
        -1.56,
        1.56,
      ),
      a,
      0,
    )
    camera.fov = damp(
      camera.fov,
      (mode === 2 ? 67 : 54) + Math.abs(speed) * 0.14,
      3,
      dt,
    )
    camera.updateProjectionMatrix()
  }
  let previous = performance.now(),
    lastHud = 0,
    frameCount = 0,
    frameTime = 0
  function frame(now, hidden = false) {
    if (!hidden && (document.hidden || now < previous)) return
    const dt = Math.max(0, Math.min(0.1, (now - previous) / 1000))
    previous = now
    if (paused) return
    // Limit fill rate on integrated graphics, keeping the HTML instruments sharp.
    if (!hidden) frameTime += dt
    if (!hidden && ++frameCount === 90) {
      const next = clamp(
        resolution + (frameTime > 3.25 ? -0.15 : frameTime < 1.67 ? 0.05 : 0),
        0.55,
        1,
      )
      if (next !== resolution) {
        resolution = next
        resize()
      }
      frameCount = frameTime = 0
    }
    time += dt
    terrain.maintain(player.x, player.z)
    const steps = Math.max(1, Math.ceil(dt * 90))
    for (let i = 0; i < steps; i++) {
      trafficStep(dt / steps)
      drive(dt / steps)
    }
    const { x, z, speed, angle } = player
    const dx = x - bend(z)
    const elevated =
      dx < -8.6 ||
      (dx > 8.5 &&
        Math.abs(z - cross(Math.round((z + 80) / 120))) > 6 &&
        (x < width - 6 || Math.abs(x - width * Math.round(x / width)) > 6))
    const ground = dx < -15 ? 0.065 + (dx + 15) * 0.0105 : elevated ? 0.132 : 0
    ride.root.position.set(x, damp(ride.root.position.y, ground, 15, dt), z)
    ride.root.rotation.y = angle
    birds(player, time, dt, keys.has('KeyH'))
    tracks(player, keys.has('Space'))
    updateCamera(dt)
    light(camera.position, time)
    sound(speed, false, keys.has('KeyH'))
    if (now - lastHud > 50 || !lastHud) {
      lastHud = now
      el('hints').style.opacity = Math.abs(speed) > 3 ? 0 : 1
      hud(player, model, traffic)
    }
    if (!hidden) renderer.render(scene, camera)
  }
  renderer.setAnimationLoop(frame)
}
