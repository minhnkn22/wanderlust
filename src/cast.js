// Ready-made avatars worn over the shared pose rig. The walker keeps
// solving seats, doors, grips and foot placement on its own skeleton; a
// stand-in copies that pose onto the avatar's bones each frame.
import * as T from 'three'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import facts from './data/rocketbox.json' with { type: 'json' }

const files = import.meta.glob('./assets/rocketbox/*', {
  query: '?url',
  import: 'default',
})
const url = (name) => files['./assets/rocketbox/' + name]()
const loader = new GLTFLoader()
const textures = new T.TextureLoader()
const clips = new Map()
async function map(key, part, color) {
  const t = await textures.loadAsync(await url(`${key}_${part}.webp`))
  t.flipY = false
  t.colorSpace = color ? T.SRGBColorSpace : T.NoColorSpace
  t.anisotropy = 8
  return t
}
// One avatar: its mesh, the three source materials rebuilt for the browser.
export async function avatar(key) {
  const gltf = await loader.loadAsync(await url(key + '.glb'))
  const [body, bodyN, head, headN, cut] = await Promise.all([
    map(key, 'body_color', true),
    map(key, 'body_normal'),
    map(key, 'head_color', true),
    map(key, 'head_normal'),
    map(key, 'opacity_color', true),
  ])
  gltf.scene.traverse((o) => {
    if (!o.isMesh) return
    o.castShadow = o.receiveShadow = true
    o.frustumCulled = false
    const name = o.material.name
    o.material = name.endsWith('opacity')
      ? new T.MeshStandardMaterial({
          map: cut,
          alphaTest: 0.35,
          side: T.DoubleSide,
          roughness: 0.6,
        })
      : new T.MeshStandardMaterial({
          map: name.endsWith('head') ? head : body,
          normalMap: name.endsWith('head') ? headN : bodyN,
          roughness: 0.72,
        })
    o.material.name = name
  })
  return gltf.scene
}
// Clips drive rotations and the pelvis only, so each avatar keeps its own
// proportions and stays in place for the game to move.
export async function clip(key) {
  const gltf = await loader.loadAsync(await url('clip_' + key + '.glb'))
  const source = gltf.animations[0]
  source.tracks = source.tracks.filter(
    (t) => t.name.endsWith('.quaternion') || t.name === 'Bip01_Pelvis.position',
  )
  return source
}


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

const templates = new Map()
// One template per avatar, shared by the lab and the street.
export function template(key) {
  if (!templates.has(key)) templates.set(key, avatar(key))
  return templates.get(key)
}
const motion = (key) => {
  if (!clips.has(key)) clips.set(key, clip(key))
  return clips.get(key)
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

// A passer-by: captured clips while simply walking or standing, the
// bridged pose for anything the clips do not cover. Returns the per-frame
// driver, called with the arguments the rig's own pose() just received.
export async function performer(rig, key) {
  const sync = await standIn(rig, key)
  const { model } = rig.cast
  const [idleClip, walkClip] = await Promise.all([
    motion(key[0] + '_idle'),
    motion(key[0] + '_walk'),
  ])
  // Sample the clips directly: one entry per driven bone, blended by gait.
  const theirs = {}
  model.traverse((o) => (theirs[o.name] = o))
  const driven = new Map()
  for (const [n, source] of [idleClip, walkClip].entries())
    for (const track of source.tracks) {
      const [name, path] = track.name.split('.')
      if (!theirs[name]) continue
      const id = track.name
      if (!driven.has(id))
        driven.set(id, { bone: theirs[name], path, read: [null, null] })
      driven.get(id).read[n] = track.createInterpolant()
    }
  const a4 = new T.Quaternion(),
    b4 = new T.Quaternion(),
    a3 = new T.Vector3(),
    b3 = new T.Vector3()
  const bonesAtRest = []
  model.traverse((o) => {
    if (o !== model && !o.isMesh)
      bonesAtRest.push([o, o.position.clone(), o.quaternion.clone()])
  })
  const tau = Math.PI * 2
  return function drive(a) {
    const [t, phase, stride, , action, carry, smoking, flinch, sit, , , , , door, , , pack, boarding, , jump, moved] = a
    const plain =
      !action && !carry && !smoking && !flinch && !sit && !door &&
      !boarding && !jump && !moved && !(pack && Object.keys(pack).length)
    if (!plain) return sync()
    for (const [o, p, r] of bonesAtRest) {
      o.position.copy(p)
      o.quaternion.copy(r)
    }
    model.position.set(0, 0, 0)
    const k = Math.min(1, Math.max(0, stride))
    const wrap = (x, d) => ((x % d) + d) % d
    const times = [
      wrap(t, idleClip.duration),
      wrap(phase / tau, 1) * walkClip.duration,
    ]
    for (const { bone, path, read } of driven.values()) {
      const [i, w] = read
      if (path === 'quaternion') {
        if (i) a4.fromArray(i.evaluate(times[0]))
        if (w) b4.fromArray(w.evaluate(times[1]))
        bone.quaternion.copy(i ? a4 : b4)
        if (i && w) bone.quaternion.slerp(b4, k)
      } else {
        if (i) a3.fromArray(i.evaluate(times[0]))
        if (w) b3.fromArray(w.evaluate(times[1]))
        bone.position.copy(i ? a3 : b3)
        if (i && w) bone.position.lerp(b3, k)
      }
    }
  }
}
