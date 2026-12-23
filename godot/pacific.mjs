// Offline adapter for Malibu One. Keep the production shader functions in
// charge of phase, swash, reflection and colour, including the pier shadows.
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { deflateSync, inflateSync } from 'node:zlib'
import { coastalSky } from './coastalSky.mjs'
import { coastalDepth, rangeShader } from './coastalDepth.mjs'
import { beachShader, bed, shore, tideShader } from './coast.mjs'
import { along } from '../src/drivePath.js'
import { seaPhase, limitedWave } from '../src/swell.js'
import { marineClimate } from '../src/seaField.js'
import { bakeSurvey } from './foundation/orthophoto.mjs'
import { sourceBytes } from './foundation/sources.mjs'
import regionSources from './regions/malibu.json' with { type: 'json' }
import { terrainRelief } from './terrain.mjs'
import profile from '../src/builder/pacificWater.json' with { type: 'json' }
import region from '../src/builder/bigSur.json' with { type: 'json' }

const out = process.argv[2]
if (!out) throw Error('Usage: node godot/pacific.mjs <fixture directory>')

// Three modules also create DOM textures on import. Read their static GLSL
// verbatim without starting a browser, evaluating JS or modifying the web game.
function section(name, start, end = '`') {
  const src = readFileSync(`src/${name}.js`, 'utf8')
  const first = src.indexOf(start)
  const from = first + start.length
  const to = src.indexOf(end, from)
  if (first < 0 || to < 0 || src.slice(from, to).includes('${'))
    throw Error(`Check Pacific shader boundary in ${name} after ${start}`)
  return src.slice(from, to)
}
function godotShader(src) {
  return src
    .replaceAll('texture2D(', 'texture(')
    .replace(
      /mat2\(([-.\d]+,[-.\d]+),([-.\d]+,[-.\d]+)\)/g,
      'mat2(vec2($1),vec2($2))',
    )
    .replaceAll('1.e-18', '1.0e-18')
}

const atmosphere = `
uniform float cover;
uniform float marine;
uniform float sunAccess;
uniform float oceanTime;
uniform sampler2D ripples : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skyDay : source_color, filter_linear, repeat_enable;
uniform sampler2D skyGold : source_color, filter_linear, repeat_enable;
uniform sampler2D skyMoon : source_color, filter_linear, repeat_enable;
uniform sampler2D skyDusk : source_color, filter_linear, repeat_enable;
${coastalSky(section('panorama', 'uniform sampler2D skyDay,skyGold,skyMoon,skyDusk;'))}
${section('environment', 'uniform sampler2D ripples;')
  .replace('path*visible', 'path*sunAccess*visible')
  .replace(
    'return mix(dark,water,daylight)',
    'water=mix(water,vec3(.43,.53,.61),marine*haze*.68); return mix(dark,water,daylight)',
  )}
uniform vec3 sun;
uniform float day;
uniform float dusk;
`

const sky = godotShader(`
shader_type sky;
render_mode disable_fog;
${atmosphere}
uniform sampler2D storm : source_color, filter_linear, repeat_enable;
uniform sampler2D skyline : filter_linear, repeat_enable;
uniform float ridgeRow;
uniform bool fullRelief = false;
void sky() {
   vec3 d = EYEDIR;
   vec3 c;
   float dist = distance(d, sun);
   float altitude = 1.0;
   float skyVisibility = sunAccess;
   ${section('coastSky', 'const skyRadiance = `', 'gl_FragColor=')}
   // Warm forward scattering in sea air and a cool bank looking away.
   float seaAir=exp(-max(lift,0.)*10.)*smoothstep(-.002,.008,lift);
   float lowSun=day*(1.-smoothstep(.07,.35,sun.y))*(1.-cover);
   c=mix(c,vec3(.57,.68,.76),marine*seaAir*.59);
   c+=vec3(.49,.121,.029)*forward*lowSun*seaAir;
   // A higher, slower band catches the last light above the shaded coast.
   float veil=textureLod(storm,vec2(uv.x-.09+oceanTime*.00019,.19+.47*max(lift,0.)),0.).g;
   float fibers=smoothstep(.11,.46,veil)*(1.-smoothstep(.36,.93,lift))*smoothstep(.012,.16,lift);
   c=mix(c,c*vec3(.76,.72,.85)+vec3(.23,.079,.043)*(.4+forward),
         fibers*lowSun*(1.-glow)*.55);
   c+=vec3(.63,.16,.032)*exp(-dist*14.)*lowSun*skyVisibility;
   float mist = cover * .32;
   float seconds = oceanTime;
   vec3 bank=${section('weather', 'vec3 bank=', 'vec3 skyOnly=c;')}
   // Keep all four bands in reflection and ambient probes. In direct views
   // only the outer silhouette lies beyond the relief mesh (weather.js).
   if (!AT_CUBEMAP_PASS) {
      // Keep the night skyline readable against the marine layer.
      c += vec3(.013,.025,.046)*(1.-day)*(1.-cover)*exp(-max(lift,0.)*3.)
           *smoothstep(.0,.008,lift);
   }
   vec4 peaks = textureLod(skyline, vec2(.5+atan(d.x,d.z)/TAU, ridgeRow), 0.).rgba * .408;
   float warm = dusk*smoothstep(-.112,.042,sun.y);
   for (int i=3; i>=0; i--) {
      if (fullRelief && !AT_CUBEMAP_PASS && i < 3) break;
      float mask = smoothstep(0.,.005,peaks[i]) * (1.-smoothstep(peaks[i]-.001,peaks[i]+.0017,lift));
      vec3 rock = mix(vec3(.134,.20,.269), vec3(.26,.147,.123),warm);
      vec3 haze = mix(vec3(.26,.413,.59),vec3(.63,.39,.31),warm);
      vec3 tint = mix(rock, haze, .24+.19*float(i));
      tint = mix(tint,vec3(.265,.34,.398), cover*.79);
      c = mix(c,tint*(.048+.952*day),mask*smoothstep(-.007,.0,lift));
   }
   if (!AT_CUBEMAP_PASS) {
      // Match the clear sky just above the sea without retinting surf,
      // daylight fill, clouds in rain or the bright solar core.
      float rimGain = day*(1.-cover)*(1.-forward)*smoothstep(-.001,.005,lift)
                      *(1.-smoothstep(.12,.4,lift));
      c *= mix(vec3(1.),mix(vec3(.76,.79,.86),vec3(.84,.79,.75),warm),rimGain);
   }
   COLOR = c;
}
`)

const water = godotShader(`
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
${atmosphere}
uniform sampler2D bottom : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tidalMap : filter_linear, repeat_disable;
uniform sampler2D beachMap : filter_nearest, repeat_disable;
uniform vec4 seaState;
uniform vec3 origin;
uniform float time;
uniform float seaWind;
uniform vec3 coastGain;
const float fineWater = 1.;
// No inland districts or alternate shelf sources in this survey.
const vec4 shore = vec4(0.,0.,0.,1.);
const vec4 wader = vec4(0.);
float beachWeight(vec2 p) { return 0.; }
${tideShader(section('tide', 'uniform sampler2D tidalMap;'))}
${beachShader(section('tide', 'uniform sampler2D beachMap;'))}
${seaPhase}
${limitedWave}
${section('breakers', 'const swashShader = `')}

float shoreline(vec2 p, float unused) {
   // At the edges of the finite survey continue the last measured distance.
   return textureLod(tidalMap, ((p+vec2(19000.,3980.))*.25+.5)/vec2(1621.,471.), 0.).r*255.-127.;
}
varying vec3 w;
varying vec3 waterLocal;
varying float crestHeight;
void vertex() {
   // 0.5 m near cells. Gradually relax sampling outside the breaker zone.
   vec2 edge = max(vec2(0.), abs(VERTEX.xz)-30.);
   VERTEX.xz += sign(VERTEX.xz)*.00016*edge*edge*edge*edge;
   w = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz + origin;
   float q = shoreline(w.xz,0.);
   crestHeight = smoothstep(-10.,-4.,q)*safeSurge(w.y, waveHeight(w.xz,q,time,seaWind));
   // Beyond the wash a trough takes less than half of the water's depth.
   // The surveyed bed is shallower there than the waves were drawn for, and
   // they would lay it bare in patches.
   float trough = mix(1.,.45*max(.05,w.y-beachFloor(w.xz)),smoothstep(0.,4.,q));
   if (crestHeight < 0.) crestHeight = -trough*(1.-exp(crestHeight/trough));
   VERTEX.y += crestHeight;
   w.y += crestHeight;
   waterLocal = VERTEX;
}
void fragment() {
   vec3 cameraPosition = CAMERA_POSITION_WORLD + origin;
   if (shoreline(w.xz,0.) < -10.) discard;
   ${section(
     'breakers',
     'uniform float day,dusk,time,seaWind;\n void main(){',
     '// Project the reflected hull',
   ).replace('float direct=pow(', 'float direct=sunAccess*pow(')}
   vec2 pier=${section('breakers', 'vec2 pier=', 'gl_FragColor=')}
   float bankWeight=marine*smoothstep(36.,340.,viewDist)*(1.-haze);
   col=mix(col,distanceWater,bankWeight*.72);
   ALBEDO = col*mix(coastGain,vec3(1.),haze);
}
`)

for (const shader of [sky, water]) {
  for (const term of [
    'path*sunAccess*visible',
    'marine*haze',
    'vec3 domeSample(',
  ])
    if (!shader.includes(term))
      throw Error('Missing Pacific lighting adapter: ' + term)
}
if (!water.includes('float direct=sunAccess*pow('))
  throw Error('Missing directional water glint')

function field(name, size) {
  const bytes = inflateSync(readFileSync('src/assets/' + name + '.bin'))
  if (bytes.length !== size) throw Error('Unexpected dimensions for ' + name)
  return bytes
}
const horizon = field('horizon', 1536 * 71 * 4)

const climate = marineClimate(profile)
const survey = Array.from({ length: 71 }, (_, i) => 13700 + i * 100)
const path = survey.map((s) => along(s))
const stations = path.map(({ x }, i) => [x, ...climate(survey[i], [])])
if (stations.some(([x], i) => i && x >= stations[i - 1][0]))
  throw Error('Malibu shoreline is no longer monotone in X')

const chunks = [Buffer.from('PAC1')]
function append(bytes) {
  const size = Buffer.alloc(4)
  size.writeUInt32LE(bytes.length)
  chunks.push(size, bytes)
}
append(Buffer.from(JSON.stringify({ latitude: region.tie[1], stations })))
append(Buffer.from(sky))
append(Buffer.from(water))
append(shore)
append(bed)
append(horizon)
// PAC1 texture slots must stay in their established order.
for (const key of ['skyDay', 'skyGold', 'skyMoon', 'skyDusk', 'storm'])
  append(sourceBytes(regionSources.sky[key], key, 'src/assets'))
for (const image of ['spindrift', 'damp_beach_sand'])
  append(readFileSync(`src/assets/${image}.webp`))

append(Buffer.from(godotShader(rangeShader(section))))
for (const array of coastalDepth(path)) {
  const bytes = Buffer.from(array.buffer)
  const size = Buffer.alloc(4)
  size.writeUInt32LE(bytes.length)
  chunks.push(size)
  append(deflateSync(bytes))
}

const pack = Buffer.concat(chunks)
mkdirSync(out, { recursive: true })
writeFileSync(join(out, 'pacific.bin'), pack)
console.log('Pacific compiled', pack.length, 'bytes')

// The standalone ocean needs only PAC1. In a full project bake the ground
// template alongside the apron. Both materials read the same tide and damp
// textures at runtime. Split swash into colour and coverage for native light.
const project = process.argv[3]
if (project) {
  const block = (name, start, end) => start + section(name, start, end)
  const swash = section('breakers', 'const swashShader = `')
    .replace(
      'vec3 swashEdge(sampler2D sand,vec3 base,',
      'vec4 swashEdge(sampler2D sand,',
    )
    .replace('return mix(wash,base,', 'return vec4(wash,1.-')
  bakeSurvey(regionSources.terrain, 'src/assets', out)
  const mapping = readFileSync(
    'godot/foundation/orthophoto.gdshaderinc',
    'utf8',
  )
  const parts = {
    ORTHOPHOTO: mapping.replace(
      '// PHOTO_RESPONSE',
      block('environment', 'vec3 photo=', 'hills=mix(hills,photo'),
    ),
    TERRAIN: terrainRelief(section),
    WAVES: [
      tideShader(section('tide', 'uniform sampler2D tidalMap;')),
      seaPhase,
      limitedWave,
      swash,
    ].join('\n'),
    STRAND:
      block('terrainRelief', 'vec3 variation=', 'vec3 gravel=') +
      block('environment', 'vec2 sandUV=', 'float edge=abs(district.x)'),
    BACKWASH: block(
      'environment',
      'float beachBand=',
      'if(terrainClass.x>.001)',
    ).replaceAll('damp', 'dampGap'),
    REFLECTION: block(
      'environment',
      'vec2 ripple=beachBand',
      'outgoingLight=mix(outgoingLight,bank',
    ),
    MOONLIGHT: block('breakers', 'vec3 night=col', 'night+=').replace(
      '=col',
      '=wash.rgb',
    ),
  }
  let ground = readFileSync('godot/malibu/ground.gdshader', 'utf8')
  for (const [name, code] of Object.entries(parts)) {
    if (!ground.includes('// ' + name))
      throw Error('Missing ground section ' + name)
    ground = ground.replace('// ' + name, godotShader(code))
  }
  for (const file of ['tracks.gdshaderinc', 'relief.gdshaderinc'])
    copyFileSync(join('godot/malibu', file), join(project, file))
  writeFileSync(join(project, 'ground.gdshader'), ground)
  for (const scan of [
    'coast_sand_02_n',
    'coast_sand_04_diff',
    'coast_sand_04_nor_gl',
    'grass_path_3',
  ])
    copyFileSync(`src/assets/${scan}.webp`, join(out, scan + '.webp.bin'))
}
