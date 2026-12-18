import { rearViews } from './mirrors'
import { driverSeat } from './cabinSystems.js'
import { parkingCamera } from './parkingCamera'
import { glassLighting } from './cabinLight'
import { fascia, config } from './fascia'
import { driverHead } from './walker'
import { switchgear } from './steering'
import { washers } from './rain'
import { vapor } from './ember'
import { finish, windshield } from './upholstery'
import { driver } from './grip'
import { trim } from './trim'
import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { paint, plane } from './geometry'
import { drawCluster } from './cluster'

// The interior is its own detailed level of the vehicle, in metre coordinates.
export function interior(scene) {
  const root = new T.Group(),
    shell = new T.Group(),
    arms = new T.Group()
  scene.add(root)
  root.add(shell, arms)
  const surface = (color, roughness = 0.76, metalness = 0.08) =>
    new T.MeshStandardMaterial({
      color,
      roughness,
      metalness,
      side: T.DoubleSide,
    })
  const black = surface(0x11151c),
    metal = surface(0xc0c8d4, 0.3, 0.74),
    rubber = surface(0x232732, 0.72),
    light = surface(0xcad0cd),
    oak = surface(0xae8d67),
    skin = surface(0xae7053, 0.64)
  const strip = new T.MeshBasicMaterial({ color: 0x78ddff })
  finish(oak, 'ash')
  finish(rubber, 'dash')
  oak.color.set(0xc4a787)
  rubber.color.set(0x36373b)
  black.color.set(0x1b2026)
  rubber.roughness = 0.58
  windshield(shell)
  const vec = (...a) => new T.Vector3(...a)
  const item = (g, m, x, y, z, parent = shell) => {
    const o = new T.Mesh(g, m)
    parent.add(o)
    o.position.set(x, y, z)
    o.receiveShadow = true
    return o
  }
  const box = (m, x, y, z, a, b, d, r = 0, parent) =>
    item(
      r ? new RoundedBoxGeometry(a, b, d, 3, r) : new T.BoxGeometry(a, b, d),
      m,
      x,
      y,
      z,
      parent,
    )
  const ball = (m, x, y, z, a, b, d, parent) => {
    const o = item(new T.SphereGeometry(1, 16, 12), m, x, y, z, parent)
    o.scale.set(a, b, d)
    return o
  }
  const rod = (m, a, b, r1, r2 = r1, parent = shell) => {
    const u = vec(...a),
      v = vec(...b),
      len = u.distanceTo(v)
    const q = item(
      new T.CylinderGeometry(r2, r1, len, 14),
      m,
      ...u.clone().lerp(v, 0.5).toArray(),
      parent,
    )
    q.quaternion.setFromUnitVectors(vec(0, 1, 0), v.sub(u).normalize())
    return q
  }
  // Door caps, A-pillars, layered dash, floating vents, roof and sun visors.
  box(black, 0, 0.69, -0.962, 2.1, 0.67, 0.59, 0.08)
  const oldDash = new T.Group()
  shell.add(oldDash)
  box(rubber, 0, 1.005, -1.08, 2.13, 0.129, 0.8, 0.047, oldDash)
  box(oak, 0, 0.954, -0.646, 2, 0.086, 0.046, 0.011, oldDash)
  box(strip, 0, 1.003, -0.62, 2, 0.004, 0.007, 0, oldDash)
  box(rubber, 0, 0.803, -0.64, 2, 0.193, 0.11, 0.029)

  const interactive = []
  function bind(mesh, id, label) {
    mesh.userData.control = { id, label }
    interactive.push(mesh)
    return mesh
  }
  // Fine perforated grilles in the top of the dash.
  const grilleTex = paint(96, 96, (c) => {
    c.fillStyle = '#292a32'
    c.fillRect(0, 0, 96, 96)
    for (let k = 0; k < 12; k++)
      for (let l = 0; l < 12; l++) {
        c.beginPath()
        c.arc(4 + 8 * k, 4 + 8 * l, 2.4, 0, Math.PI * 2)
        c.fillStyle = '#07080b'
        c.fill()
      }
  })
  grilleTex.wrapS = grilleTex.wrapT = T.RepeatWrapping
  grilleTex.repeat.set(26, 2)
  const grille = surface(0x88888c)
  grille.map = grilleTex
  box(grille, 0, 1.07, -1.205, 1.496, 0.005, 0.114, 0.002)
  box(black, 0, 1.07, -1.11, 1.514, 0.006, 0.018, 0.002)
  for (const x of [-0.65, -0.4, 0, 0.4, 0.65])
    box(rubber, x, 1.071, -1.11, 0.012, 0.007, 0.021, 0.003)
  const trimRing = surface(0x424551)
  const doorGlass = surface(0x75a3b2, 0.17, 0.5)
  doorGlass.transparent = true
  doorGlass.userData.cabinPane = 'side'
  doorGlass.opacity = 0.18
  doorGlass.depthWrite = false
  const glass = box(doorGlass, -0.925, 1.35, -0.083, 0.007, 0.8, 1.55)
  for (const s of [-1, 1]) {
    box(rubber, s * 0.875, 1.023, -1.135, 0.225, 0.117, 0.51, 0.045)
    box(rubber, s * 0.88, 1.002, -0.763, 0.229, 0.126, 0.641, 0.048)
    box(black, s * 0.917, 1.055, -0.714, 0.082, 0.093, 0.272, 0.033)
    box(black, s * 0.881, 1.044, -0.196, 0.042, 0.032, 0.991, 0.011)
    box(grille, s * 0.853, 1.066, -0.788, 0.111, 0.005, 0.318, 0.002)
    box(black, s * 0.824, 1.059, -0.613, 0.079, 0.011, 0.161, 0.004)
    rod(rubber, [s * 0.925, 1, -1.32], [s * 0.831, 1.735, -0.379], 0.082, 0.062)
    rod(black, [s * 0.879, 1, -1.32], [s * 0.785, 1.735, -0.397], 0.027)

    box(black, s * 0.844, 1.018, -1.053, 0.17, 0.078, 0.53, 0.028)
    box(trimRing, s * 0.845, 1.047, -0.93, 0.083, 0.008, 0.167, 0.004)
  }
  const fixtures = {
    arms,
    shell,
    box,
    rod,
    ball,
    item,
    black,
    metal,
    light,
    rubber,
    strip,
    oak,
    skin,
    surface,
    bind,
    glassMaterial: doorGlass,
  }
  const cabin = trim(fixtures)
  const glow = new T.PointLight(0x90caff, 0.0, 1.24, 1.52)
  glow.position.set(-0.01, 1.051, -0.32)
  shell.add(glow)
  // Steering wheel, hub, switchgear, seam and thumb rollers.
  const wheel = new T.Group()
  shell.add(wheel)
  wheel.position.fromArray(config.wheel.center)
  rod(black, [-0.398, 0.945, -0.72], [-0.398, 1.028, -0.401], 0.086, 0.053)
  for (const s of [-1, 1]) {
    rod(
      rubber,
      [-0.398, 0.98, -0.514],
      [-0.398 + s * 0.161, 1.022, -0.477],
      0.014,
      0.012,
    )
    box(black, -0.398 + s * 0.151, 1.024, -0.471, 0.079, 0.026, 0.032, 0.01)
  }
  wheel.rotation.x = config.wheel.tilt
  const wrap = fascia(shell, wheel, fixtures)
  const seam = new T.InstancedMesh(
    new T.CylinderGeometry(0.00073, 0.00073, 0.0047, 5),
    surface(0x807269),
    284,
  )
  const st = new T.Object3D()
  for (let i = 0; i < 284; i++) {
    const a = (i * Math.PI) / 142
    st.position.set(
      Math.cos(a) * 0.168,
      Math.sin(a) * 0.168 +
        0.017 * T.MathUtils.smoothstep(-Math.sin(a) * 0.168, 0.121, 0.18),
      0.0149,
    )
    st.rotation.z = a + (i % 2 ? 0.27 : -0.27)
    st.updateMatrix()
    seam.setMatrixAt(i, st.matrix)
  }
  wheel.add(seam)
  const badge = switchgear(wheel, fixtures)
  // In-world touchscreen and actual rear-facing camera feed.
  const panel = paint(1536, 940, () => {})
  const screen = plane(
    shell,
    new T.MeshBasicMaterial({ map: panel, color: 0xd2d6da }),
    ...config.panel.center,
    config.panel.width,
    config.panel.height,
    config.panel.toe,
  )
  screen.rotation.order = 'YXZ'
  screen.rotation.x = config.panel.pitch
  panel.anisotropy = 8
  const parking = parkingCamera(scene, screen)
  // The satin rim follows the panel dimensions and toe angle.
  const bezel = box(
    surface(0x27292d, 0.27, 0.64),
    ...config.panel.center,
    config.panel.width + 0.012,
    config.panel.height + 0.012,
    0.022,
    0.008,
  )
  bezel.rotation.copy(screen.rotation)
  bezel.translateZ(-0.012)
  const mirrors = rearViews(scene, shell, bind)
  box(black, 0.018, 1.564, -0.69, 0.31, 0.103, 0.038, 0.019)
  rod(black, [0.018, 1.57, -0.687], [0.018, 1.708, -0.534], 0.012)
  for (const s of [-1, 1]) {
    box(black, s * 1.046, 1.122, -0.668, 0.243, 0.15, 0.073, 0.035).rotation.y =
      -s * 0.32
    rod(
      black,
      [s * 0.901, 1.011, -0.725],
      [s * 1.02, 1.085, -0.681],
      0.034,
      0.027,
    )
  }
  const wipe = washers(scene, root, shell, black)
  const head = driverHead()
  arms.add(head)
  const hands = driver({ ...fixtures, wheel, rim: config.wheel })
  const plume = vapor(root)
  shell.traverse((o) => {
    if (
      o.isMesh &&
      !o.material.transparent &&
      o.material.isMeshStandardMaterial
    ) {
      o.receiveShadow = true
      if (o.geometry.attributes.position.count > 1100) o.castShadow = true
    }
  })
  arms.traverse((o) => {
    if (o.morphTargetInfluences) o.castShadow = true
  })
  let last = -1,
    seen = -1,
    reverse = false
  function refresh(renderer, t, eye, mode) {
    if (!root.visible || !shell.visible) return
    illuminate.eye(eye)
    const shadow = renderer.shadowMap.autoUpdate
    const target = renderer.getRenderTarget()
    try {
      root.visible = false
      renderer.shadowMap.autoUpdate = !scene.userData.sunShadow?.map
      mirrors.render(renderer, root, t, eye, mode === 2)
      if (
        reverse &&
        (seen === -1 || t < seen || t - seen >= (mode === 2 ? 0.11 : 0.055))
      ) {
        parking.render(renderer, root)
        seen = t
      }
    } finally {
      renderer.setRenderTarget(target)
      root.visible = true
      renderer.shadowMap.autoUpdate = shadow
    }
  }
  function update(
    p,
    t,
    drive,
    inside,
    model,
    time,
    turn,
    dt,
    traffic,
    look,
    action,
    exterior,
    detail,
  ) {
    const parent = exterior || scene
    if (root.parent !== parent) parent.add(root)
    // A ready-made character sits in the seat whole; the built head is
    // only for the built body.
    head.visible = !!exterior && !hands.figure.ready
    root.visible =
      drive && (inside || !!exterior || t.roof || t.arm || t.smoking)
    shell.visible = inside
    if (!root.visible) return
    if (exterior) {
      root.position.set(0, 0, 0)
      // Parent changed from the world to the car. A quaternion copied at
      // yaw past 90 degrees can leave both X and Z at pi in XYZ order.
      root.quaternion.identity()
      head.userData.look(time, turn)
      const nod = 0.004 * Math.sin(2.1 * time) + (t.bodyLift || 0) * 0.46
      head.position.set(
        -0.394 + (t.sway || 0),
        1.214 + nod + t.eyeHeight * 0.58,
        0.251 - driverSeat.slide + (t.surge || 0),
      )
      head.rotation.set(
        0.035 + 0.014 * Math.sin(1.75 * time),
        Math.PI +
          0.24 * turn +
          0.053 * Math.sin(0.84 * time) +
          (t.shoulderCheck || 0),
        -0.05 * turn,
        'YXZ',
      )
    } else {
      root.position.set(p.x, 0, p.z)
      root.rotation.set(0, p.angle, 0, 'YXZ')
    }
    glass.position.y = 1.35 - t.aperture * 0.79
    glass.visible = t.aperture < 0.97
    wheel.rotation.z = turn
    wrap.visible = model === 3
    oldDash.visible = !wrap.visible
    strip.color.set(model === 3 ? config.accent : 0x78ddff)
    badge(model)
    if (inside) {
      const selected = model === 3 && t.driveGear === 'R'
      if (reverse !== selected) seen = last = -1
      reverse = selected
      parking.update(reverse, t.wheelAngle || 0)
      mirrors.aim(t.mirrors, t.eyeHeight, reverse && t.mirrorDip, dt)
      cabin(t, model, dt)
    }
    glow.intensity = 0.116 - 0.097 * (scene.userData.skyState?.day ?? 1)
    if (inside) wipe()
    plume(
      t,
      time,
      hands(
        t,
        inside || !!exterior,
        time,
        dt,
        exterior ? 0 : look,
        action,
        !!exterior,
        detail,
      ),
    )
    if (!inside || time - last < 0.09) return
    last = time
    drawCluster(panel, p, t, model, time, traffic)
  }
  bind(screen, 'display', 'CarOS')
  const illuminate = glassLighting(scene, root, [shell, arms], screen)
  return { update, refresh, root, screen, interactive, illuminate, figure: hands.figure }
}
