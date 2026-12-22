import * as T from 'three'
import { Batch, rand } from './geometry'
import { sidewalkFinish } from './surfaces'
import { nighttime, pavement } from './environment'
import { shellDetail } from './finishes.js'
import { wet } from './weather'
import { apronHalfLength, bayX, chargerZ, pumpZ } from './serviceLayout.js'

export const lampX = 9.1,
  pumpLampX = 9.38

// All dimensions are in the station mesh's own frame. Filter narrow markings
// separately from the concrete so the drive-by stays legible at a distance.
const paving = /* glsl */ `
  vec2 p=stationP.xz;
  const float bay=float(${bayX});
  float x=p.x,z=abs(p.y),lane=abs(x-bay);
  vec2 span=max(fwidth(p),vec2(.004));
  float blur=max(span.x,span.y);
  float detail=1.-smoothstep(.04,.18,blur);
  // Vertex colour encodes two independent, site-seeded scan offsets.
  vec2 uv=p*.4+vColor.rg;
  float grain=0., dirt=0., chips=0.;
  if(scanPaving>.5){
    grain=clamp((texture2D(cement,uv).r-.13)*5.,-.37,.38);
    dirt=clamp((texture2D(bitumen,uv*.33).r-.1)*4.,-.21,.26);
    chips=clamp((texture2D(bitumen,uv*2.7).r-.1)*5.,-.3,.4);
  }
  // Cast panels give way to patched blacktop at the road and lot ends.
  float apronEdge=min(x-6.35,9.35-z)+grain*.096;
  float slab=smoothstep(-.036,.036,apronEdge);
  vec2 period=vec2(3.12,3.9);
  vec2 panel=(p-vec2(6.35,1.95))/period;
  vec2 cut=abs(fract(panel+.5)-.5)*period;
  vec2 joint=(1.-smoothstep(vec2(.004),.009+span,cut))*.016/(span+.012);
  float shade=fract(dot(floor(panel),vec2(.364,.523)));
  vec3 concrete=vec3(.268,.246,.213)*(.88+.18*shade+grain+.45*dirt);
  concrete*=1.-.74*max(joint.x,joint.y);
  vec3 asphalt=vec3(.078,.075,.073)*(.86+dirt+chips+grain*.46);
  asphalt=mix(asphalt,vec3(.18,.135,.081)*(1.+grain+dirt),smoothstep(-.5,.44,z+chips-${apronHalfLength}));
  vec3 base=mix(asphalt,concrete,slab);
  // Paired tyre polish diverges towards the road at the ends of the lane.
  float track=abs(abs(x-bay+.039*grain+.042*pow(max(z-5.,0.),2.))-.81);
  base*=1.-(.33+dirt)*(1.-smoothstep(.04,.35,track+chips*.14));
  // Irregular drips near the motor and beneath the hose ends.
  vec2 spot=(p-vec2(bay,-1.47))*vec2(2.9,2.);
  vec2 nozzle=(vec2(x,z)-vec2(10.17,${pumpZ}))*vec2(3.5,1.6);
  float oil=min(length(spot),length(nozzle))+1.9*dirt+grain+chips;
  base*=.53+.47*smoothstep(.07,1.16,oil);
  // Broken white corners flank the actual parallel parking target. A narrow
  // diagonal buffer runs beside each island, clear of the central walk.
  vec2 d=abs(vec2(lane-1.38,z-${chargerZ}));
  float border=min(max(d.x,z-${chargerZ}-.03),max(d.y,lane-1.4));
  float white=(1.-smoothstep(.031,.061+blur*.25,border))*smoothstep(.65,1.04,lane);
  float band=abs(x-9.97);
  float diagonal=abs(fract((x+z)*1.6)-.5);
  float stripe=max(smoothstep(.29,.32,band),1.-smoothstep(.076,.109+blur,diagonal));
  float amber=stripe*(1.-smoothstep(.35,.37,band))*smoothstep(2.08,2.16,z)*(1.-smoothstep(7.35,7.45,z));
  float worn=detail*clamp(.69+chips*1.7+grain*1.4+dirt,.04,.96);
  base=mix(base,vec3(.83,.78,.64),white*worn);
  base=mix(base,vec3(.91,.51,.067),amber*worn);
  // Darkening at the feet of the cast plinths and the storefront.
  float stand=max(abs(x-11.)-.41,abs(z-${chargerZ})-.59);
  float island=max(abs(x-11.25)-.85,abs(z-${pumpZ})-1.825);
  float wall=max(14.63-x,max(p.y-7.,-13.95-p.y));
  float edge=min(min(stand,island),wall);
  base*=.42+.58*smoothstep(-.01,.36,edge+.073*dirt);
  base*=1.-.32*rain;
  diffuseColor.rgb=base;
`

// The shop already has a moving point light. Bake the fixed downlight
// footprints into the two opaque batches instead of adding lights per stop.
const spill = /* glsl */ `
  vec2 at=vec2(stationP.x,abs(stationP.z));
  vec2 lamp=(at-vec2(${pumpLampX},${pumpZ}))*vec2(.43,.32);
  vec2 entry=(at-vec2(13.6,0.))*vec2(.59,.48);
  vec2 centre=(at-vec2(${lampX},0.))*vec2(.48,.39);
  vec3 pool=vec3(1.,.88,.71)*(.57*exp(-dot(lamp,lamp))+.23*exp(-dot(centre,centre)));
  pool+=vec3(1.,.57,.235)*.91*exp(-dot(entry,entry));
  outgoingLight+=diffuseColor.rgb*pool*stationNight*(1.-smoothstep(2.1,4.1,stationP.y));
`

function finish(ground) {
  const m = new T.MeshLambertMaterial({
    vertexColors: true,
    side: T.DoubleSide,
  })
  m.customProgramCacheKey = () => (ground ? 'service-apron' : 'service-shell')
  m.onBeforeCompile = (s) => {
    s.uniforms.stationNight = nighttime
    if (ground)
      Object.assign(s.uniforms, {
        cement: { value: sidewalkFinish.map },
        bitumen: { value: pavement.map },
        scanPaving: shellDetail,
        rain: wet,
      })
    const local = 'varying vec3 stationP;\n'
    s.vertexShader =
      local +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\n stationP=position;',
      )
    s.fragmentShader =
      local +
      'uniform float stationNight;\n' +
      (ground
        ? 'uniform sampler2D cement,bitumen; uniform float scanPaving,rain;\n'
        : '') +
      s.fragmentShader
        .replace(
          '#include <color_fragment>',
          '#include <color_fragment>\n' + (ground ? paving : ''),
        )
        .replace(
          '#include <opaque_fragment>',
          spill + '\n#include <opaque_fragment>',
        )
  }
  return m
}
export const stationFinish = finish(false)
const apronFinish = finish(true)

export function apron(shop, seed) {
  const slab = new Batch(),
    random = rand(seed)
  const phase = new T.Color(random(), random(), 0)
  slab.box(11, -0.071, 0, 11.4, 0.15, 2 * apronHalfLength, phase)
  // Feather the two exposed asphalt ends into the existing dirt pad.
  for (const side of [-1, 1]) {
    const a = side * apronHalfLength,
      b = a + side * 0.78
    slab.quad(
      [5.3, 0.004, a],
      [16.7, 0.004, a],
      [16.7, -0.13, b],
      [5.3, -0.13, b],
      phase,
    )
  }
  slab.mesh(shop, apronFinish, false)
}
