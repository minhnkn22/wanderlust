import { cliff } from './cliffRoute.js'
import { bay } from './bayRoute.js'
import { foamGrid } from './cliffBreak.js'
import { strandSurface, shoreFor } from './strandWalk.js'
import { maxShoreSpans } from './builder/strand.js'
import * as T from 'three'
import { surveyGrid } from './mileGround'
import { parks } from './reserves'
import { shoreBytes } from './parkGround'
import { marineClimate, coastStep, fieldWidth, strandField } from './seaField'
import pacific from './builder/pacificWater.json'

const climate = marineClimate(pacific)
const sample = (x, z) => {
  const site = strandSurface(x, z)
  if (site?.weight > 0.5) return site.water > 0 ? 8 : 0
  return (
    surveyGrid.cover(x, z) || (surveyGrid.ground(x, z) == null ? undefined : 0)
  )
}
function texture(data, w, h, format = T.RedFormat) {
  const map = new T.DataTexture(data, w, h, format)
  map.magFilter = map.minFilter = T.LinearFilter
  map.needsUpdate = true
  return map
}

export function coastalOptics(material) {
  const field = strandField(),
    map = texture(field.data, fieldWidth, fieldWidth, T.RGFormat)
  const medium = new Float32Array(4)
  const tile = new T.Vector4(),
    reserve = new T.Vector4()
  const details = new Map()
  const beachFrame = new T.Vector4()
  const beachSpan = new T.Vector4(0, 0, 0, -1)
  const beachLines = Array.from(
    { length: maxShoreSpans },
    () => new T.Vector4(),
  )
  let active
  const coasts = [cliff, bay],
    coastalGrids = new Map()
  Object.assign(material.uniforms, {
    seaState: { value: medium },
    beachFrame: { value: beachFrame },
    beachSpan: { value: beachSpan },
    beachLines: { value: beachLines },
    shelfMap: { value: map },
    shelfFrame: { value: tile },
    coveMap: { value: map },
    coveFrame: { value: reserve },
    fineWater: { value: 1 },
  })
  return (p, s, economy) => {
    climate(s, medium)
    const b = s < 0 ? undefined : shoreFor(p.x, p.z, 320)
    if (b !== active) {
      active = b
      beachSpan.w = -1
      if (b) {
        const {
          frame,
          site: {
            beach: { line = [] },
          },
        } = b
        beachFrame.set(
          frame.x,
          frame.z,
          Math.cos(frame.angle),
          Math.sin(frame.angle),
        )
        beachSpan.set(b.left, b.right, b.water, Math.max(0, line.length - 1))
        for (let i = 1; i < line.length; i++)
          beachLines[i - 1].set(...line[i - 1], ...line[i])
      }
    }
    material.uniforms.fineWater.value = economy ? 0 : 1
    if (s < 0 || economy) {
      tile.set(0, 0, 0, 0)
      reserve.set(0, 0, 0, 0)
      return
    }
    if (field.update(p.x, p.z, sample)) map.needsUpdate = true
    tile.set(field.x, field.z, 1 / coastStep, fieldWidth)
    // A surveyed bluff and a reserve share the same signed-distance shader.
    // Bake only on the first visit and keep the larger shelf map offshore.
    for (const site of coasts) {
      if (Math.abs(s - site.s) >= 2200) continue
      let coastalGrid = coastalGrids.get(site)
      if (!coastalGrid) {
        const g = foamGrid(site)
        coastalGrid = { ...g, map: texture(g.data, g.nx, g.nz) }
        coastalGrids.set(site, coastalGrid)
      }
      const { lo, step, nx, nz, map: breakers } = coastalGrid
      if (
        p.x > lo[0] &&
        p.z > lo[1] &&
        p.x < lo[0] + step * nx &&
        p.z < lo[1] + step * nz
      ) {
        material.uniforms.coveMap.value = breakers
        reserve.set(...lo, 1 / step, 1)
        return
      }
    }
    // Existing signed-distance surveys resolve small stacks and winding bays.
    // Only resample the local tile once. Each texel stores 0.5 m at the waterline.
    let r,
      nearest = 340
    for (const q of parks) {
      const d = Math.max(
        q.lo[0] - p.x,
        q.lo[1] - p.z,
        p.x - q.lo[0] - q.step * q.nx,
        p.z - q.lo[1] - q.step * q.nz,
      )
      if (d < nearest) {
        r = q
        nearest = d
      }
    }
    if (!r) {
      reserve.set(0, 0, 0, 0)
      return
    }
    if (!details.has(r)) {
      const grid = shoreBytes(r)
      details.set(r, texture(grid, r.nx, r.nz))
    }
    material.uniforms.coveMap.value = details.get(r)
    reserve.set(r.lo[0], r.lo[1], 1 / r.step, 1)
  }
}

export const oceanShader = `
uniform sampler2D shelfMap,coveMap;
uniform vec4 shelfFrame,coveFrame,seaState;
uniform float fineWater;
uniform vec4 beachFrame,beachSpan,beachLines[${maxShoreSpans}];
vec2 beachMeters(vec2 p) {
  vec2 d=p-beachFrame.xy;
  return vec2(dot(d,vec2(beachFrame.z,-beachFrame.w)),dot(d,beachFrame.wz));
}
float beachWeight(vec2 p){
  if(beachSpan.w<0.) return 0.;
  vec2 v=beachMeters(p);
  return smoothstep(-65.,-7.,min(v.x-beachSpan.x,beachSpan.y-v.x))*(1.-smoothstep(220.,330.,abs(v.y-beachSpan.z)));
}
float shoreline(vec2 p,float linearDepth) {
  float q=linearDepth;
  if(shelfFrame.w>0.) {
    vec2 uv=((p-shelfFrame.xy)*shelfFrame.z+.5)/shelfFrame.w;
    vec2 shelf=texture2D(shelfMap,uv).rg;
    float cell=shelf.r*255./max(.001,shelf.g);
    // Avoid interpolating across missing data. Only mix back to the
    // tangent beyond the visible surf or while leaving the surveyed area.
    float edge=max(abs(uv.x-.5),abs(uv.y-.5));
    float confidence=(1.-smoothstep(.36,.49,edge))*smoothstep(0.,1.,shelf.g);
    q=mix(q,cell-128.,confidence);
    if(coveFrame.w>0.) {
      vec2 at=(p-coveFrame.xy)*coveFrame.z;
      vec2 sz=vec2(textureSize(coveMap,0));
      vec2 margin=min(at,sz-1.-at)/coveFrame.z;
      float detail=texture2D(coveMap,(at+.5)/sz).r*255.;
      q=mix(q,(detail-128.)*.5,smoothstep(4.,96.,min(margin.x,margin.y)));
    }
  }
  float blend=beachWeight(p);
  if(blend>0.) {
    vec2 v=beachMeters(p);
    float water=beachSpan.z;
    for(int i=0;i<${maxShoreSpans};i++){
      if(float(i)>=beachSpan.w)break;
      vec4 seg=beachLines[i];
      water=mix(seg.y,seg.w,clamp((v.x-seg.x)/(seg.z-seg.x),0.,1.));
      if(v.x<=seg.z)break;
    }
    q=mix(q,v.y-water,blend);
  }
  return surfDepth(p,q);
}
`
