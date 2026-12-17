import * as T from 'three'
import config from '../lab/vehicles/juniper.json'
import raw from './assets/juniper.bin?inline&url'
import { kit } from './meshkit'
import { paint } from './geometry'
import leather from './assets/fabric_leather_02_Diffuse.webp?inline'
import pores from './assets/fabric_leather_02_nor_gl.webp?inline'
import matte from './assets/fabric_leather_02_arm.webp?inline'
import suede from './assets/scuba_suede_Diffuse.webp?inline'
import pile from './assets/scuba_suede_nor_gl.webp?inline'
import nap from './assets/scuba_suede_arm.webp?inline'
export { config }
const loader = new T.TextureLoader()
function repeat(src, n, color = false) {
  const tex = typeof src === 'string' ? loader.load(src) : src
  if (color) tex.colorSpace = T.SRGBColorSpace
  tex.wrapS = tex.wrapT = T.RepeatWrapping
  tex.repeat.setScalar(n)
  tex.anisotropy = 8
  return tex
}
function textile(color, maps, n, height, sheen) {
  const m = new T.MeshPhysicalMaterial({
    color,
    side: T.DoubleSide,
    roughness: 0.9,
    sheen,
    sheenColor: 0x89878a,
    sheenRoughness: 0.77,
  })
  m.map = repeat(maps[0], n, true)
  m.normalMap = repeat(maps[1], n)
  m.roughnessMap = repeat(maps[2], n)
  m.normalScale.setScalar(height)
  return m
}
function twill() {
  const tex = paint(128, 128, (c) => {
    for (let i = 0; i < 16; i++)
      for (let j = 0; j < 16; j++) {
        const pass = (i + j) % 4 < 2
        c.save()
        c.translate(8 * i + 4, 8 * j + 4)
        if (pass) c.rotate(Math.PI / 2)
        for (let x = -4; x < 4; x++) {
          const f =
            (pass ? 66 : 34) + (1 - Math.abs(x + 0.5) / 4) * 22 + (x % 2) * 6
          c.fillStyle = 'rgb(' + f + ',' + f + ',' + (f + 2) + ')'
          c.fillRect(x, -4, 1, 8)
        }
        c.restore()
      }
  })
  return new T.MeshPhysicalMaterial({
    map: repeat(tex, 32, true),
    bumpMap: tex,
    bumpScale: 0.00016,
    metalness: 0.39,
    roughness: 0.4,
    clearcoat: 0.56,
    clearcoatRoughness: 0.29,
    side: T.DoubleSide,
  })
}
export function fascia(shell, wheel, fixtures) {
  const { surface } = fixtures
  const parts = kit(raw, 18000)
  const hide = textile(0x373638, [leather, pores, matte], 5, 0.38, 0.09)
  const plush = textile(0x39373a, [suede, pile, nap], 5, 0.24, 0.24)
  // The leather and suede use the same packed roughness/occlusion
  // textures already in memory. Keep weave visible at grazing incidence.
  hide.roughness = 0.73
  hide.aoMap = hide.roughnessMap
  hide.aoMapIntensity = 0.68
  plush.aoMap = plush.roughnessMap
  plush.aoMapIntensity = 0.76
  plush.sheenColor.set(0x817972)
  plush.sheenRoughness = 0.63
  const satin = surface(0xbbb8b0, 0.29, 0.72)
  const guide = new T.MeshBasicMaterial({
    color: config.accent,
    side: T.DoubleSide,
  })
  const surfaces = {
    rim: hide,
    welt: surface(0x514641),
    brow: plush,
    cowl: hide,
    flute: surface(0x090a0e),
    guide,
    bevel: satin,
    blade: satin,
    weave: twill(),
    under: plush,
  }
  const cockpit = new T.Group()
  shell.add(cockpit)
  for (const [name, g] of Object.entries(parts)) {
    const mesh = new T.Mesh(g, surfaces[name])
    mesh.receiveShadow = true
    const parent = name === 'rim' || name === 'welt' ? wheel : cockpit
    parent.add(mesh)
  }
  return cockpit
}
