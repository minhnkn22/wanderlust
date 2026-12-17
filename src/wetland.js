import * as T from 'three'
import { Batch, rand } from './geometry'

// A quiet estuary under an existing boardwalk. Keep the entire pool on
// the seaward side of the parking bay. Local X runs toward the road.
export function wetland(group, spec, seed, plants) {
  const {
    center: [x, z],
    axes: [w, d],
  } = spec
  const random = rand(seed),
    bank = new Batch(),
    birds = new Batch()
  const points = [],
    indices = []
  function rim(a, r) {
    const variation = 1 + 0.053 * Math.sin(7 * a) + 0.025 * Math.cos(19 * a)
    return [
      x + w * variation * r * Math.sin(a),
      -0.064,
      z + d * variation * r * Math.cos(a),
    ]
  }
  points.push(x, -0.064, z)
  for (let i = 0; i < 180; i++) {
    const a = (Math.PI * i) / 90
    points.push(...rim(a, 1))
    indices.push(0, i + 1, ((i + 1) % 180) + 1)
    for (let j = 0; j < 3; j++) {
      const [u, y, v] = rim(a, 0.98 + random() * 0.037)
      if (u > -19 || Math.abs(v - spec.walk) < 2.2) continue
      if (j === 0 && i % 4 === 0)
        plants.at(u, -0.16, v, 0.6 + random() * 0.8, 1.26)
      const tone = [0x858545, 0x8b873d, 0x47603d, 0xcfb46c][i % 4]
      for (let k = 0; k < 8; k++) {
        const bx = u + random() * 0.87,
          bz = v + random() * 0.78,
          h = 0.21 + random() * 0.8
        bank.tri(
          [bx - 0.06, -0.19, bz],
          [bx + 0.06, -0.19, bz + 0.08],
          [bx + 0.25 * h, h, bz + 0.13],
          tone,
        )
      }
    }
  }
  bank.mesh(group, undefined, false)
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(points, 3))
  geo.setIndex(indices)
  geo.computeVertexNormals()
  const clock = { value: 0 }
  const mat = new T.MeshStandardMaterial({
    color: 0x317d78,
    roughness: 0.18,
    metalness: 0.36,
    side: T.DoubleSide,
  })
  mat.onBeforeCompile = (shader) => {
    shader.uniforms.tideTime = clock
    shader.fragmentShader =
      'uniform float tideTime;\n' +
      shader.fragmentShader.replace(
        '#include <normal_fragment_maps>',
        `
    #include <normal_fragment_maps>
    vec3 at=-(vec4(vViewPosition,0.)*viewMatrix).xyz+cameraPosition;
    vec2 drift=vec2(sin(at.x*4.53+at.z*9.1+tideTime)+.53*sin(at.z*27.1-2.*tideTime),cos(at.z*5.6-at.x*7.4+tideTime*1.3));
    normal=normalize(normal+mat3(viewMatrix)*vec3(drift.x,0.,drift.y)*.056);
  `,
      )
  }
  const pool = new T.Mesh(geo, mat)
  pool.receiveShadow = true
  group.add(pool)
  // Wading birds in staggered groups at the water's edge.
  for (let i = 0; i < 17; i++) {
    const [u, y, v] = rim(3.42 + random() * 2.75, 0.72 + random() * 0.21)
    const a = random() * 6.28,
      size = 0.64 + random() * 0.42
    const pt = (dx, h, b = 0) => [
      u + size * (dx * Math.cos(a) + b * Math.sin(a)),
      y + size * h,
      v + size * (dx * Math.sin(a) - b * Math.cos(a)),
    ]
    for (const side of [-1, 1])
      birds.pole(
        pt(0, -0.08, 0.05 * side),
        pt(0.02, 0.39, 0.05 * side),
        0.009,
        0.01,
        0x393024,
        5,
      )
    birds.pole(pt(-0.28, 0.36), pt(-0.02, 0.39), 0.025, 0.113, 0xdbdfe1)
    birds.pole(pt(-0.02, 0.39), pt(0.16, 0.44), 0.113, 0.048, 0xfff8ed)
    birds.pole(pt(0.14, 0.43), pt(0.07, 0.65), 0.057, 0.038, 0xfff8ed)
    birds.pole(pt(0.07, 0.65), pt(0.19, 0.79), 0.04, 0.038, 0xfff8ed)
    birds.pole(pt(0.15, 0.79), pt(0.25, 0.79), 0.046, 0.034, 0xfff8ed)
    birds.pole(pt(0.24, 0.79), pt(0.38, 0.77), 0.023, 0.001, 0xf8ac3f, 6)
  }
  birds.mesh(group)
  return (t) => (clock.value = t)
}
