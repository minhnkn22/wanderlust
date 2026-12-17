import { vehicle } from './fleet'
import { models } from './vehicles.js'
export { models }
import { crossover } from './modelY'
import { touring } from './granturismo'
import * as T from 'three'
import { paint, plane, tau } from './geometry.js'
const black = new T.MeshStandardMaterial({ color: 0x111118, roughness: 0.52 })
const rubber = new T.MeshStandardMaterial({ color: 0x0f0e11, roughness: 0.95 })
const chrome = new T.MeshStandardMaterial({
  color: 0xbfc3cd,
  metalness: 0.8,
  roughness: 0.24,
})
const windowMat = new T.MeshStandardMaterial({
  color: 0x233b52,
  roughness: 0.14,
  metalness: 0.32,
  envMapIntensity: 2.9,
  side: T.DoubleSide,
})
const bright = new T.MeshBasicMaterial({ color: 0xfff6cf })
const shadow = new T.MeshBasicMaterial({
  transparent: true,
  depthWrite: false,
  map: paint(128, 128, (c, w, h) => {
    const g = c.createRadialGradient(64, 64, 6, 64, 64, 64)
    g.addColorStop(0, '#100a17ed')
    g.addColorStop(0.55, '#110810a8')
    g.addColorStop(1, '#10081800')
    c.fillStyle = g
    c.fillRect(0, 0, w, h)
  }),
})
const plate = new T.MeshBasicMaterial({ map: paint(768, 340, () => {}) })
export function printPlate(text, dark) {
  const map = plate.map,
    c = map.image.getContext('2d')
  c.fillStyle = dark ? '#101317' : '#f6f4e8'
  c.fillRect(0, 0, 768, 340)
  c.strokeStyle = dark ? '#73624a' : '#aaa99e'
  c.lineWidth = 6
  c.beginPath()
  c.roundRect(10, 10, 748, 320, 19)
  c.stroke()
  c.textAlign = 'center'
  c.fillStyle = dark ? '#ffc85e' : '#c5372f'
  c.font = dark ? '700 48px Arial' : 'italic bold 72px Georgia,serif'
  c.fillText(dark ? 'C A L I F O R N I A' : 'California', 384, 79)
  c.font = 'bold 23px Arial'
  c.fillText('JUN', 69, 60)
  c.fillStyle = dark ? '#fabe43' : '#102e53'
  c.font = '600 202px "Barlow Condensed",sans-serif'
  c.fillText(text, 384, 267, 682)
  c.font = 'bold 19px Arial'
  c.fillText('P A C I F I C   •   C O A S T', 384, 314)
  for (const x of [128, 640])
    for (const y of [40, 301]) {
      c.fillStyle = '#84878e'
      c.beginPath()
      c.arc(x, y, 9, 0, 7)
      c.fill()
    }
  map.needsUpdate = true
  return map.image
}
printPlate('FRANK', false)
const cube = new T.BoxGeometry(1, 1, 1)
const cylinder = new T.CylinderGeometry(1, 1, 1, 32)
function loft(parent, sections, material) {
  const vertices = [],
    index = []
  const points = sections[0].length
  sections.forEach((s, i) =>
    s.forEach((p, j) => {
      vertices.push(...p)
      if (!i || !j) return
      let a = i * points + j
      index.push(a - points - 1, a - 1, a, a - points - 1, a, a - points)
    }),
  )
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(vertices, 3))
  geo.setIndex(index)
  geo.computeVertexNormals()
  const mesh = new T.Mesh(geo, material)
  mesh.castShadow = true
  mesh.receiveShadow = true
  parent.add(mesh)
}
// Only the player needs independent contact shadows during flight.
export function groundShadow(root) {
  const material = shadow.clone()
  const patches = root.children.filter(m => m.material === shadow).map(m => {
    m.material = material
    return {m, y:m.position.y, rx:m.rotation.x}
  })
  let raised = false
  return (lift, pitch) => {
    if (!lift && !raised) return
    raised = lift > 0
    material.opacity = shadow.opacity / (1 + lift * 1.65)
    for (const {m,y,rx} of patches) {
      m.visible = lift < .12 || m.position.z === 0
      m.position.y = y - lift + (raised ? m.position.z*Math.sin(pitch) : 0)
      m.rotation.x = rx - (raised ? pitch : 0)
    }
  }
}
export function car(type = 0, color = models[type].color, traffic = false) {
  if (type === 3) return crossover(color, shadow, plate)
  if (!type && !traffic) return touring(color, shadow, plate)
  const suv = type === 1,
    compact = type === 2
  const root = new T.Group(),
    body = new T.Group()
  root.add(body)
  if (compact) root.scale.set(0.92, 1, 0.87)
  if (suv) {
    root.scale.set(1.025, 1.12, 1.07)
    body.position.y = 0.09
  }
  const coat = new T.MeshStandardMaterial({
    color,
    metalness: 0.32,
    roughness: 0.19,
    envMapIntensity: 1.65,
    side: T.DoubleSide,
  })
  const brake = new T.MeshBasicMaterial({ color: 0xff1421 })
  const add = (geometry, mat, x, y, z, w, h, d, parent = body) => {
    const mesh = new T.Mesh(geometry, mat)
    mesh.position.set(x, y, z)
    mesh.scale.set(w, h, d)
    mesh.castShadow = true
    mesh.receiveShadow = true
    parent.add(mesh)
    return mesh
  }
  const box = (mat, ...args) => add(cube, mat, ...args)
  const cyl = (mat, x, y, z, r, h, parent) =>
    add(cylinder, mat, x, y, z, r, h, r, parent)
  const shape = [
    [-2.23, 0.82, 0.69],
    [-2.09, 0.96, 0.78],
    [-1.62, 1.01, 0.92],
    [-1.19, 1.005, 0.94],
    [-0.72, 0.974, 0.93],
    [0.35, 0.972, 0.93],
    [1.12, 1.03, 1.01],
    [1.64, 1.05, 1.02],
    [2.06, 1.01, 0.995],
    [2.19, 0.91, 0.94],
  ]
  const panels = shape.map(([z, w, y]) => {
    const pts = [
      [0, 0.21],
      [w * 0.89, 0.21],
      [w * 0.966, 0.32],
      [w * 0.984, 0.58],
      [w, 0.78 * y],
      [w * 0.994, 0.91 * y],
      [w * 0.93, y],
      [w * 0.74, y + 0.015],
    ]
    return [
      ...pts,
      ...pts
        .slice()
        .reverse()
        .map(([x, y]) => [-x, y]),
    ].map(([x, y]) => [x, y, z])
  })
  loft(body, panels, coat)
  box(coat, 0, 0.552, 2.14, 1.826, 0.77, 0.105)
  box(coat, 0, 0.465, -2.18, 1.65, 0.45, 0.1)
  const high = suv ? 1.62 : compact ? 1.48 : 1.35
  const end = suv ? 1.92 : compact ? 1.7 : 1.51
  const back = suv ? 1.73 : compact ? 1.16 : 0.57
  const cab = [
    [-1.1, 0.922, 0.88],
    [-0.33, high - 0.04, 0.718],
    [-0.18, high, 0.7],
    [back - 0.13, high, 0.7],
    [back, high - 0.045, 0.72],
    [end, 0.978, 0.871],
  ]
  const glass = cab.map(([z, y, w]) => [
    [-0.897, 0.885, z],
    [-w, y - 0.025, z],
    [-w * 0.85, y, z],
    [0, y + 0.026, z],
    [w * 0.85, y, z],
    [w, y - 0.025, z],
    [0.897, 0.885, z],
  ])
  // The Sierra has a retracting front roof panel between its rails.
  let hatch
  if (suv && !traffic) {
    const lip = 0.64
    glass.splice(
      3,
      0,
      glass[2].map(([x, y]) => [x, y, lip]),
    )
    for (const strip of [glass.slice(0, 3), glass.slice(3)])
      loft(body, strip, windowMat)
    for (const row of [glass.slice(1, 3), glass.slice(3, 6)])
      loft(
        body,
        row.map((r) =>
          r.slice(1, 6).map(([x, y, z]) => [x * 1.03, y + 0.018, z]),
        ),
        coat,
      )
    for (const side of [-1, 1]) {
      loft(
        body,
        glass.slice(2, 4).map((r) => (side === 1 ? r.slice(4) : r.slice(0, 3))),
        windowMat,
      )
      box(coat, side * 0.615, high, 0.23, 0.21, 0.052, 0.824)
      box(black, side * 0.514, high, 0.23, 0.034, 0.075, 0.84)
    }
    for (const z of [-0.18, lip])
      box(black, 0, high + 0.022, z, 1.055, 0.055, 0.03)
    hatch = box(windowMat, 0, high + 0.054, 0.23, 1.048, 0.023, 0.826)
    box(black, 0, 1.021, 0.23, 1.3, 0.025, 1.1)
  } else {
    loft(body, glass, windowMat)
    loft(
      body,
      glass
        .slice(1, 5)
        .map((row) =>
          row.slice(1, 6).map(([x, y, z]) => [x * 1.03, y + 0.018, z]),
        ),
      coat,
    )
  }
  if (!traffic) {
    const lines = new T.MeshStandardMaterial({
      color: 0x3d3c42,
      roughness: 0.4,
    })
    for (let i = 1; i <= 9; i++) {
      const v = i / 10
      const y = T.MathUtils.lerp(high - 0.045, 0.978, v) + 0.031
      const z = T.MathUtils.lerp(back, end, v) + 0.008
      box(lines, 0, y, z, 1.08 + v * 0.27, 0.004, 0.007)
    }
    box(black, 0, high - 0.02, back + 0.071, 0.49, 0.042, 0.041)
    box(brake, 0, high - 0.017, back + 0.095, 0.418, 0.017, 0.018)
  }
  const wheels = []
  for (let s of [-1, 1]) {
    const beam = (a, b, w, mat = coat) => {
      const f = new T.Vector3(...a),
        t = new T.Vector3(...b),
        mid = f.clone().lerp(t, 0.5)
      const mesh = box(mat, mid.x, mid.y, mid.z, w, w, f.distanceTo(t))
      mesh.lookAt(t)
    }
    beam([s * 0.87, 0.92, -1.09], [s * 0.72, high - 0.04, -0.33], 0.065)
    beam([s * 0.72, high - 0.04, back], [s * 0.88, 0.974, end], 0.126)
    beam([s * 0.898, 0.89, 0.16], [s * 0.715, high, 0.16], 0.046, black)
    if (suv) box(black, s * 0.62, high + 0.082, 0.75, 0.056, 0.065, 1.85)
    box(black, s * 0.968, 0.235, 0, 0.078, 0.11, 2.2)
    box(black, s * 0.97, 0.91, -0.69, 0.22, 0.056, 0.08)
    box(coat, s * 1.076, 0.978, -0.68, 0.189, 0.119, 0.21)
    box(windowMat, s * 1.076, 0.974, -0.571, 0.16, 0.081, 0.012)
    box(chrome, s * 0.994, 0.788, 0.35, 0.021, 0.036, 0.21)
    for (let z of [-1.43, 1.43]) {
      const wheel = new T.Group()
      wheel.position.set(s * 0.927, suv ? 0.389 : 0.351, z)
      root.add(wheel)
      wheels.push(wheel)
      const disc = (mat, x, r, h) => {
        cyl(mat, x * s, 0, 0, r, h, wheel).rotation.z = Math.PI / 2
      }
      disc(rubber, 0, suv ? 0.396 : 0.356, 0.286)
      disc(chrome, 0.142, 0.261, 0.021)
      disc(black, 0.155, 0.229, 0.015)
      {
        disc(chrome, 0.164, 0.072, 0.026)
        for (let i = 0; i < 6; i++) {
          const angle = (i * tau) / 6
          box(
            chrome,
            0.17 * s,
            Math.cos(angle) * 0.137,
            Math.sin(angle) * 0.137,
            0.026,
            0.188,
            0.041,
            wheel,
          ).rotation.x = angle + 0.14
        }
      }
    }
    if (traffic) {
      const x = s * 0.998
      box(black, x, 0.561, 0.147, 0.015, 0.613, 0.019)
      box(black, x, 0.555, -0.925, 0.019, 0.537, 0.014)
      box(black, x, 0.689, 1.015, 0.02, 0.417, 0.017)
      for (const j of [-0.075, 0.858])
        box(chrome, x * 1.013, 0.781, j, 0.017, 0.033, 0.18)
      box(black, s * 0.919, 0.644, -2.122, 0.076, 0.131, 0.22)
      box(bright, s * 0.956, 0.662, -2.077, 0.022, 0.04, 0.265)
    }
    box(bright, s * 0.612, 0.628, -2.241, 0.409, 0.08, 0.022)
  }
  box(black, 0, 0.368, -2.239, 1.38, 0.154, 0.024)
  box(black, 0, 0.805, 2.202, 1.824, 0.205, 0.036)
  box(brake, 0, 0.857, 2.226, 1.76, 0.026, 0.017)
  box(black, 0, 0.276, 2.186, 1.836, 0.173, 0.109)
  box(black, 0, 0.365, 2.207, 1.32, 0.063, 0.056)
  for (let s of [-1, 1]) {
    for (let i = 0; i < 3; i++) {
      box(
        brake,
        s * (0.54 + i * 0.138),
        0.791,
        2.232,
        0.093,
        0.078,
        0.02,
      ).rotation.z = -s * 0.21
    }
    box(black, s * 0.78, 0.451, 2.205, 0.218, 0.041, 0.029)
    box(brake, s * 0.78, 0.461, 2.221, 0.157, 0.018, 0.018)
    for (let i = 0; i < 2; i++) {
      cyl(
        chrome,
        s * (0.662 + 0.141 * i),
        0.289,
        2.242,
        0.066,
        0.14,
      ).rotation.x = Math.PI / 2
      cyl(
        black,
        s * (0.662 + 0.141 * i),
        0.289,
        2.316,
        0.052,
        0.012,
      ).rotation.x = Math.PI / 2
    }
    for (let i = 0; i < 3; i++)
      box(black, s * (0.13 + 0.184 * i), 0.221, 2.19, 0.026, 0.123, 0.21)
  }
  box(black, 0, 0.543, 2.205, 0.529, 0.235, 0.04)
  plane(body, plate, 0, 0.542, 2.228, 0.486, 0.199)
  box(chrome, 0, 0.79, 2.238, 0.089, 0.043, 0.014).rotation.z = 0.48
  box(suv ? black : coat, 0, 1.007, 2.081, 1.841, 0.048, 0.144)
  if (suv) {
    box(black, 0, 1.01, 2.127, 1.902, 0.09, 0.08)
    box(black, 0, 0.4, 2.211, 1.97, 0.082, 0.13)
    for (let s of [-1, 1]) {
      box(black, s * 0.86, 1.18, 1.99, 0.14, 0.43, 0.15)
      box(brake, s * 0.86, 1.18, 2.08, 0.1, 0.362, 0.053)
      box(black, s * 0.97, 0.68, 0, 0.076, 0.093, 4.08)
    }
  }
  if (compact) {
    box(black, 0, 1.19, 2.06, 1.98, 0.06, 0.212)
    for (let s of [-1, 1]) box(black, s * 0.68, 1.1, 2.06, 0.035, 0.18, 0.12)
  }
  plane(root, shadow, 0, 0.032, 0, 3.8, 6.66).rotation.x = -Math.PI / 2
  return { root, body, wheels, brake, coat, hatch }
}

export function streetCar(type, color) {
  return vehicle(type, color, shadow)
}
