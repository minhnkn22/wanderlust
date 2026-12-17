import * as T from 'three'
import { palmForm } from './canopyRecipe'
import { palmAtlas } from './palmAtlas'
import { seconds, seaWind } from './weather'
import barkImage from './assets/palm_tree_bark.webp?inline'
import { scatterLeaves } from './leafLight'

const barkMap = new T.TextureLoader().load(barkImage)
barkMap.wrapS = barkMap.wrapT = T.RepeatWrapping
barkMap.colorSpace = T.SRGBColorSpace
barkMap.anisotropy = 4
const bark = new T.MeshLambertMaterial({ map: barkMap, vertexColors: true })
const leaves = new T.MeshLambertMaterial({
  map: palmAtlas(),
  side: T.DoubleSide,
  alphaTest: 0.31,
  vertexColors: true,
})
leaves.onBeforeCompile = (s) => {
  s.uniforms.wind = seconds
  s.uniforms.squall = seaWind
  s.vertexShader =
    'uniform float wind,squall;\n' +
    s.vertexShader.replace(
      '#include <begin_vertex>',
      `
    #include <begin_vertex>
    float gust=sin(.74*wind+position.x*.043-position.z*.027);
    float tip=uv.y*uv.y;
    float flex=sin(2.37*wind+position.x*.51+position.z*.26+gust);
    transformed.xz+=vec2(.091,.053)*(1.+squall*2.75)*tip*(flex+.46*gust);
    transformed.y+=.045*tip*tip*sin(5.7*wind+position.z*1.5+gust)*(1.+1.7*squall);
 `,
    )
  scatterLeaves(s)
}

function indexed(group, material) {
  const points = [],
    uv = [],
    rgb = [],
    faces = []
  return {
    points,
    uv,
    rgb,
    faces,
    build() {
      if (!points.length) return
      const g = new T.BufferGeometry()
      g.setAttribute('position', new T.Float32BufferAttribute(points, 3))
      g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
      g.setAttribute('color', new T.Float32BufferAttribute(rgb, 3))
      g.setIndex(faces)
      g.computeVertexNormals()
      const mesh = new T.Mesh(g, material)
      mesh.receiveShadow = mesh.castShadow = true
      group.add(mesh)
    },
  }
}

export function palmGrove(group, r) {
  const stems = indexed(group, bark),
    crown = indexed(group, leaves)
  function palm(x, z, h, base = 0) {
    const { dx, dz, fan, girth, fronds } = palmForm(h, r)
    const phase = dx * 3.76
    // Smooth cylindrical UVs follow the arc and a slight root flare.
    const rings = [
      -0.65 / h,
      0,
      0.036,
      0.1,
      0.21,
      0.38,
      0.57,
      0.75,
      0.88,
      0.923,
      0.94,
      0.987,
      1.018,
    ]
    for (let k = 0; k < rings.length; k++) {
      const t = rings[k],
        b = stems.points.length / 3
      const radius =
        girth *
        (0.83 +
          0.36 * (1 - t) ** 2 +
          0.38 * Math.max(0, 1 - Math.abs(t) * 13) +
          (k >= 10 ? [0.39, 0.84, 0.38][k - 10] : 0))
      const w = k < 2 ? 0.49 : k >= 10 ? 0.31 : 0.92 - 0.19 * t
      for (let i = 0; i <= 8; i++) {
        const a = (i * Math.PI) / 4 + phase
        stems.points.push(
          x + dx * Math.sin(t * 1.9) + radius * Math.cos(a),
          base + h * t,
          z + dz * t + radius * Math.sin(a),
        )
        stems.uv.push(i / 8, t * h * 0.41 + dz)
        stems.rgb.push(w * 1.1, w, w * 0.89)
        if (i === 8 || !k) continue
        const a0 = b + i - 9
        stems.faces.push(a0, a0 + 9, a0 + 1, a0 + 1, a0 + 9, a0 + 10)
      }
    }
    const u = x + dx * Math.sin(1.9),
      v = z + dz
    for (const f of fronds) {
      const { yaw, reach, rise, span, fold, age, dry, twist, tone } = f
      const c = Math.cos(yaw),
        s = Math.sin(yaw)
      const segments = fan ? 4 : 5
      const light = 0.68 + 0.34 * tone
      const green = 1.06 - age * 0.49
      const warm = 0.42 + 0.31 * age
      for (let k = 0; k <= segments; k++) {
        const t = k / segments
        const d = t * reach
        const tip = base + h + rise * t + Math.sin(t * 3.14) * fold
        const half =
          span *
          (fan
            ? 0.34 + 0.71 * Math.sin(1.94 * t)
            : 0.8 + 0.31 * Math.sin(t * 3.4))
        const b = crown.points.length / 3
        for (const side of [-1, 0, 1]) {
          const off = side * half
          const edge =
            tip +
            twist * off -
            Math.abs(off) * (0.36 + 0.13 * Math.cos(6 * t + age * 15))
          crown.points.push(u + c * d - s * off, edge, v + s * d + c * off)
          crown.uv.push((fan ? 0.75 : 0.25) + side * 0.244, t)
          const ao = (0.37 + 0.67 * Math.sqrt(t)) * light * (side < 0 ? 0.9 : 1)
          if (dry) crown.rgb.push(ao * 0.66, ao * 0.39, ao * 0.16)
          else crown.rgb.push(ao * warm, ao * green, ao * (0.24 + 0.11 * tone))
        }
        if (!k) continue
        // Shared central rib provides a folded silhouette from both sides.
        for (let j = b - 3; j < b - 1; j++)
          crown.faces.push(j, j + 1, j + 3, j + 3, j + 1, j + 4)
      }
    }
  }
  return {
    palm,
    build() {
      stems.build()
      crown.build()
    },
  }
}
