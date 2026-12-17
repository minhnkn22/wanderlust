import * as T from 'three'
import oak from './assets/oak_wood_planks_diff.webp?inline'
import oakN from './assets/oak_wood_planks_nor_gl.webp?inline'
import walnut from './assets/natural_walnut_veneer_diff.webp?inline'
import walnutN from './assets/natural_walnut_veneer_nor_gl.webp?inline'
import concrete from './assets/concrete_floor_02_diff.webp?inline'
import concreteN from './assets/concrete_floor_02_nor_gl.webp?inline'
import jersey from './assets/cotton_jersey_diff.webp?inline'
import jerseyN from './assets/cotton_jersey_nor_gl.webp?inline'
import blue from './assets/denim_fabric_diff.webp?inline'
import blueN from './assets/denim_fabric_nor_gl.webp?inline'
const samples = {
  oak: [oak, oakN],
  walnut: [walnut, walnutN],
  stone: [concrete, concreteN],
  jersey: [jersey, jerseyN],
  blue: [blue, blueN],
}
const tex = new T.TextureLoader(),
  cache = new Map()
export function swatch(type, x = 1, y = x) {
  const key = [type, x, y].join('/')
  if (!cache.has(key)) {
    const [map, normalMap] = samples[type].map((f) => {
      const t = tex.load(f)
      t.wrapS = t.wrapT = T.RepeatWrapping
      t.repeat.set(x, y)
      t.anisotropy = 8
      return t
    })
    map.colorSpace = T.SRGBColorSpace
    cache.set(key, { map, normalMap })
  }
  return cache.get(key)
}
export function milled(type, x, y, color = 0xffffff, roughness = 0.59) {
  return new T.MeshStandardMaterial({
    ...swatch(type, x, y),
    color,
    roughness,
    normalScale: new T.Vector2(0.46, 0.46),
  })
}
