import * as T from 'three'
import { Batch } from './geometry'
import { wet } from './weather'
import cedardiff from './assets/japanese_cedar_planks_diff.webp?inline'
import cedararm from './assets/japanese_cedar_planks_arm.webp?inline'
import cedarnor_gl from './assets/japanese_cedar_planks_nor_gl.webp?inline'
import stonediff from './assets/stacked_stone_wall_diff.webp?inline'
import stonearm from './assets/stacked_stone_wall_arm.webp?inline'
import stonenor_gl from './assets/stacked_stone_wall_nor_gl.webp?inline'
import coraldiff from './assets/coral_stone_wall_diff.webp?inline'
import coralarm from './assets/coral_stone_wall_arm.webp?inline'
import coralnor_gl from './assets/coral_stone_wall_nor_gl.webp?inline'
import cementdiff from './assets/brushed_concrete_diff.webp?inline'
import cementarm from './assets/brushed_concrete_arm.webp?inline'
import cementnor_gl from './assets/brushed_concrete_nor_gl.webp?inline'

const loader = new T.TextureLoader()
function surface(image, detail, packed, scale, exposure) {
  const [map, normalMap, arm] = [image, detail, packed].map((url) => {
    const t = loader.load(url)
    t.wrapS = t.wrapT = T.RepeatWrapping
    t.anisotropy = 4
    return t
  })
  map.colorSpace = T.SRGBColorSpace
  const mat = new T.MeshStandardMaterial({
    map,
    normalMap,
    aoMap: arm,
    roughnessMap: arm,
    vertexColors: true,
    color: new T.Color().setScalar(exposure),
    normalScale: new T.Vector2(scale, scale),
  })
  mat.onBeforeCompile = (s) => {
    s.uniforms.coastWet = wet
    s.fragmentShader =
      'uniform float coastWet;\n' +
      s.fragmentShader.replace(
        '#include <roughnessmap_fragment>',
        `
    #include <roughnessmap_fragment>
    float soak=coastWet*(.31+.65*abs(inverseTransformDirection(normalize(vNormal),viewMatrix).y));
    roughnessFactor=mix(roughnessFactor,.29,soak);
    diffuseColor.rgb*=1.-.38*soak;
   `,
      )
  }
  return mat
}
const finish = {
  cedar: surface(cedardiff, cedarnor_gl, cedararm, 0.63, 1.15),
  stone: surface(stonediff, stonenor_gl, stonearm, 0.88, 1.9),
  coral: surface(coraldiff, coralnor_gl, coralarm, 0.91, 1.34),
  concrete: surface(cementdiff, cementnor_gl, cementarm, 0.57, 2.67),
}

export const sidewalkFinish = finish.concrete

// Face-local projection keeps the mortar level even on rotated parcels.
// The natural grain runs vertically on the scan. Rotate it for horizontal boards.
class SurfaceBatch extends Batch {
  uv = []
  constructor(key, size) {
    super()
    this.key = key
    this.size = size
  }
  box(x, y, z, w, h, d, color = 0xffffff, a = 0) {
    const first = this.p.length
    super.box(x, y, z, w, h, d, color, a)
    const c = Math.cos(a),
      s = Math.sin(a)
    for (let i = first; i < this.p.length; i += 3) {
      const side = Math.floor((i - first) / 36)
      const dx = this.p[i] - x,
        dz = this.p[i + 2] - z
      const u = dx * c - dz * s,
        v = dx * s + dz * c
      const along = side === 1 ? v : u,
        across = side === 2 ? v : this.p[i + 1]
      const ox = (x * 0.19) % 1,
        oy = (z * 0.23) % 1
      if (this.key === 'cedar' && h < Math.max(w, d))
        this.uv.push(across / this.size + oy, along / this.size + ox)
      else this.uv.push(along / this.size + ox, across / this.size + oy)
    }
  }
  // Conform both ends of each slab to the tangent of the road. Sloped
  // entrance wings meet their neighbours at the same height on both sides.
  slab(along, s, offset, width, left, right, tone, depth = 1.982) {
    const first = this.p.length
    this.box(offset, 0, 0, width, 0.224, depth, tone)
    const near = along(s - depth * 0.5),
      far = along(s + depth * 0.5)
    for (let i = first; i < this.p.length; i += 3) {
      const back = this.p[i + 2] > 0,
        p = back ? near : far
      const x = this.p[i]
      this.p[i] = p.x + Math.cos(p.angle) * x
      this.p[i + 1] += (back ? left : right) - 0.112
      this.p[i + 2] = p.z - Math.sin(p.angle) * x
    }
  }
  flush(parent) {
    if (!this.p.length) return
    const m = this.mesh(parent, finish[this.key], this.key !== 'concrete')
    m.geometry.setAttribute('uv', new T.Float32BufferAttribute(this.uv, 2))
    m.name = 'Malibu · ' + this.key
    this.uv = []
  }
}
export function surfaces() {
  const cedar = new SurfaceBatch('cedar', 1.66),
    stone = new SurfaceBatch('stone', 2.44),
    coral = new SurfaceBatch('coral', 2.18),
    concrete = new SurfaceBatch('concrete', 2.5)
  return {
    cedar,
    stone,
    coral,
    concrete,
    build(parent) {
      for (const m of [cedar, stone, coral, concrete]) m.flush(parent)
    },
  }
}
