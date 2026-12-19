import * as T from 'three'
import { unpack } from './meshkit'
import field from './assets/tide.bin?inline&url'
const dist = unpack(field)
export const tidalMap = new T.DataTexture(dist, 1621, 471, T.RedFormat)
tidalMap.magFilter = tidalMap.minFilter = T.LinearFilter
tidalMap.needsUpdate = true
export function surf(x, z) {
  const u = (x + 19000) / 4,
    v = (z + 3980) / 4,
    i = (u | 0) + 1621 * (v | 0)
  const row = (k) => T.MathUtils.lerp(dist[k], dist[k + 1], u % 1)
  return T.MathUtils.lerp(row(i), row(i + 1621), v % 1) - 127
}
export const coastDrop = (x) =>
  2.08 * T.MathUtils.smoothstep(Math.min(x + 19000, -12520 - x), 0, 330)
export const tideShader = `
 uniform sampler2D tidalMap;
 float coastDrop(float x){
   return 2.08*smoothstep(0.,330.,min(x+19000.,-12520.-x));
 }
 float coastRange(vec2 p){
   vec2 edge=min(p+vec2(19000.,3980.),vec2(-12520.,-2100.)-p);
   return smoothstep(0.,135.,min(edge.x,edge.y));
 }
 float surfDepth(vec2 p,float linearDepth){
   vec2 uv=((p+vec2(19000.,3980.))*.25+.5)/vec2(1621.,471.);
   return mix(linearDepth,texture2D(tidalMap,uv).r*255.-127.,coastRange(p));
 }
`

// Heights of the seabed at the same four-metre survey vertices used for
// the mesh. The surf shader and on-foot motion sample the same triangles.
import { triangle, ramp } from './swell'
const bed = new Uint8Array(dist.length)
for (let j = 0; j < 471; j++)
  for (let i = 0; i < 1621; i++) {
    const x = i * 4 - 19000,
      z = j * 4 - 3980,
      n = i + 1621 * j
    const q = dist[n] - 127 + 0.62 * Math.cos(z * 0.52 + x * 0.45)
    bed[n] = Math.round(255 * ramp(-16, 10, q))
  }
export const beachMap = new T.DataTexture(bed, 1621, 471, T.RedFormat)
beachMap.needsUpdate = true
export function bedAt(x, z) {
  const u = (x + 19000) / 4,
    v = (z + 3980) / 4
  if (u < 0 || v < 0 || u >= 1620 || v >= 470) return -0.11
  const i = Math.floor(u) + 1621 * Math.floor(v)
  return (
    -0.11 -
    ((coastDrop(x) + 1.73) *
      triangle(
        bed[i],
        bed[i + 1],
        bed[i + 1621],
        bed[i + 1622],
        u % 1,
        v % 1,
      )) /
      255
  )
}
export const beachShader = `
 uniform sampler2D beachMap;
 float beachFloor(vec2 p){
   vec2 coord=(p+vec2(19000.,3980.))*.25;
   ivec2 k=ivec2(clamp(floor(coord),vec2(0.),vec2(1619.,469.)));
   vec2 f=fract(coord);
   float a=texelFetch(beachMap,k,0).x;
   float b=texelFetch(beachMap,k+ivec2(1,0),0).x;
   float c=texelFetch(beachMap,k+ivec2(0,1),0).x;
   float d=texelFetch(beachMap,k+ivec2(1,1),0).x;
   float h=f.x+f.y<1.?a+f.x*(b-a)+f.y*(c-a):d+(1.-f.x)*(c-d)+(1.-f.y)*(b-d);
   return -.11-(1.73+coastDrop(p.x))*h;
 }`
