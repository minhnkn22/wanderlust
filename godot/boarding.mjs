// Sample the browser door in car metres. Animation tracks are local to
// Rocketbox (+Z forward), while the moving origin stays in the native game.
import assert from 'node:assert/strict'
import * as T from 'three'
import { doorPose } from '../src/boarding.js'
import { ease, pulse } from '../src/rituals.js'
import { grasp, holdOf, release } from '../src/hold.js'
import { juniper } from '../src/vehiclePackage.js'

const door = juniper.doors.find((d) => d.side === juniper.driverSide)
const up = new T.Vector3(0, 1, 0)
const pivot = new T.Vector3(...door.pivot)
const vec = (...a) => new T.Vector3(...a)
const at = (o) => o.getWorldPosition(vec())
const mix = T.MathUtils.lerp
const yaw = -1.32
const duration = 2.48
const steps = Math.round(duration * 60)
const poses = Array.from({ length: steps + 1 }, (_, i) =>
  doorPose(i / steps, yaw),
)
export const boarding = {
  duration,
  frames: poses.map(({ x, z, yaw, stand, open }) => [x, z, yaw, stand, open]),
}

// Read the fitted Drive sample from the same capture as the wheel. Only
// the existing wheel fit changes bone lengths. All reaches use rotations.
export function transfer({
  model,
  bones,
  idle,
  drive,
  cup,
  arms,
  carry,
  scale,
  ankle,
  capture,
  applyClip,
  turn,
  reach,
}) {
  const local = (p, pose, size) =>
    p
      .sub(vec(pose.x, 0, pose.z))
      .applyAxisAngle(up, -Math.PI - pose.yaw)
      .divideScalar(size)
  const seated = drive.tracks
    .map((track) => {
      const [name, field] = track.name.split('.')
      const bone = bones[name]
      if (!bone) return null
      const v = bone[field]
      const value = v.clone().fromArray(track.createInterpolant().evaluate(0.5))
      if (name === 'Bip01' && field === 'position')
        value.add(vec(poses[0].x, 0, poses[0].z))
      return { v, value }
    })
    .filter(Boolean)
  const root = bones.Bip01
  const rest = Object.values(bones).map((b) => [
    b,
    b.position.clone(),
    b.quaternion.clone(),
  ])
  const clips = []
  for (const holding of [false, true]) {
    for (const arm of Object.values(arms)) release(arm)
    const touches = [0, 0]
    let vertical
    clips.push(
      capture(
        holding ? 'BoardCup' : 'Board',
        model,
        cup,
        steps + 1,
        duration,
        (u) => {
          const pose = poses[Math.round(u * steps)]
          const { stand, lean, open } = pose
          const size = mix(1, scale, stand)
          const rise = ease(u, 0.64, 0.79)
          for (const [b, p, q] of rest) {
            b.position.copy(p)
            b.quaternion.copy(q)
          }
          applyClip(model, idle, 0)
          const sit = 1 - stand
          const cushion = 0.598
          const bend = 0.22 * sit + 0.61 * lean
          const rotate = (bone, x, y = 0) =>
            turn(
              model,
              bone,
              new T.Quaternion().setFromEuler(new T.Euler(x, y, 0)),
            )
          const close = pulse(u, 0.71, 0.81, 0.875, 0.99)
          rotate(
            bones.Bip01_Spine,
            bend + 0.56 * close,
            0.18 * lean - 0.78 * close,
          )
          rotate(bones.Bip01_Neck, -0.33 * bend)
          const pelvis = at(bones.Bip01_Pelvis)
          root.position.add(
            vec(0, cushion / size - 0.051 * lean, 0)
              .sub(pelvis)
              .multiplyScalar(sit),
          )
          for (const arm of Object.values(arms)) {
            const part = (name) => bones['Bip01_' + arm.side + '_' + name]
            const target = pose.foot(arm.sign)
            const foot = part('Foot')
            const to = vec(
              target.x / size,
              ankle + target.lift / size,
              target.z / size,
            ).lerp(at(foot), ease(u, 0.93, 1))
            reach(model, part('Thigh'), part('Calf'), foot, to)
            rotate(foot, 0, target.turn)
          }
          // Inner pull, then let go at full extension and catch the outer
          // handle around the trailing edge. Keep the right hand for coffee.
          const round = ease(u, 0.7, 0.8)
          const pull = new T.QuadraticBezierCurve3(
            vec(...door.pull),
            vec(-0.85, 0.88, door.edge),
            vec(-0.965, 0.878, 0.064),
          ).getPoint(round)
          pull.x += (1 - round) * (0.094 + 0.15 * (1 - ease(u, 0.05, 0.12)))
          pull.x -= 0.14 * pulse(u, 0.71, 0.775, 0.8, 0.84)
          pull
            .sub(pivot)
            .applyAxisAngle(up, door.angle * open)
            .add(pivot)
          const target = {
            at: local(pull, pose, size),
            flat: true,
            tips: true,
            up: vec(
              -Math.cos(Math.PI * round),
              0,
              -Math.sin(Math.PI * round),
            ).applyAxisAngle(up, door.angle * open - Math.PI - pose.yaw),
          }
          const arm = arms.L
          const weight =
            1 - ease(u, 0.153, 0.305) + pose.brace * ease(u, 0.746, 0.83)
          if (weight > 0) {
            // hold.js changes its tangent basis for near-horizontal normals.
            // Start a fresh solve instead of easing between unrelated azimuths.
            const swap = Math.abs(target.up.x) > 0.9
            if (vertical !== swap) release(arm)
            vertical = swap
            const grip = grasp(arm, target, weight, 1 / 60)
            if (u > 0.105 && weight > 0.99 && grip.miss.length() * size < 0.02)
              touches[Number(u > 0.5)]++
          } else release(arm)
          cup.scale.setScalar(mix(1 / size, 1, rise))
          cup.rotation.set(
            0,
            -Math.PI * (1 - rise) - pose.yaw * (1 - rise),
            0.08 * rise,
          )
          const take = ease(u, 0.115, 0.24)
          cup.position
            .copy(local(vec(0, 0.793, -0.204), pose, size))
            .lerp(carry, take)
          cup.position.y += take * (-0.31 * sit + 0.045 * lean)
          cup.position.z += take * (0.12 * sit + 0.15 * lean) - 0.185 * close
          cup.position.x -= take * (0.055 * sit + 0.04 * lean)
          if (holding) {
            const got = grasp(
              arms.R,
              holdOf(cup, { scale: cup.scale.x }),
              ease(u, 0, 0.11),
              1 / 60,
            )
            cup.position.addScaledVector(got.miss, take)
          }
          const seatedWeight = 1 - ease(u, 0, 0.095)
          for (const { v, value } of seated) {
            if (v.isQuaternion) v.slerp(value, seatedWeight)
            else v.lerp(value, seatedWeight)
          }
        },
      ),
    )
    console.log('Boarding grip samples', touches)
    assert(touches.every((n) => n >= 3))
  }
  for (const [b, p, q] of rest) {
    b.position.copy(p)
    b.quaternion.copy(q)
  }
  cup.scale.setScalar(1)
  return clips
}
