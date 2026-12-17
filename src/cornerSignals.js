import * as T from 'three'
import pack from './builder/cornerSignals.json' with { type: 'json' }
import { Batch, paint } from './geometry.js'
import { phase, controlFrame } from './junctionCycle.js'

const metal = 0x828979,
  rim = 0xbebcb2,
  steel = 0x636e68,
  frame = 0x262f2d,
  body = 0x121919
const bright = [0xff2813, 0xffac04, 0x12ec86].map((v) =>
  new T.Color(v).multiplyScalar(1.55),
)
const dim = [0x391715, 0x32230f, 0x10352d].map((v) => new T.Color(v))
const bladeText = (name) =>
  name
    .split(' ')
    .map((w) => pack.bladeNames[w] ?? w)
    .join(' ')

// Four retroreflective street blades in a single atlas. Names come from
// the adjoining arm on the driver's right, including turns onto the route.
function signs(parent, boards) {
  const map = paint(512, 384, (ctx, w, h) => {
    ctx.textAlign = 'center'
    ctx.textBaseline = 'middle'
    ctx.font = 'bold 63px Arial, sans-serif'
    boards.forEach(({ name }, i) => {
      const top = (i * h) / 4
      ctx.fillStyle = '#075440'
      ctx.fillRect(0, top, w, h / 4)
      ctx.strokeStyle = '#e5e8d8'
      ctx.lineWidth = 3
      ctx.strokeRect(5, top + 5, w - 10, h / 4 - 10)
      ctx.fillStyle = '#f4f7ec'
      ctx.fillText(bladeText(name), w / 2, top + h / 8 + 2, w - 32)
    })
  })
  const xyz = [],
    uv = [],
    idx = []
  boards.forEach(({ corners }, i) => {
    const j = 4 * i
    xyz.push(...corners.flat())
    const t = 1 - i * 0.25
    uv.push(0, t - 0.25, 1, t - 0.25, 1, t, 0, t)
    idx.push(j, j + 1, j + 2, j + 2, j + 3, j)
  })
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
  g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  g.setIndex(idx)
  const mat = new T.MeshLambertMaterial({
    map,
    emissiveMap: map,
    emissive: 0x6a6a6a,
  })
  const mesh = new T.Mesh(g, mat)
  g.computeVertexNormals()
  mesh.receiveShadow = true
  parent.add(mesh)
  return mesh
}

// Three submissions across all four corner assemblies. Keep centimetre
// detail in a site-local frame when hundreds of kilometres from the origin.
export function mountSignals(parent, node, height) {
  const { approaches, offset } = controlFrame(node)
  const group = new T.Group(),
    mast = new Batch(),
    boards = []
  group.position.set(node.x, 0, node.z)
  group.name = 'Signal · ' + node.id
  parent.add(group)
  const lamps = new T.InstancedMesh(
    new T.CircleGeometry(0.155, 14),
    new T.MeshBasicMaterial({ toneMapped: false }),
    24,
  )
  group.add(lamps)
  let count = 0
  for (const arm of approaches) {
    const { u, depth, plane, yaw, base, label } = arm
    const ground = height(...base)
    function xyz(x, h, d = 0) {
      const [a, b] = plane(x, d - depth)
      return [a, h + ground, b]
    }
    const post = (a, b, r, t, col = metal, n = 7) =>
      mast.pole(xyz(...a), xyz(...b), r, t, col, n)
    const box = (x, y, z, w, h, d, col) =>
      mast.box(...xyz(x, y, z), w, h, d, col, yaw)
    post([u, -0.28], [u, 6.75], 0.147, 0.092, metal, 10)
    post([u, -0.14], [u, 0.48], 0.256, 0.183, steel, 10)
    box(u, 0.07, 0, 0.49, 0.15, 0.49, steel)
    for (const y of [0.48, 1.15, 4.82, 6.08, 6.73])
      post([u, y], [u, y + 0.06], 0.169, 0.17, rim)
    box(u, 1.37, 0.15, 0.24, 0.37, 0.092, 0xf1af33)
    box(u, 1.35, 0.21, 0.132, 0.154, 0.042, body)
    post([u, 6.68], [u - 1.35, 7.78], 0.077, 0.058)
    post([u - 1.35, 7.78], [u - 2.35, 7.78], 0.059, 0.045)
    box(u - 2.5, 7.76, 0, 0.8, 0.124, 0.35, steel)
    box(u - 2.5, 7.69, 0, 0.64, 0.046, 0.29, 0xe1e3d9)
    // Rising articulated boom and downward brace, as in the Ocean Avenue reference.
    post([u, 5.62], [u - 2.62, 6.24], 0.108, 0.083)
    post([u - 2.62, 6.24], [1.02, 6.38], 0.083, 0.061)
    post([u, 6.54], [u - 2.62, 6.24], 0.033, 0.034, steel, 5)
    const right = u - 0.32,
      left = Math.max(2.22, right - 3.57)
    box((left + right) / 2, 5.79, 0.14, right - left + 0.058, 0.712, 0.075, rim)
    boards.push({
      name: label,
      corners: [
        xyz(left, 5.46, 0.205),
        xyz(right, 5.46, 0.205),
        xyz(right, 6.12, 0.205),
        xyz(left, 6.12, 0.205),
      ],
    })
    for (const [x, h] of [
      [1.5, 5.76],
      [u, 3.45],
    ]) {
      box(x, h, 0.13, 0.624, 1.53, 0.095, frame)
      box(x, h, 0.225, 0.438, 1.382, 0.225, body)
      for (let i = 0; i < 3; i++) {
        const y = h + 0.448 - i * 0.448
        // Folded visor with short side returns keeps lenses dark when off.
        box(x, y + 0.19, 0.457, 0.389, 0.044, 0.288, frame)
        for (const dir of [-1, 1])
          box(x + dir * 0.181, y + 0.115, 0.445, 0.032, 0.151, 0.215, body)
        const matrix = new T.Matrix4().makeRotationY(yaw)
        matrix.setPosition(...xyz(x, y, 0.376))
        lamps.setMatrixAt(count++, matrix)
      }
    }
  }
  const structure = mast.mesh(group)
  const names = signs(group, boards)
  const last = [-1, -1]
  function update(time) {
    for (const axis of [0, 1]) {
      const current = phase(time, axis, offset)
      if (last[axis] === current) continue
      last[axis] = current
      approaches.forEach((arm, j) => {
        if (arm.axis !== axis) return
        for (let k = 0; k < 6; k++)
          lamps.setColorAt(j * 6 + k, (k % 3 === current ? bright : dim)[k % 3])
      })
      lamps.instanceColor.needsUpdate = true
    }
  }
  update(0)
  return {
    update,
    dispose() {
      parent.remove(group)
      lamps.dispose()
      lamps.material.dispose()
      lamps.geometry.dispose()
      structure.geometry.dispose()
      names.material.map.dispose()
      names.material.dispose()
      names.geometry.dispose()
    },
  }
}
