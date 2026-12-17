import * as T from 'three'
import studio from './assets/kiara_interior.webp?inline'
import lounge from './assets/lythwood_lounge.webp?inline'
import balcony from './assets/illovo_beach_balcony.webp?inline'
import { nighttime, shoreSun } from './environment'
import { roomShader, paneVertex, paneFragment } from './windowStudy.js'
function sky(src) {
  const t = new T.TextureLoader().load(src)
  t.colorSpace = T.SRGBColorSpace
  t.wrapS = T.RepeatWrapping
  return t
}
const outside = sky(balcony)
const windowSetup = `
uniform sampler2D surroundings;
vec2 sphereUv(vec3 dir){
 return vec2(atan(dir.x,dir.z)*.159155+.5,asin(clamp(dir.y,-1.,1.))*.31831+.5);
}
`
function glass(shader, interior = '') {
  shader.uniforms.night = nighttime
  shader.uniforms.surroundings = { value: outside }
  shader.fragmentShader =
    'uniform float night;\n' + windowSetup + interior + shader.fragmentShader
}
export function tint(shader) {
  glass(shader)
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <opaque_fragment>',
    `
 vec3 ray=inverseTransformDirection(reflect(-normalize(vViewPosition),normal),viewMatrix);
 vec3 coast=texture2D(surroundings,sphereUv(ray)).rgb;
 float edge=(1.-smoothstep(.06,.37,abs(ray.y)));
 outgoingLight=mix(outgoingLight,outgoingLight*.61+coast*.156,(1.-night)*edge);
 #include <opaque_fragment>
 `,
  )
}
const rooms = [sky(studio), sky(lounge)]
// Both architectural glazing paths share the same three textures.
function furnish(shader) {
  shader.uniforms.roomA = { value: rooms[0] }
  shader.uniforms.roomB = { value: rooms[1] }
  shader.uniforms.windowSun = { value: shoreSun }
}
export function furnishBays(shader) {
  furnish(shader)
  shader.uniforms.surroundings = { value: outside }
  shader.fragmentShader =
    '#define BAY_ROOMS\n' + windowSetup + roomShader + shader.fragmentShader
}
export const panes = new T.MeshStandardMaterial({
  color: 0x384b5a,
  roughness: 0.153,
  metalness: 0.77,
  side: T.DoubleSide,
  vertexColors: true,
})
panes.onBeforeCompile = (shader) => {
  glass(shader, roomShader)
  furnish(shader)
  shader.vertexShader =
    'varying vec2 paneCoord;flat out float paneVariant;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\n' + paneVertex,
    )
  shader.fragmentShader =
    'varying vec2 paneCoord;flat in float paneVariant;\n' +
    shader.fragmentShader.replace('#include <opaque_fragment>', paneFragment)
}
