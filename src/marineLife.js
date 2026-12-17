import { parks } from './reserves'
import { terrainSample } from './parkGround'
import * as T from 'three'
import { Batch } from './geometry'
import { worldAt } from './boarding'
import { swellAt } from './swell'
import { surf } from './tide'

// Local +Z is forward. Loft from the flukes to the melon, taper into the beak.
export function dolphin() {
  const m = new Batch()
  const rings = [
    [-1.27, 0.032, 0.022],
    [-0.91, 0.083, 0.06],
    [-0.36, 0.181, 0.067],
    [0.21, 0.237, 0.032],
    [0.68, 0.201, 0.021],
    [0.91, 0.141, 0.017],
    [1, 0.064, -0.045],
    [1.2, 0.028, -0.046],
    [1.23, 0, -0.046],
  ]
  const at = ([z, r, y], i) => [
    r * Math.sin((i * Math.PI) / 8),
    r * Math.cos((i * Math.PI) / 8) + y,
    z,
  ]
  for (let j = 1; j < rings.length; j++)
    for (let i = 0; i < 16; i++) {
      const a = rings[j - 1],
        b = rings[j]
      m.quad(
        at(a, i),
        at(a, i + 1),
        at(b, i + 1),
        at(b, i),
        [
          0x3e5663, 0x435e69, 0x4a6b76, 0x557a81, 0x749199, 0x9aafb0, 0xc3cdca,
          0xd9dcd8,
        ][i < 8 ? i : 15 - i],
      )
    }
  for (const s of [-1, 1]) {
    m.quad(
      [0, 0.03, -0.99],
      [s * 0.39, 0.09, -1.35],
      [s * 0.15, 0.071, -1.28],
      [0, 0.058, -1.25],
      0x455960,
    )
    m.tri(
      [s * 0.12, -0.07, 0.58],
      [s * 0.44, -0.245, 0.07],
      [s * 0.17, -0.08, 0.3],
      0x435863,
    )
    m.quad(
      [s * 0.042, 0.17, -0.3],
      [0, 0.51, -0.39],
      [s * 0.027, 0.32, -0.095],
      [s * 0.04, 0.186, 0.13],
      0x3f5866,
    )
  }
  const group = new T.Group(),
    body = m.mesh(
      group,
      new T.MeshStandardMaterial({
        vertexColors: true,
        roughness: 0.23,
        side: T.DoubleSide,
      }),
      false,
    )
  body.geometry.computeVertexNormals()
  return body
}
export function marineLife(scene, pods, along) {
  const prototype = dolphin(),
    view = new T.Vector3()
  const ring = new T.Mesh(
    new T.RingGeometry(0.77, 1, 32),
    new T.MeshBasicMaterial({
      color: 0xe9ffff,
      transparent: true,
      opacity: 0.5,
      depthWrite: false,
      side: T.DoubleSide,
    }),
  )
  ring.rotation.x = -Math.PI / 2
  const offshorePods = parks
    .filter((r) => r.dolphins)
    .map((r) => {
      const p = r.points.at(-1)
      return {
        station: r.station,
        offshore: terrainSample(p.x, p.z).shore + 43,
        origin: {
          ...p,
          s: r.station,
          angle: Math.atan2(r.sea[1], -r.sea[0]),
          level: -r.base - 0.32,
        },
      }
    })
  const animals = [...pods, ...offshorePods].flatMap(
    ({ station, offshore, origin }) => {
      const a = origin || along(station)
      return [0, 1, 2].map((i) => {
        const body = prototype.clone(),
          foam = ring.clone()
        scene.add(body, foam)
        return { body, foam, a, i, offshore }
      })
    },
  )
  return {
    tick(p, t, enabled) {
      for (const { a, i, offshore, body, foam } of animals) {
        body.visible = foam.visible = false
        if (!enabled || Math.abs(p.s - a.s) > 310) continue
        const phase = t * 0.074 + i * 0.13
        const { x, z } = worldAt(
          a,
          -offshore - 3 * i - 7 * Math.cos(phase),
          64 * Math.sin(phase),
        )
        const depth = a.level ? -(terrainSample(x, z)?.shore ?? 0) : surf(x, z)
        if (depth < 9) continue
        const h = swellAt(x, z, depth, t).height + (a.level ?? -2.4)
        const arc = (t * 0.251 + i * 0.188) % 1
        if (arc < 0.48) {
          body.visible = true
          body.position.set(
            x,
            h - 0.68 + 1.68 * Math.sin((arc / 0.48) * Math.PI),
            z,
          )
          body.rotation.set(
            -0.6 * Math.cos((arc / 0.48) * Math.PI),
            a.angle + Math.atan2(7 * Math.sin(phase), 64 * Math.cos(phase)),
            0.13,
            'YXZ',
          )
        }
        if (arc > 0.36 && arc < 0.69) {
          foam.visible = true
          foam.position.set(x, h + 0.061, z)
          foam.scale.setScalar(0.36 + (arc - 0.36) * 4)
        }
      }
    },
    framed(camera) {
      return animals.some(({ body }) => {
        if (!body.visible || body.position.distanceTo(camera.position) > 185)
          return false
        view.copy(body.position).project(camera)
        return (
          Math.abs(view.x) < 0.81 &&
          Math.abs(view.y) < 0.81 &&
          Math.abs(view.z) < 1
        )
      })
    },
  }
}
