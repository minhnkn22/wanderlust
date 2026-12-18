import { standShape, foot } from './habitatShape'
import { offshoot } from './canopyRecipe'
import { scatterLeaves } from './leafLight'
import { leafTint } from './leafTint'
import * as T from 'three'
import { seconds, seaWind } from './weather'
import atlas from './assets/chaparral.webp?inline'
import { bakedTrees, specimens } from './treeCards'
import { treeSpecies } from './builder/trees.js'

const map = new T.TextureLoader().load(atlas)
map.colorSpace = T.SRGBColorSpace
map.anisotropy = 4
export const brush = new T.MeshLambertMaterial({
  map,
  vertexColors: true,
  side: T.DoubleSide,
  alphaTest: 0.245,
})
brush.onBeforeCompile = (s) => {
  scatterLeaves(s)
  s.uniforms.elapsed = seconds
  s.uniforms.gale = seaWind
  s.vertexShader =
    'uniform float elapsed,gale;\n' +
    s.vertexShader.replace(
      '#include <begin_vertex>',
      `
    #include <begin_vertex>
    float height=fract(uv.y*2.);
    float gust=sin(elapsed*1.36+position.x*.24+position.z*.39);
    float flicker=sin(elapsed*3.7+position.x*1.14+position.z*.66);
    float tip=height*height*(1.+gale*2.61);
    transformed.x+=tip*(.055*gust+.021*sin(elapsed*3.48+position.z));
    transformed.z+=tip*(.037*gust+.011*flicker);
    // A second, slower gust moves the grass plate in broad, coherent waves.
    float stems=step(.667,uv.x)*(1.-step(.5,uv.y));
    float bend=sin(elapsed*.87-position.x*.12-position.z*.054);
    transformed.xz+=stems*tip*vec2(.073,.026)*bend;
    transformed.y-=stems*tip*.018*bend*bend;
  `,
    )
  // Use the rounded canopy normal on both sides. Otherwise one half
  // of every crossing reads as a very dark vertical strip.
  s.vertexShader = s.vertexShader.replace(
    '#include <defaultnormal_vertex>',
    `
    #include <defaultnormal_vertex>
    transformedNormal=normalMatrix*normal;
  `,
  )
  s.fragmentShader = s.fragmentShader
    .replace(
      '#include <map_fragment>',
      `
    // A small cluster of foliage catches more light than the interior.
    // Avoid amplifying distant cutouts to bright speckled silhouettes.
    float fadeLeaf=smoothstep(30.,149.,length(vViewPosition));
    vec4 leaf=texture2D(map,vMapUv,mix(-.51,.14,fadeLeaf));
    leaf.a=min(1.,leaf.a*(1.+.24*fadeLeaf));
    diffuseColor*=leaf;
  `,
    )
    .replace(
      '#include <normal_fragment_begin>',
      `
    #include <normal_fragment_begin>
    normal=normalize(vNormal);
  `,
    )
}
// Cover disappears gradually before the 160 m terrain cell is culled.
// Keep field crowns and verges separate from the main skyline trees.
const shortRange = brush.clone()
shortRange.onBeforeCompile = (shader) => {
  brush.onBeforeCompile(shader)
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <alphatest_fragment>',
    `
    diffuseColor.a*=1.-smoothstep(95.,139.,length(vViewPosition));
    #include <alphatest_fragment>
  `,
  )
}
const aspect = [0.944, 1.229, 1.253, 0.639, 1.289, 2.151]
export function grove(group, r, near = false, ground) {
  const positions = [],
    uv = [],
    color = [],
    normals = [],
    indices = []
  let trees
  function layer(x, y, z, h, width, type, offset, warmth, tint, hue) {
    const tree = type < 4
    const dry = (3 - (tint & 7)) * 0.25
    const exposure = 0.91 + 0.044 * (tint >> 3)
    const count = h < 1 ? 2 : 3
    const fan = type === 4
    const rows = tree && h > 3.6 && !near ? 2 : 1
    const lean = (warmth - 0.5) * h * (ground && fan ? 0.58 : 0.16)
    for (let j = 0; j < count; j++) {
      const a = offset + (j * Math.PI) / count
      const c = Math.cos(a),
        s = Math.sin(a),
        flip = j % 2
      const ht = h * (1 - (tree ? 0.042 : 0.092) * j)
      const spread = width * (1.04 - 0.063 * j)
      const exposed = (1.04 - 0.059 * j) * hue * exposure
      for (let m = 0; m <= rows; m++) {
        const b = positions.length / 3
        const v = m / rows
        const wind = lean * v
        // The two halves of a canopy change heading above the crotch. Vary
        // the sides' pitch and normals so sunlight rolls across the crown.
        const twist = rows === 2 && m === 1 ? 0.19 * (1 - 2 * flip) : 0
        const ao =
          (tree ? 0.37 + 1.22 * Math.sqrt(v) : 0.46 + 1.21 * v) * exposed
        for (let side = 0; side < 2; side++) {
          const sign = side * 2 - 1
          const u = flip ? 1 - side : side
          const along = (u - foot[type]) * (flip ? -2 : 2) * spread
          const away = along * twist
          positions.push(
            x + c * along - s * away + wind,
            y + ht * v,
            z + s * along + c * away + 0.31 * wind,
          )
          uv.push(
            ((type % 3) + 0.008 + 0.984 * u) / 3,
            (1 - Math.floor(type / 3) + 0.008 + 0.984 * v) / 2,
          )
          const patch = 1 + 0.121 * sign * (warmth - 0.5)
          const val = ao * patch
          color.push(
            val * (0.84 + 0.32 * warmth + (type === 5 ? 0.54 : 0.23) * dry),
            val * ((fan ? 1.28 : 1.02) - 0.085 * dry),
            val * (1.03 - 0.28 * warmth - 0.19 * dry),
          )
          const slope = tree ? 0.887 - 0.33 * v : 0.69
          normals.push(slope * c * sign, 0.38 + 0.56 * v, slope * s * sign)
        }
        if (m) indices.push(b - 2, b - 1, b, b - 1, b + 1, b)
      }
    }
  }
  function at(x, y, z, h, hue = 1, type = h < 3.6 ? 4 : Math.floor(r() * 4)) {
    const angle = r() * Math.PI,
      scale = 0.43 + 0.17 * r(),
      warmth = r()
    // A species id places a baked tree. The three draws above are spent
    // either way, so neighbouring plants keep their shapes.
    if (typeof type === 'string') {
      const species = treeSpecies(type)
      if (!species) throw Error('Unknown tree species ' + type)
      if (bakedTrees()) {
        // Groves under one parent share a batch, so a district's street
        // trees cost one stand-in draw however many groves planted them.
        trees ??= group.userData.treeBatch ??= specimens(group)
        trees.at(type, x, y, z, h, angle * 2, hue * (0.92 + 0.16 * warmth))
        return
      }
      type = species.plate
    }
    const tint = leafTint(x, z)
    if (ground && type === 5 && h > 2.23) type = 4
    const w = h * aspect[type] * scale
    // Break the 5 m survey rhythm. Retain the surveyed root for steep
    // transitions, and limit the number of additional ground probes.
    if (ground && type === 4 && warmth > 0.69) {
      const dx = 0.98 * Math.cos(angle * 2),
        dz = 0.98 * Math.sin(angle * 2)
      const height = ground(x + dx, z + dz)
      if (height > 0.4 && Math.abs(height - y) < 1.24) {
        x += dx
        z += dz
        y = height - 0.22 * h
      }
    }
    layer(x, y, z, h, w, type, angle, warmth, tint, hue)
    if (type === 4) {
      const extra = offshoot(x, y, z, h, warmth, ground)
      if (extra) {
        const [u, b, v, k] = extra
        layer(
          u,
          b,
          v,
          k,
          0.81 * k,
          4,
          angle + 2.47,
          1 - warmth,
          tint,
          hue * 0.86,
        )
      }
    }
  }
  function build() {
    trees?.build()
    if (!positions.length) return
    const g = new T.BufferGeometry()
    for (const [name, a, n] of [
      ['position', positions, 3],
      ['uv', uv, 2],
      ['color', color, 3],
      ['normal', normals, 3],
    ])
      g.setAttribute(name, new T.Float32BufferAttribute(a, n))
    g.setIndex(indices)
    const mesh = new T.Mesh(g, near ? shortRange : brush)
    mesh.receiveShadow = mesh.castShadow = true
    group.add(mesh)
  }
  const buffers = { positions, uv, color, normals, indices }
  function stand(x, y, z, plant) {
    standShape(buffers, x, y, z, plant)
  }
  return { at, build, stand }
}
