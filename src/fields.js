import * as T from 'three'
import cropSource from './assets/cropland.bin?inline&url'
import { unpack } from './meshkit'
import { grove } from './chaparral'
import { rand } from './geometry'
import { leafTint } from './leafTint'
import { plots, farming } from './cropRows'
import { bedTexture } from './cropArt'
import { cropBeds } from './cropBeds'
import belts from './builder/coastFarms.json'

export const cropland = JSON.parse(new TextDecoder().decode(unpack(cropSource)))
const data = plots(cropland)
const recipe = farming(belts)
for (const p of data.profiles) p.plan = recipe(p)

const stems = new T.MeshLambertMaterial({
  side: T.DoubleSide,
  vertexColors: true,
  alphaTest: 0.37,
})

stems.onBeforeCompile = (shader) => {
  shader.vertexShader = shader.vertexShader.replace(
    '#include <project_vertex>',
    `
    vec3 loc=(modelMatrix*vec4(transformed,1.)).xyz;
    transformed.y-=2.7*smoothstep(152.,213.,distance(loc.xz,cameraPosition.xz));
    #include <project_vertex>
  `,
  )
}

function cultivate(group, i, j, ground, safe) {
  const X = i * data.size,
    Z = j * data.size
  let random
  const crowns = grove(group, () => random(), true)
  const { positions, indices, uv, tints } = cropBeds(
    data,
    i,
    j,
    ground,
    safe,
    (x, y, z, tint, seed) => {
      random = rand(seed)
      crowns.at(x, y, z, 3.7 + random() * 1.2, tint, 2)
    },
  )
  crowns.build()
  if (!indices.length) return
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(positions, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(tints, 3))
  g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  g.setIndex(indices)
  g.computeVertexNormals()
  if (!stems.map) stems.map = bedTexture()
  const mesh = new T.Mesh(g, stems)
  mesh.position.set(X, 0, Z)
  mesh.receiveShadow = true
  group.add(mesh)
}

// Scatter loose patches on live terrain triangles. The ground contact mask
// follows road cuts and park overlays. Each cluster shares the local light.
function natural(group, i, j, height, cover, safe, r) {
  const X = i * data.size,
    Z = j * data.size
  const crowns = grove(group, r, true)
  for (let n = 0; n < 65; n++) {
    const x = X + 7 + r() * (data.size - 14),
      z = Z + 7 + r() * (data.size - 14)
    const code = cover(x, z)
    if (![0, 1, 2, 3, 10].includes(code) || !safe(x, z)) continue
    const shade = leafTint(x, z)
    const moisture = (shade & 7) / 7
    const thicket = code === 1 || code === 2 || code === 10 || moisture > 0.67
    const count = thicket ? 4 : 2
    for (let k = 0; k < count; k++) {
      const a = r() * Math.PI * 2,
        reach = k === 0 ? 0 : 1 + r() * 4.4
      const u = x + reach * Math.cos(a),
        v = z + reach * Math.sin(a),
        y = height(u, v)
      if (y < 0.38) continue
      const tall = k === 0 && thicket
      const h = tall ? 1.34 + r() * 2.34 : 0.52 + r() * 0.66
      crowns.at(u, y - 0.17 * h, v, h, 0.76 + r() * 0.41, tall ? 4 : 5)
    }
  }
  crowns.build()
}

// Called only while the cell is resident. Lazy construction keeps costs off
// the distant horizon. Economy retains nearby crops and the source aerial.
export function fieldLayer(group, i, j, tile, n, weights, cover, clear) {
  const key = i + ':' + j
  const crops = !!data.cells[key]
  const x0 = i * data.size,
    z0 = j * data.size
  const safe = (x, z) => {
    const k =
      Math.round((n * (x - x0)) / data.size) * (n + 1) +
      Math.round((n * (z - z0)) / data.size)
    return Math.abs(weights[k * 2]) > 22 && clear(x, z)
  }
  let plot, swath
  group.userData.updateFields = (x, z, economy) => {
    const d = Math.hypot(x - x0 - 80, z - z0 - 80)
    const close = d < (economy ? 264 : 350)
    if (close && crops && !plot) {
      plot = new T.Group()
      cultivate(plot, i, j, tile.height, safe)
      if (plot.children.length) group.add(plot)
    }
    if (plot) plot.visible = close
    const detail = !economy && d < 264
    if (detail && !swath) {
      swath = new T.Group()
      natural(
        swath,
        i,
        j,
        tile.height,
        cover,
        safe,
        rand(i * 2017 + j * 4993 + 491),
      )
      if (swath.children.length) group.add(swath)
    }
    if (swath) swath.visible = detail
  }
}
