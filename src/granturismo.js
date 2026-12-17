import * as T from 'three'
import source from './assets/berlinetta.bin?url&inline'
import { kit } from './meshkit'
import { paint, plane } from './geometry'

export function touring(color, shadow, plate) {
  const parts = kit(source, 10000)
  const root = new T.Group(),
    body = new T.Group(),
    wheels = []
  root.add(body)
  function finish(color, metalness, roughness) {
    return new T.MeshStandardMaterial({
      color,
      metalness,
      roughness,
      side: T.DoubleSide,
    })
  }
  const coat = new T.MeshPhysicalMaterial({
    color,
    metalness: 0.54,
    roughness: 0.215,
    clearcoat: 1,
    clearcoatRoughness: 0.115,
    side: T.DoubleSide,
  })
  const glass = finish(0x162532, 0.57, 0.095)
  const brake = new T.MeshBasicMaterial({ color: 0xff1520 })
  const materials = {
    paint: coat,
    carbon: finish(0x24242b, 0.58, 0.25),
    black: finish(0x222128, 0.24, 0.48),
    alloy: finish(0xcac9c4, 0.94, 0.19),
    graphite: finish(0x424449, 0.83, 0.26),
    red: finish(0x602522, 0.19, 0.45),
    rubber: finish(0x17171a, 0.06, 0.75),
    steel: finish(0x4b4849, 0.79, 0.37),
    white: new T.MeshBasicMaterial({ color: 0xfff3d7 }),
    tail: brake,
    glass,
    windshield: glass,
    dial: finish(0x111516, 0.2, 0.6),
    steering: finish(0x211e20, 0.15, 0.42),
  }
  const centers = [-1.486, 1.314]
  const wheelSet = new T.Group()
  const steering = new T.Group()
  steering.position.set(0, 0.68, -0.726)
  body.add(steering)
  for (const [key, g] of Object.entries(parts)) {
    const rolling = key.startsWith('wheel:')
    const material = materials[rolling ? key.slice(6) : key]
    const mesh = new T.Mesh(g, material)
    mesh.castShadow = mesh.receiveShadow = true
    mesh.name = key
    if (rolling) {
      g.translate(1.024, -0.399, -1.611)
      wheelSet.add(mesh)
    } else if (key === 'steering') {
      g.translate(0, -0.68, 0.726)
      steering.add(mesh)
    } else body.add(mesh)
  }
  for (const side of [-1, 1])
    for (const z of centers) {
      const wheel = wheelSet.clone()
      wheel.scale.x = -side
      wheel.position.set(side * 1.019, 0.4, (z + 0.235) * 1.04)
      root.add(wheel)
      wheels.push(wheel)
    }
  plane(root, shadow, 0, 0.033, 0, 4.35, 6.52).rotation.x = -Math.PI / 2
  plane(body, plate, 0, 0.332, 2.254, 0.411, 0.146)
  const emblem = new T.MeshBasicMaterial({
    transparent: true,
    map: paint(512, 64, (c) => {
      c.font = 'bold 47px sans-serif'
      c.fillStyle = '#eaded7'
      c.textAlign = 'center'
      c.fillText('S O L S T I C E', 256, 51)
    }),
  })
  plane(body, emblem, 0, 0.64, 2.284, 0.5, 0.066)
  // Rear valance and a curved, recessed ribbon of LEDs.
  function band(width, y, thickness, z, mat) {
    const geo = new T.PlaneGeometry(width, thickness, 30, 1)
    const pos = geo.attributes.position
    for (let i = 0; i < pos.count; i++) {
      const u = (pos.getX(i) / width) * 2
      pos.setZ(i, z - 0.154 * u * u - 0.03 * u ** 6)
      pos.setY(i, y + pos.getY(i) + 0.044 * u ** 4)
    }
    geo.computeVertexNormals()
    body.add(new T.Mesh(geo, mat))
  }
  band(2.17, 0.757, 0.09, 2.275, materials.carbon)
  band(2.15, 0.773, 0.022, 2.28, brake)
  band(2.14, 0.739, 0.012, 2.28, brake)
  const panel = paint(512, 128, () => {})
  const cluster = plane(
    body,
    new T.MeshBasicMaterial({ map: panel }),
    0,
    0.779,
    -1.012,
    0.33,
    0.082,
  )
  cluster.rotation.x = -0.19
  let last = -1
  function update(inside, speed, angle) {
    steering.rotation.z = angle * 1.4
    parts.windshield && (body.getObjectByName('windshield').visible = !inside)
    cluster.visible = inside
    const mph = Math.round(Math.abs(speed) * 2.237)
    if (!inside || last === mph) return
    last = mph
    const c = panel.image.getContext('2d')
    c.fillStyle = '#081315'
    c.fillRect(0, 0, 512, 128)
    c.fillStyle = '#b9fcf2'
    c.font = 'bold 77px monospace'
    c.textAlign = 'center'
    c.fillText(mph, 248, 96)
    c.font = 'bold 29px sans-serif'
    c.fillText('MPH', 369, 90)
    c.fillText(speed < 0 ? 'R' : 'D', 91, 90)
    for (let i = 0; i < 37; i++) {
      c.fillStyle = i < 7 + (mph % 30) ? '#ef9963' : '#425056'
      c.fillRect(16 + i * 13, 10, 10, 12)
    }
    panel.needsUpdate = true
  }
  return { root, body, wheels, brake, coat, update }
}
