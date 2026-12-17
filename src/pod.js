// A pod crosses the west rail, away from the player and the pier piles.
// The local long axis points towards the rostrum. Follow the curved path
// and use the offshore wave function to place the surface disturbances.
import * as T from 'three'
import { swellAt } from './swell'
import { seaWind } from './weather'
import { rand } from './geometry'

function bottlenose() {
  const xyz = [],
    colors = [],
    idx = [],
    c = new T.Color()
  function add(x, y, z, col) {
    xyz.push(x, y, z)
    c.set(col)
    colors.push(c.r, c.g, c.b)
  }
  // Elliptical cross-sections from tail stock to beak
  const sections = [
    [-1.3, 0, 0.04, 0.07],
    [-1.12, 0, 0.054, 0.093],
    [-0.81, 0.04, 0.1, 0.15],
    [-0.4, 0.086, 0.187, 0.217],
    [0, 0.1, 0.263, 0.273],
    [0.33, 0.093, 0.284, 0.286],
    [0.61, 0.072, 0.252, 0.256],
    [0.811, 0.036, 0.209, 0.202],
    [0.917, 0.015, 0.162, 0.17],
    [0.99, -0.014, 0.121, 0.103],
    [1.045, -0.059, 0.094, 0.056],
    [1.26, -0.056, 0.064, 0.043],
    [1.308, -0.059, 0.009, 0.008],
  ]
  for (const [k, [z, y, w, h]] of sections.entries()) {
    for (let j = 0; j < 24; j++) {
      const a = (j * Math.PI) / 12,
        b = Math.cos(a)
      add(
        w * Math.sin(a),
        y + h * b,
        z,
        b < -0.54 ? 0xbfc9c9 : b < 0.18 ? 0x678090 : 0x324855,
      )
      if (k) {
        const i = k * 24 + j,
          f = k * 24 + ((j + 1) % 24)
        idx.push(i - 24, f - 24, i, f - 24, f, i)
      }
    }
  }
  function fin(edge, center) {
    const k = xyz.length / 3
    for (const pt of [...edge, center]) add(...pt, 0x334855)
    for (let i = 0; i < edge.length; i++)
      idx.push(k + i, k + ((i + 1) % edge.length), k + edge.length)
  }
  fin(
    [
      [0, 0.29, 0.15],
      [0, 0.5, -0.056],
      [0, 0.61, -0.29],
      [0, 0.423, -0.228],
      [0, 0.28, -0.42],
    ],
    [0.025, 0.36, -0.09],
  )
  for (const s of [-1, 1]) {
    fin(
      [
        [0, 0.03, -1.18],
        [s * 0.24, 0.046, -1.23],
        [s * 0.47, 0.025, -1.45],
        [s * 0.15, 0, -1.38],
        [0, 0, -1.43],
      ],
      [s * 0.13, 0.061, -1.29],
    )
    fin(
      [
        [0.2 * s, 0, 0.58],
        [0.365 * s, -0.1, 0.421],
        [0.559 * s, -0.277, 0.011],
        [0.31 * s, -0.141, 0.201],
        [0.18 * s, -0.051, 0.295],
      ],
      [0.32 * s, -0.08, 0.33],
    )
  }
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  g.setIndex(idx)
  g.computeVertexNormals()
  return g
}
export function dolphins(group) {
  const skin = new T.MeshStandardMaterial({
    roughness: 0.21,
    vertexColors: true,
    side: T.DoubleSide,
  })
  skin.userData.local = true
  const g = bottlenose(),
    r = rand(717)
  const pod = [0, 0.68, 1.75].map((delay, i) => {
    const body = new T.Mesh(g, skin)
    body.scale.setScalar(i === 2 ? 0.77 : 1)
    group.add(body)
    const foam = new T.BufferGeometry()
    const coords = new T.BufferAttribute(new Float32Array(3 * 92), 3)
    foam.setAttribute('position', coords)
    const mist = new T.PointsMaterial({
      size: 0.082,
      color: 0xf5ffff,
      transparent: true,
      depthWrite: false,
    })
    mist.userData.local = true
    const spray = new T.Points(foam, mist)
    spray.frustumCulled = false
    group.add(spray)
    const drops = Array.from({ length: coords.count }, () => [
      r() - 0.5,
      r(),
      r() - 0.5,
    ])
    return { body, delay, spray, coords, drops }
  })
  const point = new T.Vector3()
  return (time) => {
    for (const [i, { body, delay, spray, coords, drops }] of pod.entries()) {
      const t = (time % 37) - delay
      const z = 171 + t * 6.15
      const x = -44 - i * 3.21 + 3.87 * Math.sin(t * 0.47 + i)
      point.set(x, 0, z).applyMatrix4(group.matrix)
      const sea =
        -2.4 + swellAt(point.x, point.z, 100, time, seaWind.value).height
      const phase = ((t + 0.23 * i) % 3.24) - 1.62
      const height = 1.06 + 0.49 * Math.sin(i + Math.floor(t / 3.24) * 3.8)
      body.visible = t > 0 && t < 14 && Math.abs(phase) < 0.99
      body.position.set(x, sea + height - 4.905 * phase * phase, z)
      body.rotation.set(
        Math.atan2(9.81 * phase, 6.15),
        0.28 * Math.cos(t * 0.47 + i),
        0.09 * Math.sin(time),
        'YXZ',
      )
      const impact = Math.sqrt(height / 4.905)
      const age = phase - (phase < 0 ? -impact : impact)
      spray.visible = t > 0 && t < 14 && age >= 0 && age < 0.78
      if (!spray.visible) continue
      spray.material.opacity = 0.83 * (1 - age / 0.78)
      drops.forEach(([a, b, d], k) => {
        const up = Math.max(0, (b * 4.6 - 4.905 * age) * age)
        coords.setXYZ(
          k,
          x + a * (0.52 + age * 5),
          sea + 0.046 + up,
          z - age * 4.9 + d * (1.3 + age * 4.8),
        )
      })
      coords.needsUpdate = true
    }
  }
}
