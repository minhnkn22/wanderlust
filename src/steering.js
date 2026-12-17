import * as T from 'three'
import { finish } from './upholstery'
import { paint, plane } from './geometry'

// Proportions from the US Model Y owner's manual, Steering Wheel and Interior.
// Sculpt the tapered airbag and spokes as separate curved, chamfered shells.
export function switchgear(
  wheel,
  { surface, box, bind, black, metal, rod, item },
) {
  const chrome = surface(0xa6a7a8, 0.31, 0.59),
    pad = finish(surface(0x39393a, 0.62), 'dash')
  const satin = surface(0x262728, 0.43, 0.16)
  const curve = (mat, r, points) =>
    item(
      new T.TubeGeometry(
        new T.CatmullRomCurve3(points.map((p) => new T.Vector3(...p))),
        48,
        r,
        9,
      ),
      mat,
      0,
      0,
      0,
      wheel,
    )
  const sculpt = (m, z, depth, r, scale, ...points) => {
    const shape = new T.Shape()
    shape.moveTo(...points[0])
    for (const p of points.slice(1)) shape.bezierCurveTo(...p)
    shape.closePath()
    const g = new T.ExtrudeGeometry(shape, {
      depth,
      bevelSegments: 7,
      curveSegments: 14,
      bevelSize: r,
      bevelThickness: r,
    })
    const pos = g.attributes.position,
      uv = g.attributes.uv
    for (let i = 0; i < pos.count; i++) {
      const x = pos.getX(i),
        y = pos.getY(i)
      pos.setZ(i, pos.getZ(i) - x * x * 0.00068 - y * y * 0.00045)
      uv.setXY(i, x * 0.004, y * 0.004)
    }
    g.scale(0.001 * scale, 0.001 * scale, 0.001)
    g.computeVertexNormals()
    return item(g, m, 0, 0, z, wheel)
  }
  const outline = [
    [-64, 21],
    [-68, 45, -61, 49, 0, 49],
    [61, 49, 68, 45, 64, 21],
    [61, -2, 48, -47, 40, -59],
    [33, -70, -33, -70, -40, -59],
    [-48, -47, -61, -2, -64, 21],
  ]
  sculpt(pad, -0.014, 30, 10, 1.095, ...outline)
  sculpt(black, 0.029, 5, 2, 0.963, ...outline)
  bind(sculpt(pad, 0.033, 6, 4, 0.884, ...outline), 'horn', 'Horn')
  const brand = paint(512, 144, (c) => {
    c.textAlign = 'center'
    c.font = '500 86px Arial'
    c.fillStyle = '#101112'
    c.fillText('T E S L A', 256, 95)
    c.fillStyle = '#a9a9aa'
    c.fillText('T E S L A', 256, 99)
    c.fillStyle = '#b9b8b8'
    c.fillText('T E S L A', 256, 97)
  })
  const badge = plane(
    wheel,
    new T.MeshStandardMaterial({
      map: brand,
      transparent: true,
      metalness: 0.23,
      roughness: 0.36,
    }),
    0,
    0.017,
    0.0434,
    0.081,
    0.0228,
  )
  const extra = paint(512, 144, (c) => {
    c.font = 'bold 82px Arial'
    c.fillStyle = '#676767'
    c.textAlign = 'center'
    c.fillText('C O A S T', 256, 100)
  })
  for (const side of [-1, 1]) {
    const shape = [
      [51, 29],
      [72, 31, 139, 30, 151, 18],
      [157, 12, 169, -2, 174, -14],
      [156, -23, 96, -38, 52, -41],
      [52, -41, 51, 29, 51, 29],
    ]
    const back = sculpt(satin, -0.009, 19, 6, 1, ...shape)
    back.scale.x = side
    const bevel = sculpt(chrome, 0.014, 1, 2, 0.978, ...shape)
    bevel.scale.x = side
    const key = sculpt(satin, 0.017, 2, 1.4, 0.957, ...shape)
    key.scale.x = side
    bind(
      key,
      side < 0 ? 'audio' : 'pilot',
      side < 0
        ? 'Play / pause · Scroll for volume'
        : 'Cruise · Scroll for speed',
    )
    const x = side * 0.115
    box(black, x, 0, 0.012, 0.032, 0.03, 0.01, 0.005, wheel)
    rod(chrome, [x, -0.011, 0.015], [x, 0.011, 0.015], 0.009, 0.009, wheel)
    for (let j = -4; j <= 4; j++)
      rod(
        black,
        [x, j * 0.00225 - 0.00085, 0.015],
        [x, j * 0.00225 + 0.00085, 0.015],
        0.0093,
        0.0093,
        wheel,
      )
    const symbols = paint(256, 128, (c) => {
      c.strokeStyle = '#e7ebed'
      c.lineWidth = 4
      c.lineCap = 'round'
      c.lineJoin = 'round'
      c.beginPath()
      if (side < 0) {
        c.moveTo(16, 74)
        c.lineTo(26, 101)
        c.lineTo(54, 101)
        c.lineTo(64, 74)
        c.quadraticCurveTo(40, 62, 16, 74)
        c.moveTo(40, 100)
        c.lineTo(54, 77)
        c.moveTo(27, 24)
        c.quadraticCurveTo(65, 38, 27, 50)
        c.closePath()
        for (let y of [26, 37, 48]) {
          c.moveTo(8, y)
          c.lineTo(19, y)
        }
        c.moveTo(192, 59)
        c.lineTo(201, 59)
        c.lineTo(216, 46)
        c.lineTo(216, 82)
        c.lineTo(201, 69)
        c.lineTo(192, 69)
        c.closePath()
        c.moveTo(226, 54)
        c.quadraticCurveTo(234, 64, 226, 74)
      } else {
        c.arc(42, 64, 19, Math.PI * 0.86, Math.PI * 2.14)
        c.moveTo(42, 64)
        c.lineTo(53, 53)
        c.moveTo(194, 29)
        c.lineTo(223, 29)
        c.lineTo(223, 46)
        c.lineTo(194, 46)
        c.closePath()
        c.moveTo(223, 35)
        c.lineTo(236, 29)
        c.lineTo(236, 46)
        c.lineTo(223, 41)
        c.moveTo(198, 84)
        c.bezierCurveTo(198, 104, 224, 104, 224, 84)
        c.moveTo(211, 99)
        c.lineTo(211, 108)
        c.roundRect(206, 70, 10, 22, 5)
      }
      c.stroke()
    })
    plane(
      wheel,
      new T.MeshBasicMaterial({ map: symbols, transparent: true }),
      x,
      0,
      0.0128,
      0.076,
      0.038,
      side * 0.157,
    )
    const arc = [
      [0.047, -0.061, 0.006],
      [0.036, -0.103, 0.009],
      [0.022, -0.141, 0.012],
      [0.014, -0.146, 0.012],
      [0, -0.146, 0.012],
    ]
    curve(
      satin,
      0.009,
      arc.map(([a, b, c]) => [a * side, b, c - 0.01]),
    )
    curve(
      chrome,
      0.0021,
      arc.map(([a, b, c]) => [a * side, b, c]),
    )
  }
  const wipe = box(black, -0.54, 1.047, -0.469, 0.032, 0.031, 0.034, 0.009)
  bind(wipe, 'wipers', 'Wipers · Auto / Off / I–IV')
  return (model) => {
    badge.material.map = model === 3 ? brand : extra
  }
}
