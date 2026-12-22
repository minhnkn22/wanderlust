import { liftedCup } from './tableProps'
import { drinkPose, weightShift } from './performanceClips'
import { smokePose, gesture, ease } from './rituals'
import { uniformRig } from './uniform'
import { portraitRig, persona } from './identity'
import clips from './data/stride.json'
import {
  ankle,
  measuredStep,
  stanceWidth,
  supportFoot,
  sampleTrack,
} from './gait'
import { windbreaker, denim, attire } from './outfit'
import { skinTones } from './identity'
import { vapor, cigarette as rolled, lighter } from './ember'
import { snackRack, taste, animateDrink } from './refreshments'
import * as T from 'three'
import { drawProduct, holds as heldAs } from './stock'
import { holdOf } from './hold.js'
import { Batch, plane, paint } from './geometry'
import { unpack } from './meshkit'
import legacy from './assets/driver.bin?inline&url'
import figure from './assets/figure.bin?inline&url'
import { measured } from './measured'
import { wear, outfitFor, shod, fitted } from './garb'
import { hairStyles, wardrobe } from './identity'
export { measured }

// The hm08 figure keeps its garments in the pattern space of the earlier rig.
// Each joint carries its pattern position, its position on the measured body
// and the stretch between them, so every bound mesh takes the same proportions.
function rig() {
  const bytes = unpack(measured ? figure : legacy)
  const [len, num, indices] = new Uint32Array(bytes.buffer, 0, 3)
  const rows = JSON.parse(new TextDecoder().decode(bytes.slice(12, 12 + len)))
  const bones = rows.map((r) =>
    measured ? [r[0], r[1], r[5], r[6], r[7]] : r.slice(0, 5),
  )
  const fitting = measured
    ? rows.map((r) => {
        const m = new T.Matrix4()
        // prettier-ignore
        m.set(
          r[8], r[9], r[10], 0,
          r[11], r[12], r[13], 0,
          r[14], r[15], r[16], 0,
          0, 0, 0, 1,
        )
        return m.multiply(new T.Matrix4().makeTranslation(-r[2], -r[3], -r[4]))
      })
    : null
  const g = new T.BufferGeometry()
  let cursor = len + 12
  for (const [name, size, scale] of [
    ['position', 3, 14000],
    ['normal', 3, 32767],
    ['uv', 2, 15000],
  ]) {
    const a = new Int16Array(bytes.buffer, cursor, num * size)
    cursor += a.byteLength
    g.setAttribute(
      name,
      new T.BufferAttribute(
        Float32Array.from(a, (k) => k / scale),
        size,
      ),
    )
  }
  g.setAttribute(
    'skinIndex',
    new T.BufferAttribute(bytes.slice(cursor, cursor + 4 * num), 4),
  )
  cursor += num * 4
  g.setAttribute(
    'skinWeight',
    new T.BufferAttribute(bytes.slice(cursor, cursor + 4 * num), 4, true),
  )
  cursor += num * 4
  g.setIndex(
    new T.BufferAttribute(new Uint16Array(bytes.buffer, cursor, indices), 1),
  )
  cursor += 2 * indices
  if (measured) {
    // 0 skin, 1 shirt, 2 trousers, 3 shoe upper, 4 sole
    cursor += -cursor & 3
    g.setAttribute(
      'part',
      new T.BufferAttribute(
        Float32Array.from(bytes.subarray(cursor, cursor + num)),
        1,
      ),
    )
    cursor += num + (-num & 3)
  }
  const url = URL.createObjectURL(
    new Blob([bytes.subarray(cursor)], { type: 'image/webp' }),
  )
  const map = new T.TextureLoader().load(url, () => URL.revokeObjectURL(url))
  map.flipY = false
  map.colorSpace = T.SRGBColorSpace
  // Keep the side bunches clear of the head restraint and roof trim.
  const positions = g.attributes.position
  for (let i = 0; i < (measured ? 0 : num); i++) {
    const x = positions.getX(i),
      y = positions.getY(i),
      z = positions.getZ(i)
    if (y <= 1.35) continue
    const t = T.MathUtils.smoothstep(Math.abs(x), 0.103, 0.26)
    positions.setXYZ(i, x * (1 - 0.27 * t), y - 0.043 * t, z + 0.014 * t)
  }
  g.userData.shared = true
  return { g, map, bones, fitting }
}
let shared
const shirts = [0xe7e2d6, 0x35506b, 0xa9483a, 0x4f6b52, 0xd9b45a, 0x2c2f38, 0x8a6f9c, 0xc9785a]
const trousers = [0x304154, 0x23262d, 0x6d6352, 0x3f4a3c, 0x54657c]
const hairTints = [0x35251d, 0x17120f, 0x5a3b26, 0x8a6a45, 0x241a17, 0xb9975f, 0x6f3a23, 0x8d8a86]
export const driverHead = portraitRig
let torso
function headless(g) {
  if (measured) return g
  const body = new T.BufferGeometry()
  for (const [name, attr] of Object.entries(g.attributes))
    body.setAttribute(name, attr)
  const a = g.index.array,
    v = g.attributes.position,
    ids = []
  for (let i = 0; i < a.length; i += 3)
    if (Math.max(v.getY(a[i]), v.getY(a[i + 1]), v.getY(a[i + 2])) < 1.338)
      ids.push(a[i], a[i + 1], a[i + 2])
  body.setIndex(ids)
  body.userData.shared = true
  return body
}
let footShade
import { localRig } from './localRig'
// Draw, or stop drawing, the generated body, clothes, face and hair. Layers,
// not `visible`: dress() keeps choosing garments under an avatar without
// bringing them back on screen.
function covered(skin, head, on) {
  skin.material.visible = !on
  const set = (o) => (on ? o.layers.disableAll() : o.layers.set(0))
  for (const o of skin.children) if (o.isMesh) o.traverse(set)
  for (const o of head.children) if (!o.isBone) o.traverse(set)
}
export function walker(
  tone = 0xffffff,
  uniform,
  guest = false,
  fixed = null,
  name = '',
  // 'f' or 'm' from the person's regional data; any avatar when absent.
  presents = '',
) {
  const { g, map, bones, fitting } = (shared ??= rig()),
    root = new T.Group(),
    byName = {}
  const player = tone === 0xffffff && !uniform
  // Each body idles on its own clock so a queue never breathes in step.
  let own = (tone % 977) * 0.071 + (fixed || 0) * 1.7
  for (let i = 0; i < name.length; i++) own += name.charCodeAt(i) * 0.37
  const skin = new T.SkinnedMesh(
    player || fixed !== null ? (torso ??= headless(g)) : g,
    new T.MeshStandardMaterial({
      map,
      roughness: 0.82,
      side: T.DoubleSide,
      color: tone,
    }),
  )
  skin.material.userData.local = true
  skin.material.userData.measured = measured
  skin.castShadow = skin.receiveShadow = true
  skin.frustumCulled = false
  skin.normalizeSkinWeights()
  const parts = bones.map(([name]) => (byName[name] = new T.Bone()))
  bones.forEach(([, parent, x, y, z], i) => {
    const b = parts[i]
    b.name = bones[i][0]
    b.position.set(x, y, z)
    if (parent >= 0) {
      b.position.sub(new T.Vector3(...bones[parent].slice(2)))
      parts[parent].add(b)
    } else skin.add(b)
  })
  skin.updateMatrixWorld(true)
  skin.bind(new T.Skeleton(parts))
  if (fitting)
    fitting.forEach((m, i) => skin.skeleton.boneInverses[i].copy(m))
  localRig(skin)
  skin.scale.setScalar(1.038)
  root.add(skin)
  let glance
  let soak
  // Every measured figure has a portrait. Passers-by take a stable look
  // from their tint so the same person keeps the same face and clothes.
  const pick = measured && !player ? tone % 251 : 0
  const look = fixed ?? (measured && !player ? pick % 4 : null)
  if (player || look !== null) {
    const face = portraitRig(look)
    glance = face.userData.look
    byName.Head.add(face)
    face.position.set(0, player || measured ? 0.014 : -0.008, 0.012)
    if (measured && !player) face.scale.setScalar(0.925)
    if (fixed === null && look !== null)
      face.userData.cut(...(fitted ? [pick % hairStyles, hairTints[(pick >> 3) % hairTints.length]] : [pick % 3]))
    if (player) {
      windbreaker(skin, byName)
      soak = denim(skin.material)
      if (measured) shod(skin, wardrobe.at(-1))
    } else if (measured && !(uniform && fixed !== null)) {
      const c = new T.Color(tone)
      const dark = c.r + c.g + c.b < 1.5
      skin.material.color.set(0xffffff)
      attire(skin.material, {
        skin: skinTones[look],
        shirt: uniform
          ? uniform
          : dark
            ? tone
            : shirts[(pick >> 2) % shirts.length],
        dye: dark ? tone : trousers[(pick >> 4) % trousers.length],
        shoe: [0xe9e6df, 0x2b2c31, 0x7a5a43, 0x4a5f7a][pick % 4],
      })
      // Modelled shoes for everyone; a whole outfit for passers-by.
      const worn = fixed === null && !uniform ? outfitFor(pick) : { shoes: 'sneakers' }
      wear(skin, {
        ...worn,
        skin: skinTones[look],
        shirt: dark ? tone : shirts[(pick >> 2) % shirts.length],
        dye: dark ? tone : trousers[(pick >> 4) % trousers.length],
      })
    }
  }
  const hipRest = bones.find((b) => b[0] === 'LeftUpLeg')[3],
    ankleRest = (0.098 / 0.11493) * bones.find((b) => b[0] === 'LeftFoot')[3]
  const locks = [supportFoot(), supportFoot()]
  const contacts = []
  if (uniform && fixed !== null) {
    uniformRig(skin, byName, uniform, fixed, name)
    skin.scale.setScalar(1.09)
  } else if (uniform) {
    // Uniform and cap follow the animated chest and head.
    const material = new T.MeshStandardMaterial({
      color: uniform,
      roughness: 0.81,
    })
    const apron = new T.Mesh(
      new T.CylinderGeometry(0.126, 0.159, 0.347, 24),
      material,
    )
    apron.scale.z = 0.711
    apron.position.set(0, -0.095, 0.008)
    byName.Spine2.add(apron)
    const tag = new T.Mesh(
      new T.BoxGeometry(0.064, 0.029, 0.004),
      new T.MeshStandardMaterial({ color: 0xf1e9be }),
    )
    tag.position.set(0.053, 0.025, 0.14)
    tag.rotation.y = 0.35
    apron.add(tag)
    const cap = new T.Mesh(
      new T.SphereGeometry(0.124, 28, 14, 0, Math.PI * 2, 0, 1.61),
      material,
    )
    cap.position.set(0, 0.139, -0.013)
    cap.scale.set(1, 0.88, 1.21)
    byName.Head.add(cap)
    const brim = new T.Mesh(
      new T.CylinderGeometry(0.115, 0.118, 0.009, 26),
      material,
    )
    brim.scale.z = 0.842
    brim.position.set(0, 0.14, 0.077)
    byName.Head.add(brim)
    skin.scale.setScalar(tone === 0xffd7ba ? 1.121 : 1.09)
  } else {
    footShade ??= new T.MeshBasicMaterial({
      map: paint(96, 96, (c) => {
        const g = c.createRadialGradient(48, 48, 0, 48, 48, 48)
        g.addColorStop(0, '#150f14aa')
        g.addColorStop(0.53, '#120f1433')
        g.addColorStop(1, '#120f1400')
        c.fillStyle = g
        c.fillRect(0, 0, 96, 96)
      }),
      transparent: true,
      depthWrite: false,
    })
    for (let i = 0; i < 2; i++) {
      const shadow = plane(root, footShade.clone(), 0, 0.013, 0, 0.3, 0.46)
      shadow.material.userData.local = true
      shadow.rotation.x = -Math.PI / 2
      contacts.push(shadow)
    }
  }
  const props = {}
  if (tone === 0xffffff) {
    for (const kind of ['food', 'water', 'coffee', 'meal']) {
      const batch = new Batch()
      drawProduct(batch, kind, 0, -0.087, 0)
      props[kind] = batch.mesh(root)
      props[kind].visible = false
      props[kind].userData.hold = heldAs[kind]
    }
  }
  const bites = tone === 0xffffff || guest ? snackRack(root) : {}
  let cigarette, plume, breath, flint, paper
  if (tone === 0xffffff) {
    cigarette = new T.Group()
    root.add(cigarette)
    paper = rolled(cigarette)
    plume = vapor(root)
    breath = vapor(root)
    flint = lighter(root)
  }
  // Two-bone reach with the elbow biased down and away from the torso.
  const palms = []
  // What each hand closes on this frame, in root space: the one description
  // an avatar worn over this rig solves its own arm and fingers from.
  const holds = []
  // A worn avatar, once it has one: its mouth is where a rim or filter goes.
  let dressed = null
  function grip(item, side = 'Right', weight = 1, hold = false, round = null) {
    if (round)
      holds.push({ side, weight, at: round.at ?? item.clone(), ...round })
    const arm = byName[side + 'Arm'],
      fore = byName[side + 'ForeArm'],
      hand = byName[side + 'Hand']
    const sign = side === 'Right' ? -1 : 1
    const shoulder = arm.getWorldPosition(new T.Vector3())
    const target = root.localToWorld(
      item
        .clone()
        .add(
          hold
            ? new T.Vector3(
                sign * (hold === 'small' ? 0.061 : 0.075),
                -0.036,
                hold === 'small' ? 0.004 : -0.056,
              )
            : new T.Vector3(sign * 0.036, 0.015, -0.035),
        ),
    )
    const ray = target.clone().sub(shoulder)
    const a = fore.position.length() * skin.scale.x,
      b = hand.position.length() * skin.scale.x
    const reach = T.MathUtils.clamp(
      ray.length(),
      Math.abs(a - b) + 0.001,
      a + b - 0.002,
    )
    ray.normalize()
    const along = (a * a - b * b + reach * reach) / (2 * reach)
    const out = new T.Vector3(sign * 0.56, -1, 0.04).applyQuaternion(
      root.getWorldQuaternion(new T.Quaternion()),
    )
    out.addScaledVector(ray, -out.dot(ray)).normalize()
    const elbow = shoulder
      .addScaledVector(ray, along)
      .addScaledVector(out, Math.sqrt(Math.max(0, a * a - along * along)))
    function aim(bone, child, point) {
      const dir = point
        .clone()
        .sub(bone.getWorldPosition(new T.Vector3()))
        .normalize()
      dir.applyQuaternion(
        bone.parent.getWorldQuaternion(new T.Quaternion()).invert(),
      )
      bone.quaternion.slerp(
        new T.Quaternion().setFromUnitVectors(
          child.position.clone().normalize(),
          dir,
        ),
        weight,
      )
    }
    aim(arm, fore, elbow)
    aim(fore, hand, target)
    if (hold) {
      // Align the palm across the handle instead of inheriting the forearm
      // twist. Local +Z is the index edge, local -Y curls into the grip.
      const axis = new T.Vector3(
        hold === 'small' ? -0.91 : -0.44,
        sign * 0.249,
        sign * (hold === 'small' ? 0.32 : 0.864),
      ).normalize()
      const knuckles = new T.Vector3(0, 1, 0)
      const normal = knuckles.clone().cross(axis).normalize()
      knuckles.crossVectors(axis, normal)
      const rotation = new T.Quaternion().setFromRotationMatrix(
        new T.Matrix4().makeBasis(axis, normal, knuckles),
      )
      rotation
        .premultiply(root.getWorldQuaternion(new T.Quaternion()))
        .premultiply(fore.getWorldQuaternion(new T.Quaternion()).invert())
      palms.push({ hand, rotation, weight })
    }
  }
  function pose(
    t,
    phase,
    stride,
    run = 0,
    action,
    carry,
    smoking = false,
    flinch = 0,
    sit = 0,
    water = 0,
    dt = 0,
    ground,
    lean = 0,
    door = 0,
    handle = null,
    effort = 0,
    pack = {},
    boarding = null,
    seatHeight = 0.5,
    jump,
    motion,
  ) {
    palms.length = 0
    holds.length = 0
    if (soak) soak.value = Math.max(0, water, soak.value - 0.016 * dt)
    glance?.(t, lean, stride, phase, action, effort)
    const load = jump?.load || 0,
      tuck = jump?.tuck || 0
    const hips = byName.Hips
    // Standing idle: settle on one leg, dwell, then shift to the other.
    // The planted feet stay locked, so the legs absorb the transfer.
    const still =
      (1 - stride) * (1 - Math.min(1, sit)) * (jump || boarding || door ? 0 : 1)
    const settle =
      still *
      Math.tanh(
        2.6 * Math.sin(0.19 * t + own) + 1.5 * Math.sin(0.123 * t + 2.1 * own),
      )
    const inhale = Math.sin(1.5 * t + own)
    // CMU walk / jog loops sampled by distance, matched to right heel strike.
    const track = (i) =>
      T.MathUtils.lerp(
        sampleTrack(clips[0], phase, i),
        sampleTrack(clips[1], phase, i),
        run,
      )
    // Sit low enough for the crown to clear the sloping glass. Use the
    // same pelvis drop in the leg solve so the feet stay on their marks.
    const seatDrop = boarding ? 0.34 * (1 - boarding.stand) + 0.051 * boarding.lean : 0
    const legs = []
    hips.position.x =
      (track(12) * 1.04 - (0.012 - 0.007 * run) * Math.sin(phase)) * stride +
      0.006 * Math.sin(0.92 * t + own) * (1 - stride) +
      0.021 * settle
    const bend =
      (0.042 + track(27) * 0.62 + 0.119 * run + effort * 0.1) * stride
    hips.rotation.set(
      bend + load * 0.21 + tuck * 0.07,
      track(6) * stride,
      track(7) * stride * 0.84 + 0.034 * settle,
      'YXZ',
    )
    const invScale = 1 / skin.scale.x
    // Lower the pelvis just enough to reach both ankle targets on slopes.
    // Pitch the toes off the surface before lifting the heel.
    let crouch =
      stride *
        (0.026 -
          track(11) * 0.72 +
          0.016 * run +
          0.011 * Math.cos(2 * phase) * (1 - run)) +
      (1 - stride) * (0.008 + 0.003 * Math.sin(1.7 * t)) +
      0.143 * load +
      0.036 * tuck +
      0.039 * flinch +
      (motion ? sit : ease(sit, 0.13, 1)) *
        (hipRest - (seatHeight + 0.077) * invScale)
    for (const [side, dir] of [
      ['Left', 1],
      ['Right', -1],
    ]) {
      const leg = byName[side + 'UpLeg'],
        shin = byName[side + 'Leg'],
        foot = byName[side + 'Foot']
      const step = measuredStep(
        ankle(phase, dir, run, stride, T.MathUtils.smoothstep(water, 0, 0.32)),
        track,
        dir,
        stride,
        run,
      )
      // Solve in actor space. Keep the planted ankle independent of pelvis
      // yaw, lateral transfer and the character's uniform mesh scale.
      const a = shin.position.length(),
        b = foot.position.length()
      let lateral = locks[legs.length](
        root,
        step,
        dir * stanceWidth(run, stride) + step.lateral,
        run,
        stride,
        dt > 0 && !sit && !door && !jump?.air,
      )
      if (sit) {
        // Place each foot before loading the chair. Solve the knee from
        // the cushion height and floor, including during the rise.
        const load = sit
        lateral = T.MathUtils.lerp(lateral, dir * 0.143, load)
        step.z = T.MathUtils.lerp(step.z, 0.392 + dir * 0.043, load)
        step.lift = step.lift * (1 - load) + 0.013 * Math.sin(load * Math.PI)
        step.pitch *= 1 - load
        step.turn = dir * 0.063 * load
      }
      if (jump?.air) {
        const front = dir === jump.lead
        lateral = T.MathUtils.lerp(lateral, dir * 0.128, tuck)
        step.z = T.MathUtils.lerp(
          step.z,
          front ? 0.17 + 0.096 * run : -0.18 - 0.135 * run,
          tuck,
        )
        step.pitch = T.MathUtils.lerp(step.pitch, front ? 0.29 : 0.84, tuck)
        step.lift = T.MathUtils.lerp(
          step.lift,
          front ? 0.225 + 0.07 * run : 0.16 + 0.024 * run,
          tuck,
        )
      }
      if (boarding) {
        const target = boarding.foot(dir)
        lateral = target.x
        Object.assign(step, target, { pitch: -target.lift * 0.39 })
      }
      const grade = ground ? ground(lateral, step.z) : 0
      const planted = 1 - Math.min(1, step.lift / 0.115)
      const pitch = ground
        ? Math.atan(
            (ground(lateral, step.z - 0.07) - ground(lateral, step.z + 0.15)) /
              0.22,
          ) * planted
        : 0
      const roll = ground
        ? Math.atan(
            (ground(lateral + 0.065, step.z) -
              ground(lateral - 0.065, step.z)) /
              0.13,
          ) * planted
        : 0
      const shadow = contacts[legs.length]
      if (shadow) {
        shadow.visible = !jump?.air
        shadow.position.set(lateral, 0.015 + grade, step.z + 0.06)
        shadow.rotation.set(-Math.PI / 2 + pitch, 0, roll, 'ZXY')
        shadow.material.opacity = 0.76 * Math.exp(-step.lift * 13)
      }
      const hip = leg.position.clone().applyQuaternion(hips.quaternion)
      const delta = new T.Vector3(
        lateral * invScale - hips.position.x,
        ankleRest + (step.lift + grade) * invScale - bones[0][3],
        0.006 + step.z * invScale - hips.position.z,
      ).sub(hip)
      delta.y += seatDrop
      const available = Math.sqrt(
        Math.max(0.01, (a + b - 0.001) ** 2 - delta.x ** 2 - delta.z ** 2),
      )
      crouch = Math.max(crouch, -delta.y - available)
      legs.push({ leg, shin, foot, step, side, dir, a, b, delta, pitch, roll })
    }
    hips.position.y = bones[0][3] - crouch - seatDrop
    byName.Spine.rotation.x =
      (0.012 + track(9) * 0.85) * stride +
      0.043 * run * stride -
      0.18 * flinch +
      0.009 * Math.sin(2.3 * t)
    byName.Spine.rotation.z =
      (track(28) * 0.72 - lean * (0.11 + 0.15 * run)) * stride - 0.043 * settle
    byName.Spine2.rotation.x = -(0.011 + 0.014 * effort) * inhale
    byName.Spine1.rotation.y = track(8) * stride * 0.39 + 0.114 * lean
    byName.Spine2.rotation.y =
      track(8) * stride * 0.61 + 0.024 * Math.sin(t * 1.85) + 0.096 * lean
    byName.Head.rotation.y =
      track(10) * stride +
      0.026 * Math.sin(t * 1.2) +
      still *
        (0.07 * Math.sin(0.31 * t + own) +
          0.04 * Math.sin(0.83 * t + 1.3 * own) -
          0.05 * settle) +
      0.55 * flinch +
      0.43 * lean
    byName.Head.rotation.z =
      0.09 * lean - 0.48 * (byName.Spine.rotation.z + hips.rotation.z)
    byName.Neck.rotation.x =
      -0.22 * load - 0.053 * tuck - bend * 0.37 + track(29) * 0.58 * stride

    for (const {
      leg,
      shin,
      foot,
      step,
      side,
      dir,
      a,
      b,
      delta,
      pitch,
      roll,
    } of legs) {
      const arm = byName[side + 'Arm']
      const offset = dir === 1 ? 0 : 3
      // Retarget both recorded arm directions in chest space. Preserve
      // elbow rotation while allowing the hand to swing across the body.
      const fore = byName[side + 'ForeArm']
      const offsetHand = dir === 1 ? 21 : 24
      const swing =
        track(offset) * 0.76 + track(dir === 1 ? 3 : 0) * -0.24 + run * 0.106
      const flare = 0.185 + 0.32 * track(offset + 1) + 0.044 * run
      const shoulder = byName[side + 'Shoulder']
      shoulder.rotation.y = dir * swing * stride * 0.11
      shoulder.rotation.z =
        dir * ((0.012 + 0.018 * run) * stride + 0.014 * inhale)
      arm.rotation.set(
        0.08 * (1 - stride) + stride * (swing - 0.066 * run),
        -dir * 0.036,
        -dir * (1.31 + 0.13 * still + stride * (0.26 - flare) - 0.29 * flinch),
        'XYZ',
      )
      // Pump opposite the raised knee, open elbows to balance the landing.
      const reach = dir === jump?.lead ? -0.4 : 1.12
      arm.rotation.x = arm.rotation.x * (1 - tuck) + 0.49 * load - tuck * reach
      arm.rotation.z += dir * (0.23 * load + 0.32 * tuck)
      const armFrame = shoulder.quaternion.clone().multiply(arm.quaternion)
      const ray = new T.Vector3(
        dir * 0.075 + track(offsetHand) * 0.54,
        track(offsetHand + 1) * (1.03 - 0.095 * run) - 0.2 * (1 - run),
        track(offsetHand + 2) * (0.75 + 0.2 * run) + 0.12 * run,
      )
        .normalize()
        .applyQuaternion(armFrame.invert())
      fore.rotation.set(
        0,
        -dir * (0.26 + 0.54 * flinch + 0.74 * tuck),
        dir * 0.1 * still,
      )
      fore.quaternion.slerp(
        new T.Quaternion().setFromUnitVectors(
          byName[side + 'Hand'].position.clone().normalize(),
          ray,
        ),
        stride * (1 - flinch) * (1 - tuck),
      )
      // Two-bone solve with an outward knee pole. Convert the absolute
      // joint frames back into the parent-relative frames used by skinning.
      delta.y += crouch
      const d = Math.max(0.001, delta.length())
      const along = (a * a - b * b + d * d) / (2 * d)
      const axis = delta.clone().normalize()
      const pole = new T.Vector3(dir * 0.088 + lean * 0.07, 0, 1)
      pole.addScaledVector(axis, -axis.dot(pole)).normalize()
      const knee = axis
        .multiplyScalar(along)
        .addScaledVector(pole, Math.sqrt(Math.max(0, a * a - along * along)))
      const thighQ = new T.Quaternion().setFromUnitVectors(
        shin.position.clone().normalize(),
        knee.clone().normalize(),
      )
      const calfQ = new T.Quaternion().setFromUnitVectors(
        foot.position.clone().normalize(),
        delta.sub(knee).normalize(),
      )
      leg.quaternion.copy(hips.quaternion).invert().multiply(thighQ)
      shin.quaternion.copy(thighQ).invert().multiply(calfQ)
      foot.rotation.set(
        step.pitch + pitch,
        dir * 0.077 + (step.turn ?? 0),
        roll,
        'YXZ',
      )
      foot.quaternion.premultiply(calfQ.invert())
      byName[side + 'ToeBase'].rotation.x = -0.34 * Math.max(0, step.pitch)
    }
    if (sit || motion?.fold) {
      const weight = Math.sin(Math.PI * ease(sit, 0, 0.92))
      byName.Spine.rotation.x += sit * 0.046 + (motion?.fold ?? 0.38 * weight)
      byName.Spine.rotation.z += motion?.roll || 0
      byName.Neck.rotation.x += motion?.nod ?? -0.19 * weight
      byName.Head.rotation.y *= 1 - 0.4 * weight
      for (const side of ['Left', 'Right']) {
        if (
          (side === 'Right' && (action || carry)) ||
          (side === 'Left' && smoking)
        )
          continue
        grip(
          new T.Vector3(
            (side === 'Left' ? 1 : -1) * 0.152,
            seatHeight + 0.17,
            0.263,
          ),
          side,
          sit,
        )
      }
    }
    if (boarding) {
      byName.Spine.rotation.x +=
        0.35 * boarding.lean +
        0.29 * weightShift(1 - boarding.stand, boarding.rising).fold +
        0.076 * (1 - boarding.stand)
      byName.Spine1.rotation.y += 0.18 * boarding.lean
      byName.Neck.rotation.x -= 0.19 * boarding.lean
    }
    if (door) {
      byName.Spine.rotation.x += 0.23 * Math.abs(door)
      byName.Head.rotation.y += 0.23 * door
      const near = door < 0 ? 'Left' : 'Right'
      const far = door < 0 ? 'Right' : 'Left'
      const turn = boarding
        ? T.MathUtils.smoothstep(boarding.stand, 0.22, 0.89)
        : T.MathUtils.smoothstep(1 - sit, 0.04, 0.45)
      const bar = handle.palm && { up: inside(handle.palm), flat: true, tips: true }
      const point = root.worldToLocal(handle)
      // A door that swings out of an arm's reach is let go, not followed.
      const within = (side) => {
        const own = dressed?.cast?.arms?.[side]
        const from = root.worldToLocal(
          (own?.upper ?? byName[side + 'Arm']).getWorldPosition(new T.Vector3()),
        )
        const span = own ? own.a + own.b + own.tips[0] : 0.68
        return 1 - T.MathUtils.smoothstep(from.distanceTo(point) - span, -0.02, 0.1)
      }
      const brace = Math.abs(door)
      if (turn < 1) grip(point, near, brace * (1 - turn) * within(near), false, bar)
      if (turn > 0) grip(point, far, brace * turn * within(far), false, bar)
    }
    const kind = action?.prop || (!smoking && carry)
    const moving = action ? Math.min(1, Math.sin(action.pct * Math.PI) * 2) : 0
    const sip = taste(action)
    const g = gesture(action)
    const puff = smoking && !action ? smoking : null
    const { lift, light, exhale, ember } = smokePose(puff)
    const reach = action && ['reach', 'pay'].includes(action.kind) ? moving : 0
    byName.Head.rotation.x =
      -bend * 0.56 -
      (track(9) * 0.64 + 0.036 * run) * stride -
      sip * 0.12 +
      reach * 0.13 +
      0.08 * lift
    if (action?.kind === 'water' || action?.kind === 'coffee') {
      const neck = drinkPose(action.kind, action.pct)
      byName.Head.rotation.x += sip * 0.12 + neck.pitch
      byName.Head.rotation.y += neck.yaw
      byName.Head.rotation.z += neck.roll
    }
    if (kind || action) {
      byName.RightArm.rotation.set(
        -0.27 - sip * 0.46 - reach * 0.95,
        0.14,
        1.12,
        'XYZ',
      )
      byName.RightForeArm.rotation.set(
        0,
        0.35 + reach * 0.29,
        -0.4 - sip * 1.76,
        'XYZ',
      )
    }
    const lips = () =>
      dressed?.mouth?.(new T.Vector3()) ??
      root.worldToLocal(
        byName.Head.localToWorld(new T.Vector3(0, 0.041, 0.121)),
      )
    if (cigarette) {
      cigarette.visible = !!puff
      const at = lips()
      const low = dressed?.carry
      cigarette.position
        .set(...(low ? [-0.2, low - 0.29 * sit, 0.27] : [-0.253, 0.939 - 0.18 * sit, 0.212]))
        .lerp(
          at.clone().add(new T.Vector3(-0.007, -0.003, 0.022 + 0.048 * light)),
          lift,
        )
      cigarette.rotation.set(
        0.54 - 0.43 * lift,
        -0.76 + 0.46 * lift + 0.54 * light,
        0,
      )
      const tip = paper(puff)
        .applyQuaternion(cigarette.quaternion)
        .add(cigarette.position)
      const strike = flint(puff, tip)
      if (strike)
        grip(strike, 'Left', light, 'small', { up: new T.Vector3(0, 1, 0), radius: 0.0115 })
      if (puff)
        grip(cigarette.position, 'Right', 1, 'small', {
          up: new T.Vector3(0, 0, -1).applyQuaternion(cigarette.quaternion),
          slot: true,
        })
      plume({ smoking: !!ember, opacity: ember, aperture: 0.45 }, t, tip)
      breath(
        { smoking: !!exhale, opacity: exhale * 1.39, aperture: 0.19 },
        t,
        at,
      )
    }
    // Relax the fingers progressively from index to pinky. Keep the
    // action hand on the cup and allow the other wrist to trail the arm.
    for (const [side, dir] of [
      ['Left', 1],
      ['Right', -1],
    ]) {
      const busy = dir < 0 ? kind || puff || action : light || g.left
      const swing = stride * Math.sin(phase - 0.31) * dir
      byName[side + 'Hand'].rotation.set(
        busy ? 0 : 0.052 * swing,
        0,
        busy ? 0 : dir * (0.052 + 0.057 * swing),
      )
      for (const [index, finger] of [
        'Index',
        'Middle',
        'Ring',
        'Pinky',
      ].entries())
        for (let j = 1; j <= 3; j++) {
          const rest =
            (0.26 + 0.058 * index + 0.48 * run + 0.024 * swing) *
            (j === 2 ? 1.3 : j === 3 ? 0.68 : 1)
          byName[side + 'Hand' + finger + j].rotation.z =
            -dir * (busy ? (kind ? 0.48 : 0.23) : rest)
        }
    }
    // How much higher an avatar carries things than the rig under it.
    const higher = dressed?.carry ? dressed.carry - 1.06 : 0
    for (const [key, obj] of Object.entries(props)) {
      obj.visible =
        (key === kind &&
          !bites[action?.kind] &&
          (action || !['coffee', 'water'].includes(key))) ||
        (key === 'food' && action?.kind === 'food')
      if (key === 'food' && action?.kind === 'food') {
        // Held by its back edge, its open top toward the eater's other hand.
        obj.position.set(0.13, 1.102 - 0.28 * sit + higher, 0.292)
        obj.rotation.set(-0.08, dressed ? -0.5 : -1.57, 0.05)
        grip(obj.position, 'Left', g.held, false, holdOf(obj, { normal: [-1, 0, 0] }))
        continue
      }
      if (!obj.visible) continue
      // Blend to the mouth on sip or bite and back to the hip.
      const k = 1 - Math.cos(sip * 1.57)
      const avatar = dressed?.carry !== undefined
      obj.position.set(
        -0.24 + 0.19 * k + (avatar ? 0.03 : 0),
        (avatar ? dressed.carry + (key === 'meal' ? 0.03 : -0.05) : 0.922) + 0.495 * k + (avatar ? 0.16 : 0.295) * reach - 0.182 * sit,
        (avatar ? 0.3 : 0.176) + 0.037 * k + (avatar ? 0.16 : 0.253) * reach,
      )
      // Tip the box toward the seated wearer so the fingers can support
      // the underside without folding the wrist down toward the lap.
      obj.rotation.x = -k * 1.15 - (avatar && key === 'meal' ? 0.32 * sit : 0)
      // An avatar's own hand holds it by the back edge; the rig's, across it.
      obj.rotation.y = avatar ? 0.35 : -1.57
      grip(obj.position, 'Right', 1, false, holdOf(obj))
    }
    for (const [key, obj] of Object.entries(bites)) {
      const drink = key === 'water' || key === 'coffee'
      obj.visible = action?.kind === key || (!action && drink && key === kind)
      if (!obj.visible) continue
      const held = action ? g.held : 0
      const cup = key === 'coffee' && sit > 0.9 && liftedCup(action)
      if (cup) {
        obj.visible = false
        const k =
          ease(action.pct, 0.15, 0.43) * (1 - ease(action.pct, 0.66, 0.9))
        const tilt = -0.73 * k - 0.16 * g.tipped
        const q = new T.Quaternion().setFromAxisAngle(
          new T.Vector3(1, 0, 0),
          tilt,
        )
        const rim = cup.userData.rim
        const mouth = lips()
          .add(new T.Vector3(0, 0, -0.018))
          .sub(new T.Vector3(0, rim, -0.04).applyQuaternion(q))
        const base = root
          .worldToLocal(cup.getWorldPosition(new T.Vector3()))
          .lerp(mouth, k)
        base.y += Math.sin(k * Math.PI) * 0.066
        cup.position.copy(
          cup.parent.worldToLocal(root.localToWorld(base.clone())),
        )
        cup.quaternion
          .copy(cup.parent.getWorldQuaternion(new T.Quaternion()).invert())
          .multiply(root.getWorldQuaternion(new T.Quaternion()))
          .multiply(q)
        grip(
          base.add(new T.Vector3(0, rim * 0.57, 0).applyQuaternion(q)),
          'Right',
          ease(action.pct, 0, 0.15) * (1 - ease(action.pct, 0.9, 1)),
          'cup',
          {
            up: new T.Vector3(0, 1, 0).applyQuaternion(q),
            radius: cup.userData.radius ?? 0.036,
          },
        )
        continue
      }
      const tilt = drink
        ? -sip * (key === 'coffee' ? 0.73 : 1.04) - 0.43 * g.tipped
        : 0
      // Counterbalance each footfall. Fade out before the rim meets the lips.
      const sway = drink ? stride * (1 - held) * (1 - sip) * (1 - sit) : 0
      const swing = Math.sin(phase - 0.46)
      obj.rotation.set(
        tilt + 0.056 * swing * sway,
        0,
        0.08 * (1 - sip) + (0.073 * lean + 0.026 * Math.cos(phase)) * sway,
      )
      // Rim height and lip edge come from the thing's own definition.
      // Food is tipped up toward the mouth, so the hand stays below the face.
      const own = obj.userData.hold
      if (!drink && dressed?.mouth) obj.rotation.x = own.tilt[0] + own.tilt[1] * sip
      const portion = key === 'meal' ? 0.61 + 0.13 * (action.initial - g.progress) : 1
      const contact = lips().sub(
        new T.Vector3(
          0,
          drink ? own.rim : dressed?.mouth ? own.high ?? 0 : 0,
          drink ? -own.lip : dressed?.mouth ? -own.bite : key === 'meal' ? -0.045 : -0.006,
        ).multiplyScalar(dressed?.mouth ? portion : 1).applyQuaternion(obj.quaternion),
      )
      if (key === 'food') {
        obj.position.set(0.09, 1.196 - 0.28 * sit + higher, 0.298).lerp(contact, sip)
        obj.scale.setScalar(
          ease(sip, 0.01, 0.34) *
            (1 - ease(action.pct - 0.24 * g.bite, 0.314, 0.345)),
        )
      } else {
        obj.position
          .set(
            // Carried at the waist with a bent elbow, not down at the hip.
            -0.16 - 0.082 * sit + (0.034 + 0.082 * sit) * held,
            (dressed?.carry ?? 1.06) - 0.29 * sit + held * (0.089 - 0.03 * sit),
            0.265 - 0.04 * sit + (0.081 + 0.04 * sit) * held,
          )
          .lerp(contact, sip)
        obj.position.z +=
          0.051 * Math.sin(sip * Math.PI) + sway * swing * (0.066 + 0.038 * run)
        obj.position.y +=
          sway * (0.012 * Math.cos(2 * phase - 0.62) + 0.034 * run)
        obj.position.x += sway * (0.015 * swing - 0.031 * lean)
        if (key === 'meal') obj.scale.setScalar(portion)
      }
      grip(
        obj.position,
        'Right',
        key === 'food' && dressed ? g.held : 1,
        drink ? 'cup' : 'small',
        holdOf(obj, key === 'meal' ? { scale: obj.scale.x } : null),
      )
    }
    if (bites.water) {
      const at = animateDrink(
        bites,
        action,
        pack,
        new T.Vector3(0.146, 1.126 - 0.26 * sit, 0.299),
      )
      if (g.left && action.kind !== 'food' && !liftedCup(action))
        grip(at, 'Left', g.left, 'small', {
          up: new T.Vector3(0, 1, 0).applyQuaternion(bites[action.kind].quaternion),
          radius: 0.015,
        })
    }
    settleHands()
  }
  // A world direction, in root space.
  const inside = (d) =>
    d.clone().applyQuaternion(root.getWorldQuaternion(new T.Quaternion()).invert())
  function settleHands() {
    for (const { hand, rotation, weight } of palms)
      hand.quaternion.slerp(rotation, weight)
    palms.length = 0
  }
  // Calls made after pose() also need the final palm orientation. There
  // is no later hand-swing pass to consume their queued wrist rotations.
  // `shape` is what the hand closes on there, for an avatar worn over this
  // rig, as hold.js describes it; its `at` is `item` unless it says.
  function reach(item, side, weight, hold, shape) {
    grip(item, side, weight, hold)
    settleHands()
    const own = shape ?? (hold ? { up: upright, radius: hold === 'cup' ? 0.037 : 0.012 } : null)
    handOver?.(side, weight, own && { at: item.clone(), ...own })
    if (!hold) return
    for (const finger of ['Index', 'Middle', 'Ring', 'Pinky'])
      for (let j = 1; j <= 3; j++) {
        const joint = byName[side + 'Hand' + finger + j].rotation
        joint.z = T.MathUtils.lerp(
          joint.z,
          (side === 'Right' ? 1 : -1) * (j === 2 ? 0.69 : 0.43),
          weight,
        )
      }
  }
  pose(0, 0, 0)
  // Passers-by, apron staff and the player wear a ready-made avatar and move on
  // captured clips where they can; `?cast=off` keeps the generated figure.
  const cover = (on) => covered(skin, byName.Head, on)
  const upright = new T.Vector3(0, 1, 0)
  let act = pose,
    resync,
    handOver,
    waiting
  if (
    measured &&
    (!uniform || fixed !== null) &&
    globalThis.document &&
    !globalThis.plainFigures &&
    new URLSearchParams(location.search).get('cast') !== 'off'
  ) {
    // Standing heights in root space, whatever pose the rig is in now.
    const rig = {
      root,
      bones: byName,
      skin,
      cover,
      holds,
      hip: bones[0][3] * skin.scale.x,
      ankle: bones.find((b) => b[0] === 'LeftFoot')[3] * skin.scale.x,
    }
    let drive,
      worn,
      pending,
      last = [0, 0, 0]
    // `key` names an avatar, or a function choosing one from the cast.
    const adopt = (key) => {
      if (key === worn) return
      worn = key
      // Keep each load's model, mouth and carry height private until it wins.
      // The bones and this frame's targets still belong to the same walker.
      const next = (pending = { ...rig })
      const plain = () => {
        drive?.remove()
        drive = dressed = pending = null
        cover(false)
      }
      if (!key || key === 'classic') return plain()
      // The player never appears as the generated figure while a chosen
      // avatar loads; one already worn stays on until the next is ready.
      if (player) cover(true)
      import('./cast.js')
        .then((m) =>
          m.performer(
            next,
            typeof key === 'function' ? key(m) : key,
            // Apron staff keep their shop colour over an avatar's own clothes.
            uniform ? { apron: uniform } : null,
          ),
        )
        .then((d) => {
          if (pending !== next) return d.remove()
          drive?.remove()
          dressed = next
          drive = d
          cover(true)
          drive(last)
        })
        .catch((e) => {
          console.warn('Avatar unavailable, using the generated figure', e)
          if (pending === next) plain(), (worn = null)
        })
        .then(() => globalThis.dispatchEvent?.(new Event('castready')))
    }
    if (player) {
      persona.wearers.add(adopt)
      adopt(persona.key)
    } else
      adopt((m) => {
        const fit = m.castKeys.filter((k) => !presents || m.presents(k) === presents)
        let own = 0
        for (let i = 0; i < name.length; i++) own += name.charCodeAt(i)
        return fit[(pick + (fixed ?? 0) + (uniform ? own + (uniform % 7) : 0)) % fit.length]
      })
    act = (...a) => {
      pose(...a)
      drive?.((last = a))
    }
    // For callers that turn bones by hand after posing.
    resync = () => drive?.sync()
    handOver = (...a) => drive?.reach(...a)
    waiting = () => !skin.material.visible && !drive
  }
  return { root, pose: act, bones: byName, grip: reach, skin, cover, holds, held: bites, worn: () => dressed?.cast ?? null, sync: () => resync?.(), waiting: () => !!waiting?.() }
}
