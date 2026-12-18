import { Vector3 } from 'three'
import { lodgePlan } from './lodges'
import { worldAt } from './boarding'

// A pair of short dissolves covers the two changes of posture. The walk
// controller stays beside the bed throughout, including when the tab hides.
const up = new Vector3(0, 1, 0)
export function bedCamera(action, frame, avatar, camera, time, lift = 0) {
  if (!action?.room || action.pct < 0.16 || action.pct > 0.84) return
  const pad = action.room.pillow
  // Align the long axis of any mattress to the pose, with the head at
  // the pillow. Each room owns its world-space bed transform.
  if (pad) frame = { ...pad, angle: pad.angle - Math.PI / 2 }
  const dy = pad ? pad.y + lift - 0.68 : 0
  const [x, z] = pad ? [-0.71, 0.24] : lodgePlan.mattress
  const feet = worldAt(frame, x - 0.91, z - 0.28)
  const eye = worldAt(
    frame,
    x - (pad ? 2.05 : 2.45) + 0.32 * action.pct,
    z + (pad ? 0.78 : 1.94),
  )
  const gaze = worldAt(frame, x + 0.14, z - 0.21)
  avatar.root.rotation.set(-Math.PI / 2, 0, -Math.PI / 2, 'XYZ')
  avatar.root.rotateOnWorldAxis(up, frame.angle)
  avatar.root.position.set(feet.x, 1.001 + dy, feet.z)
  avatar.bones.Head.rotation.y = 0.45
  for (const [side, sign] of [
    ['Left', 1],
    ['Right', -1],
  ]) {
    avatar.bones[side + 'Arm'].rotation.set(0.04, 0, -sign * 1.435)
    avatar.bones[side + 'ForeArm'].rotation.set(0, -sign * 0.12, 0)
  }
  avatar.bones.Spine.rotation.x -= 0.028 + 0.01 * Math.sin(1.7 * time)
  avatar.sync?.()
  camera.position.set(eye.x, 2.38 + dy, eye.z)
  camera.lookAt(gaze.x, 1.03 + dy, gaze.z)
  camera.fov = 47
}
