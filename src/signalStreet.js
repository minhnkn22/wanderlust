import * as T from 'three'
import { crossingLine, stopBar } from './avenueFlow.js'
import { Batch } from './geometry'
import { sign } from './world'
import { walker } from './walker'
import { crowdDetail } from './crowdDetail'
import { phaseRate } from './gait'

// One small texture per junction, shared by both curb faces. Update at
// second boundaries only, even when the simulated clock is accelerated.
function walkDisplay(group, frame, node) {
  const surface = document.createElement('canvas')
  surface.width = 128
  surface.height = 96
  const ctx = surface.getContext('2d'),
    map = new T.CanvasTexture(surface)
  map.colorSpace = T.SRGBColorSpace
  const face = new T.MeshBasicMaterial({ map, toneMapped: false })
  const geometry = new T.PlaneGeometry(0.64, 0.48)
  for (const side of [-1, 1]) {
    const x = side * (node.widths[0] / 2 + (side > 0 ? 1.72 : 1.08))
    const z = node.line - (side > 0 ? 1.17 : 0.53)
    frame.box(x, 2.53, z, 0.28, 0.57, 0.724, 0x25282a)
    const display = new T.Mesh(geometry, face)
    display.rotation.y = (-side * Math.PI) / 2
    display.position.set(x - side * 0.145, 2.53, z)
    group.add(display)
  }
  let last
  return () => {
    const count = node.crossing ? node.seconds : 0
    if (count === last) return
    last = count
    ctx.fillStyle = '#101419'
    ctx.fillRect(0, 0, 128, 96)
    if (count) {
      ctx.fillStyle = count > 4 ? '#e7fff1' : '#ff9d20'
      ctx.font = 'bold 83px monospace'
      ctx.textAlign = 'center'
      ctx.fillText(String(count), 64, 78)
    } else {
      ctx.strokeStyle = '#ff5924'
      ctx.fillStyle = '#ff5924'
      ctx.lineCap = 'round'
      ctx.lineWidth = 9
      for (const [x, y] of [
        [48, 25],
        [60, 16],
        [72, 21],
        [84, 32],
        [35, 49],
      ]) {
        ctx.beginPath()
        ctx.moveTo(x, y)
        ctx.lineTo(x === 35 ? 53 : x, 62)
        ctx.stroke()
      }
      ctx.beginPath()
      ctx.arc(66, 60, 23, 0, Math.PI * 2)
      ctx.fill()
    }
    map.needsUpdate = true
  }
}

// Use the same rotated road frame for the stop line, signal faces and walker.
export function signalStreet(parent, nodes, solids) {
  const streets = nodes.map((node, index) => {
    const group = new T.Group(),
      frame = new Batch()
    group.position.set(node.x, 0, node.z)
    group.rotation.y = node.bearing
    parent.add(group)
    const steel = 0x717a79,
      black = 0x242b2b,
      aluminum = 0xabb0ae
    const lights = new T.InstancedMesh(
      new T.CircleGeometry(0.169, 18),
      new T.MeshBasicMaterial({ toneMapped: false }),
      4 * 6,
    )
    lights.frustumCulled = false
    group.add(lights)
    let count = 0
    for (let i = 0; i < 4; i++) {
      const axis = i % 2,
        yaw = (i * Math.PI) / 2
      const c = Math.round(Math.cos(yaw)),
        s = Math.round(Math.sin(yaw))
      const u = node.widths[axis] / 2 + 1.08,
        v = -node.widths[1 - axis] / 2 - 1.72
      const point = (x, y, z) => [x * c + z * s, y, z * c - x * s]
      const box = (x, y, z, w, h, d, color) =>
        frame.box(...point(x, y, z), w, h, d, color, yaw)
      const pole = (a, b, r, rad, col = steel) =>
        frame.pole(point(...a), point(...b), r, rad, col, 10)
      const base = point(u, 0, v),
        world = node.world(base[0], base[2])
      solids.push([world.x, world.z, 0.17, 0.17])
      pole([u, 0, v], [u, 6.87, v], 0.135, 0.086)
      pole([u, 0.01, v], [u, 0.52, v], 0.233, 0.164, 0x474e50)
      for (const y of [0.1, 0.52, 1.4, 3.28, 6.34, 6.84])
        pole([u, y, v], [u, y + 0.058, v], 0.154, 0.157, aluminum)
      pole([u, 6.48, v], [0.43, 6.48, v], 0.107, 0.071)
      pole([u, 5.52, v], [u - 1.86, 6.48, v], 0.05, 0.046)
      pole([u, 6.79, v], [u + 0.81, 7.82, v], 0.072, 0.044)
      pole([u + 0.81, 7.82, v], [u + 1.47, 7.82, v], 0.044, 0.045)
      box(u + 1.51, 7.76, v, 0.82, 0.145, 0.36, black)
      box(u + 1.51, 7.68, v, 0.69, 0.034, 0.29, 0xe6cfa0)
      box(u, 1.24, v + 0.15, 0.189, 0.32, 0.08, 0xbb982f)
      box(u, 1.25, v + 0.201, 0.081, 0.083, 0.027, 0xb8b6b0)
      const name = node.roads[1 - axis]
      const w = Math.min(3.56, u - 2.5)
      box(u - w / 2 - 0.36, 6.05, v, w + 0.11, 0.721, 0.086, 0x9eaaab)
      sign(
        group,
        name,
        ...point(u - w / 2 - 0.36, 6.05, v + 0.055),
        w,
        0.65,
        '#14583f',
        '#fffcea',
        yaw,
      )
      for (const [a, h] of [
        [1.13, 5.69],
        [u, 3.84],
      ]) {
        box(a, h, v + 0.14, 0.678, 1.56, 0.084, 0x343938)
        box(a, h, v + 0.25, 0.489, 1.41, 0.21, black)
        for (let k = 0; k < 3; k++) {
          const y = h + 0.45 - k * 0.45
          box(a, y + 0.198, v + 0.423, 0.43, 0.046, 0.26, black)
          for (const j of [-1, 1])
            box(a + j * 0.201, y + 0.068, v + 0.405, 0.038, 0.253, 0.197, black)
          const matrix = new T.Matrix4().makeRotationY(yaw)
          matrix.setPosition(...point(a, y, v + 0.368))
          lights.setMatrixAt(count++, matrix)
        }
      }
      const span = node.widths[1 - axis]
      for (
        let x = -node.widths[axis] / 2 + 0.68;
        x < node.widths[axis] / 2 - 0.33;
        x += 0.94
      )
        box(x, -0.008, crossingLine(span), 0.44, 0.008, 2.72, 0xece8d9)
      box((u - 1.5) / 2, -0.005, stopBar(span), u - 1.52, 0.008, 0.31, 0xe9e3cf)
    }
    const showWalk = walkDisplay(group, frame, node)
    frame.mesh(group)
    const actor = walker(
      [0xadcdbe, 0xe2b593, 0xadbbcc, 0xe8dc9d][index % 4],
      null,
      false,
      index % 4,
    )
    actor.root.visible = false
    group.add(actor.root)
    return { node, group, lights, actor, showWalk, detail: crowdDetail(actor) }
  })
  const colors = [0xff2812, 0xffaf03, 0x17ed80].map((v) => new T.Color(v))
  return (x, z, low) => {
    for (const a of streets) {
      const { node, group, lights, actor } = a,
        d = Math.hypot(node.x - x, node.z - z)
      group.visible = d < (low ? 140 : 215)
      if (!group.visible) continue
      const state = node.lights.join()
      if (state !== a.state) {
        a.state = state
        for (let i = 0; i < lights.count; i++) {
          const k = i % 3,
            lamp = node.lights[Math.floor(i / 6) % 2]
          const on = lamp === ['red', 'amber', 'green'][k]
          lights.setColorAt(
            i,
            colors[k].clone().multiplyScalar(on ? 1.34 : 0.036),
          )
        }
        lights.instanceColor.needsUpdate = true
      }
      actor.root.visible = d < (low ? 32 : 65)
      if (!actor.root.visible) continue
      a.showWalk()
      a.detail(d, low)
      actor.root.position.set(
        (node.meters - node.extent) * node.direction,
        0.018,
        node.line,
      )
      const theta = (node.direction * Math.PI) / 2 - actor.root.rotation.y
      actor.root.rotation.y +=
        Math.atan2(Math.sin(theta), Math.cos(theta)) *
        (1 - Math.exp(-8 * (node.time - (a.drawn ?? -1))))
      a.drawn = node.time
      actor.pose(node.time, node.meters * phaseRate(0), node.crossing ? 1 : 0)
      if (!node.crossing)
        actor.bones.Head.rotation.y += 0.55 * Math.sin(node.time * 1.55)
    }
  }
}
