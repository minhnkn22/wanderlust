import chapter from './builder/malibu.json' with { type: 'json' }
import registry from '../lab/registry.json' with { type: 'json' }
// Distances in metres. q increases offshore, advancing phase moves the
// wave towards land. Keep phase independent of the driver's yaw.
export const clamp01 = (x) => Math.max(0, Math.min(1, x))
const ease = (t) => t * t * (3 - 2 * t)
export const ramp = (lo, hi, x) => ease(clamp01((x - lo) / (hi - lo)))
export function swellAt(x, z, q, t, wind = 0) {
  const u = 0.963 * x - 0.27 * z
  const a =
    0.985 * t +
    q * 0.344 +
    0.54 * Math.sin(u * 0.073 + 0.27 * t) +
    0.23 * Math.sin(u * 0.194 - 0.39 * t)
  const group =
    0.84 +
    0.13 * Math.sin(0.279 * t + u * 0.023) +
    0.08 * Math.cos(0.19 * t + u * 0.071)
  const h = Math.cos(a)
  const wash =
    (0.255 * h +
      0.082 * Math.sin(2 * a) +
      0.055 * Math.cos(1.7 * t + u * 0.39)) *
    group *
    (1 + 0.48 * wind)
  const sea =
    (0.246 * Math.sin(0.058 * x + 0.227 * z + 1.29 * t) +
      0.132 * Math.sin(0.396 * z - 0.137 * x + 1.57 * t)) *
    (1 + 0.56 * wind)
  const face =
    (0.405 * h + 0.178 * (2 * h * h - 1) + 0.083 * Math.sin(2 * a)) *
    group *
    (1 + 0.47 * wind)
  const w = ramp(-0.2, 7, q),
    k = ramp(5, 37, q)
  return {
    phase: a,
    group,
    height: ((1 - w) * wash + w * face) * (1 - k) + k * sea,
  }
}
export const seaPhase = `
float surgePhase(vec2 p,float q,float t){
 float u=dot(p,vec2(.963,-.27));
 return .985*t+q*.344+.54*sin(u*.073+.27*t)+.23*sin(u*.194-.39*t);
}
float swellSet(vec2 p,float t){
 float u=dot(p,vec2(.963,-.27));
 return .84+.13*sin(.279*t+u*.023)+.08*cos(.19*t+u*.071);
}
float waveHeight(vec2 p,float q,float t,float wind){
 float a=surgePhase(p,q,t);
 float h=cos(a);
 float g=swellSet(p,t);
 float u=dot(p,vec2(.963,-.27));
 float wash=(.255*h+.082*sin(2.*a)+.055*cos(1.7*t+u*.39))*g*(1.+.48*wind);
 float sea=(.246*sin(dot(p,vec2(.058,.227))+1.29*t)+.132*sin(p.y*.396-p.x*.137+1.57*t))*(1.+.56*wind);
 float face=(.405*h+.178*(2.*h*h-1.)+.083*sin(2.*a))*g*(1.+.47*wind);
 return mix(mix(wash,face,smoothstep(-.2,7.,q)),sea,smoothstep(5.,37.,q));
}`
// Interpolate the same diagonal as the indexed beach, including when
// the player or a shoe mark crosses a four-metre cell boundary.
export function triangle(a, b, c, d, u, v) {
  return u + v < 1
    ? a + u * (b - a) + v * (c - a)
    : d + (1 - u) * (c - d) + (1 - v) * (b - d)
}
export function surfMix(x, z, time, wind, distance) {
  const t = time - distance / 343
  const phase = swellAt(x, z, 9, t, wind)
  const crash = ramp(0.03, 0.99, Math.cos(phase.phase - 0.25)) * phase.group
  const foam = swellAt(x, z, -1, t, wind)
  const fizz = ramp(-0.65, 0.91, Math.cos(foam.phase - 0.54))
  const shore = 1 - ramp(5, 100, distance)
  return { crash, fizz, shore }
}

const gates = registry
  .filter((site) => site.access != null)
  .map((site) => site.start + site.access - 3)
  .concat(
    chapter.stops
      .filter((q) => q.activity === 'beach')
      .map((q) => q.station - 3),
  )
export const gateAt = (s) => gates.includes(s)
export const beachReach = (s) =>
  chapter.beaches.some(([a, b]) => s >= a && s <= b)
export function throughGate(s, r) {
  return gates.some((access) => s >= access + r && s <= access + 6 - r)
}

// The highway is at y=0, flat verge at -0.11 and the unsurveyed sea at
// -0.32. Keep *all* vertices below dry ground, including on the outside
// of bends where the local shoreline tangent no longer follows the road.
// A convex interpolation between any three such vertices is also safe.
export const waterCeiling = -0.19
export function safeSurge(level, surge) {
  const room = Math.max(0, waterCeiling - level)
  return Math.min(room, surge * Math.min(1, room / maxSurge))
}
// Triangle inequality on the three harmonics, including group amplification
// and maximum wind. Keep a margin when changing the analytic wave profile.
export const maxSurge = 1.06
export const limitedWave = `
 float safeSurge(float level,float surge){
    float room=max(0.,${waterCeiling}-level);
    return min(room, surge*min(1.,room/${maxSurge}));
 }`
