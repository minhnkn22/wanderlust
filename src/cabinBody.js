// The player's chosen character in the driver's seat. The same avatar the
// street shows: hips and legs from its captured seated clip, chest and head
// set for driving with its eyes at the camera, its own arms and fingers
// solved onto the wheel and whatever the hands hold.
// The hand-built body in grip.js stays as the fallback: for the custom
// figure, while an avatar loads, and if one cannot be had.
import * as T from 'three'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { persona } from './identity'
import { limb, grasp, reading } from './hold.js'
import { removeRig } from './localRig.js'

const vec = (...a) => new T.Vector3(...a)
// How a driver sits to this wheel. The eye is the camera's and the seat's
// (`driverSeat` in cabinSystems.js), set close enough that arms reach the
// rim at very nearly their own length. The back is a little eased into the
// seat (`pitch`, radians ahead of upright, so negative), the head level, the
// shoulders slightly forward (`shrug`) and the camera a little behind the
// eyes it stands for (`ahead`, metres). Arms still too short for a bent
// elbow (`bend`, the most of its length an arm is asked to span) are
// lengthened at the elbow and wrist, to at most `stretch` times their own.
// A leg spans at most `legs` of its length.
const posture = { pitch: -0.1, shrug: 0.14, ahead: 0.04, bend: 0.95, stretch: 1.1, legs: 0.93 }
const X = vec(1, 0, 0),
  Y = vec(0, 1, 0)
export function cabinBody(parent, wheel, rim) {
  // The body faces down the car: the cabin looks along -Z.
  const body = new T.Group()
  body.rotation.y = Math.PI
  body.visible = false
  parent.add(body)
  const inverse = new T.Matrix4()
  const point = (v) => v.applyMatrix4(inverse)
  const line = (v) => v.transformDirection(inverse)
  let worn = null,
    wanted
  const off =
    !globalThis.document ||
    new URLSearchParams(location.search).get('cast') === 'off' ||
    new URLSearchParams(location.search).get('cabin') === 'classic'
  function adopt(key) {
    if (key === wanted) return
    wanted = key
    const drop = () => {
      if (worn) removeRig(worn.model)
      worn = null
    }
    if (off || !key || key === 'classic') return drop()
    import('./cast.js')
      .then(async (m) => {
        const [source, seated] = await Promise.all([
          m.template(key),
          m.clip(m.presents(key) + '_sit'),
        ])
        if (wanted !== key) return
        const model = m.steady(clone(source))
        const bones = {},
          head = []
        model.traverse((o) => {
          bones[o.name] = o
          if (o.isMesh) {
            o.frustumCulled = false
            // Hair and lashes hang on more than the head: hidden from its
            // own eyes. The head itself is drawn in to a point instead.
            if (o.material.name.endsWith('opacity')) head.push(o)
          }
        })
        drop()
        body.add(model)
        body.updateMatrixWorld(true)
        // Arms are measured in the rest pose, before any clip turns them.
        const arms = { L: limb(body, bones, 'L'), R: limb(body, bones, 'R') }
        if (!arms.L || !arms.R || !bones.Bip01_LEye || !bones.Bip01_Spine1)
          throw new Error('not a Biped skeleton')
        // Attitudes at rest, in the body's space: the chest, shoulders and
        // head are set from these, not from the clip's lounging pose.
        body.getWorldQuaternion(base).invert()
        const rest = Object.fromEntries(
          ['Spine1', 'Spine2', 'Head', 'L_Clavicle', 'R_Clavicle'].map((n) => [
            n,
            bones['Bip01_' + n].getWorldQuaternion(new T.Quaternion()).premultiply(base),
          ]),
        )
        const span = (a, b) =>
          bones[a].getWorldPosition(vec()).distanceTo(bones[b].getWorldPosition(vec()))
        worn = {
          key,
          model,
          bones,
          head,
          seated,
          play: m.applyClip,
          reach: m.reach,
          rest,
          arms,
          // Joint offsets and lengths as modelled, for `fit` to lengthen.
          natural: ['L', 'R'].map((side) => {
            const { fore, hand, a, b } = arms[side]
            return { arm: arms[side], fore: fore.position.clone(), hand: hand.position.clone(), a, b }
          }),
          leg: span('Bip01_L_Thigh', 'Bip01_L_Calf') + span('Bip01_L_Calf', 'Bip01_L_Foot'),
          fit: 0,
          memo: { L: {}, R: {} },
          stretch: vec(),
          last: {},
        }
      })
      .catch((e) => {
        console.warn('Cabin avatar unavailable, using the built body', e)
        if (wanted === key) drop(), (wanted = undefined)
      })
  }
  persona.wearers.add(adopt)
  adopt(persona.key)
  const eyes = vec(),
    other = vec(),
    rimAt = vec(),
    rimUp = vec(),
    hub = vec(),
    spin = new T.Quaternion(),
    base = new T.Quaternion(),
    kept = new T.Quaternion(),
    tilt = new T.Quaternion()
  // One hand on one target. Each kind of target keeps its own eased side
  // and elbow swing, so the wheel is found again where it was left.
  function hold(side, kind, target, weight, dt) {
    const arm = worn?.arms[side]
    if (!arm || !(weight > 0.001)) return null
    const memo = worn.memo[side]
    arm.state = memo[kind] ?? null
    const got = grasp(arm, target, weight, dt)
    memo[kind] = arm.state
    if (kind === 'across')
      worn.stretch.multiplyScalar(0.97).sub(got.miss.clone().applyQuaternion(body.quaternion).multiplyScalar(0.4)).clampLength(0, 0.09)
    if (weight > 0.999) worn.last[side] = { kind, target, miss: got.miss.length() }
    return got
  }
  return {
    get ready() {
      return !!worn
    },
    get key() {
      return worn?.key
    },
    show(on) {
      body.visible = on && !!worn
    },
    get shown() {
      return body.visible
    },
    // Seat the body with its eyes at `eye` (cabin space), rolled `lean`
    // toward the door, feet toward `feet`; `standing` is up through the
    // roof. `far` brings the right shoulder forward for a long reach. From its
    // own eyes the head is hidden.
    seat(eye, lean, time, firstPerson, feet, standing = false, gaze = 0, twist = 0, far = 0) {
      const { model, bones, head, seated, play, reach, rest } = worn
      for (const o of head) o.visible = !firstPerson
      bones.Bip01_Head.scale.setScalar(1)
      play(model, seated, ((time * 0.35) / seated.duration) % 1)
      body.rotation.set(0, Math.PI, -lean, 'YXZ')
      body.position.set(0, 0, 0)
      model.position.set(0, 0, 0)
      parent.updateWorldMatrix(true, false)
      body.updateMatrixWorld(true)
      const here = (o, out) => body.worldToLocal(o.getWorldPosition(out))
      // The clip lounges in a chair, looking down. Hips and legs stay the
      // clip's; the chest, shoulders and head are set for driving.
      body.getWorldQuaternion(base).invert()
      const set = (name, q) => {
        const bone = bones['Bip01_' + name]
        bone.parent.getWorldQuaternion(kept).premultiply(base).invert()
        bone.quaternion.copy(kept.multiply(q))
      }
      const pitch = (standing ? 0.04 : posture.pitch) + 0.006 * Math.sin(time * 1.7)
      // The chest turns a little with the wheel, the shoulder of the
      // rising hand going forward with it.
      tilt.setFromAxisAngle(Y, twist / 2).multiply(spin.setFromAxisAngle(X, pitch))
      set('Spine1', spin.copy(tilt).multiply(rest.Spine1))
      tilt.setFromAxisAngle(Y, twist).multiply(spin.setFromAxisAngle(X, pitch))
      set('Spine2', spin.copy(tilt).multiply(rest.Spine2))
      set('Head', spin.setFromAxisAngle(Y, gaze).multiply(rest.Head))
      for (const [side, way] of [['L', -1], ['R', 1]])
        set(
          side + '_Clavicle',
          spin.setFromAxisAngle(Y, standing ? 0 : way * posture.shrug + (way > 0 ? far : 0)).premultiply(tilt).multiply(rest[side + '_Clavicle']),
        )
      body.updateMatrixWorld(true)
      // Where the eyes are now, in the cabin; then move them to `eye`.
      parent.worldToLocal(bones.Bip01_LEye.getWorldPosition(eyes))
      parent.worldToLocal(bones.Bip01_REye.getWorldPosition(other))
      body.position.copy(eye).sub(eyes.add(other).multiplyScalar(0.5))
      if (!standing) body.position.z -= posture.ahead
      // What a long reach is still short by, the body leans in to make up.
      if (far > 0.01) body.position.addScaledVector(worn.stretch, Math.min(1, far / 0.45))
      else worn.stretch.set(0, 0, 0)
      body.updateMatrix()
      inverse.copy(body.matrix).invert()
      body.updateMatrixWorld(true)
      ;['L', 'R'].forEach((side, i) => {
        const thigh = bones[`Bip01_${side}_Thigh`]
        const to = point(feet[i].clone())
        // Pedals out of a short leg's reach: the foot rests on the floor
        // short of them, the knee still bent.
        const hip = here(thigh, eyes)
        const most = posture.legs * worn.leg,
          dx = to.x - hip.x,
          dy = to.y - hip.y
        if (to.distanceTo(hip) > most)
          to.z = hip.z + Math.sqrt(Math.max(0.01, most * most - dx * dx - dy * dy))
        reach(body, thigh, bones[`Bip01_${side}_Calf`], bones[`Bip01_${side}_Foot`], to)
      })
      if (!worn.fit && !standing && Math.abs(lean) < 0.01) this.fit()
      const [upper, lower] = [bones.Bip01_MUpperLip, bones.Bip01_MBottomLip]
      worn.lips =
        upper && lower
          ? parent.worldToLocal(upper.getWorldPosition(eyes).add(lower.getWorldPosition(other)).multiplyScalar(0.5)).clone()
          : null
      // From its own eyes the head closes to a point at the top of the
      // neck: nothing in front of the eye, and no hole to look down.
      if (firstPerson) bones.Bip01_Head.scale.setScalar(0.001)
    },
    // Lengthen both arms alike until a hand at a quarter to three leaves the
    // elbow bent and a hand carried up by the turning wheel is still on it.
    // Done once seated, from where the shoulders then are.
    fit() {
      let k = 1
      for (const { arm, a, b } of worn.natural) {
        const s = arm.sign < 0 ? 1 : -1
        spin.setFromAxisAngle(X, wheel.rotation.x)
        const r = rim.radius - rim.section
        body.worldToLocal(arm.upper.getWorldPosition(other))
        for (const [angle, most] of [[0.27, posture.bend], [1.02, 1]]) {
          rimAt.set(s * r * Math.cos(angle), r * Math.sin(angle), 0).applyQuaternion(spin).add(wheel.position)
          k = Math.max(k, (point(rimAt).distanceTo(other) - arm.palm[0]) / (most * (a + b)))
        }
      }
      k = Math.min(k, posture.stretch)
      for (const { arm, fore, hand, a, b } of worn.natural) {
        arm.fore.position.copy(fore).multiplyScalar(k)
        arm.hand.position.copy(hand).multiplyScalar(k)
        arm.a = a * k
        arm.b = b * k
      }
      worn.fit = k
    },
    // The mouth in cabin space, for a rim or a filter to meet.
    mouth(out) {
      return worn.lips ? out.copy(worn.lips) : null
    },
    // A hand on the rim at `angle` round the wheel (0 at three o'clock),
    // thumb toward twelve.
    // thumb toward twelve; `across`, reaching over from the other side.
    wheel(side, angle, weight, dt, across = false) {
      const s = (side === 'R') === !across ? 1 : -1
      const r = rim.radius - rim.section
      // The wheel's tilt only: its turn is already in `angle`.
      spin.setFromAxisAngle(hub.set(1, 0, 0), wheel.rotation.x)
      rimAt.set(r * Math.cos(angle), r * Math.sin(angle), 0).applyQuaternion(spin).add(wheel.position)
      rimUp.set(-s * Math.sin(angle), s * Math.cos(angle), 0).applyQuaternion(spin)
      hub.copy(wheel.position).sub(rimAt).normalize()
      return hold(
        side,
        across ? 'across' : 'wheel',
        {
          at: point(rimAt.clone()),
          up: line(rimUp.clone()),
          radius: rim.section,
          along: true,
          // Palms on the outside of the rim, facing the hub.
          face: line(hub),
          facing: 0.6,
          lean: 0.36,
          swing: [-0.3, 0.3],
          half: 0.1,
          front: 0.05,
        },
        weight,
        dt,
      )
    },
    // A hand closed on something, as hold.js describes it (round, pinched or
    // between two fingers) but in cabin space.
    take(side, kind, shape, weight, dt, mouth) {
      return hold(
        side,
        kind,
        {
          ...shape,
          at: point(shape.at.clone()),
          up: line(shape.up.clone()).normalize(),
          face: shape.face ? line(shape.face.clone()).normalize() : null,
          mouth: mouth ? point(mouth.clone()) : null,
          sip: mouth ? 1 : 0,
          half: 0.1,
          front: 0.05,
        },
        weight,
        dt,
      )
    },
    // A hand laid palm-toward `facing` at `at`, the elbow resting at `elbow`
    // and the fingers pointing along `ahead`.
    rest(side, kind, at, facing, weight, dt, elbow, ahead) {
      const arm = worn?.arms[side]
      if (!arm) return null
      // No farther than the arm comfortably goes.
      at = point(at.clone())
      body.worldToLocal(arm.upper.getWorldPosition(other))
      const far = at.distanceTo(other),
        most = 0.93 * (arm.a + arm.b) + arm.palm[0]
      if (far > most) at.sub(other).multiplyScalar(most / far).add(other)
      return hold(
        side,
        kind,
        {
          at,
          up: line(facing.clone()).normalize(),
          flat: true,
          face: ahead ? line(ahead.clone()).normalize() : null,
          facing: 0.6,
          elbow: elbow ? point(elbow.clone()) : null,
          half: 0.1,
          front: 0.05,
        },
        weight,
        dt,
      )
    },
    // Measured on the bones as drawn, for lab/cabinHands.test.mjs: each
    // hand against what it last closed on, in metres and radians.
    probe() {
      if (!worn) return null
      body.updateMatrixWorld(true)
      const { bones } = worn
      const out = { key: worn.key, fit: worn.fit, head: bones.Bip01_Head.scale.x }
      out.hair = worn.head.filter((o) => o.visible).length
      // The largest offset any bone hands the GPU: small wherever the car is.
      out.skin = 0
      worn.model.traverse((o) => {
        if (!o.isSkinnedMesh) return
        o.skeleton.update()
        const m = o.skeleton.boneMatrices
        for (let i = 12; i < m.length; i += 16)
          out.skin = Math.max(out.skin, Math.abs(m[i]), Math.abs(m[i + 1]), Math.abs(m[i + 2]))
      })
      for (const side of ['L', 'R']) {
        const last = worn.last[side]
        const r = reading(limb(body, bones, side), last && (!last.target.flat || last.target.way) ? last.target : null)
        out[side] = {
          kind: last?.kind,
          miss: last?.miss,
          bend: r.bend,
          deviation: r.deviation,
          twist: r.twist,
          palm: r.palm,
          tips: r.tips,
          off: r.off,
          elbowRise: r.elbow.y - r.shoulder.y,
          elbow: r.elbow.clone().applyMatrix4(body.matrix).toArray(),
          reach: (worn.arms[side].a + worn.arms[side].b) / worn.fit,
        }
      }
      return out
    },
  }
}
