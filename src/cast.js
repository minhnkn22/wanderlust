// Ready-made avatars worn over the shared pose rig. The walker keeps
// solving seats, doors, grips and foot placement on its own skeleton; a
// stand-in copies that pose onto the avatar's bones each frame.
import * as T from 'three'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import facts from './data/rocketbox.json' with { type: 'json' }
import { phaseRate } from './gait.js'
import { limb, grasp, release } from './hold.js'
import { localRig, removeRig } from './localRig.js'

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
  const mixed = facts.variants?.[key]
  if (mixed) return compose(key, mixed)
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
// A variant from art/rocketbox-inputs.json: a recorded avatar with some of
// its colour maps repainted by art/rocketbox.py. Mesh and normals are shared.
async function compose(key, v) {
  const model = clone(await template(v.from))
  const [body, head, cut] = await Promise.all(
    ['body_color', 'head_color', 'opacity_color'].map(
      (part) => v.textures[part] && map(key, part, true),
    ),
  )
  model.traverse((o) => {
    if (!o.isMesh) return
    const name = o.material.name,
      swap = name.endsWith('opacity') ? cut : name.endsWith('head') ? head : body
    if (!swap) return
    o.material = o.material.clone()
    o.material.map = swap
    o.material.name = name
  })
  return model
}
// A packed clip from art/rocketbox.py: per-frame bone rotations, a root
// track with the forward travel removed, and that travel in metres.
export async function clip(key) {
  const meta = facts.clips[key]
  const data = await (await fetch(await url('clip_' + key + '.bin'))).arrayBuffer()
  const [frames, count] = new Uint32Array(data, 0, 2)
  return {
    ...meta,
    bones: meta.bones.map((n) => n.replaceAll(' ', '_')),
    root: new Float32Array(data, 8, frames * 3),
    turns: new Int16Array(data, 8 + frames * 12, frames * count * 4),
  }
}
// Pose `out` (bone name → {q, used}) from `clip` at cycle fraction `at`.
const qa = new T.Quaternion(),
  qb = new T.Quaternion()
function sample(source, at, name, index, out) {
  const f = at * (source.frames - 1),
    i = Math.min(source.frames - 2, Math.floor(f)),
    n = source.bones.length
  qa.fromArray(source.turns, (i * n + index) * 4)
  qb.fromArray(source.turns, ((i + 1) * n + index) * 4)
  if (qa.dot(qb) < 0) qb.set(-qb.x, -qb.y, -qb.z, -qb.w)
  qa.x += (qb.x - qa.x) * (f - i)
  qa.y += (qb.y - qa.y) * (f - i)
  qa.z += (qb.z - qa.z) * (f - i)
  qa.w += (qb.w - qa.w) * (f - i)
  return out.copy(qa).normalize()
}
function rootAt(source, at, out) {
  const f = at * (source.frames - 1),
    i = Math.min(source.frames - 2, Math.floor(f))
  return out.fromArray(source.root, i * 3).lerp(v.fromArray(source.root, i * 3 + 3), f - i)
}


export const castKeys = Object.keys(facts.avatars).filter((k) => !facts.avatars[k].reserved)
// Which clip set an avatar or variant moves with.
export const presents = (key) => (facts.variants?.[key]?.from ?? key)[0]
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

// Put `model` in `source`'s pose at cycle fraction `at`, in place.
export function applyClip(model, source, at) {
  source.bones.forEach((name, index) => {
    const bone = model.getObjectByName(name)
    if (bone) sample(source, at, name, index, bone.quaternion)
  })
  rootAt(source, at, model.getObjectByName('Bip01').position)
}
// Bone matrices reach the GPU as 32-bit floats. In world space they are good
// to millimetres near the origin and to centimetres 300 km along the coast,
// where skin tears into shards. Keep each copy's matrices relative to its own
// mesh, worked out in double precision, so skinning is as exact anywhere.
export function steady(model) {
  // `?steady=off` leaves three.js's world-space matrices, for the checks.
  if (new URLSearchParams(globalThis.location?.search).get('steady') === 'off') return model
  model.traverse((mesh) => {
    if (mesh.isSkinnedMesh) localRig(mesh)
  })
  return model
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
// per-frame sync; the caller hides the rig's own body with `rig.cover(true)`.
// Body materials with a shop-colour apron painted through the baked mask.
const aprons = new Map()
async function aproned(material, key, color) {
  const source = facts.variants?.[key]?.from ?? key,
    id = key + '/' + color
  if (!aprons.has(id)) {
    const mask = await map(source, 'apron')
    const m = material.clone()
    m.name = material.name
    m.onBeforeCompile = (shader) => {
      shader.uniforms.apronMask = { value: mask }
      shader.uniforms.apronTint = { value: new T.Color(color) }
      shader.fragmentShader =
        'uniform sampler2D apronMask; uniform vec3 apronTint;\n' +
        shader.fragmentShader.replace(
          '#include <map_fragment>',
          `#include <map_fragment>
          float apronShade=clamp(dot(diffuseColor.rgb,vec3(.3,.59,.11))*.3+.8,.78,1.06);
          diffuseColor.rgb=mix(diffuseColor.rgb,apronTint*apronShade,texture2D(apronMask,vMapUv).r);`,
        )
    }
    m.customProgramCacheKey = () => 'apron'
    aprons.set(id, m)
  }
  return aprons.get(id)
}
export async function standIn(rig, key, wear) {
  const model = steady(clone(await template(key)))
  if (wear?.apron != null) {
    const bodies = []
    model.traverse((o) => o.isMesh && o.material.name.endsWith('body') && bodies.push(o))
    for (const o of bodies) o.material = await aproned(o.material, key, wear.apron)
  }
  const { root, bones, skin } = rig
  const theirs = {}
  model.traverse((o) => (theirs[o.name] = o))
  model.updateMatrixWorld(true)
  const height = (o) => o.getWorldPosition(v).y
  const rise = height(theirs.Bip01_Pelvis)
  skin.updateMatrixWorld(true)
  root.updateMatrixWorld(true)
  const inRoot = (o, out) => root.worldToLocal(o.getWorldPosition(out))
  const scale = (rig.hip ?? inRoot(bones.Hips, v).y) / rise
  model.scale.setScalar(scale)
  const ankle =
    (rig.ankle ?? inRoot(bones.LeftFoot, v).y) -
    height(theirs.Bip01_L_Foot) * scale
  // Rest frames: the walker's bind pose has no rotations, so a joint's
  // world rotation is already its change from rest.
  const dir = (a, b, out) => out.copy(b).sub(a).normalize()
  const links = pairs
    .filter(([a, b]) => bones[a] && theirs[b])
    .map(([a, b, child]) => {
      const bone = theirs[b]
      const rest = bone.getWorldQuaternion(new T.Quaternion())
      const fix = new T.Quaternion()
      // The joint that gives this bone its line at rest: the table's, else
      // its first child; a fingertip continues the segment before it.
      const named = theirs[next(b)]
      const far = named && named !== bone ? named : bone.children.find((c) => c.isBone)
      if (child && bones[child]) {
        const here = bone.getWorldPosition(new T.Vector3())
        const from = far
          ? dir(here, far.getWorldPosition(new T.Vector3()), new T.Vector3())
          : dir(bone.parent.getWorldPosition(new T.Vector3()), here, new T.Vector3())
        // Our rest direction in bind space: child offset with no rotation.
        const to = bones[child].position.clone().normalize()
        fix.setFromUnitVectors(from, to)
        // Hands also match the line across the knuckles, so the palm
        // faces the same way and the wrist carries no stray roll.
        const hand = /^(Left|Right)Hand$/.exec(a)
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
    // Different arm lengths and shoulder heights: bring each wrist to the
    // rig's wrist, where held things, handles and table edges are.
    model.updateMatrixWorld(true)
    sync.arm('Left')
    sync.arm('Right')
  }
  sync.arm = (ours) => {
    const side = ours[0]
    const arm = [
      theirs[`Bip01_${side}_UpperArm`],
      theirs[`Bip01_${side}_Forearm`],
      theirs[`Bip01_${side}_Hand`],
    ]
    reach(root, ...arm, inRoot(bones[ours + 'Hand'], w))
    relax(root, ...arm, theirs[`Bip01_${side}_Finger2`])
  }
  rig.cast = { model, sync, key }
  // Take the avatar off; whoever wears it decides what shows instead.
  sync.remove = () => removeRig(model)
  // Only the head and neck, part way: for a clip-driven body whose head
  // should still do what the rig's head is doing (tipping back to drink).
  const heads = links.filter(({ bone }) => /_(Neck|Head)$/.test(bone.name))
  sync.look = (k) => {
    skin.updateMatrixWorld(true)
    root.getWorldQuaternion(base).invert()
    for (const { source, bone, rest } of heads) {
      source.getWorldQuaternion(hold).premultiply(base).multiply(rest)
      bone.parent.getWorldQuaternion(parent).premultiply(base).invert()
      bone.quaternion.slerp(parent.multiply(hold), k)
    }
  }
  return sync
}

// Two-bone leg correction in `root` space: bend the knee and swing the
// thigh so the ankle lands at height `y`, keeping the foot's own attitude.
const hipAt = new T.Vector3(),
  kneeAt = new T.Vector3(),
  footAt = new T.Vector3(),
  aim = new T.Vector3(),
  axis = new T.Vector3(),
  turnBy = new T.Quaternion(),
  keep = new T.Quaternion(),
  inv = new T.Quaternion(),
  world = new T.Quaternion(),
  above = new T.Quaternion()
// Turn `bone` by `by`, a rotation in `root` space, where it is.
export function turn(root, bone, by) {
  root.getWorldQuaternion(inv).invert()
  bone.getWorldQuaternion(world).premultiply(inv).premultiply(by)
  bone.parent.getWorldQuaternion(above).premultiply(inv).invert()
  bone.quaternion.copy(above.multiply(world))
  bone.updateMatrixWorld(true)
}
export function plant(root, thigh, calf, foot, y) {
  root.worldToLocal(foot.getWorldPosition(goal)).setY(y)
  reach(root, thigh, calf, foot, goal)
}
// The same correction to a point in `root` space: used for legs above and
// for arms, so a hand meets the prop or handle the rig's own hand holds.
const goal = new T.Vector3()
export function reach(root, thigh, calf, foot, to) {
  const at = (o, out) => root.worldToLocal(o.getWorldPosition(out))
  at(thigh, hipAt)
  at(calf, kneeAt)
  at(foot, footAt)
  root.getWorldQuaternion(inv).invert()
  foot.getWorldQuaternion(keep).premultiply(inv)
  aim.copy(to)
  const a = kneeAt.distanceTo(hipAt),
    b = footAt.distanceTo(kneeAt),
    d = Math.min(aim.distanceTo(hipAt), a + b - 1e-3)
  const up = hipAt.clone().sub(kneeAt),
    down = footAt.clone().sub(kneeAt)
  const now = up.angleTo(down),
    want = Math.acos(
      Math.min(1, Math.max(-1, (a * a + b * b - d * d) / (2 * a * b))),
    )
  axis.crossVectors(down, up)
  if (axis.lengthSq() > 1e-10) {
    turn(root, calf, turnBy.setFromAxisAngle(axis.normalize(), now - want))
    at(foot, footAt)
  }
  turn(
    root,
    thigh,
    turnBy.setFromUnitVectors(
      footAt.sub(hipAt).normalize(),
      aim.sub(hipAt).normalize(),
    ),
  )
  // Put the foot back in the attitude the clip gave it.
  foot.parent.getWorldQuaternion(above).premultiply(inv).invert()
  foot.quaternion.copy(above.multiply(keep))
  foot.updateMatrixWorld(true)
}

// The wrist and the hand's attitude stay where the rig put them (they hold
// the cup or the handle); the elbow swings around the shoulder-wrist line
// to where the wrist bends least, held near where it was.
const lineTo = new T.Vector3(),
  palmTo = new T.Vector3(),
  elbowTo = new T.Vector3(),
  tryAt = new T.Vector3()
export function relax(root, upper, lower, hand, knuckle, pull = 0.35, most = 1) {
  if (!knuckle) return 0
  const at = (o, out) => root.worldToLocal(o.getWorldPosition(out))
  at(upper, hipAt)
  at(lower, kneeAt)
  at(hand, footAt)
  at(knuckle, palmTo).sub(footAt).normalize()
  lineTo.copy(footAt).sub(hipAt).normalize()
  elbowTo.copy(kneeAt).sub(hipAt)
  let best = 0,
    least = Infinity
  for (let a = -most; a <= most + 1e-3; a += 0.1) {
    tryAt.copy(elbowTo).applyAxisAngle(lineTo, a).add(hipAt)
    const cost = palmTo.angleTo(tryAt.subVectors(footAt, tryAt)) + pull * Math.abs(a)
    if (cost < least) {
      least = cost
      best = a
    }
  }
  if (!best) return 0
  root.getWorldQuaternion(inv).invert()
  hand.getWorldQuaternion(keep).premultiply(inv)
  turn(root, upper, turnBy.setFromAxisAngle(lineTo, best))
  hand.parent.getWorldQuaternion(above).premultiply(inv).invert()
  hand.quaternion.copy(above.multiply(keep))
  hand.updateMatrixWorld(true)
  return best
}

// A passer-by: captured clips while simply walking or standing, the
// bridged pose for anything the clips do not cover. Returns the per-frame
// driver, called with the arguments the rig's own pose() just received.
export async function performer(rig, key, wear) {
  // Clips first, so the avatar never stands in its rest pose waiting for them.
  const [idle, walk, run, seated] = await Promise.all(
    ['idle', 'walk', 'run', 'sit'].map((n) => motion(presents(key) + '_' + n)),
  )
  const sync = await standIn(rig, key, wear)
  const { model } = rig.cast
  const { root, bones } = rig
  const theirs = {}
  model.traverse((o) => (theirs[o.name] = o))
  // Every bone any clip turns, with its column in each clip.
  const driven = new Map()
  for (const source of [idle, walk, run, seated])
    source.bones.forEach((name, index) => {
      if (!theirs[name]) return
      if (!driven.has(name)) driven.set(name, { bone: theirs[name], at: new Map() })
      driven.get(name).at.set(source, index)
    })
  const mixed = new T.Quaternion(),
    part = new T.Quaternion(),
    place = new T.Vector3(),
    step = new T.Vector3()
  const reach = model.scale.x
  // Ankle height above the floor when this avatar stands.
  model.updateMatrixWorld(true)
  const floor = root.worldToLocal(theirs.Bip01_L_Foot.getWorldPosition(new T.Vector3())).y
  const bonesAtRest = []
  model.traverse((o) => {
    if (o !== model && !o.isMesh)
      bonesAtRest.push([o, o.position.clone(), o.quaternion.clone()])
  })
  // Hands that hold something are solved on the avatar's own arm over the
  // clip, so the body keeps its captured motion while it carries and eats.
  const arms = { Left: limb(root, theirs, 'L'), Right: limb(root, theirs, 'R') }
  for (const arm of Object.values(arms))
    if (arm) Object.assign(arm, { fade: 0, last: null })
  rig.cast.arms = arms
  // A late reach can bend the captured idle over a counter. The clip
  // restores the spine on the next pose, just as it does the reaching arm.
  rig.cast.bendForward = (angle) =>
    turn(root, theirs.Bip01_Spine, turnBy.setFromAxisAngle(axis.set(1, 0, 0), angle))
  const lip = [theirs.Bip01_MUpperLip, theirs.Bip01_MBottomLip]
  const mouthAt = new T.Vector3()
  // Where a rim or a filter meets this face, in the rig's root space.
  if (lip[0] && lip[1])
    rig.mouth = (out) =>
      root.worldToLocal(lip[0].getWorldPosition(out).add(lip[1].getWorldPosition(step)).multiplyScalar(0.5))
  // A carried drink rides at this wearer's own elbow height, forearm level.
  rig.carry = arms.Right
    ? root.worldToLocal(arms.Right.upper.getWorldPosition(new T.Vector3())).y - arms.Right.a - 0.05 * arms.Right.size
    : undefined
  const tips = (k) => k === 'coffee' || k === 'water'
  // `?hold=off` shows the whole-body bridged pose this replaced, for
  // comparison in the lab and to prove the hands check can fail.
  const overlay = new URLSearchParams(globalThis.location?.search).get('hold') !== 'off'
  if (!overlay) delete rig.mouth, delete rig.carry
  const smooth = (x) => x * x * (3 - 2 * x)
  const boned = (arm) => [arm.upper, arm.fore, arm.hand, ...arm.fingers.flatMap((f) => f.steps.map((s) => s.bone))]
  // What the rig says each hand has hold of: the latest word for that side.
  const heldBy = (name) => rig.holds?.findLast((h) => h.side === name && h.weight > 0.001)
  function holdThings(action, dt) {
    // The head follows the rig's drinking head while the action runs.
    const pct = tips(action?.kind) ? action.pct : 0
    const tip = pct ? smooth(Math.min(1, pct / 0.14, (1 - pct) / 0.12)) : 0
    if (tip > 0.001) sync.look(tip)
    rig.mouth?.(mouthAt)
    for (const [name, arm] of Object.entries(arms)) {
      if (!arm) continue
      const hold = heldBy(name)
      const bones = boned(arm)
      if (hold) {
        arm.fade = dt > 0 ? Math.min(1, arm.fade + dt / 0.25) : 1
        const near = 1 - Math.min(1, hold.at.distanceTo(mouthAt) / 0.3)
        arm.held = { ...hold, mouth: mouthAt, sip: near }
        const got = grasp(arm, arm.held, hold.weight * smooth(arm.fade), dt)
        arm.miss = got.miss.length()
        // An arm too short for where the rig put it: the thing comes to the hand.
        if (hold.thing && hold.weight === 1 && arm.fade === 1 && arm.miss > 1e-3) {
          hold.thing.position.add(got.miss)
          arm.held.at = hold.at.clone().add(got.miss)
        }
        arm.last ??= bones.map(() => new T.Quaternion())
        bones.forEach((b, i) => arm.last[i].copy(b.quaternion))
      } else letGo(arm, bones, dt)
    }
  }
  // A hand that has just let go eases back to the clip.
  function letGo(arm, bones, dt) {
    arm.held = null
    if (!arm.fade || !arm.last) return
    arm.fade = dt > 0 ? Math.max(0, arm.fade - dt / 0.25) : 0
    if (!arm.fade) return release(arm)
    bones ??= boned(arm)
    bones.forEach((b, i) => b.quaternion.slerp(arm.last[i], smooth(arm.fade)))
  }
  // A hand sent somewhere after the pose: to a handlebar, a rod, a tray. With
  // nothing said of its shape the wrist just goes where the rig's went.
  const late = { Left: null, Right: null }
  pose.reach = (name, weight, shape) => {
    const arm = arms[name]
    if (!overlay || !arm || !(weight > 0.001)) return
    if (shape) {
      const was = arm.state
      arm.state = late[name]
      arm.held = shape
      arm.miss = grasp(arm, shape, weight, 0).miss.length()
      late[name] = arm.state
      arm.state = was
      return
    }
    const three = [arm.upper, arm.fore, arm.hand]
    const before = three.map((b) => b.quaternion.clone())
    sync.arm(name)
    three.forEach((b, i) => b.quaternion.copy(before[i].slerp(b.quaternion, weight)))
  }
  const tau = Math.PI * 2
  pose.remove = sync.remove
  pose.sync = sync
  // Clips and the bridged pose differ, so a change of mode is eased over
  // a third of a second from the pose last shown, not cut.
  const shown = bonesAtRest.map(([o]) => [o, o.position.clone(), o.quaternion.clone()])
  const spot = new T.Vector3()
  let mode = null,
    since = -1,
    last = -1
  return pose
  function pose(a) {
    const was = drive(a) ? 'clip' : 'bridge',
      now = a[0] ?? 0
    // Nothing to ease from when the pose last shown is an old one: the
    // character has been out of sight, in the car for instance.
    if (now - last > 0.25 || now < last) since = -1
    else if (mode && was !== mode) since = now
    last = now
    mode = was
    const k = since < 0 ? 1 : Math.min(1, Math.max(0, (now - since) / 0.33))
    if (k < 1) {
      const e = k * k * (3 - 2 * k)
      for (const [o, p, r] of shown) {
        o.position.copy(p.lerp(o.position, e))
        o.quaternion.copy(r.slerp(o.quaternion, e))
      }
      model.position.copy(spot.lerp(model.position, e))
    } else {
      for (const [o, p, r] of shown) {
        p.copy(o.position)
        r.copy(o.quaternion)
      }
      spot.copy(model.position)
    }
  }
  function drive(a) {
    const [t, phase, stride, , action, carry, smoking, flinch, sit, water, , , , door, , , , boarding, , jump, moved] = a
    // The pack only matters during an action; a jump state object is
    // passed every frame and counts only while it is doing something.
    const leaping = jump && (jump === true || jump.air || jump.load || jump.tuck || jump.perch)
    // Something in the hand rides on the clips; anything else the clips do
    // not cover takes the whole body to the bridged pose.
    const busy = action || carry || smoking
    const holding = overlay && busy && (tips(action?.kind) || rig.holds?.length > 0)
    const plain =
      (holding || !busy) && !flinch && !door &&
      // The game keeps passing the final weight-shift sample while seated.
      !boarding && !leaping && (!moved || (holding && sit === 1)) && !(water > 0.05)
    if (!plain) {
      sync()
      // That pose brings the wrist to the thing; the hand then closes on it.
      for (const [name, arm] of Object.entries(arms)) {
        if (!arm) continue
        const hold = overlay && heldBy(name)
        arm.fade = 0
        arm.held = hold || null
        if (hold) arm.miss = grasp(arm, hold, hold.weight, a[10] || 0).miss.length()
        else release(arm)
      }
      return
    }
    for (const [o, p, r] of bonesAtRest) {
      o.position.copy(p)
      o.quaternion.copy(r)
    }
    model.position.set(0, 0, 0)
    const k = Math.min(1, Math.max(0, stride)),
      fast = Math.min(1, Math.max(0, a[3] || 0))
    const wrap = (x) => ((x % 1) + 1) % 1
    // The game advances `phase` by distance; play each gait by the same
    // distance over its own measured stride so the feet do not slide.
    const metres = phase / phaseRate(fast)
    const down = Math.min(1, Math.max(0, sit || 0))
    const layers = [
      [idle, (1 - k) * (1 - down), wrap(t / idle.duration)],
      [seated, (1 - k) * down, wrap(t / seated.duration)],
      [walk, k * (1 - fast), wrap(metres / (walk.travel * reach))],
      [run, k * fast, wrap(metres / (run.travel * reach))],
    ].filter((l) => l[1] > 0.001)
    for (const { bone, at } of driven.values()) {
      let total = 0
      for (const [source, weight, time] of layers) {
        const index = at.get(source)
        if (index === undefined) continue
        sample(source, time, bone.name, index, part)
        total += weight
        if (total === weight) mixed.copy(part)
        else mixed.slerp(part, weight / total)
      }
      if (total) bone.quaternion.copy(mixed)
    }
    place.set(0, 0, 0)
    for (const [source, weight, time] of layers)
      place.addScaledVector(rootAt(source, time, step), weight)
    theirs.Bip01.position.copy(place)
    // Seats differ in height and depth: rest the avatar's pelvis where
    // the rig's own solve put its hips on this seat.
    if (down > 0.001) {
      model.updateMatrixWorld(true)
      root.worldToLocal(bones.Hips.getWorldPosition(place))
      root.worldToLocal(theirs.Bip01_Pelvis.getWorldPosition(step))
      model.position.addScaledVector(place.sub(step), down)
      // The captured chair and this seat differ in height: reach the floor.
      model.updateMatrixWorld(true)
      for (const side of ['L', 'R']) {
        const foot = theirs[`Bip01_${side}_Foot`]
        const y = root.worldToLocal(foot.getWorldPosition(step)).y
        plant(
          root,
          theirs[`Bip01_${side}_Thigh`],
          theirs[`Bip01_${side}_Calf`],
          foot,
          y + (floor - y) * down,
        )
      }
    }
    if (holding) holdThings(action, a[10] || 0)
    else for (const arm of Object.values(arms)) if (arm) letGo(arm, null, a[10] || 0)
    return true
  }
}
