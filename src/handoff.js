import * as T from 'three'
import { Batch } from './geometry'
import { drawProduct, holds } from './stock'
import { holdOf } from './hold.js'

// Pickup props share the till's timeline. Only the transaction can debit
// the player or put the product in the bag.
export function serviceTray(group, actor, venue) {
  const items = new Map()
  for (const choice of venue.choices) {
    if (choice.type !== 'order' || items.has(choice.item)) continue
    const body = new Batch()
    drawProduct(body, choice.item, 0, 0, 0)
    if (choice.item === 'coffee') {
      for (let k = 0; k < 16; k++) {
        const p = (j) => [
          0.059 * Math.cos((j * Math.PI) / 8),
          0.224,
          0.059 * Math.sin((j * Math.PI) / 8),
        ]
        body.tri([0, 0.224, 0], p(k + 1), p(k), 0x241c16)
      }
    }
    const mesh = body.mesh(
      group,
      new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }),
    )
    if (choice.item === 'coffee') mesh.scale.setScalar(0.82)
    // Drawn from its base here, not 87 mm down as it is in a hand.
    const own = holds[choice.item]
    const [x, y, z] = own?.centre ?? [0, 0, 0]
    const size = mesh.scale.x
    mesh.userData.hold = own && (own.pinch
      ? { ...own, centre: [x, y + 0.087, z] }
      : { radius: own.radius * size, at: (own.at + 0.087) * size })
    mesh.name = 'Pickup/' + venue.uid + '/' + choice.item
    mesh.visible = false
    items.set(choice.item, mesh)
  }
  const smooth = T.MathUtils.smoothstep
  return (action) => {
    const prop =
      action?.kind === 'pay' && action.venue === venue.uid
        ? items.get(action.prop)
        : null
    for (const item of items.values()) item.visible = item === prop
    if (!prop) return
    prop.material.color.set(action.product?.color || 0xffffff)
    const t = action.pct
    // Finish closing before lifting. Rest the item on the counter before
    // drawing the hand back and easing the whole arm into its idle pose.
    const lift = smooth(t, 0.16, 0.37) - smooth(t, 0.62, 0.8)
    const reach = smooth(t, 0.16, 0.8)
    const withdraw = smooth(t, 0.81, 0.94)
    const weight = smooth(t, 0, 0.16) * (1 - smooth(t, 0.86, 1))
    const turn = Math.sin(Math.PI * t)
    const { bones } = actor
    bones.Head.rotation.x += 0.25 * turn
    bones.Head.rotation.y -= 0.42 * turn
    const bend = 0.52 * reach * (1 - smooth(t, 0.84, 1))
    bones.Spine.rotation.x += bend
    actor.worn()?.bendForward(bend)
    prop.position.set(
      venue.counter.x + Math.cos(venue.yaw || 0) * (0.48 - 0.281 * reach),
      1.157 + 0.122 * lift,
      venue.z + Math.cos(venue.yaw || 0) * (-0.38 + 0.26 * reach),
    )
    // The target is in the shop frame. Transform once to actor space for IK.
    const target = prop.position.clone().sub(actor.root.position)
    target.y += action.prop === 'meal' ? 0.06 : 0.118
    const turned = actor.root.quaternion.clone().invert()
    target.applyQuaternion(turned)
    // Lift clear of the worktop while pulling back toward the till.
    const retreat = new T.Vector3(0, 0.09, -0.22).multiplyScalar(withdraw)
    target.add(retreat)
    const shape = holdOf(prop)
    if (shape) {
      // The product stays square to the counter; the hand comes from the
      // till's side, with either broad side of a packet toward the palm.
      shape.at.sub(actor.root.position).applyQuaternion(turned)
      shape.at.add(retreat)
      shape.closure = 1 - smooth(t, 0.8, 0.87)
      shape.up.applyQuaternion(turned)
      shape.flip = !!shape.pinch && Math.abs(shape.up.y) < 0.5
      if (shape.face?.applyQuaternion(turned).z < 0) shape.face.negate()
    }
    actor.grip(target, 'Right', weight, 'cup', shape ?? undefined)
  }
}
