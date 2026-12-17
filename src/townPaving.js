import * as T from 'three'
import { Batch } from './geometry'
import { pavement, highwayAsphalt } from './environment'
import { sidewalkFinish } from './surfaces'
import { wet } from './weather'

// Scan texture stays fixed in the district frame. Carry a second, metre-
// scaled tangent frame so saw cuts and gutter wear follow the actual street.
export class StreetSurface extends Batch {
  local = []
  patch(u, v, a, b, width, seed) {
    while (this.local.length < this.p.length) this.local.push(0)
    const frame = (x, y) => [x + seed, y, width]
    const l = frame(u, a),
      r = frame(v, a),
      s = frame(v, b),
      t = frame(u, b)
    this.local.push(...l, ...r, ...s, ...l, ...s, ...t)
  }
  mesh(group, material, cast) {
    while (this.local.length < this.p.length) this.local.push(0)
    const m = super.mesh(group, material, cast)
    if (m)
      m.geometry.setAttribute(
        'blockUV',
        new T.Float32BufferAttribute(this.local, 3),
      )
    this.local = []
    return m
  }
}

function scanned(source, chunk, key) {
  const m = source.clone()
  m.side = T.DoubleSide
  m.onBeforeCompile = (shader) => {
    source.onBeforeCompile(shader)
    shader.uniforms.townRain = wet
    shader.vertexShader =
      'attribute vec3 blockUV; varying vec3 blockCoords;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\n blockCoords=blockUV;',
      )
    shader.fragmentShader =
      'uniform float townRain; varying vec3 blockCoords;\n' +
      shader.fragmentShader.replace(
        '#include <map_fragment>',
        '#include <map_fragment>\n' + chunk,
      )
  }
  m.customProgramCacheKey = () => source.customProgramCacheKey() + key
  return m
}

export const townAsphalt = scanned(
  pavement,
  `
  float side=abs(blockCoords.y), width=blockCoords.z;
  float distanceToCurb=width*.5-side;
  float run=blockCoords.x;
  float lane=side-.25*width;
  float grit=texture2D(map,vMapUv*2.57).r;
  float rough=texture2D(map,vMapUv*.17).r;
  float shoulder=1.-smoothstep(.03,.47,distanceToCurb);
  float wheels=1.-smoothstep(.024,.37,abs(abs(lane)-.82+.18*rough));
  vec2 patchExtent=abs(vec2(blockCoords.y-.28*width,mod(run,61.)-13.2))-vec2(.68,1.54);
  float patchEdge=max(patchExtent.x,patchExtent.y);
  float coverage=smoothstep(.0,4.,width);
  float seam=abs(blockCoords.y+.07*(grit-.12)+.015*sin(run*4.2)+.08*sin(run*.51));
  float blur=max(fwidth(seam),.018);
  float joint=(1.-smoothstep(.009,.016+blur,seam))*(1.-smoothstep(.04,.18,blur));
  diffuseColor.rgb*=.85+clamp(grit*.9+rough*.18,0.,.5);
  diffuseColor.rgb*=1.-coverage*(.23*shoulder+.15*wheels+.48*joint+.24*(1.-smoothstep(-.012,.015,patchEdge)));
  diffuseColor.rgb*=1.-.24*townRain;
`,
  'town-asphalt',
)
townAsphalt.normalMap = highwayAsphalt.normalMap
townAsphalt.normalScale.setScalar(0.24)
townAsphalt.color.setHex(0xb4aca3)
export const sidewalk = scanned(
  sidewalkFinish,
  `
  vec2 metres=vec2(blockCoords.x,blockCoords.y);
  vec2 cell=metres/vec2(1.58,2.24);
  vec2 span=max(fwidth(metres),vec2(.009));
  vec2 cut=abs(fract(cell)-.5)*vec2(1.58,2.24);
  vec2 edges=(1.-smoothstep(vec2(.003),.007+span,cut))*(.013/(span+.008));
  float skew=fract(dot(floor(cell),vec2(.61803,.219)));
  diffuseColor.rgb*=vec3(.83,.77,.68)*(.76+.17*skew)*(1.-max(edges.x,edges.y));
`,
  'town-walk',
)
