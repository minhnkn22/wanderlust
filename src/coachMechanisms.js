import * as T from 'three'
import { wiperPivots } from './rain'
import { chargingPose } from './vehiclePackage.js'

// Each blade is a flexible strip bent against the same curved canopy as the
// exterior glass. Use the cabin's two pivots, skeleton dimensions and phase.
export function bladePair(parent, roofAt, black) {
  const segments = []
  for (const [x, v, start, end] of wiperPivots) {
    const middle = (start + end) / 2
    segments.push(
      [x, v, 0, middle, 0.027, 0.006],
      [x, v, middle - 0.04, middle + 0.04, 0.019, 0.012],
    )
    for (let j = 0; j < 10; j++)
      segments.push([
        x,
        v,
        start + ((end - start) * j) / 10,
        start + ((end - start) * (j + 1)) / 10,
        0.009,
        0.006,
      ])
  }
  const blade = new T.InstancedMesh(
    new T.CylinderGeometry(1, 1, 1, 7),
    black,
    segments.length,
  )
  blade.name = 'Front wiper pair'
  blade.frustumCulled = false
  const obj = new T.Object3D(),
    up = new T.Vector3(0, 1, 0)
  parent.add(blade)
  let last
  return (angle = 0.054) => {
    if (angle === last) return
    last = angle
    const sn = Math.sin(angle),
      cs = Math.cos(angle)
    segments.forEach(([x, v, a, b, lift, r], i) => {
      const pt = (d) => {
        const t = 0.011 + 0.243 * (v + sn * d)
        const [half] = roofAt(t, 1)
        const [u, y, z] = roofAt(
          t,
          T.MathUtils.clamp(((x + cs * d) * 0.957) / half, -0.986, 0.986),
        )
        return new T.Vector3(u, y + lift * 0.81, z - lift * 0.64)
      }
      const low = pt(a),
        high = pt(b)
      obj.position.copy(low).lerp(high, 0.5)
      obj.scale.set(r, low.distanceTo(high) + 0.002, r)
      obj.quaternion.setFromUnitVectors(up, high.sub(low).normalize())
      obj.updateMatrix()
      blade.setMatrixAt(i, obj.matrix)
    })
    blade.instanceMatrix.needsUpdate = true
  }
}

export function portAssembly(part, { body, box, mesh, trim, rim, brake }) {
  const [x, y, z] = part.socket,
    sign = Math.sign(x)
  const hinge = new T.Group()
  hinge.name = 'Charge door'
  hinge.position.set(x, y + 0.078, z)
  body.add(hinge)
  // An upward-swinging smoked lens nests over the receptacle. Keep it closed
  // while driving. Only render the socket interior when the cover is raised.
  box(trim, x - sign * 0.031, y, z, 0.061, 0.167, 0.266, 0.027)
  const dark = new T.MeshPhysicalMaterial({
    color: 0x1f1116,
    clearcoat: 1,
    roughness: 0.19,
    metalness: 0.4,
  })
  box(dark, sign * 0.007, -0.078, 0, 0.016, 0.153, 0.251, 0.008, hinge)
  box(brake, sign * 0.016, -0.041, 0.049, 0.003, 0.008, 0.129, 0.001, hinge)
  const socket = new T.Group()
  socket.position.set(x, y, z)
  socket.name = 'Charge socket'
  body.add(socket)
  const ring = mesh(
    new T.TorusGeometry(0.049, 0.004, 6, 36),
    rim,
    0,
    0,
    0,
    socket,
  )
  ring.rotation.y = Math.PI / 2
  const lamp = new T.MeshBasicMaterial({ color: 0x31ffa6 })
  box(lamp, 0.006 * sign, 0, -0.091, 0.009, 0.03, 0.008, 0.003, socket)
  let phase = 0,
    beat = 0
  return (charging, dt) => {
    const state = chargingPose(part, phase, charging, dt)
    phase = state.phase
    hinge.rotation.z = state.hinge
    socket.visible = phase > 0.03
    beat = charging ? (beat + dt * 4.5) % (Math.PI * 2) : 0
    lamp.color.set(0x32ffa1).multiplyScalar(0.96 + 0.85 * Math.cos(beat))
    return state
  }
}
