// Keep the leisure equipment on the same +Z rigs as the walking hands.
import * as T from 'three'
import { Batch } from './geometry.js'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { dogWalk } from './companions.js'
import { longboard } from './shoreGear.js'

function sportsVisor(actor, tint) {
  const m = new Batch()
  // Front-only visor, with a light lower seam across the bill.
  for (let i = 0; i < 20; i++) {
    const p = (k, h, depth) => {
      const t = k / 10 - 1
      return [
        t * 0.089,
        0.158 + h - 0.023 * depth - 0.014 * t * t,
        0.107 - 0.064 * t * t + 0.079 * depth * (1 - t * t),
      ]
    }
    m.quad(p(i, 0, 0), p(i + 1, 0, 0), p(i + 1, 0.032, 0), p(i, 0.032, 0), tint)
    m.quad(p(i, 0, 0), p(i + 1, 0, 0), p(i + 1, 0, 1), p(i, 0, 1), tint)
    m.quad(
      p(i, 0, 1),
      p(i + 1, 0, 1),
      p(i + 1, -0.005, 1),
      p(i, -0.005, 1),
      0xffedcf,
    )
  }
  m.mesh(actor.bones.Head, undefined, false)
}

// A moving bottle cap carries dozens of moulded ribs. Batch the parts
// by material on the cap itself, so it can still unscrew independently.
function batchCap(root) {
  const cap = root.children.find((child) => child.userData.cap)?.userData.cap
  if (!cap) return
  for (const material of new Set(cap.children.map((m) => m.material))) {
    const parts = cap.children.filter(
      (m) => m.isMesh && m.material === material,
    )
    if (parts.length < 2) continue
    const merged = mergeGeometries(
      parts.map((m) => {
        m.updateMatrix()
        return m.geometry.clone().applyMatrix4(m.matrix)
      }),
    )
    if (!merged) continue
    cap.remove(...parts)
    const mesh = new T.Mesh(merged, material)
    mesh.castShadow = parts[0].castShadow
    cap.add(mesh)
  }
}

export function promenadeGear(a) {
  const { kind, actor } = a
  if (a.drink === 'water') batchCap(actor.root)
  if (kind === 'walk' || !kind) return
  const hand = new T.Vector3()
  if (kind === 'run') sportsVisor(actor, 0x154565)
  if (kind === 'surf') {
    const board = longboard(actor.root)
    board.rotation.z = -Math.PI / 2
    return (pace) => {
      board.rotation.x = -0.07 + 0.018 * Math.sin(a.phase) * pace
      board.position.set(
        -0.34,
        0.675 + 0.011 * Math.cos(2 * a.phase) * pace,
        0.055,
      )
      // Carry by the top rail so the shoulder and elbow clear the deck.
      const { centre, radius } = board.userData.rail
      hand.fromArray(centre).applyQuaternion(board.quaternion).add(board.position)
      actor.grip(hand, 'Right', 1, 'small', {
        up: new T.Vector3(0, 0, 1).applyQuaternion(board.quaternion),
        face: new T.Vector3(0, -1, 0),
        facing: 1,
        radius,
      })
    }
  }
  if (kind === 'dog') {
    const dog = dogWalk(actor.root)
    return (pace, t) => {
      const grip = dog(true, a.distance, pace, t)
      actor.grip(grip.at, 'Right', 1, 'small', grip)
    }
  }
}
