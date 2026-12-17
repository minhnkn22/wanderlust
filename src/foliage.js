import { leafTint } from './leafTint'
import * as T from 'three'
import { paint, rand } from './geometry'
import { grove } from './chaparral'
import { scatterLeaves } from './leafLight'
import { seconds, seaWind } from './weather'

// The two elevations share one atlas. The broad plate has long laterals
// and open branch whorls, the sheltered plate keeps a denser central spire.
function conifers(c) {
  for (let variant = 0; variant < 2; variant++) {
    const r = rand(variant ? 815 : 1762)
    c.save()
    c.translate(512 * variant, 0)
    c.beginPath()
    c.rect(2, 3, 508, 509)
    c.clip()
    c.lineCap = 'round'
    function stroke(x, y, u, v, w, color, sag) {
      c.beginPath()
      c.moveTo(x, y)
      c.quadraticCurveTo((x + u) / 2, (y + v) / 2 + sag, u, v)
      c.lineWidth = w
      c.strokeStyle = color
      c.stroke()
    }
    // Small tufts sit forward of weathered inner twigs. Vary whole whorls
    // before the smaller sprays to separate the masses at driving distance.
    function spray(x, y, len, sign, hue, bright) {
      const a = (-0.67 + 2.2 * r()) * sign,
        tip = y - len * (1.4 * r() - 0.62)
      const end = x + a * len
      stroke(x, y, end, tip, Math.max(1.6, len * 0.17), '#514536', 2)
      for (let i = 0; i < 8; i++) {
        const t = (i + 0.31 * r()) / 8
        const xx = x + (end - x) * t,
          yy = y + (tip - y) * t
        const u = xx + sign * len * (1.67 * r() - 0.68)
        const v = yy - (r() * 1.6 - 0.51) * len
        const shade = bright + 16 * r() - 0.21 * (v - tip)
        stroke(
          xx,
          yy,
          u,
          v,
          0.17 * len + 1.04,
          'hsl(' + hue + ',26%,' + shade + '%)',
          1.75,
        )
        stroke(
          u,
          v,
          u - sign * len * 0.28,
          v - len * 0.19,
          0.8,
          'hsl(' + hue + ',32%,' + (shade + 9) + '%)',
          1,
        )
      }
    }
    const trunk = (y) =>
      256 +
      (variant ? 12 : 7) *
        Math.sin((512 - y) * 0.011) *
        Math.max(0, 1 - y / 380)
    for (let y = 512; y > 34; y -= 8) {
      const w = 0.016 * y + 2.5
      stroke(trunk(y), y, trunk(y - 8), y - 8, w, '#494139', 0)
      stroke(
        trunk(y) - 0.27 * w,
        y,
        trunk(y - 8) - 0.27 * w,
        y - 8,
        w * 0.31,
        '#6f6454',
        0,
      )
    }
    const count = variant ? 25 : 37
    for (let j = count; j >= 0; j--) {
      const y = 42 + ((variant ? 306 : 368) * j) / count + 12 * (r() - 0.5)
      for (const sign of [-1, 1]) {
        if (j > 5 && r() < (variant ? 0.17 : 0.08)) continue
        const start = trunk(y)
        const f = j / count
        const shape = variant
          ? Math.sin(f * 2.27 + 0.05) ** 0.74
          : 0.055 + 0.945 * f ** 0.68
        const length = (variant ? 186 : 182) * shape * (0.42 + 0.67 * r())
        const sway = (r() - 0.53) * 90 * shape
        const slope = (variant ? -0.19 : 0.08) * length + sway
        const iris = sign * 4
        const center = y + iris
        stroke(
          start,
          center,
          start + sign * length,
          center + slope,
          2.2 + 2 * f,
          '#5e5144',
          14,
        )
        const hue = 92 + 28 * r(),
          tone = (variant ? 12 : 11) + 21 * r() + 7 * (1 - f)
        const sprays = 7 + length / 7
        for (let i = 0; i < sprays; i++) {
          const k = (i + r() * 0.68) / sprays
          const x = start + sign * length * k
          const z = center + slope * k + 28 * k * (1 - k) + 20 * (r() - 0.5)
          spray(x, z, 3 + 14 * r(), sign, hue, tone + 6 * k)
        }
      }
    }
    c.restore()
  }
}
const material = new T.MeshLambertMaterial({
  map: paint(1024, 512, conifers),
  vertexColors: true,
  side: T.DoubleSide,
  alphaTest: 0.305,
})
material.onBeforeCompile = (s) => {
  scatterLeaves(s)
  s.uniforms.elapsed = seconds
  s.uniforms.gale = seaWind
  s.vertexShader =
    'uniform float elapsed,gale;\n' +
    s.vertexShader.replace(
      '#include <begin_vertex>',
      `
   #include <begin_vertex>
   float strength=uv.y*uv.y*(1.+gale*2.);
   transformed.xz+=vec2(.058,.046)*strength*sin(elapsed*1.32+position.x*.49+position.z*.32);
 `,
    )
  s.fragmentShader = s.fragmentShader.replace(
    '#include <normal_fragment_begin>',
    `
  #include <normal_fragment_begin>
  normal=normalize(vNormal);
 `,
  )
}

export function branches(group, pine = false) {
  if (!pine) {
    const stems = grove(group, rand(4011))
    return {
      build: stems.build,
      at(x, y, z, h, hue) {
        stems.at(x, y - 0.18, z, h, hue, 4)
      },
    }
  }
  const coords = [],
    uv = [],
    colors = [],
    normals = [],
    faces = []
  return {
    at(x, y, z, height, hue) {
      const tint = leafTint(x, z)
      const dry = (3 - (tint & 7)) * 0.25
      const spread = 0.5 + 0.5 * Math.sin(12.711 * x + 2.71 * z)
      const side = spread > 0.58 ? 1 : 0
      const w = height * (side ? 0.4 : 0.32) * (0.83 + 0.29 * spread)
      for (let i = 0; i < 3; i++) {
        const a = (i * Math.PI) / 3 + x,
          c = Math.cos(a),
          s = Math.sin(a)
        const j = coords.length / 3
        const h = height * (1 - 0.029 * i)
        for (let m = 0; m < 4; m++) {
          const k = m % 2,
            l = m >> 1,
            u = k * 2 - 1
          coords.push(x + w * u * c, y - 0.18 + l * h, z + w * u * s)
          uv.push((side + 0.003 + 0.994 * (i % 2 ? 1 - k : k)) * 0.5, l)
          const tone = (l ? 1.02 : 0.38) * hue * (0.91 + 0.039 * (tint >> 3))
          colors.push(
            tone * (1 + dry * 0.24),
            tone * (1 - dry * 0.06),
            tone * (0.86 - dry * 0.19),
          )
          normals.push(0.72 * c * u, 0.4 + 0.4 * l, 0.72 * s * u)
        }
        faces.push(j, j + 1, j + 2, j + 2, j + 1, j + 3)
      }
    },
    build() {
      if (!coords.length) return
      const g = new T.BufferGeometry()
      g.setAttribute('position', new T.Float32BufferAttribute(coords, 3))
      g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
      g.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
      g.setAttribute('normal', new T.Float32BufferAttribute(normals, 3))
      g.setIndex(faces)
      const mesh = new T.Mesh(g, material)
      mesh.receiveShadow = true
      group.add(mesh)
    },
  }
}
