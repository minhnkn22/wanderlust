// Getting into and out of the car, baked from captured motion.
//
// Hips, spine, shoulders, head and weight shift come from motion capture
// (godot/people/motion). godot/people/boarding.json says where the body and
// feet go at this door and when, godot/vehicles/model_y holds the measured
// opening. The solver keeps the captured movement and only adds a smooth
// offset, holds each shoe still while it carries weight, bends the back far
// enough for the head to clear the roof, and closes the hands on the door,
// the wheel and the cup. A new car or character needs data only.
//
// Car metres: +x passenger side, -z forward. Rocketbox faces +Z, so an actor
// with yaw 0 stands under a half turn.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import * as T from 'three'
import plan from './people/boarding.json' with { type: 'json' }
import sources from './people/motion/sources.json' with { type: 'json' }
import { landing } from '../src/boarding.js'
import { ease } from '../src/rituals.js'
import { grasp, holdOf, release } from '../src/hold.js'
import car from './vehicles/model_y/sheet.json' with { type: 'json' }

const door = car.parts['door-fl']
const wheel = car.parts.steer
const { entry, rests } = car.cabin
const UP = new T.Vector3(0, 1, 0)
const pivot = new T.Vector3(...door.pivot)
const vec = (...a) => new T.Vector3(...a)
const quat = () => new T.Quaternion()
const spin = (axis, angle) => quat().setFromAxisAngle(axis, angle)
const mix = T.MathUtils.lerp
const wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a))
const RATE = 60

// Monotone cubic through [t, value] keys: no overshoot, still at the ends.
export function curve(keys) {
  const n = keys.length
  const slope = keys.slice(1).map(([t, v], i) => (v - keys[i][1]) / (t - keys[i][0]))
  const m = keys.map((_, i) => {
    if (!i || i === n - 1 || slope[i - 1] * slope[i] <= 0) return 0
    return (2 * slope[i - 1] * slope[i]) / (slope[i - 1] + slope[i])
  })
  return (t) => {
    if (t <= keys[0][0]) return keys[0][1]
    if (t >= keys[n - 1][0]) return keys[n - 1][1]
    let i = 0
    while (keys[i + 1][0] < t) i++
    const h = keys[i + 1][0] - keys[i][0]
    const u = (t - keys[i][0]) / h
    const u2 = u * u,
      u3 = u2 * u
    return (
      (2 * u3 - 3 * u2 + 1) * keys[i][1] +
      (u3 - 2 * u2 + u) * h * m[i] +
      (3 * u2 - 2 * u3) * keys[i + 1][1] +
      (u3 - u2) * h * m[i + 1]
    )
  }
}
const line = (keys) => (t) => {
  if (t <= keys[0][0]) return keys[0][1]
  for (let i = 1; i < keys.length; i++)
    if (t <= keys[i][0])
      return mix(keys[i - 1][1], keys[i][1], (t - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]))
  return keys.at(-1)[1]
}
// In over a..b, out over c..d.
const window4 = (t, [a, b, c, d]) => (b > a ? ease(t, a, b) : +(t >= a)) * (d > c ? 1 - ease(t, c, d) : 1)
// The same as a straight ramp, for motions that share one approach.
const phase = (t, [a, b, c, d]) =>
  Math.max(0, Math.min(1, b > a ? (t - a) / (b - a) : +(t >= a), d > c ? (d - t) / (d - c) : 1))
// Hold the peaks of a needed correction, then round them off.
function smooth(values, reach) {
  const peak = values.map((_, i) => Math.max(...values.slice(Math.max(0, i - reach), i + reach + 1)))
  return peak.map((_, i) => {
    let sum = 0,
      total = 0
    for (let j = -reach; j <= reach; j++) {
      const w = Math.cos((Math.PI * j) / (2 * reach + 2)) ** 2
      sum += w * peak[Math.min(peak.length - 1, Math.max(0, i + j))]
      total += w
    }
    return sum / total
  })
}

export function motion(name) {
  const file = readFileSync(new URL('./people/motion/' + name + '.bin', import.meta.url))
  const data = file.buffer.slice(file.byteOffset, file.byteOffset + file.length)
  const [frames, count] = new Uint32Array(data, 0, 2)
  assert.equal(count, sources.bones.length)
  return {
    frames,
    duration: sources.clips[name].duration,
    bones: sources.bones,
    root: new Float32Array(data, 8, frames * 3),
    turns: new Int16Array(data, 8 + frames * 12, frames * count * 4),
  }
}

// Where the actor stands or sits, shared by both characters: [x, z, yaw,
// standing share, door opening] in car metres.
const { seat } = entry
const placed = (way, value) =>
  value[1] === 'seat'
    ? [...seat, 0]
    : value[1] === 'stand'
      ? [...(way.from ?? landing), way.standYaw]
      : value.slice(1, 4)
function route(way) {
  const [x, z, yaw] = [0, 1, 2].map((i) => curve(way.body.map((row) => [row[0], placed(way, row)[i]])))
  const open = curve(way.door)
  const [a, b] = way.stand
  const stand = (t) => (a < b ? 1 - ease(t, a, b) : ease(t, b, a))
  return (t) => ({ x: x(t), z: z(t), yaw: yaw(t), stand: stand(t), open: open(t) })
}
const count = (way) => Math.round(way.duration * RATE)
// 30 samples a second, the rate Godot keeps the clips at, so the body and
// the leg that plants the shoe are always read between the same two keys.
const KEPT = 30
const table = (way) => {
  const at = route(way)
  assert.equal((way.duration * KEPT) % 1 < 1e-6 || (way.duration * KEPT) % 1 > 1 - 1e-6, true)
  return Array.from({ length: Math.round(way.duration * KEPT) + 1 }, (_, i) => {
    const p = at(i / KEPT)
    return [p.x, p.z, p.yaw, p.stand, p.open].map((v) => Number(v.toFixed(6)))
  })
}
export const boarding = {
  exit: { duration: plan.exit.duration, frames: table(plan.exit) },
  enter: {
    duration: plan.enter.duration,
    from: plan.enter.from,
    frames: table(plan.enter),
  },
  // When each shoe carries weight and each hand is closed on something, for
  // the checks in tests/boarding.gd.
  contact: Object.fromEntries(
    Object.entries({ exit: plan.exit, enter: plan.enter }).map(([key, way]) => [
      key,
      {
        feet: Object.fromEntries(
          Object.entries(way.feet).map(([side, steps]) => {
            const times = [0, ...steps.flatMap((s) => s.t), way.duration]
            return [side, steps.map((_, i) => [times[2 * i], times[2 * i + 1]]).concat([times.slice(-2)])]
          }),
        ),
        left: way.left.map(({ at, t }) => ({ at, t })),
        right: way.right.map(({ at, t }) => ({ at, t })),
      },
    ]),
  ),
  points: Object.fromEntries(['handle', 'grip', 'tow'].map((k) => [k, entry[k]])),
}

const ceiling = curve(entry.rail)
const LEG = ['Thigh', 'Calf', 'Foot', 'Toe0']

export function transfer({
  key,
  model,
  bones,
  idle,
  drive,
  cup,
  arms,
  carry,
  scale,
  capture,
  applyClip,
}) {
  const at = (o) => o.getWorldPosition(vec())
  const facing = (o) => o.getWorldQuaternion(quat())
  const body = Object.values(bones)
  const root = bones.Bip01
  const part = (side, name) => bones[`Bip01_${side}_${name}`]
  const rest = body.map((b) => [b, b.position.clone(), b.quaternion.clone()])
  const restore = () => {
    for (const [b, p, q] of rest) {
      b.position.copy(p)
      b.quaternion.copy(q)
    }
  }
  const put = (pose) => {
    model.position.set(pose.x, 0, pose.z)
    model.quaternion.copy(spin(UP, Math.PI + pose.yaw))
    model.scale.setScalar(mix(1, scale, pose.stand))
    model.updateMatrixWorld(true)
    return model.scale.x
  }
  // Turn a bone to a world attitude.
  const face = (bone, q) => {
    bone.quaternion.copy(facing(bone.parent).invert().multiply(q))
    bone.updateMatrixWorld(true)
  }
  const heading = () => {
    const across = at(part('L', 'Thigh')).sub(at(part('R', 'Thigh')))
    return Math.atan2(-across.z, across.x)
  }
  const shoes = () =>
    Object.fromEntries(
      ['L', 'R'].map((side) => [side, { at: at(part(side, 'Foot')), q: facing(part(side, 'Foot')) }]),
    )

  // Measure the standing pose, the ball of each shoe and the crown of the head.
  restore()
  model.position.set(0, 0, 0)
  model.quaternion.identity()
  model.scale.setScalar(1)
  applyClip(model, idle, 0)
  model.updateMatrixWorld(true)
  const upright = {
    turns: body.map((b) => b.quaternion.clone()),
    root: root.position.clone(),
    hips: at(bones.Bip01_Pelvis),
    chest: at(bones.Bip01_Spine2),
    shoes: shoes(),
  }
  const ball = {},
    legs = {}
  for (const side of ['L', 'R']) {
    const [thigh, calf, foot, toe] = LEG.map((name) => at(part(side, name)))
    ball[side] = toe.clone().sub(foot).applyQuaternion(upright.shoes[side].q.clone().invert())
    legs[side] = thigh.distanceTo(calf) + calf.distanceTo(foot)
  }
  const crown = []
  {
    const inverse = bones.Bip01_Head.matrixWorld.clone().invert()
    const points = []
    model.traverse((o) => {
      if (!o.isSkinnedMesh || o.material.name.endsWith('_body')) return
      const p = vec()
      for (let i = 0; i < o.geometry.attributes.position.count; i += 3)
        points.push(o.getVertexPosition(i, p).applyMatrix4(o.matrixWorld).applyMatrix4(inverse).clone())
    })
    for (let i = 0; i < 90; i++) {
      // Even directions over a sphere, then the farthest vertex each way.
      const y = 1 - (2 * i + 1) / 90,
        a = i * 2.399963
      const d = vec(Math.sqrt(1 - y * y) * Math.cos(a), y, Math.sqrt(1 - y * y) * Math.sin(a))
      crown.push(points.reduce((best, p) => (p.dot(d) > best.dot(d) ? p : best)))
    }
  }

  // The fitted cabin pose at the straight wheel, in car space.
  const seated = drive.tracks
    .map((track) => {
      const [name, field] = track.name.split('.')
      if (!bones[name]) return null
      const v = bones[name][field]
      return { v, name, field, value: v.clone().fromArray(track.createInterpolant().evaluate(0.5)) }
    })
    .filter(Boolean)
  const cabin = new T.Matrix4().makeRotationY(Math.PI)
  const cabinTurn = spin(UP, Math.PI)
  const toDrive = (weight) => {
    if (weight <= 0) return
    const inverse = model.matrixWorld.clone().invert()
    for (const { v, name, field, value } of seated) {
      const to = value.clone()
      if (name === 'Bip01') {
        if (field === 'position') to.applyMatrix4(cabin).applyMatrix4(inverse)
        else to.premultiply(cabinTurn).premultiply(model.quaternion.clone().invert())
      }
      if (field === 'quaternion') v.slerp(to, weight)
      else v.lerp(to, weight)
    }
    model.updateMatrixWorld(true)
  }
  restore()
  put({ x: seat[0], z: seat[1], yaw: 0, stand: 0 })
  toDrive(1)
  const cushion = at(bones.Bip01_Pelvis)
  const floor = shoes()

  function build(way) {
    const steps = count(way)
    const place = route(way)
    // Where every key wants the hips: x, height, z and heading.
    const goals = way.body.map((row) => {
      const [x, z, yaw] = placed(way, row)
      const sat = row[1] === 'seat'
      return {
        t: row[0],
        x: sat ? cushion.x : x,
        z: sat ? cushion.z : z,
        yaw,
        y: sat ? cushion.y : row[4],
      }
    })
    // One captured clip laid through those goals. Between them only the
    // difference is eased, so every sway and dip of the capture stays.
    const layers = way.layers.map((layer) => {
      const own = { reach: 'f_reach' }[layer.clip] ?? key[1] + '_' + layer.clip
      const still = layer.clip === 'idle'
      const source = still ? idle : motion(own)
      const clock = still ? () => 0 : line(layer.time[key[1]])
      const show = (part) => {
        restore()
        model.position.set(0, 0, 0)
        model.quaternion.identity()
        model.scale.setScalar(1)
        applyClip(model, source, part)
        model.updateMatrixWorld(true)
      }
      const pose = (t) => show(still ? 0 : clock(t) / source.duration)
      show(layer.stands === 'end' ? 1 : 0)
      const tall = upright.hips.y / at(bones.Bip01_Pelvis).y
      const read = goals.map((goal) => {
        pose(goal.t)
        return { goal, hips: at(bones.Bip01_Pelvis).multiplyScalar(tall), yaw: heading() }
      })
      // Clip directions into the car: take the seat, or the first goal.
      const anchor = read[layer.seat === 1 ? read.length - 1 : 0]
      const align = wrap(anchor.goal.yaw - anchor.yaw)
      const aligned = spin(UP, Math.PI + align)
      let last = align
      const offsets = read.map(({ goal, hips, yaw }) => {
        const size = mix(1, scale, place(goal.t).stand)
        const p = hips.clone().multiplyScalar(size).applyQuaternion(aligned)
        last += wrap(goal.yaw - yaw - last)
        return [goal.t, goal.x - p.x, goal.y === undefined ? 0 : goal.y - p.y, goal.z - p.z, last]
      })
      const [dx, dy, dz, dyaw] = [1, 2, 3, 4].map((i) => curve(offsets.map((o) => [o[0], o[i]])))
      return {
        weight: (t) => (layer.in ? ease(t, ...layer.in) : 1),
        sample(t, size) {
          pose(t)
          const hips = at(bones.Bip01_Pelvis).multiplyScalar(tall * size).applyQuaternion(aligned)
          return {
            hips: hips.add(vec(dx(t), dy(t), dz(t))),
            root: root.quaternion.clone().premultiply(spin(UP, Math.PI + dyaw(t))),
            // `ease` quiets an arm the capture used for something else.
            turns: body.map((b, i) => {
              const side = /^Bip01_([LR])_(Clavicle|UpperArm|Forearm|Hand|Finger)/.exec(b.name)?.[1]
              return b.quaternion.clone().slerp(upright.turns[i], layer.ease?.[side] ?? 0)
            }),
          }
        },
      }
    })
    const trunk = [1, 2, 3].map((i) => curve(way.trunk.map((row) => [row[0], row[i]])))
    const look = [1, 2].map((i) => curve(way.look.map((row) => [row[0], row[i]])))

    // Blend the layers at t and leave the model in car space.
    function stance(t) {
      const pose = place(t)
      const size = mix(1, scale, pose.stand)
      let now
      for (const layer of layers) {
        const w = layer.weight(t)
        if (w <= 0) continue
        const next = layer.sample(t, size)
        if (!now || w >= 1) now = next
        else {
          now.hips.lerp(next.hips, w)
          now.root.slerp(next.root, w)
          now.turns.forEach((q, i) => q.slerp(next.turns[i], w))
        }
      }
      restore()
      put(pose)
      body.forEach((b, i) => b.quaternion.copy(now.turns[i]))
      face(root, now.root)
      model.updateMatrixWorld(true)
      shiftHips(now.hips.clone().sub(at(bones.Bip01_Pelvis)))
      const [a, b] = way.drive
      toDrive(a > 1 ? ease(t, a, b) : 1 - ease(t, a, b))
      return { pose, size }
    }
    function shiftHips(by) {
      root.position.add(
        by.applyQuaternion(model.quaternion.clone().invert()).divideScalar(model.scale.x),
      )
      model.updateMatrixWorld(true)
    }

    // Shoes: still between steps, rolling onto the ball before they leave.
    const ends = [0, way.duration].map((t) => {
      const pose = place(t)
      if (pose.stand < 0.5) return floor
      const size = put(pose)
      return Object.fromEntries(
        ['L', 'R'].map((side) => [
          side,
          {
            at: upright.shoes[side].at.clone().multiplyScalar(size).applyQuaternion(model.quaternion).add(model.position),
            q: upright.shoes[side].q.clone().premultiply(model.quaternion),
          },
        ]),
      )
    })
    const spots = Object.fromEntries(
      Object.entries(way.feet).map(([side, list]) => [
        side,
        [
          { ...ends[0][side], ground: ends[0] !== floor, size: ends[0] === floor ? 1 : scale },
          ...list.map((step) => {
            if (step.to === 'floor') return { ...floor[side], ground: false, size: 1 }
            if (step.to === 'stand') return { ...ends[1][side], ground: true, size: scale }
            return {
              at: vec(step.to[0], upright.shoes[side].at.y * scale, step.to[1]),
              q: upright.shoes[side].q.clone().premultiply(spin(UP, Math.PI + step.yaw)),
              ground: true,
              size: scale,
            }
          }),
        ],
      ]),
    )
    const ROLL = 0.16
    function shoe(side, t, size) {
      const list = way.feet[side]
      const stood = (spot, roll) => {
        const p = spot.at.clone()
        const reach = ball[side].clone().multiplyScalar(size)
        // The ball of the shoe is the fixed point while the body's scale
        // blends between the cabin and the street.
        p.add(ball[side].clone().multiplyScalar(spot.size - size).applyQuaternion(spot.q))
        if (spot.ground) p.y = upright.shoes[side].at.y * size
        if (!roll) return { at: p, q: spot.q.clone(), roll: 0 }
        const toe = p.clone().add(reach.clone().applyQuaternion(spot.q))
        const axis = vec(0, 1, 0).cross(reach.clone().applyQuaternion(spot.q).setY(0)).normalize()
        const q = spin(axis, roll).multiply(spot.q)
        return { at: toe.sub(reach.applyQuaternion(q)), q, roll }
      }
      for (const [i, step] of list.entries()) {
        const [off, on] = step.t
        const push = spots[side][i].ground ? 0.55 : 0.16
        if (t < off) return stood(spots[side][i], push * ease(t, off - ROLL, off) ** 1.5)
        if (t >= on) continue
        const u = (t - off) / (on - off)
        const from = stood(spots[side][i], push)
        const to = stood(spots[side][i + 1], 0)
        const glide = (v) => {
          const c = Math.min(1, Math.max(0, v))
          return c * c * c * (10 - 15 * c + 6 * c * c)
        }
        // Crossing the sill, a shoe whose outside end is beside the rear
        // pillar goes round it: out before back, forward before in. One that
        // lands farther forward keeps clear of the open door instead.
        const { outer, inner, top } = entry.sill
        const crosses = (from.at.x - outer) * (to.at.x - outer) < 0
        const outward = to.at.x < from.at.x
        const beside = (outward ? to : from).at.z > entry.pillar - 0.2
        const [gx, gz] = !crosses
          ? [glide(u), glide(u)]
          : outward
            ? beside
              ? [glide(u / 0.9), glide((u - 0.1) / 0.9)]
              : [glide((u - 0.1) / 0.9), glide(u / 0.85)]
            : beside
              ? [glide((u - 0.22) / 0.78), glide(u / 0.66)]
              : [glide(u / 0.9), glide((u - 0.15) / 0.85)]
        const p = vec(mix(from.at.x, to.at.x, gx), 0, mix(from.at.z, to.at.z, gz))
        p.y = mix(from.at.y, to.at.y, ease(u, 0.05, 0.95)) + step.lift * Math.sin(Math.PI * u) ** 1.3
        // The toe hangs while the shoe crosses the sill.
        const over = Math.min(ease(p.x, outer - 0.2, outer), 1 - ease(p.x, inner, inner + 0.22))
        if (crosses) p.y = Math.max(p.y, mix(p.y, top + upright.shoes[side].at.y * size + 0.05, over))
        const q = from.q.clone().slerp(to.q, ease(u, 0.1, 0.85))
        return { at: p, q, roll: push * (1 - ease(u, 0, 0.5)), swing: true }
      }
      return stood(spots[side].at(-1), 0)
    }
    function plantLeg(side, target) {
      const [thigh, calf, foot, toe] = LEG.map((name) => part(side, name))
      const hip = at(thigh),
        knee = at(calf),
        ankle = at(foot)
      const a = hip.distanceTo(knee),
        b = knee.distanceTo(ankle)
      const was = ankle.clone().sub(hip).normalize()
      const captured = knee.clone().sub(hip).projectOnPlane(was).normalize()
      const to = target.at.clone().sub(hip)
      const far = to.length()
      const d = Math.min(far, 0.998 * (a + b))
      to.normalize()
      // Keep the captured knee, steered by the hips and the shoe.
      const ahead = vec(0, 0, 1).applyQuaternion(spin(UP, heading()))
      const toes = ball[side].clone().applyQuaternion(target.q).setY(0).normalize()
      const pole = captured
        .multiplyScalar(0.7)
        .add(ahead)
        .addScaledVector(toes, 0.6)
        .addScaledVector(UP, 0.7)
        .projectOnPlane(to)
        .normalize()
      const along = (a * a + d * d - b * b) / (2 * d)
      const bend = hip
        .clone()
        .addScaledVector(to, along)
        .addScaledVector(pole, Math.sqrt(Math.max(0, a * a - along * along)))
      const end = hip.clone().addScaledVector(to, d)
      const frame = (x, side2) =>
        quat().setFromRotationMatrix(
          new T.Matrix4().makeBasis(x, vec().crossVectors(side2, x).normalize(), side2),
        )
      const hinge = (x, y) => vec().crossVectors(x, y).normalize()
      const oldHinge = hinge(knee.clone().sub(hip), ankle.clone().sub(knee))
      const newHinge = hinge(bend.clone().sub(hip), end.clone().sub(bend))
      const steer = (bone, from, dest) =>
        face(
          bone,
          frame(dest.normalize(), newHinge)
            .multiply(frame(from.normalize(), oldHinge).invert())
            .multiply(facing(bone)),
        )
      const shin = ankle.clone().sub(knee),
        thighLine = knee.clone().sub(hip)
      const calfWas = facing(calf)
      steer(thigh, thighLine, bend.clone().sub(hip))
      face(
        calf,
        frame(end.clone().sub(bend).normalize(), newHinge)
          .multiply(frame(shin.normalize(), oldHinge).invert())
          .multiply(calfWas),
      )
      face(foot, target.q)
      if (target.roll) turnBone(toe, vec(1, 0, 0).applyQuaternion(spin(UP, Math.atan2(toes.x, toes.z))), -target.roll)
      return far - d
    }
    const turnBone = (bone, axis, angle) => {
      face(bone, facing(bone).premultiply(spin(axis, angle)))
      bone.updateMatrixWorld(true)
    }
    const spine = [
      ['Bip01_Spine', 0.3],
      ['Bip01_Spine1', 0.3],
      ['Bip01_Spine2', 0.2],
      ['Bip01_Neck', 0.2],
    ]
    // Fold the back about the hips. Roll leans toward the actor's left.
    function fold(pitch, roll, twist = 0) {
      const yaw = spin(UP, heading())
      const across = vec(1, 0, 0).applyQuaternion(yaw)
      const ahead = vec(0, 0, 1).applyQuaternion(yaw)
      for (const [name, share] of spine) {
        turnBone(bones[name], across, pitch * share)
        turnBone(bones[name], ahead, -roll * share)
        if (twist) turnBone(bones[name], UP, twist * share)
      }
    }
    // Lean the whole back toward a point beside or ahead of the body.
    function leanTo(v) {
      const angle = v.length()
      if (angle < 1e-5) return
      const axis = vec().crossVectors(UP, v).normalize()
      for (const [name, share] of spine) if (name !== 'Bip01_Neck') turnBone(bones[name], axis, angle * share * 1.25)
    }
    function headroom() {
      let least = Infinity
      const p = vec()
      for (const c of crown) {
        p.copy(c).applyMatrix4(bones.Bip01_Head.matrixWorld)
        if (p.x < entry.railX - 0.1 || p.z > entry.pillar + 0.3) continue
        const inside = Math.max(0, p.x - entry.railX)
        least = Math.min(least, ceiling(p.z) + Math.min(0.05, inside * 0.35) - p.y)
      }
      return least
    }

    // What a hand closes on, in car metres, with the door where it is now.
    const hung = (point, open) =>
      vec(...entry[point]).sub(pivot).applyAxisAngle(UP, door.angle * open).add(pivot)
    const turned = (open, ...v) => vec(...v).normalize().applyAxisAngle(UP, door.angle * open)
    const outside = (point) => (open) => ({
      at: hung(point, open),
      up: turned(open, 0.85, 0, 0.5),
      face: turned(open, 0.5, 0.2, -0.85),
      from: turned(open, -0.7, 0, 1).multiplyScalar(0.38),
    })
    // The ledge under the side glass: a hand on top of it pushes the door,
    // takes some weight and pulls it shut again.
    const ledge = (point, leave = [0.24, 0.16, 0]) => (open) => ({
      at: hung(point, open),
      up: vec(0, -1, 0),
      face: turned(open, -0.6, 0, -0.8),
      from: vec(0.24, 0.16, 0).applyAxisAngle(UP, door.angle * open),
      leave: vec(...leave).applyAxisAngle(UP, door.angle * open),
    })
    const hold = {
      handle: outside('handle'),
      grip: ledge('grip'),
      // The hand slips off the rear end as the door swings away.
      tow: ledge('tow', [0.1, 0.08, 0.32]),
      wheel() {
        const angle = 0.55
        const tilt = spin(vec(1, 0, 0), wheel.tilt)
        const r = wheel.radius - wheel.section
        const rim = vec(Math.cos(angle) * r, Math.sin(angle) * r, 0).applyQuaternion(tilt)
        return {
          at: rim.clone().add(vec(...wheel.pivot)),
          up: vec(-Math.sin(angle), Math.cos(angle), 0).applyQuaternion(tilt),
          face: rim.clone().negate().normalize(),
          radius: wheel.section,
        }
      },
    }
    const holdAt = (name, open) => {
      const place = hold[name](open)
      const inverse = model.quaternion.clone().invert()
      const target = {
        at: model.worldToLocal(place.at),
        up: place.up.applyQuaternion(inverse),
        face: place.face.applyQuaternion(inverse),
        facing: 0.5,
        from: place.from?.applyQuaternion(inverse),
        leave: place.leave?.applyQuaternion(inverse),
      }
      // With the door nearly shut the elbow has to stay on the seat side.
      if (name === 'grip' && open < 0.35) target.elbow = model.worldToLocal(vec(...entry.elbow))
      return Object.assign(
        target,
        place.radius ? { radius: place.radius, facing: 0.6, lean: 0.36, swing: [-0.6, 0.6] } : { flat: true, tips: true, radius: 3 },
      )
    }

    // First pass: how far the hips must drop for planted legs to reach, and
    // how far the back must fold to pass under the roof.
    const times = Array.from({ length: steps + 1 }, (_, i) => i / RATE)
    // One where the clip meets the standing idle. No correction may be left
    // there: a lean or a bent knee would show as a jump between the clips.
    const idling = (t) =>
      way.from ? 1 - ease(t, 0, 0.4) : ease(t, way.duration - 0.4, way.duration)
    const drops = [],
      strain = []
    for (const t of times) {
      const { size } = stance(t)
      let drop = 0
      for (const side of ['L', 'R']) {
        const target = shoe(side, t, size)
        const hip = at(part(side, 'Thigh'))
        const most = legs[side] * size * mix(0.985, 1.001, idling(t))
        const flat = Math.hypot(hip.x - target.at.x, hip.z - target.at.z)
        strain.push([flat / most, side, t])
        const high = target.at.y + Math.sqrt(Math.max(0, most * most - flat * flat))
        drop = Math.max(drop, hip.y - high)
      }
      drops.push(drop)
    }
    const drop = smooth(drops, 7)
    // How far the back must lean for the left hand to arrive.
    const MOST = 0.62
    const most = {}
    const leans = times.map((t, i) => {
      const { pose, size } = stance(t)
      shiftHips(vec(0, -drop[i], 0))
      fold(trunk[0](t), trunk[1](t), trunk[2](t))
      const kept = body.map((b) => b.quaternion.clone())
      const sum = vec()
      for (const span of way.left) {
        const w = window4(t, span.t)
        if (!w) continue
        const target = holdAt(span.at, pose.open)
        const to = hold[span.at](pose.open).at.sub(at(part('L', 'UpperArm'))).setY(0).normalize()
        for (let angle = 0; angle <= MOST; angle += 0.03) {
          body.forEach((b, j) => b.quaternion.copy(kept[j]))
          model.updateMatrixWorld(true)
          leanTo(to.clone().multiplyScalar(angle))
          release(arms.L)
          const { miss } = grasp(arms.L, target, 1, 0)
          if (miss.length() * size < 0.008 || angle > MOST - 0.03) {
            sum.addScaledVector(to, angle * w)
            if (w > 0.99) most[span.at] = Math.max(most[span.at] ?? 0, angle)
            break
          }
        }
      }
      release(arms.L)
      return sum
    })
    const tilt = smooth(leans.map((v) => v.length()), 8)
    const lean = leans.map((_, i) => {
      const toward = vec()
      for (let j = -14; j <= 14; j++) {
        const v = leans[Math.min(steps, Math.max(0, i + j))]
        toward.addScaledVector(v, Math.cos((Math.PI * j) / 30) ** 2)
      }
      return toward.lengthSq() > 1e-9 ? toward.setLength(tilt[i] * (1 - idling(times[i]))) : toward
    })
    const bends = times.map((t, i) => {
      stance(t)
      shiftHips(vec(0, -drop[i], 0))
      const w = window4(t, way.duck.t)
      fold(trunk[0](t), trunk[1](t), trunk[2](t))
      leanTo(lean[i])
      if (w < 0.02) return 0
      const kept = spine.map(([name]) => bones[name].quaternion.clone())
      let bend = 0
      while (headroom() < 0.05 && bend < 1.4) {
        bend += 0.02
        spine.forEach(([name], j) => bones[name].quaternion.copy(kept[j]))
        model.updateMatrixWorld(true)
        fold(bend * Math.cos(way.duck.roll), bend * Math.sin(way.duck.roll))
      }
      return bend
    })
    const duck = smooth(bends, 9)

    const report = { drop: Math.max(...drop), duck: Math.max(...duck), lean: most, leg: 0, grips: {} }
    report.strain = strain.reduce((a, b) => (b[0] > a[0] ? b : a))

    return [false, true].map((holding) => {
      const states = {}
      for (const arm of Object.values(arms)) release(arm)
      const bearing = (up) => {
        const a = Math.abs(up.x) > 0.9 ? vec(0, 0, 1) : vec(1, 0, 0)
        a.addScaledVector(up, -a.dot(up)).normalize()
        return [a, vec().crossVectors(up, a)]
      }
      const close = (name, arm, target, w) => {
        // hold.js eases the side a hand comes from. Carry that side in the
        // world, so a turning body or a tilting door never swaps it.
        const was = states[name]
        const [a, b] = bearing(target.up)
        arm.state = was
          ? { ...was, theta: Math.atan2(was.way.clone().applyQuaternion(model.quaternion.clone().invert()).dot(b), was.way.clone().applyQuaternion(model.quaternion.clone().invert()).dot(a)) }
          : null
        const got = grasp(arm, target, w, 1 / RATE)
        const { theta } = arm.state
        states[name] = {
          ...arm.state,
          way: a.multiplyScalar(Math.cos(theta)).addScaledVector(b, Math.sin(theta)).applyQuaternion(model.quaternion),
        }
        model.updateMatrixWorld(true)
        return got
      }
      const reachFor = (name, arm, t, size, span, open, cupHeld) => {
        const u = phase(t, span.t)
        if (u <= 0) {
          states[name] = null
          return
        }
        // Once let go of, the outside handle swings on without the hand.
        const swung = span.at === 'handle' ? place(Math.min(t, span.t[2] + 0.16)).open : open
        const target = holdAt(span.at, swung)
        // Come to a part from in front of it, never through it.
        if (target.flat)
          target.at
            .addScaledVector(target.up, -0.014 / size)
            .addScaledVector((t > span.t[2] && target.leave) || target.from, (1 - ease(u, 0.42, 1)) / size)
        // The arm goes to a point clear of the part first, then onto it.
        const got = close(name, arm, target, ease(u, 0, 0.55))
        if (u === 1) {
          const miss = got.miss.length() * size
          const row = (report.grips[name] ??= { frames: 0, close: 0, worst: 0 })
          row.frames++
          row.close += miss < 0.02
          if (miss > row.worst) row.when = t
          row.worst = Math.max(row.worst, miss)
        }
        return got
      }
      const label = (way === plan.exit ? 'BoardOut' : 'BoardIn') + (holding ? 'Cup' : '')
      const clip = capture(label, model, cup, steps + 1, way.duration, (u) => {
        const i = Math.round(u * steps)
        const t = times[i]
        const { pose, size } = stance(t)
        shiftHips(vec(0, -drop[i], 0))
        fold(trunk[0](t), trunk[1](t), trunk[2](t))
        leanTo(lean[i])
        fold(duck[i] * Math.cos(way.duck.roll), duck[i] * Math.sin(way.duck.roll))
        turnBone(bones.Bip01_Neck, UP, 0.4 * look[0](t))
        turnBone(bones.Bip01_Head, UP, 0.6 * look[0](t))
        const aside = vec(1, 0, 0).applyQuaternion(spin(UP, heading() + look[0](t)))
        turnBone(bones.Bip01_Head, aside, look[1](t))
        // The eyes stay on the ground ahead, not between the knees.
        turnBone(bones.Bip01_Head, aside, -0.45 * duck[i] * Math.cos(way.duck.roll))
        for (const side of ['L', 'R']) report.leg = Math.max(report.leg, plantLeg(side, shoe(side, t, size)))

        for (const [n, span] of way.left.entries()) reachFor('left ' + span.at, arms.L, t, size, span, pose.open, n)
        const take = way === plan.exit ? ease(t, ...way.cup.carry) : 1 - ease(t, ...way.cup.carry)
        const grip = way === plan.exit ? ease(t, ...way.cup.take) : 1
        // Carried in front of the right side of the chest, level.
        cup.scale.setScalar(mix(1 / size, 1, pose.stand))
        const turned = heading()
        const inHand = carry
          .clone()
          .sub(upright.chest)
          .multiplyScalar(size)
        inHand.y += way.cup.raise * (1 - pose.stand)
        // Drawn in while the door swings past.
        inHand.z -= way.cup.tuck * window4(t, way.cup.pass) * size
        inHand.applyQuaternion(spin(UP, turned)).add(at(bones.Bip01_Spine2))
        // Settle into the standing carry that the next clip starts from.
        const standing = ease(pose.stand, 0.6, 1)
        const known = model.localToWorld(carry.clone())
        const calm = way === plan.exit ? ease(t, way.duration - 0.5, way.duration) : 1 - ease(t, 0, 0.4)
        inHand.lerp(known, standing * calm)
        const holder = vec(...rests.cup)
        cup.position.copy(model.worldToLocal(holder.lerp(inHand, take)))
        cup.quaternion
          .copy(model.quaternion.clone().invert())
          .slerp(quat().setFromEuler(new T.Euler(0, 0, 0.08)), take * pose.stand)
        cup.updateMatrixWorld(true)
        if (holding) {
          const got = close('cup', arms.R, holdOf(cup, { scale: cup.scale.x }), grip)
          cup.position.addScaledVector(got.miss, take)
        } else for (const span of way.right) reachFor('right ' + span.at, arms.R, t, size, span, pose.open)
        // The last frames belong to the pose that takes over.
        const [a, b] = way.drive
        const back = a > 1 ? ease(t, b - 0.2, b) : 1 - ease(t, 0, 0.1)
        if (back > 0) toDrive(back)
      })
      return clip
    }).concat([report])
  }

  const clips = []
  for (const way of [plan.exit, plan.enter]) {
    const [plain, carried, report] = build(way)
    clips.push(plain, carried)
    console.log(key, plain.name, JSON.stringify(report, (_, v) => (typeof v === 'number' ? Number(v.toFixed(3)) : v)))
    assert(report.leg < 0.02, 'A planted leg is too short in ' + plain.name)
    for (const [name, row] of Object.entries(report.grips))
      assert(row.close >= 0.5 * row.frames, name + ' misses its hold in ' + plain.name)
  }
  restore()
  cup.scale.setScalar(1)
  model.position.set(0, 0, 0)
  model.quaternion.identity()
  model.scale.setScalar(1)
  model.updateMatrixWorld(true)
  return clips
}
