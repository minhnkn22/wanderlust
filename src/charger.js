import * as T from 'three'
import { along } from './coast'
import { nearestStop, chargerZ } from './serviceLayout.js'
import { localAt } from './boarding.js'

// A lead runs from the nearest pedestal to the vehicle's actual socket.
// Route it behind the rear bumper when the port faces away from the stand.
export function chargingLead(scene, stationAt = along) {
  const rubber = new T.MeshStandardMaterial({
    color: 0x171820,
    roughness: 0.57,
  })
  const lead = new T.Mesh(new T.BufferGeometry(), rubber)
  const plug = new T.Mesh(
    new T.CylinderGeometry(0.036, 0.045, 0.173, 16),
    rubber,
  )
  const collar = new T.Mesh(
    new T.CylinderGeometry(0.046, 0.046, 0.014, 16),
    new T.MeshBasicMaterial({ color: 0x74f5b6 }),
  )
  plug.add(collar)
  collar.position.y = -0.051
  lead.castShadow = plug.castShadow = true
  lead.visible = plug.visible = false
  scene.add(lead, plug)
  let previous
  const up = new T.Vector3(0, 1, 0)
  const at = (p, x, y, z) =>
    new T.Vector3(x, y, z)
      .applyAxisAngle(up, p.angle)
      .add(new T.Vector3(p.x, 0, p.z))
  return (state, car, ride, bay) => {
    const pose = ride.root.userData.port
    lead.visible = plug.visible = !!(state && pose?.coupled)
    if (!lead.visible) {
      previous = null
      return
    }
    const spec = ride.spec
    const [x, y, z] = spec.chargePort.socket
    const sign = Math.sign(x)
    const port = ride.body.localToWorld(
      new T.Vector3(x + 0.14 * sign * (1 - pose.insertion), y, z),
    )
    if (previous && previous.distanceToSquared(port) < 0.000025) return
    previous = port
    const face = ride.body
      .localToWorld(new T.Vector3(x + sign * 0.51, y - 0.18, z))
      .sub(port)
      .normalize()
    plug.position.copy(port).addScaledVector(face, 0.085)
    plug.quaternion.setFromUnitVectors(up, face)
    const a = stationAt(nearestStop(car.s))
    const start = bay
      ? new T.Vector3(bay.x + 0.19, 1.38, bay.z)
      : [-chargerZ, chargerZ]
          .map((z) => at(a, 10.63, 1.57, z))
          .sort(
            (x, y) => x.distanceToSquared(port) - y.distanceToSquared(port),
          )[0]
    const [u, v] = localAt(car, start)
    const rear =
      spec.dimensions.wheelbase / 2 + spec.dimensions.rearOverhang + 0.33
    const guide = at(car, 1.44 * sign, 0.32, z - 0.14)
    const points = [start]
    if (u * sign < 1.14) {
      if (v < rear - 0.2) points.push(at(car, u, 0.18, (rear + v) * 0.5))
      points.push(at(car, u, 0.157, rear), at(car, 1.42 * sign, 0.116, rear))
    } else {
      points.push(start.clone().lerp(guide, 0.65).setY(0.154))
    }
    points.push(
      guide,
      port.clone().addScaledVector(face, 0.309),
      port.clone().addScaledVector(face, 0.146),
    )
    const cable = new T.CatmullRomCurve3(points)
    lead.geometry.dispose()
    lead.geometry = new T.TubeGeometry(cable, 48, 0.019, 8, false)
  }
}
