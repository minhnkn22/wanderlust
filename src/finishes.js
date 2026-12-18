import * as T from 'three'
import pack from './builder/finishes.json' with { type: 'json' }
import measured from './data/finishScans.json' with { type: 'json' }
import stuccoTone from './assets/white_stucco.webp?inline'
import stuccoRelief from './assets/white_stucco_nor_gl.webp?inline'
import brickTone from './assets/factory_brick_diff.webp?inline'
import brickRelief from './assets/factory_brick_nor_gl.webp?inline'
import clayTone from './assets/clay_roof_tiles_02_diff.webp?inline'
import clayRelief from './assets/clay_roof_tiles_02_nor_gl.webp?inline'

// Scanned finishes for every mesh that uses the shared building shell.
// Walls and pitched roofs are mapped in metres from their own plane, so a
// rotated parcel keeps level courses. Set detail to 0 for the old flat shell:
// no relief and no extra texture reads.
export const shellDetail = { value: 1 }
if (
  globalThis.location &&
  new URLSearchParams(location.search).get('scans') === 'off'
)
  shellDetail.value = -1
export function scanDetail(on) {
  if (shellDetail.value >= 0) shellDetail.value = on ? 1 : 0
}

const loader = new T.TextureLoader()
function map(url, colour) {
  const t = loader.load(url)
  t.wrapS = t.wrapT = T.RepeatWrapping
  t.anisotropy = 4
  t.colorSpace = colour ? T.SRGBColorSpace : T.NoColorSpace
  return t
}
const { plaster, brick, clay } = pack.surfaces
const scan = (s) => measured.scans[s.scan]
const perMetre = (s) => 1 / (s.repeat ?? scan(s).metres)
const share = (s) => new T.Vector3(...scan(s).mean.map((v) => 1 / v))
const uniforms = {
  stucco: { value: map(stuccoTone, true) },
  stuccoRelief: { value: map(stuccoRelief) },
  brickTone: { value: map(brickTone, true) },
  brickRelief: { value: map(brickRelief) },
  clayTone: { value: map(clayTone, true) },
  clayRelief: { value: map(clayRelief) },
  shellRepeat: {
    value: new T.Vector3(perMetre(plaster), perMetre(brick), perMetre(clay)),
  },
  shellRelief: {
    value: new T.Vector3(plaster.relief, brick.relief, clay.relief),
  },
  brickShare: { value: share(brick) },
  clayShare: { value: share(clay) },
  shellDetail,
}

const header = `
#ifndef SHELL_KIND
#define SHELL_KIND 0.
#endif
uniform sampler2D stucco,stuccoRelief,brickTone,brickRelief,clayTone,clayRelief;
uniform vec3 shellRepeat,shellRelief,brickShare,clayShare;
uniform float shellDetail;
uniform mat3 normalMatrix;
varying vec3 facade,shellFace;
varying vec2 shellUV;
#define SHELL_FLAT shellFlat
`
// Plane frame: E runs level along the face, S up the wall or up the slope.
// Built from the flat vertex normal, so it is exact far from the origin.
const plane = `
vec3 shellE=cross(vec3(0.,1.,0.),shellN);
float shellSteep=length(shellE);
shellE=shellSteep>.02?shellE/shellSteep:vec3(1.,0.,0.);
vec3 shellS=cross(shellN,shellE);
`
// shellFlat keeps the unperturbed normal for glass and room parallax.
const frame =
  `
vec3 shellFlat=normal;
vec3 shellN=normalize(shellFace);
${plane}
float shellCode=floor(SHELL_KIND/8.+.01);
vec3 shellTone=vec3(1.);
bool shellScan=shellDetail>.5&&shellSteep>.02;
if(shellScan&&shellCode<6.5){
  vec2 dx=dFdx(shellUV),dy=dFdy(shellUV);
  vec3 bump;
  if(shellCode<1.5){
    float k=shellRepeat.x;
    bump=textureGrad(stuccoRelief,shellUV*k,dx*k,dy*k).xyz*2.-1.;
    bump.xy*=shellRelief.x*shellSteep;
  }else if(shellCode<2.5){
    float k=shellRepeat.y;
    bump=textureGrad(brickRelief,shellUV*k,dx*k,dy*k).xyz*2.-1.;
    bump.xy*=shellRelief.y;
    shellTone=textureGrad(brickTone,shellUV*k,dx*k,dy*k).rgb*brickShare;
  }else{
    float k=shellRepeat.z;
    bump=textureGrad(clayRelief,shellUV*k,dx*k,dy*k).xyz*2.-1.;
    bump.xy*=shellRelief.z;
    shellTone=textureGrad(clayTone,shellUV*k,dx*k,dy*k).rgb*clayShare;
  }
  vec3 lit=normalMatrix*(shellE*bump.x+shellS*bump.y+shellN*bump.z);
  // Seen from behind, keep the relief and turn the plane to the viewer.
  if(dot(normalMatrix*shellN,normal)<0.)lit=reflect(lit,normalize(normalMatrix*shellN));
  normal=normalize(lit);
}
`
export function finishShell(shader) {
  Object.assign(shader.uniforms, uniforms)
  shader.vertexShader =
    'varying vec3 facade,shellFace;\nvarying vec2 shellUV;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      `#include <begin_vertex>
 facade=position;shellFace=normal;
 vec3 shellN=normalize(normal);
 ${plane}
 shellUV=vec2(dot(position,shellE),dot(position,shellS));`,
    )
  shader.fragmentShader =
    header +
    shader.fragmentShader.replace(
      '#include <normal_fragment_maps>',
      '#include <normal_fragment_maps>\n' + frame,
    )
}
