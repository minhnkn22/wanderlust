import * as T from 'three'
import leather from './assets/leather_white.webp?inline'
import grain from './assets/leather_white_n.webp?inline'
import veneer from './assets/olive_veneer.webp?inline'
import pores from './assets/olive_veneer_n.webp?inline'
import hide from './assets/fabric_leather_01.webp?inline'
import creases from './assets/fabric_leather_01_n.webp?inline'

const loader = new T.TextureLoader()
function tile(src, u, v, color = false) {
  const t = loader.load(src)
  if (color) t.colorSpace = T.SRGBColorSpace
  t.wrapS = t.wrapT = T.RepeatWrapping
  t.repeat.set(u, v)
  t.anisotropy = 8
  return t
}
const materials = {
  ash: [tile(veneer, 1.55, 0.18, true), tile(pores, 1.55, 0.18), 0.42],
  nappa: [tile(leather, 1, 1, true), tile(grain, 1, 1), 0.24],
  grip: [tile(hide, 3, 0.37, true), tile(creases, 3, 0.37), 0.26],
  dash: [tile(leather, 2, 1, true), tile(grain, 2, 1), 0.31],
}
export function finish(m, name) {
  const [color, normal, strength] = materials[name]
  m.map = color
  m.normalMap = normal
  m.normalScale.setScalar(strength)
  // Retain relief and variations in the hide, and allow different seat dyes.
  if (name !== 'ash') {
    m.onBeforeCompile = (shader) => {
      shader.fragmentShader = shader.fragmentShader.replace(
        '#include <map_fragment>',
        `
    vec3 hide=texture2D(map,vMapUv).rgb;
    float mottling=clamp(dot(hide,vec3(.25,.65,.1))*${name === 'grip' ? '8.65' : '3.44'},.4,1.43);
    diffuseColor.rgb*=mottling;
    `,
      )
    }
    m.customProgramCacheKey = () => name
  }
  return m
}
// Curved laminated windscreen. A clear central sightline with a gradient
// sun band, frit at the bonded edge and a grazing-angle dash reflection.
export function windshield(parent) {
  const g = new T.PlaneGeometry(1, 1, 40, 14)
  const v = g.attributes.position,
    uv = g.attributes.uv
  for (let i = 0; i < v.count; i++) {
    const t = uv.getY(i),
      x = uv.getX(i) * 2 - 1
    v.setXYZ(
      i,
      x * (0.919 - 0.095 * t),
      1.024 + 0.661 * t,
      -1.322 + 0.842 * t - 0.052 * Math.sin(Math.PI * t) - 0.074 * (1 - x * x),
    )
  }
  g.computeVertexNormals()
  // The light pass installs the optical shader with the shared driver pose.
  const glass = new T.MeshBasicMaterial({
    transparent: true,
    depthWrite: false,
  })
  glass.userData.cabinPane = 'front'
  const mesh = new T.Mesh(g, glass)
  mesh.renderOrder = 4
  parent.add(mesh)
}
