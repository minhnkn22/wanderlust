// Baked trees (art/trees/bake.mjs): a simplified trunk, foliage cluster
// cards lit through a baked normal atlas, and a two-plate stand-in for the
// distance and for Light graphics. Species and sizes come from
// src/builder/trees.js; nothing here knows a place or a species by name.
import * as T from 'three'
import { kit } from './meshkit'
import { scatterLeaves } from './leafLight'
import { seconds, seaWind } from './weather'
import {
  NEAR_TREES,
  nearTrees,
  treeBlock,
  treeSize,
  treeSpecies,
} from './builder/trees.js'

// Vite rewrites each glob call in place, so both must stay literal. Node's
// geometry checks import this module through the grove without Vite, where
// import.meta.env is absent; they never draw a baked tree.
const bins = import.meta.env
  ? import.meta.glob('./assets/trees/*.bin', {
      query: '?inline&url',
      import: 'default',
      eager: true,
    })
  : {}
const images = import.meta.env
  ? import.meta.glob('./assets/trees/*.webp', {
      query: '?inline',
      import: 'default',
      eager: true,
    })
  : {}

// 1 draws card models near the camera. 0 (Light graphics, or the adaptive
// setting's economy state) keeps trees already built on their stand-ins and
// plants plates in places built from then on. -1, `?trees=off`, forces the
// stand-ins everywhere. `?trees=plates` restores the old atlas plates for
// before-and-after captures.
const query =
  globalThis.location && new URLSearchParams(location.search).get('trees')
const detail = { value: query === 'off' ? -1 : 1 }
export function treeDetail(on) {
  if (detail.value >= 0) detail.value = on ? 1 : 0
}
// Asked when a grove is built: plant baked trees, or the plates they replace?
// Light graphics at build time plants plates, at no cost over the old scene.
export const bakedTrees = () => query !== 'plates' && detail.value !== 0

const loader = new T.TextureLoader()
function image(model, suffix, colour) {
  const t = loader.load(images['./assets/trees/' + model + suffix + '.webp'])
  t.colorSpace = colour ? T.SRGBColorSpace : T.NoColorSpace
  t.anisotropy = 4
  return t
}

// Local wind: the model's own height sets how far a point may move.
function sway(shader, height) {
  shader.uniforms.elapsed = seconds
  shader.uniforms.gale = seaWind
  shader.vertexShader =
    'uniform float elapsed,gale;\nattribute vec3 puff;\nvarying vec3 vPuff;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      `
    #include <begin_vertex>
    vec3 puffNormal=puff;
    #ifdef USE_INSTANCING
      float phase=dot(instanceMatrix[3].xz,vec2(.24,.39));
      puffNormal=mat3(instanceMatrix)*puff;
    #else
      float phase=0.;
    #endif
    vPuff=normalMatrix*puffNormal;
    vPuff*=inversesqrt(max(dot(vPuff,vPuff),1e-6))*step(.25,dot(puff,puff));
    float lift=clamp(position.y/${height.toFixed(2)},0.,1.);
    float gust=sin(elapsed*1.36+phase+position.x*.21+position.z*.17);
    float flutter=sin(elapsed*3.3+phase+position.x*1.3+position.y*.9);
    transformed.xz+=lift*lift*(1.+gale*2.4)*${(height * 0.011).toFixed(3)}*
      vec2(gust+.3*flutter,.6*gust-.25*flutter);
  `,
    )
  shader.fragmentShader = 'varying vec3 vPuff;\n' + shader.fragmentShader
}

const models = new Map()
function model(id) {
  if (models.has(id)) return models.get(id)
  const s = treeSpecies(id),
    name = s.model,
    b = s.baked
  const parts = kit(bins['./assets/trees/' + name + '.bin'])
  const centre = new T.Vector3(...b.crown.centre),
    radii = new T.Vector3(...b.crown.radii)
  // A rounded crown normal, the same on both faces of a card, keeps the
  // canopy lit as one mass. The baked normal then breaks it into clusters.
  // Trunk vertices come first in the mesh and keep their own normals.
  for (const [key, skip] of [
    ['near', b.wood.vertices],
    ['far', 0],
  ]) {
    const g = parts[key],
      p = g.attributes.position,
      puff = new Float32Array(p.count * 3),
      v = new T.Vector3()
    for (let i = skip; i < p.count; i++) {
      v.fromBufferAttribute(p, i).sub(centre).divide(radii)
      v.y = v.y * 0.8 + 0.45
      v.normalize().toArray(puff, i * 3)
    }
    g.setAttribute('puff', new T.BufferAttribute(puff, 3))
  }
  const cards = new T.MeshLambertMaterial({
    map: image(name, '', true),
    normalMap: image(name, '_n', false),
    side: T.DoubleSide,
    alphaTest: 0.34,
  })
  cards.onBeforeCompile = (shader) => {
    scatterLeaves(shader)
    sway(shader, b.height)
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <map_fragment>',
        `
      // Keep thin leaf coverage from dissolving as the mip level rises.
      float fadeLeaf=smoothstep(18.,90.,length(vViewPosition));
      vec4 leaf=texture2D(map,vMapUv,mix(-1.,-.1,fadeLeaf));
      leaf.a=min(1.,leaf.a*(.82+1.*fadeLeaf));
      diffuseColor*=leaf;
    `,
      )
      .replace(
        '#include <normal_fragment_maps>',
        `
      #include <normal_fragment_maps>
      float leafy=step(.5,dot(vPuff,vPuff));
      normal=normalize(mix(normal,vPuff,.55*leafy));
    `,
      )
  }
  const far = new T.MeshLambertMaterial({
    map: image(name, '_far', true),
    side: T.DoubleSide,
    alphaTest: 0.4,
  })
  far.onBeforeCompile = (shader) => {
    scatterLeaves(shader)
    sway(shader, b.height)
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <normal_fragment_begin>',
      `
      #include <normal_fragment_begin>
      normal=normalize(vPuff);
    `,
    )
  }
  const m = { s, parts, cards, far }
  models.set(id, m)
  return m
}

// One field per block and species. Every tree has a stand-in instance in
// one far mesh. The trees nearest the camera are redrawn as card models in a
// second mesh and their stand-ins collapsed, so cost follows the camera:
// two draws per block in view, and card triangles only for trees close by.
const eye = new T.Vector3(),
  hidden = new T.Matrix4().makeScale(0, 0, 0)
class TreeField extends T.Object3D {
  constructor(trees, far, near, range) {
    super()
    // The renderer calls update(camera) on LOD objects before their children.
    this.isLOD = true
    this.autoUpdate = true
    Object.assign(this, { trees, far, near, range, shown: [], at: null })
    this.add(far, near)
  }
  update(camera) {
    const on = detail.value > 0
    this.worldToLocal(eye.setFromMatrixPosition(camera.matrixWorld))
    if (this.at && this.on === on && Math.hypot(eye.x - this.at.x, eye.z - this.at.z) < 2)
      return
    this.at = { x: eye.x, z: eye.z }
    this.on = on
    const next = on ? nearTrees(this.trees, eye.x, eye.z, this.range, this.shown) : []
    for (const i of this.shown) this.far.setMatrixAt(i, this.trees[i].matrix)
    next.forEach((i, n) => {
      this.far.setMatrixAt(i, hidden)
      this.near.setMatrixAt(n, this.trees[i].matrix)
      this.near.setColorAt(n, this.trees[i].colour)
    })
    if (next.length || this.shown.length) {
      this.far.instanceMatrix.needsUpdate = true
      this.near.instanceMatrix.needsUpdate = true
      this.near.instanceColor.needsUpdate = true
    }
    this.near.count = next.length
    this.near.visible = next.length > 0
    this.shown = next
  }
}

export function specimens(group) {
  const blocks = new Map(),
    dummy = new T.Object3D(),
    lift = new T.Color()
  function at(id, x, y, z, h, yaw = 0, tone = 1) {
    const size = treeSize(id, h)
    if (!size) throw Error('Unknown tree species ' + id)
    const key = id + '/' + treeBlock(x, z)
    if (!blocks.has(key)) blocks.set(key, [id, []])
    blocks.get(key)[1].push({ x, y, z, size, yaw, tone })
    return size
  }
  function build() {
    for (const [id, list] of blocks.values()) {
      const { s, parts, cards, far } = model(id)
      const stand = new T.InstancedMesh(parts.far, far, list.length)
      list.forEach((t, n) => {
        dummy.position.set(t.x, t.y, t.z)
        dummy.rotation.set(0, t.yaw, 0)
        dummy.scale.setScalar(t.size.scale)
        dummy.updateMatrix()
        t.matrix = dummy.matrix.clone()
        t.colour = new T.Color().setScalar(t.tone * s.tone)
        stand.setMatrixAt(n, t.matrix)
        // The stand-in has no baked normals to catch the sun; lift it to match.
        stand.setColorAt(n, lift.copy(t.colour).multiplyScalar(1.22))
      })
      const near = new T.InstancedMesh(
        parts.near,
        cards,
        Math.min(list.length, NEAR_TREES),
      )
      near.setColorAt(0, list[0].colour)
      // Card models are always beside the camera; their bounds change as
      // the selection does, so they skip the frustum test.
      near.frustumCulled = false
      near.visible = false
      near.count = 0
      stand.castShadow = stand.receiveShadow = true
      near.castShadow = near.receiveShadow = true
      const field = new TreeField(list, stand, near, s.near)
      field.name = 'Trees ' + id
      group.add(field)
    }
    blocks.clear()
  }
  return { at, build }
}
