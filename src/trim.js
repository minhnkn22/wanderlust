import {sportSeat} from './seat'
import { finish } from './upholstery'
import { driverSeat } from './cabinSystems.js'
import * as T from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { paint } from './geometry'

// Bake fixed trim by finish. Switches and anything which moves remain separate.
export function trim({
  shell,
  box,
  rod,
  item,
  ball,
  black,
  metal,
  rubber,
  light,
  oak,
  strip,
  surface,
  bind,
  glassMaterial,
}) {
  const group = new T.Group()
  shell.add(group)
  const B = (m, x, y, z, w, h, d, r = 0.004) =>
    box(m, x, y, z, w, h, d, r, group)
  const pipe = (m, r, ...points) =>
    item(
      new T.TubeGeometry(
        new T.CatmullRomCurve3(points.map((p) => new T.Vector3(...p))),
        Math.max(4, points.length * 4),
        r,
        7,
      ),
      m,
      0,
      0,
      0,
      group,
    )
  const trim = surface(0x393e47, 0.52, 0.35),
    belt = surface(0x272933)
  const stitch = surface(0x989490)
  const thread = surface(0xaaa192, 0.86)
  const stitches = []
  const stitchAlong = (...positions) => {
    const path = new T.CatmullRomCurve3(
      positions.map((q) => new T.Vector3(...q)),
    )
    const count = Math.floor(path.getLength() / 0.0078)
    for (let k = 0; k < count; k++) {
      const u = k / count
      const q = new T.Quaternion().setFromUnitVectors(
        new T.Vector3(0, 1, 0),
        path.getTangentAt(u),
      )
      stitches.push(
        new T.Matrix4().compose(path.getPointAt(u), q, new T.Vector3(1, 1, 1)),
      )
    }
  }
  const carpet = rubber.clone()
  carpet.color.set(0x30323a)
  const seats = surface(0xe2dcd0, 0.56)
  const perforation = paint(128, 128, (c) => {
    c.fillStyle = '#f7f6f5'
    c.fillRect(0, 0, 128, 128)
    for (let i = 0; i <= 16; i++)
      for (let j = 0; j <= 16; j++) {
        c.beginPath()
        c.arc(i * 8 + (j % 2) * 4, j * 8, 1.35, 0, Math.PI * 2)
        c.fillStyle = '#756757'
        c.fill()
      }
  })
  perforation.wrapS = perforation.wrapT = T.RepeatWrapping
  perforation.repeat.set(5, 6)
  const insert = seats.clone()
  finish(seats, 'nappa')
  insert.map = perforation
  insert.bumpMap = perforation
  insert.bumpScale = 0.0005
  const led = new T.MeshBasicMaterial({ color: 0xfff3d7 })
  const pane = glassMaterial.clone()
  pane.opacity = 0.12
  const sky = pane.clone()
  sky.opacity = 0.32
  // Headliner, tinted panoramic roof, tailgate and carpeted footwells.
  B(carpet, 0, 0.161, 0.11, 1.88, 0.147, 3.74, 0.04)
  B(black, 0, 0.56, -1.024, 1.95, 0.8, 0.237, 0.04)
  B(black, 0, 0.65, 1.98, 1.88, 1, 0.32, 0.08)
  B(carpet, 0, 1.01, 1.717, 1.72, 0.084, 0.68, 0.04)
  B(rubber, 0, 1.679, -0.433, 1.78, 0.11, 0.241, 0.039)
  B(black, 0, 1.708, 1.338, 1.79, 0.121, 0.146, 0.054)
  B(pane, 0, 1.365, 1.69, 1.59, 0.013, 0.89, 0).rotation.x = 0.763
  B(black, 0, 1.075, 1.988, 1.87, 0.098, 0.148)
  for (let i = 0; i < 10; i++)
    B(trim, 0, 1.148 + i * 0.047, 1.91 - i * 0.049, 1.45, 0.002, 0.002, 0)
  const roof = box(sky, 0, 1.718, 0.448, 1.58, 0.009, 1.76)
  const lamp = new T.PointLight(0xffedc9, 0, 2.3, 1.5)
  lamp.position.set(0, 1.548, -0.178)
  shell.add(lamp)
  B(black, 0, 1.618, -0.408, 0.35, 0.073, 0.266, 0.029)
  const visors = []
  for (const s of [-1, 1]) {
    B(black, s * 0.831, 1.66, 0.45, 0.197, 0.116, 1.94, 0.052)
    B(rubber, s * 0.761, 1.684, 0.45, 0.053, 0.056, 1.96, 0.023)
    B(black, s * 0.818, 1.351, 1.648, 0.289, 0.158, 0.973, 0.055).rotation.x =
      0.758
    B(rubber, s * 0.881, 1.321, 0.425, 0.13, 0.732, 0.149, 0.034).rotation.z =
      s * 0.11
    B(trim, s * 0.825, 1.359, 0.427, 0.047, 0.228, 0.099, 0.018)
    B(metal, s * 0.796, 1.436, 0.412, 0.017, 0.045, 0.075, 0.009)
    B(belt, s * 0.797, 1.071, 0.403, 0.018, 0.719, 0.048, 0.005)
    for (const i of [-1, 1])
      B(trim, s * 0.786, 1.114, 0.403 + i * 0.019, 0.002, 0.585, 0.002, 0)
    B(black, s * 0.784, 1.205, 0.403, 0.02, 0.084, 0.058, 0.008)
    B(metal, s * 0.785, 1.182, 0.366, 0.009, 0.039, 0.034, 0.003)
    B(black, s * 0.779, 1.182, 0.366, 0.004, 0.021, 0.019, 0.001)
    for (const z of [0.789, -0.064]) {
      const rear = z > 0
      const mid = rear ? 0.934 : -0.271,
        len = rear ? 1.04 : 1.42
      B(rubber, s * 0.905, 0.618, mid, 0.15, 0.817, len, 0.041)
      B(black, s * 0.85, 1.009, mid, 0.122, 0.056, len, 0.018)
      B(oak, s * 0.823, 0.928, mid, 0.036, 0.085, len - 0.042, 0.014)
      B(strip, s * 0.803, 0.978, mid, 0.009, 0.003, len - 0.036, 0)
      B(seats, s * 0.821, 0.811, mid, 0.052, 0.124, len - 0.08, 0.027)
      for (const y of [0.767, 0.855])
        stitchAlong(
          [s * 0.7945, y, mid - len / 2 + 0.105],
          [s * 0.7945, y, mid],
          [s * 0.7945, y, mid + len / 2 - 0.105],
        )
      B(black, s * 0.804, 0.651, mid, 0.128, 0.094, len - 0.29, 0.031)
      B(seats, s * 0.786, 0.698, mid, 0.153, 0.082, len - 0.27, 0.024)
      B(
        trim,
        s * 0.755,
        0.779,
        z - 0.283,
        0.066,
        0.083,
        0.327,
        0.027,
      ).rotation.x = 0.5
      B(
        metal,
        s * 0.719,
        0.798,
        z - 0.293,
        0.012,
        0.016,
        0.229,
        0.006,
      ).rotation.x = 0.5
      B(black, s * 0.824, 0.389, mid, 0.15, 0.123, len - 0.18, 0.044)
      B(black, s * 0.792, 0.741, z + 0.054, 0.118, 0.015, 0.154, 0.006)
      for (const at of rear ? [0] : [-0.032, 0.032]) {
        const w = box(
          trim,
          s * 0.79,
          0.755,
          z + 0.051 + at,
          0.075,
          0.02,
          0.041,
          0.005,
        )
        w.rotation.x = -0.14
        if (!rear && s < 0) bind(w, 0, 'Driver window')
        B(light, s * 0.785, 0.768, z + 0.051 + at, 0.017, 0.001, 0.003, 0)
      }
      if (rear || s === 1)
        B(pane, s * 0.893, 1.317, mid, 0.006, 0.62, len, 0).rotation.z =
          s * 0.132
      if (rear) {
        B(black, s * 0.861, 1.305, 1.42, 0.128, 0.68, 0.129, 0.03)
        B(belt, s * 0.749, 1.097, 1.358, 0.046, 0.588, 0.021).rotation.z =
          -s * 0.126
      }
    }
    // Driver and passenger visors hinge independently.
    const hinge = new T.Group()
    shell.add(hinge)
    hinge.position.set(s * 0.436, 1.607, -0.521)
    hinge.name = s < 0 ? 'leftVisor' : 'rightVisor'
    visors.push(hinge)
    const flap = box(rubber, 0, 0, 0.103, 0.45, 0.027, 0.21, 0.013, hinge)
    bind(flap, s === -1 ? 6 : 7, 'Sun visor')
    box(trim, 0, -0.015, 0.106, 0.223, 0.004, 0.121, 0.002, hinge)
    box(metal, 0, -0.018, 0.159, 0.061, 0.003, 0.006, 0.001, hinge)
    const button = box(
      led,
      s * 0.088,
      1.574,
      -0.379,
      0.088,
      0.014,
      0.057,
      0.006,
    )
    bind(button, 5, 'Reading lights')
    for (const z of [0.853]) {
      pipe(
        trim,
        0.013,
        [s * 0.813, 1.598, z - 0.128],
        [s * 0.756, 1.577, z - 0.085],
        [s * 0.756, 1.577, z + 0.085],
        [s * 0.813, 1.598, z + 0.128],
      )
    }
    // Two-part backrests with soft bolsters and inset perforated upholstery.
    for (const rear of [false, true]) {
      const x = s * (rear ? 0.511 : 0.392),
        // The driver's seat is set forward on its rails.
        z = rear ? 1.341 : 0.463 - (s === Math.sign(driverSeat.eye[0]) ? driverSeat.slide : 0)
      B(black, x, 0.365, z - 0.217, 0.524, 0.253, 0.467, 0.052)
      B(seats, x, 0.497, z - 0.21, 0.576, 0.171, 0.579, 0.081)
      B(insert, x, 0.561, z - 0.259, 0.382, 0.049, 0.463, 0.023)
      if(!rear){
        sportSeat(x,z,{seats,insert,trim,group,item,pipe,stitchAlong,stitch,metal})
        for(const d of [-1,1]){
          B(seats,x+d*.221,.572,z-.236,.125,.116,.49,.052)
          stitchAlong([x+d*.227,.616,z-.46],[x+d*.227,.63,z-.32],[x+d*.227,.63,z-.15])
        }
      }else{
      B(seats, x, 0.879, z, 0.565, 0.745, 0.171, 0.079).rotation.x = 0.167
      B(insert, x, 0.863, z - 0.093, 0.357, 0.602, 0.055, 0.027).rotation.x =
        0.164
      for (const d of [-1, 1]) {
        const h = x + d * 0.221
        B(seats, h, 0.851, z - 0.092, 0.125, 0.66, 0.151, 0.061).rotation.x =
          0.197
        B(seats, h, 0.569, z - 0.241, 0.117, 0.097, 0.486, 0.047)
        pipe(
          stitch,
          0.0019,
          [h, 0.548, z - 0.46],
          [h, 0.62, z - 0.314],
          [h, 0.613, z - 0.217],
        )
        pipe(
          stitch,
          0.002,
          [h, 0.561, z - 0.209],
          [h, 0.772, z - 0.181],
          [h, 1.085, z - 0.12],
          [h, 1.156, z - 0.081],
        )
        stitchAlong(
          [x + d * 0.236, 0.615, z - 0.443],
          [x + d * 0.236, 0.616, z - 0.323],
          [x + d * 0.236, 0.616, z - 0.24],
        )
        for (const shift of [-0.006, 0.006]) {
          const u = x + d * (0.22 + shift)
          stitchAlong(
            [u, 0.622, z - 0.215],
            [u, 0.779, z - 0.183],
            [u, 0.946, z - 0.151],
            [u, 1.104, z - 0.118],
          )
        }
        // Work on the flat front of the insert, in its tilted local frame.
        const seamPoint = (dx, dy) => [
          x + d * dx,
          1.33 + dy * Math.cos(0.11) + 0.034 * Math.sin(0.11),
          z - 0.01 + dy * Math.sin(0.11) - 0.034 * Math.cos(0.11),
        ]
        stitchAlong(
          seamPoint(0.111, -0.071),
          seamPoint(0.111, 0),
          seamPoint(0.111, 0.071),
        )
        stitchAlong(
          seamPoint(0.111, 0.071),
          seamPoint(0.054, 0.071),
          seamPoint(0, 0.071),
        )
        B(metal, x + d * 0.068, 1.237, z + 0.04, 0.012, 0.159, 0.012)
      }
      B(seats, x, 1.329, z + 0.053, 0.326, 0.271, 0.166, 0.078).rotation.x =
        0.11
      B(seats, x, 1.33, z - 0.01, 0.294, 0.22, 0.068, 0.033).rotation.x = 0.11
      }
      B(black, x - s * 0.297, 0.573, z - 0.186, 0.048, 0.089, 0.075, 0.014)
      B(
        surface(0xb92f23),
        x - s * 0.297,
        0.617,
        z - 0.186,
        0.04,
        0.014,
        0.062,
        0.005,
      )
    }
  }
  B(seats, 0, 0.487, 1.096, 0.55, 0.17, 0.542, 0.061)
  B(seats, 0, 0.891, 1.365, 0.56, 0.731, 0.173, 0.065).rotation.x = 0.188
  B(insert, 0, 0.862, 1.278, 0.349, 0.485, 0.052, 0.025).rotation.x = 0.188
  B(seats, 0, 1.227, 1.381, 0.302, 0.158, 0.131, 0.046)
  // Console, phone tray and rear climate screen.
  B(black, 0, 0.468, -0.053, 0.318, 0.466, 1.147, 0.069)
  B(trim, 0, 0.692, -0.025, 0.333, 0.056, 1.12, 0.026)
  B(black, 0, 0.722, -0.067, 0.312, 0.026, 1.015, 0.013)
  B(rubber, 0, 0.774, 0.314, 0.339, 0.133, 0.435, 0.041)
  for (const s of [-1, 1]) {
    pipe(
      stitch,
      0.0015,
      [s * 0.139, 0.827, 0.105],
      [s * 0.145, 0.84, 0.155],
      [s * 0.145, 0.84, 0.5],
    )
    B(black, s * 0.078, 0.818, -0.453, 0.148, 0.039, 0.278, 0.016).rotation.x =
      0.63
    B(trim, s * 0.078, 0.839, -0.45, 0.138, 0.008, 0.248, 0.004).rotation.x =
      0.63
  }
  for (const z of [-0.043, -0.204]) {
    item(
      new T.CylinderGeometry(0.069, 0.069, 0.015, 48),
      metal,
      0,
      0.738,
      z,
      group,
    )
    item(
      new T.CylinderGeometry(0.065, 0.065, 0.017, 48),
      black,
      0,
      0.739,
      z,
      group,
    )
    item(
      new T.CylinderGeometry(0.055, 0.055, 0.018, 48),
      rubber,
      0,
      0.739,
      z,
      group,
    )
  }
  B(black, 0, 0.669, 0.553, 0.287, 0.176, 0.048, 0.023)
  B(trim, 0, 0.663, 0.58, 0.25, 0.141, 0.009, 0.004)
  for (const s of [-1, 1]) {
    B(
      trim,
      -0.394 + s * 0.103,
      0.324,
      -0.837,
      0.101,
      0.12,
      0.027,
      0.011,
    ).rotation.x = -0.321
    for (let j = 0; j < 4; j++)
      B(
        metal,
        -0.394 + s * 0.103,
        0.29 + j * 0.025,
        -0.806 + j * 0.008,
        0.093,
        0.007,
        0.008,
      )
  }
  const seams = new T.InstancedMesh(
    new T.CylinderGeometry(0.00072, 0.00072, 0.005, 5),
    thread,
    stitches.length,
  )
  stitches.forEach((m, i) => seams.setMatrixAt(i, m))
  shell.add(seams)
  const grouped = new Map()
  for (const o of group.children) {
    o.updateMatrix()
    if (!grouped.has(o.material)) grouped.set(o.material, [])
    const g = o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone()
    g.applyMatrix4(o.matrix)
    if (o.material.isMeshStandardMaterial && !o.material.transparent) {
      const p = g.attributes.position,
        normal = g.attributes.normal
      const colors = new Float32Array(p.count * 3)
      for (let i = 0; i < p.count; i++) {
        const y = p.getY(i),
          x = Math.abs(p.getX(i)),
          z = p.getZ(i)
        const edge = Math.min(0.96 - x, y - 0.2, 1.82 - z)
        const cavity = 1 - 0.36 * Math.exp(-Math.max(0, edge) * 9)
        const well = 0.58 + 0.42 * T.MathUtils.smoothstep(y, 0.33, 1.31)
        const sky = 0.89 + 0.11 * normal.getY(i)
        const crease = 1 - 0.31 * Math.exp(-Math.abs(y - 0.59) * 21)
        const shade = well * cavity * sky * crease
        colors.set([shade, shade, shade], i * 3)
      }
      g.setAttribute('color', new T.BufferAttribute(colors, 3))
    }
    grouped.get(o.material).push(g)
    o.geometry.dispose()
  }
  group.clear()
  for (const [material, parts] of grouped) {
    const baked = parts[0].attributes.color ? material.clone() : material
    if (baked !== material) {
      baked.vertexColors = true
      baked.onBeforeCompile = material.onBeforeCompile
      baked.customProgramCacheKey = material.customProgramCacheKey
      baked.color = material.color
    }
    item(mergeGeometries(parts), baked, 0, 0, 0, group)
  }

  return (t, model, dt) => {
    const k = 1 - Math.exp(-dt * 11)
    roof.visible = !t.roof
    sky.opacity = model === 3 ? 0.29 : 0.92
    seats.color.set([0xaa5838, 0x635b53, 0x393d42, 0xebe6dc][model])
    insert.color.copy(seats.color).multiplyScalar(.945)
    oak.color.set(model===3?0x676d78:0xc4a787)
    lamp.intensity += ((t.dome ? 0.91 : 0) - lamp.intensity) * k
    led.color.set(t.dome ? 0xfff2bf : 0x535862)
    visors.forEach(
      (h, i) =>
        (h.rotation.x +=
          (((i ? t.rightVisor : t.visor) ? 1.28 : -0.072) - h.rotation.x) * k),
    )
  }
}
