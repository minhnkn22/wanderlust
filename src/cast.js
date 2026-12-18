// Ready-made avatars worn over the shared pose rig. The walker keeps
// solving seats, doors, grips and foot placement on its own skeleton; a
// stand-in copies that pose onto the avatar's bones each frame.
import * as T from 'three'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import facts from './data/rocketbox.json' with { type: 'json' }

export const castKeys = Object.keys(facts.avatars)
// Walker joint → avatar bone, and the child that gives each its direction.
const side = (ours, theirs) => [
  [ours + 'Shoulder', `Bip01_${theirs}_Clavicle`, null],
  [ours + 'Arm', `Bip01_${theirs}_UpperArm`, ours + 'ForeArm'],
  [ours + 'ForeArm', `Bip01_${theirs}_Forearm`, ours + 'Hand'],
  [ours + 'Hand', `Bip01_${theirs}_Hand`, ours + 'HandMiddle1'],
  [ours + 'UpLeg', `Bip01_${theirs}_Thigh`, ours + 'Leg'],
  [ours + 'Leg', `Bip01_${theirs}_Calf`, ours + 'Foot'],
  [ours + 'Foot', `Bip01_${theirs}_Foot`, ours + 'ToeBase'],
  [ours + 'ToeBase', `Bip01_${theirs}_Toe0`, null],
  ...['Thumb', 'Index', 'Middle', 'Ring', 'Pinky'].flatMap((f, i) =>
    [1, 2, 3].map((n) => [
      `${ours}Hand${f}${n}`,
      `Bip01_${theirs}_Finger${i}${n > 1 ? n - 1 : ''}`,
      `${ours}Hand${f}${n + 1}`,
    ]),
  ),
]
const pairs = [
  ['Hips', 'Bip01_Pelvis', null],
  ['Spine', 'Bip01_Spine', 'Spine1'],
  ['Spine1', 'Bip01_Spine1', 'Spine2'],
  ['Spine2', 'Bip01_Spine2', 'Neck'],
  ['Neck', 'Bip01_Neck', 'Head'],
  ['Head', 'Bip01_Head', null],
  ...side('Left', 'L'),
  ...side('Right', 'R'),
]
const childOf = {
  Bip01_Spine: 'Bip01_Spine1',
  Bip01_Spine1: 'Bip01_Spine2',
  Bip01_Spine2: 'Bip01_Neck',
  Bip01_Neck: 'Bip01_Head',
}
const steps = {
  UpperArm: 'Forearm',
  Forearm: 'Hand',
  Hand: 'Finger2',
  Thigh: 'Calf',
  Calf: 'Foot',
  Foot: 'Toe0',
}
// The avatar bone that gives `name` its direction at rest.
const next = (name) => {
  if (childOf[name]) return childOf[name]
  const part = name.split('_').pop()
  return steps[part] ? name.slice(0, -part.length) + steps[part] : name
}

let load
const templates = new Map()
// The lab and the street share one loader and one template per avatar.
export function template(key) {
  if (!templates.has(key))
    templates.set(
      key,
      (load ??= import('./rocketboxLab.js')).then((m) => m.avatar(key)),
    )
  return templates.get(key)
}
const q = new T.Quaternion(),
  v = new T.Vector3(),
  w = new T.Vector3()
// Dress `rig` (from walker()) as avatar `key`. Returns a promise of the
// per-frame sync; the rig's own body is hidden once the avatar is ready.
export async function standIn(rig, key) {
  const model = clone(await template(key))
  const { root, bones, skin } = rig
  const theirs = {}
  model.traverse((o) => (theirs[o.name] = o))
  model.updateMatrixWorld(true)
  const height = (o) => o.getWorldPosition(v).y
  const rise = height(theirs.Bip01_Pelvis)
  skin.updateMatrixWorld(true)
  root.updateMatrixWorld(true)
  const inRoot = (o, out) => root.worldToLocal(o.getWorldPosition(out))
  const scale = inRoot(bones.Hips, v).y / rise
  model.scale.setScalar(scale)
  const ankle =
    inRoot(bones.LeftFoot, v).y - height(theirs.Bip01_L_Foot) * scale
  // Rest frames: the walker's bind pose has no rotations, so a joint's
  // world rotation is already its change from rest.
  const dir = (a, b, out) => out.copy(b).sub(a).normalize()
  const links = pairs
    .filter(([a, b]) => bones[a] && theirs[b])
    .map(([a, b, child]) => {
      const bone = theirs[b]
      const rest = bone.getWorldQuaternion(new T.Quaternion())
      const fix = new T.Quaternion()
      const far = theirs[next(b)]
      if (child && bones[child] && far && far !== bone) {
        const from = dir(
          bone.getWorldPosition(new T.Vector3()),
          far.getWorldPosition(new T.Vector3()),
          new T.Vector3(),
        )
        // Our rest direction in bind space: child offset with no rotation.
        const to = bones[child].position.clone().normalize()
        fix.setFromUnitVectors(from, to)
        // Hands also match the line across the knuckles, so the palm
        // faces the same way and the wrist carries no stray roll.
        const hand = globalThis.castKnuckles && /^(Left|Right)Hand$/.exec(a)
        if (hand) {
          const s = b.replace('Hand', '')
          const across = dir(
            theirs[s + 'Finger1'].getWorldPosition(new T.Vector3()),
            theirs[s + 'Finger4'].getWorldPosition(new T.Vector3()),
            new T.Vector3(),
          )
          const ours = bones[a + 'Pinky1'].position
            .clone()
            .sub(bones[a + 'Index1'].position)
            .normalize()
          const frame = (x, y) => {
            const yy = y.clone().addScaledVector(x, -y.dot(x)).normalize()
            return new T.Quaternion().setFromRotationMatrix(
              new T.Matrix4().makeBasis(x, yy, x.clone().cross(yy)),
            )
          }
          fix.copy(frame(to, ours)).multiply(frame(from, across).invert())
        }
      }
      return { source: bones[a], bone, rest: fix.multiply(rest) }
    })
  const hold = new T.Quaternion(),
    base = new T.Quaternion(),
    parent = new T.Quaternion()
  root.add(model)
  skin.material.visible = false
  for (const o of skin.children) if (o.isMesh) o.visible = false
  const face = bones.Head.getObjectByName('Driver')
  if (face) face.visible = false
  const feet = [
    [bones.LeftFoot, theirs.Bip01_L_Foot],
    [bones.RightFoot, theirs.Bip01_R_Foot],
  ]
  function sync() {
    skin.updateMatrixWorld(true)
    root.getWorldQuaternion(base).invert()
    model.position.set(0, 0, 0)
    model.updateMatrixWorld(true)
    // Pelvis: our hip position in the avatar's own space.
    const pelvis = theirs.Bip01_Pelvis
    bones.Hips.getWorldPosition(v)
    pelvis.parent.worldToLocal(v)
    pelvis.position.copy(v)
    for (const { source, bone, rest } of links) {
      // Change from rest in root space, applied to the avatar's rest frame.
      source.getWorldQuaternion(hold).premultiply(base).multiply(rest)
      bone.parent.getWorldQuaternion(parent).premultiply(base).invert()
      bone.quaternion.copy(parent.multiply(hold))
      bone.updateMatrixWorld(true)
    }
    // Different leg lengths: settle the lower foot where ours stands.
    let drop = Infinity
    for (const [a, b] of feet)
      drop = Math.min(
        drop,
        inRoot(a, v).y - (inRoot(b, w).y + ankle),
      )
    model.position.y = Math.abs(drop) < 0.3 ? drop : 0
  }
  rig.cast = { model, sync, key }
  return sync
}
