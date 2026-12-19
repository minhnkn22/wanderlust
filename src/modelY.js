import { juniper, wheelFit, doorTravel } from './vehiclePackage.js'
import { portAssembly, bladePair } from './coachMechanisms'
import { seating, solarGlass } from './greenhouse'
import { clearFinish } from './reflections'
import { sheetMetal } from './coachwork'
import { tint } from './glazing'
import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { paint, plane } from './geometry'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'

// Original approximate Model Y crossover. Dimensions and wheelbase in metres.
export function crossover(color, shadow, plate, spec = juniper) {
  const dims = spec.dimensions
  const root = new T.Group(),
    body = new T.Group(),
    wheels = []
  root.add(body)
  root.name = spec.id
  body.name = 'Body'

  const mat = (color, metalness = 0.2, roughness = 0.4) =>
    new T.MeshStandardMaterial({
      color,
      roughness,
      metalness,
      side: T.DoubleSide,
    })
  const coat = new T.MeshPhysicalMaterial({
    color,
    metalness: 0.21,
    roughness: 0.23,
    clearcoat: 1,
    clearcoatRoughness: 0.09,
    side: T.DoubleSide,
  })
  const glass = mat(0x192536, 0.62, 0.095),
    trim = mat(0x12161e, 0.19, 0.38),
    rim = mat(0x78818b, 0.64, 0.23),
    tire = mat(0x111215, 0, 0.78)
  const brake = new T.MeshBasicMaterial({
      color: 0xff1421,
      side: T.DoubleSide,
    }),
    led = new T.MeshBasicMaterial({ color: 0xfff8ee, side: T.DoubleSide })
  function mesh(g, m, x = 0, y = 0, z = 0, parent = body) {
    const o = new T.Mesh(g, m)
    o.position.set(x, y, z)
    o.castShadow = o.receiveShadow = true
    parent.add(o)
    return o
  }
  const box = (m, x, y, z, w, h, d, r = 0.02, parent) =>
    mesh(
      new RoundedBoxGeometry(w, h, d, Math.min(w, h, d) < 0.039 ? 1 : 2, r),
      m,
      x,
      y,
      z,
      parent,
    )
  const curve = (pts, m, r, parent) =>
    mesh(
      new T.TubeGeometry(
        new T.CatmullRomCurve3(pts.map((a) => new T.Vector3(...a))),
        24,
        r,
        6,
        false,
      ),
      m,
      0,
      0,
      0,
      parent,
    )
  function grid(m, n, k, pt, parent = body) {
    const g = new T.PlaneGeometry(1, 1, n, k),
      p = g.attributes.position
    for (let j = 0; j <= k; j++)
      for (let i = 0; i <= n; i++)
        p.setXYZ(j * (n + 1) + i, ...pt(i / n, j / k))
    // Each side of the car uses the same parameterization, which reverses
    // the winding on one flank. Orient panels before shadow bias is applied.
    g.computeVertexNormals()
    const center = Math.floor(k / 2) * (n + 1) + Math.floor(n / 2)
    const norm = g.attributes.normal
    const outward =
      norm.getX(center) * p.getX(center) +
      norm.getY(center) * (p.getY(center) - 0.59) +
      norm.getZ(center) * p.getZ(center)
    if (outward < 0) {
      const a = g.index.array
      for (let i = 0; i < a.length; i += 3) {
        const t = a[i]
        a[i] = a[i + 1]
        a[i + 1] = t
      }
      g.computeVertexNormals()
    }
    return mesh(g, m, 0, 0, 0, parent)
  }
  // The lathed shoulder carries a continuous UV seam. Circumferential
  // grooves run along U, with siping and embossed type on the sidewall.
  function rubberRelief([_, width, aspect, rim]) {
    const relief = paint(2048, 256, (c, w, h) => {
      c.fillStyle = '#aaa'
      c.fillRect(0, 0, w, h)
      c.fillStyle = '#191919'
      for (const row of [90, 115, 141, 166]) c.fillRect(0, row, w, 5)
      c.strokeStyle = '#464646'
      c.lineWidth = 3
      for (let x = -32; x < w; x += 32) {
        for (const side of [-1, 1]) {
          c.beginPath()
          c.moveTo(x, 128 + side * 6)
          c.lineTo(x + 8, 128 + side * 28)
          c.lineTo(x + 8, 128 + side * 40)
          c.lineTo(x + 20, 128 + side * 68)
          c.stroke()
        }
      }
      c.font = 'bold 17px Arial'
      c.fillStyle = '#f9f9f9'
      for (let x = 0; x < w; x += 512)
        for (const y of [36, 234]) {
          c.fillText('P E R F O R M A N C E', x + 24, y)
          c.fillText(width + ' / ' + aspect + '  R' + rim + '   XL', x + 260, y)
        }
    })
    relief.colorSpace = T.NoColorSpace
    relief.wrapS = T.RepeatWrapping
    return relief
  }
  tire.bumpScale = 0.0019
  tire.color.set(0x222327)
  const rubber = [tire, tire.clone()]
  rubber[0].bumpMap = rubberRelief(dims.front)
  rubber[1].bumpMap = rubberRelief(dims.rear)
  const shoulder = [
    [0.273, -0.122],
    [0.289, -0.126],
    [0.312, -0.131],
    [0.33, -0.13],
    [0.352, -0.123],
    [0.364, -0.11],
    [0.369, -0.096],
    [0.37, -0.056],
    [0.37, 0],
  ]
  const section = [
    ...shoulder,
    ...shoulder
      .slice(0, -1)
      .reverse()
      .map(([r, x]) => [r, -x]),
  ]
  const brakePaint = mat(0xc93221, 0.48, 0.32)
  const seal = mat(0x141619, 0.2, 0.64)
  // Keep the construction coordinates in chassis space under each hinge.
  const panels = {},
    panes = {},
    handles = {}
  const reverse = new T.MeshBasicMaterial({
    color: 0x515767,
    side: T.DoubleSide,
  })
  const control = portAssembly(spec.chargePort, {
    body,
    mesh,
    box,
    trim,
    rim,
    brake,
  })
  for (const part of spec.doors) {
    const s = part.side
    const hinge = new T.Group()
    hinge.name = part.id
    hinge.position.set(...part.pivot)
    body.add(hinge)
    const panel = (panels[s] = new T.Group())
    panel.position.copy(hinge.position).negate()
    hinge.add(panel)
    panel.add((panes[s] = new T.Group()), (handles[s] = new T.Group()))
    panes[s].name = part.id + '-glass'
    handles[s].name = part.id + '-handle'
  }
  const aperture = { value: 0 }
  function doors(side = 0, amount = 0, phase) {
    let anchor
    for (const part of spec.doors) {
      const s = part.side
      const active = s === side
      const a = doorTravel(
        part,
        active ? amount : 0,
        active ? phase : 0,
        s === spec.driverSide ? aperture.value : 0,
      )
      panels[s].parent.rotation.y = a.yaw
      panes[s].position.y = -a.drop
      handles[s].rotation.y = a.handle
      if (!active) continue
      // The hand is on the inside of the door until its owner is clear of it,
      // then goes round the back edge to the outer handle.
      const round = T.MathUtils.smoothstep(phase ?? 0, 0.7, 0.8)
      const inner = new T.Vector3(...part.pull)
      panels[s].updateWorldMatrix(true, true)
      const outer = panels[s].worldToLocal(
        handles[s].children[0].getWorldPosition(new T.Vector3()),
      )
      const edge = new T.Vector3((inner.x + outer.x) / 2, inner.y, part.edge)
      anchor = panels[s].localToWorld(
        new T.QuadraticBezierCurve3(inner, edge, outer).getPoint(round),
      )
      // The side of the door it lies on, out of the palm's way.
      anchor.palm = new T.Vector3(s * Math.cos(Math.PI * round), 0, -Math.sin(Math.PI * round))
        .transformDirection(panels[s].matrixWorld)
    }
    return anchor
  }
  sheetMetal({
    panels,
    handles,
    reverse,
    spec,
    grid,
    curve,
    box,
    coat,
    trim,
    seal,
    rim,
    mat,
    led,
    brake,
  })
  // Greenhouse, panoramic glass and trim
  const canopy = [
    [-1.36, 0.799, 0.952, 0.96],
    [-1.1, 0.824, 1.14, 0.986],
    [-0.59, 0.795, 1.464, 1.007],
    [-0.19, 0.746, 1.585, 1.021],
    [0.4, 0.735, 1.617, 1.047],
    [0.89, 0.748, 1.571, 1.073],
    [1.35, 0.768, 1.475, 1.096],
    [1.83, 0.801, 1.264, 1.107],
    [2.19, 0.789, 1.096, 1.087],
  ]
  const top = new T.CatmullRomCurve3(
    canopy.map(([z, w, h]) => new T.Vector3(w, h, z)),
  )

  coat.onBeforeCompile = (s) => clearFinish(s)
  glass.transparent = true
  glass.opacity = 0.5
  glass.depthWrite = true
  const sideGlass = glass.clone()
  for (const pane of [glass, sideGlass]) {
    pane.customProgramCacheKey = () =>
      pane === glass ? 'windscreen' : 'sideGlass'
    pane.onBeforeCompile = (shader) => {
      tint(shader)
      clearFinish(shader, true)
      solarGlass(shader, aperture, pane === sideGlass)
    }
  }
  const shell = new T.Group()
  body.add(shell)
  function roofAt(t, x) {
    const v = top.getPoint(t)
    return [
      v.x * x,
      v.y -
        0.05 * T.MathUtils.smoothstep(v.y, 1.06, 1.61) +
        0.045 * (1 - x * x),
      v.z,
    ]
  }
  const wipe = bladePair(shell, roofAt, trim)
  grid(glass, 42, 22, (t, x) => roofAt(t, x * 2 - 1), shell)
  for (const s of [-1, 1]) {
    const side = (t, f) => {
      const [x, y, z] = roofAt(t, s)
      return [
        x + (s * (0.896 - 0.045 * Math.abs(t - 0.5)) - x) * f,
        y + (1.003 + 0.046 * z - y) * f,
        z,
      ]
    }
    for (const [from, to, parent, n] of [
      [0, 0.164, shell, 7],
      [0.164, 0.46, panels[s], 14],
      [0.46, 1, shell, 24],
    ]) {
      const pane = (u, f) => {
        const t = T.MathUtils.lerp(from, to, u)
        const bend = t <= 0.46 ? (t - 0.164) / 0.296 : (1 - t) / 0.54
        return side(t + 0.012 * f * Math.max(0, bend), f)
      }
      grid(sideGlass, n, 6, pane, parent === panels[s] ? panes[s] : parent)
      curve(
        Array.from({ length: 12 }, (_, i) => pane(i / 11, 1)),
        trim,
        0.023,
        parent,
      )
    }
    curve(
      Array.from({ length: 23 }, (_, i) => side(i / 22, 0)),
      trim,
      0.023,
      shell,
    )
    curve(
      Array.from({ length: 19 }, (_, i) => side(i / 18, 0)),
      coat,
      0.033,
      shell,
    )
    for (const [t, w] of [
      [0.46, 0.048],
      [0.675, 0.021],
    ])
      curve(
        [side(t, 0), side(t + 0.012, 0.52), side(t + 0.035, 1)],
        trim,
        w,
        shell,
      )
    grid(
      coat,
      16,
      6,
      (t, f) => {
        const v = side(0.806 + t * 0.194 + 0.045 * f * (1 - t), f)
        v[0] += s * 0.009
        return v
      },
      shell,
    )
    for (const axle of [-1, 1]) {
      const { x, z, width, radius } = wheelFit(dims, axle, s)
      const tread = rubber[axle < 0 ? 0 : 1]
      const wheel = new T.Group()
      wheel.name = (s < 0 ? 'Left ' : 'Right ') + (axle < 0 ? 'front' : 'rear')
      wheel.position.set(x, radius - 0.004, z)
      wheel.userData.radius = radius
      wheel.scale.set(width / 0.262, radius / 0.37, radius / 0.37)
      root.add(wheel)
      wheels.push(wheel)
      const hoop = (m, r, d, w) => {
        const o = mesh(
          new T.CylinderGeometry(r, r, d, 48),
          m,
          w * s,
          0,
          0,
          wheel,
        )
        o.rotation.z = Math.PI / 2
      }
      const casing = new T.LatheGeometry(
        section.map(([r, x]) => new T.Vector2(r, x)),
        64,
      )
      casing.rotateZ(Math.PI * 0.5)
      mesh(casing, tread, 0, 0, 0, wheel)
      plane(root, shadow, x, 0.049, z, 0.72, 1.12).rotation.x = -Math.PI * 0.5
      hoop(trim, 0.281, 0.017, 0.128)
      hoop(rim, 0.207, 0.024, 0.126)
      hoop(trim, 0.138, 0.022, 0.132)
      const caliper = box(
        brakePaint,
        x + s * width * 0.43,
        radius + 0.023,
        z - 0.159,
        0.035,
        0.197,
        0.071,
        0.025,
      )
      caliper.rotation.x = -0.162
      for (let i = 0; i < 10; i++) {
        const a = (i * Math.PI) / 5
        box(
          rim,
          0.154 * s,
          Math.cos(a) * 0.156,
          Math.sin(a) * 0.156,
          0.014,
          0.216,
          0.038,
          0.006,
          wheel,
        ).rotation.x = a + 0.22 * s
        box(
          trim,
          0.158 * s,
          Math.cos(a + 0.16) * 0.163,
          Math.sin(a + 0.16) * 0.163,
          0.016,
          0.202,
          0.025,
          0.004,
          wheel,
        ).rotation.x = a + 0.095 * s
        box(
          rim,
          0.164 * s,
          Math.cos(a) * 0.164,
          Math.sin(a) * 0.164,
          0.005,
          0.185,
          0.006,
          0.002,
          wheel,
        ).rotation.x = a + 0.21 * s
      }
      const band = (material, radius, tube, x) => {
        const ring = mesh(
          new T.TorusGeometry(radius, tube, 6, 56),
          material,
          x * s,
          0,
          0,
          wheel,
        )
        ring.rotation.y = Math.PI / 2
      }
      for (const r of [0.345, 0.329, 0.296])
        band(tread, r, 0.0017, r === 0.329 ? 0.13 : 0.126)
      band(rim, 0.273, 0.003, 0.14)
      band(trim, 0.24, 0.005, 0.145)
      for (let i = 0; i < 5; i++) {
        const a = i * Math.PI * 0.4
        box(
          trim,
          s * 0.17,
          0.049 * Math.sin(a),
          0.049 * Math.cos(a),
          0.008,
          0.015,
          0.016,
          0.002,
          wheel,
        )
      }
      hoop(trim, 0.069, 0.028, 0.153)
      hoop(rim, 0.028, 0.002, 0.169)
      const arch = Array.from({ length: 26 }, (_, i) => {
        const a = -0.22 + (i / 25) * 3.58
        return [s * 0.944, 0.365 + 0.403 * Math.sin(a), z + 0.403 * Math.cos(a)]
      })
      curve(arch, trim, 0.025)
      grid(trim, 40, 2, (u, t) => {
        const a = -0.22 + u * 3.58
        return [
          s * (0.908 + t * 0.041),
          0.365 + 0.395 * Math.sin(a),
          z + 0.395 * Math.cos(a),
        ]
      })
      const well = mesh(
        new T.CircleGeometry(0.407, 44, -0.355, Math.PI + 0.71),
        trim,
        s * 0.907,
        0.358,
        z,
      )
      well.rotation.y = (s * Math.PI) / 2
    }
  }
  box(trim, 0, 0.578, 2.435, 0.468, 0.189, 0.031, 0.01)
  plane(body, plate, 0, 0.58, 2.453, 0.435, 0.16)
  const mark = paint(512, 96, (c) => {
    c.fillStyle = '#d7dde2'
    c.textAlign = 'center'
    c.font = 'bold 55px Arial'
    c.fillText('T  E  S  L  A', 256, 68)
  })
  plane(
    body,
    new T.MeshBasicMaterial({ map: mark, transparent: true }),
    0,
    0.976,
    2.456,
    0.532,
    0.079,
  )
  plane(root, shadow, 0, 0.044, 0, 4.03, 6.7).rotation.x = -Math.PI / 2
  const cabin = new T.Group()
  shell.name = 'roof'
  cabin.name = 'cabin'
  body.add(cabin)
  seating({ mat, box, mesh, curve, rim, trim, cabin })
  box(trim, 0, 0.985, -0.919, 1.638, 0.15, 0.596, 0.039, cabin)
  box(mat(0x696f78), 0, 1.016, -0.617, 1.612, 0.046, 0.068, 0.01, cabin)
  const steering = mesh(
    new T.TorusGeometry(0.18, 0.023, 10, 48),
    trim,
    -0.398,
    1.031,
    -0.392,
    cabin,
  )
  steering.rotation.x = -0.29
  box(trim, 0, 0, 0, 0.34, 0.075, 0.035, 0.01, steering)
  box(trim, 0, 0.008, 0, 0.148, 0.128, 0.06, 0.03, steering)
  box(trim, 0.036, 1.165, -0.537, 0.377, 0.239, 0.032, 0.017, cabin)
  const screen = paint(480, 282, () => {})
  plane(
    cabin,
    new T.MeshBasicMaterial({ map: screen }),
    0.035,
    1.165,
    -0.519,
    0.35,
    0.208,
  )
  // Merge fixed pieces by finish to keep the chassis and wheels affordable.
  for (const part of [
    body,
    ...wheels,
    shell,
    cabin,
    ...Object.values(panels),
    ...Object.values(panes),
    ...Object.values(handles),
  ]) {
    const bins = new Map()
    for (const o of part.children.slice()) {
      if (!o.isMesh || o.isInstancedMesh || o.material.map || o === steering)
        continue
      o.updateMatrix()
      const g = o.geometry.index
        ? o.geometry.toNonIndexed()
        : o.geometry.clone()
      g.applyMatrix4(o.matrix)
      if (!rubber.includes(o.material)) g.deleteAttribute('uv')
      if (!bins.has(o.material)) bins.set(o.material, [])
      bins.get(o.material).push(g)
      part.remove(o)
      o.geometry.dispose()
    }
    for (const [m, pieces] of bins) {
      const o = mesh(mergeGeometries(pieces), m, 0, 0, 0, part)
      if (m === glass || m === sideGlass) {
        o.castShadow = false
        o.renderOrder = 1
      }
    }
  }
  // Fit both fascia ends to the published overhangs. Transform plate
  // attachments with their panels and apply the inverse scale to normals.
  for (const [side, rest, shoulder, target] of [
    [-1, 2.478, 1.88, dims.wheelbase / 2 + dims.frontOverhang],
    [1, 2.512, 2.01, dims.wheelbase / 2 + dims.rearOverhang],
  ]) {
    const scale = (target - shoulder) / (rest - shoulder)
    const fit = (z) => side * shoulder + (z - side * shoulder) * scale
    const n = new T.Vector3()
    for (const o of body.children) {
      if (!o.isMesh) continue
      if (o.position.z * side > shoulder) {
        o.position.z = fit(o.position.z)
        continue
      }
      const g = o.geometry,
        { position: p, normal } = g.attributes
      if (g.boundingBox === null) g.computeBoundingBox()
      if ((side > 0 ? g.boundingBox.max.z : -g.boundingBox.min.z) <= shoulder)
        continue
      for (let i = 0; i < p.count; i++) {
        const z = p.getZ(i)
        if (z * side <= shoulder) continue
        p.setZ(i, fit(z))
        n.fromBufferAttribute(normal, i)
        n.z /= scale
        n.normalize()
        normal.setXYZ(i, n.x, n.y, n.z)
      }
      g.computeBoundingBox()
    }
  }
  let last = ''
  function update(inside, speed, turn, t, dt = 1 / 60) {
    wipe(t?.bladeAngle)
    root.userData.port = control(t?.charging, dt)
    reverse.color
      .set(t?.driveGear === 'R' ? 0xfffff4 : 0x515767)
      .multiplyScalar(t?.driveGear === 'R' ? 2 : 1)
    aperture.value = t?.aperture || 0
    shell.visible = !inside
    cabin.visible = true
    steering.rotation.z = turn
    if (!t) return
    const mph = t.driveGear === 'P' ? 0 : Math.round(Math.abs(speed) * 2.237),
      soc = Math.round(t.tanks[3])
    const id = [mph, soc, t.auto, t.limit, t.driveGear, !!t.charging].join()
    if (id === last) return
    last = id
    const c = screen.image.getContext('2d')
    c.fillStyle = '#17212c'
    c.fillRect(0, 0, 480, 282)
    c.fillStyle = '#ffffff'
    c.font = 'bold 76px sans-serif'
    c.fillText(mph, 26, 96)
    c.font = '25px sans-serif'
    c.fillText('MPH', 31, 130)
    c.fillText(soc + '%', 28, 247)
    c.fillStyle = t.auto ? '#5ad7ff' : '#fafafa'
    c.fillText(
      t.charging
        ? 'CHARGING'
        : t.auto
          ? 'FSD   ' + t.limit
          : t.driveGear === 'P'
            ? 'PARK'
            : t.driveGear === 'R'
              ? 'REVERSE'
              : 'DRIVE',
      26,
      187,
    )
    for (const i of [-1, 0, 1]) {
      c.beginPath()
      c.moveTo(330 + i * 95, 280)
      c.quadraticCurveTo(304 + i * 65, 160, 351 + i * 7, 61)
      c.lineWidth = i ? 4 : 21
      c.strokeStyle = i ? '#95a7b0' : t.auto ? '#269efe' : '#667584'
      c.stroke()
    }
    c.fillStyle = 'white'
    c.fillRect(297, 178, 42, 65)
    screen.needsUpdate = true
  }
  return { root, body, wheels, coat, brake, update, doors, spec }
}
