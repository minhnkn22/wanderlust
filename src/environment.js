import { terrainShade } from './valleyLight'
import { terrainBase, terrainTone, terrainNormals } from './terrainRelief'
import shellA from './assets/coast_sand_04_diff.webp?inline'
import shellN from './assets/coast_sand_04_nor_gl.webp?inline'
import basaltURL from './assets/asphalt_07_Diffuse.webp?inline'
import grainURL from './assets/asphalt_07_nor_gl.webp?inline'
import { maintenance } from './highway'
import { roadSurface } from './roadSurface'
import { solarLight, followSun } from './sunlight'
import { lampPattern } from './illumination'
import { skyCapture } from './panorama'
import { breakers, swashShader } from './breakers'
import { coastalOptics } from './ocean'
import { seconds, seaWind } from './weather'
import { seaPhase, limitedWave } from './swell'
import { tidalMap, tideShader } from './tide'
import aerialRoute from './assets/coastal.webp?inline'
import ridgeURL from './assets/highland.webp?inline'
import aerialURL from './assets/pch.webp?inline'
import sandURL from './assets/coast_sand_02.webp?inline'
import dampURL from './assets/damp_beach_sand.webp?inline'
import vergeURL from './assets/gravel_road.webp?inline'
import patchURL from './assets/asphalt_06.webp?inline'
import wornURL from './assets/worn_asphalt.webp?inline'
import { finishShell } from './finishes.js'
import roadNURL from './assets/worn_asphalt_n.webp?inline'
import sandNURL from './assets/coast_sand_02_n.webp?inline'
import { forecast, wet, cover } from './weather'
import * as T from 'three'
import { skyRadiance } from './coastSky'
import { sunPosition, ridgeLight } from './dayArc'
import road from './assets/asphalt.webp?inline'
import rock from './assets/aerial_rocks_02.webp?inline'
import soil from './assets/grass_path_3.webp?inline'
import scrub from './assets/rocky_terrain_02.webp?inline'

const loader = new T.TextureLoader()
function texture(src, repeat = 1) {
  const map = loader.load(src)
  map.colorSpace = T.SRGBColorSpace
  map.wrapS = map.wrapT = T.RepeatWrapping
  map.anisotropy = 4
  map.repeat.setScalar(repeat)
  return map
}
const surveyTex = texture(aerialRoute)
surveyTex.minFilter = T.LinearFilter
surveyTex.generateMipmaps = false
const highlandTex = texture(ridgeURL)
highlandTex.minFilter = T.LinearFilter
highlandTex.generateMipmaps = false
const aerialTex = texture(aerialURL),
  sandTex = texture(sandURL),
  dampTex = texture(dampURL),
  vergeTex = texture(vergeURL),
  patchTex = texture(patchURL),
  wornTex = texture(wornURL),
  roadNTex = texture(roadNURL),
  shellFine = texture(shellN),
  shellTone = texture(shellA),
  sandNTex = texture(sandNURL)
shellFine.colorSpace =
  roadNTex.colorSpace =
  sandNTex.colorSpace =
    T.NoColorSpace
const earth = texture(soil),
  stone = texture(rock),
  grass = texture(scrub)
export const pavement = new T.MeshStandardMaterial({
  map: texture(road, 0.135),
  side: T.DoubleSide,
  color: 0xc3c6d0,
  roughness: 0.81,
})
export const shoreSun = new T.Vector3()
export const landscape = new T.MeshLambertMaterial({ side: T.DoubleSide })
landscape.onBeforeCompile = (shader) => {
  Object.assign(shader.uniforms, {
    shoreSun: { value: shoreSun },
    shoreClock: seconds,
    shoreCloud: cover,
    shoreWind: seaWind,
    tidalMap: { value: tidalMap },
    landRain: wet,
    groundTex: { value: earth },
    aerial: { value: aerialTex },
    highland: { value: highlandTex },
    surveyTex: { value: surveyTex },
    shellTone: { value: shellTone },
    shellFine: { value: shellFine },
    beach: { value: sandTex },
    damp: { value: dampTex },
    verge: { value: vergeTex },
    beachN: { value: sandNTex },
    stoneTex: { value: stone },
    brushTex: { value: grass },
  })
  shader.vertexShader =
    'attribute vec4 skySlope; attribute vec2 localAtlas; attribute vec4 mapping; varying vec4 terrainClass,valley; attribute vec3 park; varying vec3 coastal,eyeOffset; attribute vec2 region; varying vec2 aerialUV,ridgeUV,district; varying vec3 terrainP;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\n valley=skySlope;terrainClass=mapping;coastal=park;terrainP=position+vec3(modelMatrix[3].x,0.,modelMatrix[3].z);eyeOffset=terrainP-cameraPosition; district=region;aerialUV=uv;ridgeUV=localAtlas;',
    )
  shader.fragmentShader =
    tideShader +
    limitedWave +
    seaPhase +
    swashShader +
    'uniform vec3 shoreSun; uniform float shoreClock,shoreCloud,shoreWind,landRain;\n' +
    'uniform sampler2D surveyTex; varying vec4 terrainClass,valley; varying vec3 coastal,eyeOffset; uniform sampler2D shellTone,shellFine,groundTex,stoneTex,brushTex,aerial,beach,damp,verge,beachN,highland; varying vec2 aerialUV,ridgeUV,district; varying vec3 terrainP;\n' +
    shader.fragmentShader.replace(
      '#include <color_fragment>',
      `
  ${terrainBase}
  vec2 coords=(terrainP.xz+vec2(19000.,3980.))/vec2(6480.,1880.);
  vec3 survey=texture2D(aerial,vec2(coords.x,1.-coords.y)).rgb;
  vec3 hills=mountain*(.66+2.3*variation);
  vec3 photo=pow(survey,vec3(1.17))*vec3(.92,.98,.99)*(.39+1.87*sage+2.25*granite);
  hills=mix(hills,photo,district.y*smoothstep(18.,72.,district.x)*(.27+.67*smoothstep(54.,164.,d)));
  vec3 dust=texture2D(verge,fineXZ*116.).rgb*vec3(.92,1.45,1.8);
  hills*=mix(vec3(1.),mix(vec3(.92,.86,.76),vec3(.54,.68,.57),brushShade),district.y);
  vec3 shoulder=mix(dust,gravel,smoothstep(.04,.28,variation.r)*.82);
  vec3 land=mix(shoulder,hills,max(smoothstep(.09,2.4,terrainP.y),smoothstep(21.,42.,district.x)));
  vec2 sandUV=fineXZ*122.;
  vec2 sandNormal=texture2D(beachN,sandUV).rg;
  float ridges=sandNormal.y;
  vec3 dry=texture2D(beach,sandUV).rgb*vec3(2.13,2.22,2.42);
  vec3 tide=texture2D(damp,fineXZ*75.).rgb*vec3(1.99,2.34,2.57);
  vec3 strand=mix(tide,dry,smoothstep(-.33,-.095,terrainP.y+variation.r*.12))*(.65+ridges*.69);
  // Wind-scoured dry ripples in metre coordinates. Fade with distance to
  // keep subpixel crests from sparkling as the driver goes past.
  float fine=(1.-smoothstep(6.,26.,d))*smoothstep(16.,22.,-district.x)*smoothstep(-.42,-.12,terrainP.y);
  float wave=6.2831853*dot(fineXZ,vec2(3757.,1555.))+sin(dot(fineXZ,vec2(163.,81.))*6.2831853)*1.65+variation.r*17.;
  fine*=1.-smoothstep(.76,2.91,fwidth(wave));
  float grainR=texture2D(beach,fineXZ*671.).g;
  strand*=1.+fine*(.063*sin(wave)+.025*sin(2.*wave+.67)+.48*(grainR-.26));
  // Sand fines collect in pockets on the leeward side of the beach.
  vec2 sc=mat2(107.,75.,-75.,107.)*fineXZ;
  vec3 grit=texture2D(shellTone,sc).rgb;
  vec2 relief=texture2D(shellFine,sc).rg-.5;
  float bed=(1.-smoothstep(14.,52.,d))*smoothstep(.08,.41,variation.g+grainR*.48);
  strand*=mix(vec3(1.),clamp(vec3(.56)+grit*vec3(4.2,6.2,8.2)+vec3(dot(relief,vec2(-.98,.76))),vec3(.24),vec3(1.81)),.73*bed);
  float edge=abs(district.x)+gravel.r*2.6+variation.r*3.6;
  land=mix(land,strand,smoothstep(9.,17.,-district.x+variation.r*5.));
  land=mix(land,hills, smoothstep(3.,36.,-terrainP.y));
  land*=mix(.47,1.,smoothstep(6.,8.7,edge));
  float beachBand=max(district.y,0.)*smoothstep(13.,24.,-district.x);
  float level=-.32-coastDrop(terrainP.x);
  float surface=terrainP.y-level;
  float wetShore=0.;
  float waterFilm=0.;
  float washDepth=-1.,washPhase=0.;
  if(beachBand>.001 && surface<1.1 && terrainP.y<-.19){
    // terrainP.y is the actual interpolated bed. Compare it to the sea
    // vertex equation here and a second ago, so only backwash lingers.
    float q=surfDepth(terrainP.xz,-16.);
    float reach=beachBand*smoothstep(-9.,-4.,q);
    float now=safeSurge(level,waveHeight(terrainP.xz,q,shoreClock,shoreWind));
    float prior=safeSurge(level,waveHeight(terrainP.xz,q,shoreClock-1.15,shoreWind));
    washDepth=now-surface;
    washPhase=surgePhase(terrainP.xz,q,shoreClock);
    float grain=.12*(ridges-.5)+.14*(variation.g-.15)+.1*relief.x;
    float gap=surface+grain-now;
    float damp=surface+grain-max(now,prior);
    wetShore=reach*(1.-smoothstep(.18,.89,damp));
    waterFilm=reach*max(1.-smoothstep(.005,.15,gap),.78*(1.-smoothstep(.01,.2,damp)));
    land*=mix(vec3(1.),vec3(.36,.34,.32),wetShore);
  }
  if(terrainClass.x>.001){
    vec3 tone=texture2D(surveyTex,aerialUV).rgb;
    vec3 mineral=mix(granite,sage,smoothstep(.49,.94,grade));
    vec3 field=(tone*1.22+vec3(.015,.014,.01))*(.61+mineral*1.51+variation*1.78);
    // Furrows on mapped cropland, fading into the ortho at distance.
    float row=dot(terrainP.xz,vec2(.71,.704));
    float till=cos(3.2*row)*.06+cos(6.4*row)*.03;
    field*=1.+terrainClass.y*till*(1.-smoothstep(70.,155.,d));
    vec3 detail=mix(mineral*1.23,field,.59+.34*smoothstep(40.,130.,d));
    land=mix(land,detail,terrainClass.x*smoothstep(11.,27.,edge));
  }
  if(district.y<0.){
    float woods=clamp(-district.y-1.,0.,1.);
    vec3 cut=mix(granite*1.23, sage*vec3(1.23,1.14,.92),smoothstep(.51,.93,grade));
    cut*=mix(vec3(.85,.84,.77),vec3(.28,.42,.34),woods)*(.72+1.95*variation);
    vec3 tint=texture2D(highland,ridgeUV).rgb;
    vec3 coverColor=(tint*1.23+vec3(.019,.021,.011))*(.55+1.54*granite+1.98*variation);
    cut=mix(cut,coverColor,.22+.62*smoothstep(11.,67.,abs(district.x)));
    vec3 bluff=mix(shoulder*.73,cut,smoothstep(5.,13.,edge));
    land=mix(land,bluff,min(1.,-district.y));
  }
  if(coastal.z>0.){
 float beachDist=coastal.x+variation.r*5.-1.5;
 float wash=smoothstep(.5,8.,beachDist);
 vec3 sand=mix(dry,tide,.27)*(.76+.49*ridges)*mix(vec3(.46,.48,.52),vec3(1.24,1.10,.95),wash);
 vec3 stone=granite*vec3(1.65,1.33,1.16)*(.62+2.7*variation);
 vec3 brush=mix(stone,sage*vec3(1.2,1.19,.81),smoothstep(.60,.93,grade));
 vec3 beachMix=mix(stone,sand,smoothstep(.78,.97,grade));
 vec3 bluff=mix(beachMix,brush,smoothstep(13.,32.,beachDist));
 float trail=(1.-smoothstep(1.5,3.4,coastal.y+variation.g*.91))*smoothstep(15.,30.,beachDist);
 land=mix(land,mix(bluff,gravel*vec3(1.6,1.33,1.12)+.062,trail),coastal.z*smoothstep(17.,23.,-district.x));
 }
 ${terrainTone}

 `,
    )
}
// The thin sheet on the receding beach catches sky and sun even between sets.
const shadeTerrain = landscape.onBeforeCompile
landscape.onBeforeCompile = (shader) => {
  shadeTerrain(shader)
  if (
    globalThis.location &&
    new URLSearchParams(location.search).get('probe') === 'ground'
  )
    shader.fragmentShader = '#define GROUND_PROBE\n' + shader.fragmentShader
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <normal_fragment_maps>',
    '#include <normal_fragment_maps>\n' + terrainNormals,
  )
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <opaque_fragment>',
    `
 ${terrainShade}
 if(wetShore>.001){
   vec3 toEye=normalize(cameraPosition-terrainP);
   vec2 ripple=beachBand>0. ? .19*(sandNormal-.5)+.084*relief : vec2(.068*(ridges-.5),.082);
   vec3 reflected=reflect(-toEye,normalize(vec3(ripple.x,1.,ripple.y)));
   float f=pow(1.-clamp(toEye.y,.0,1.),4.);
   float shiny=max(0.,dot(reflected,shoreSun));
   float light=smoothstep(-.15,.09,shoreSun.y);
   vec3 bank=mix(vec3(.99,.57,.28),vec3(.39,.59,.85),smoothstep(.1,.45,shoreSun.y));
   bank=mix(bank,vec3(.37,.48,.62),shoreCloud);
   float gloss=.15*wetShore+.85*waterFilm;
   float reflection=beachBand>0. ? .14+f*.63 : .048+f*.47;
   outgoingLight=mix(outgoingLight,bank*(.028+light*.7),gloss*reflection);
   outgoingLight+=gloss*light*(1.-shoreCloud)*vec3(1.,.77,.44)*(.27*pow(shiny,36.)+.35*pow(shiny,196.));
   if(washDepth>-.24){
     vec3 wash=swashEdge(damp,outgoingLight,terrainP.xz,washDepth,washPhase,shoreClock,
                         shoreSun,shoreCloud,toEye,groundDx.xz,groundDy.xz);
     outgoingLight=mix(outgoingLight,wash,wetShore*light);
   }
 }
 #include <opaque_fragment>`,
  )
}
export const nighttime = { value: 0 }
export const buildings = new T.MeshLambertMaterial({
  vertexColors: true,
  side: T.DoubleSide,
})
buildings.onBeforeCompile = (shader) => {
  shader.uniforms.night = nighttime
  // Plane frame, scanned relief and albedo share: see finishes.js.
  finishShell(shader)
  shader.fragmentShader =
    'uniform float night;\n' +
    shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
   vec2 wall=shellUV;
   float upward=abs(shellN.y);
   float plaster=texture2D(stucco,wall*.376).r;
   float bleaching=texture2D(stucco,wall*.081).r;
   bool scanned=shellScan&&shellCode>1.5&&shellCode<6.5;
   float timber=scanned?0.:step(.09,vColor.r-vColor.g)*step(vColor.b,.118);
   float slat=smoothstep(.015,.042,abs(fract(wall.y*6.7)-.5));
   float occ=mix(.56,1.,smoothstep(-.12,.72,facade.y));
   vec3 coat=vec3((.24+plaster*.78+bleaching*.36)*mix(1.,.72+.28*slat,timber)*occ);
   if(scanned)coat=shellTone*(.82+.36*bleaching)*mix(occ,1.,upward);
   outgoingLight*=mix(vec3(1.),coat,scanned?1.:1.-upward);
   if(distance(vColor.rgb,vec3(.708,.371,.178))<.025){
     outgoingLight+=vec3(1.,.58,.199)*night*1.18;
   }
   #include <opaque_fragment>
 `,
    )
}
// Beyond the finite mesh, shade the same flat sea by viewing ray.
// Neither mesh elevation nor the coastline depends on camera distance.
const farWater = `
uniform float oceanTime;
uniform sampler2D ripples;
vec3 horizonWater(vec3 ray,vec3 light,float daylight,float sunset){
 float grazing=exp(5.6*min(ray.y,0.));
 float haze=exp(41.*min(ray.y,0.));
 vec3 blue=mix(vec3(.018,.095,.153),vec3(.175,.307,.434),grazing);
 blue=mix(blue,vec3(.28,.444,.571),haze*.53);
 vec3 rose=mix(vec3(.06,.074,.131),vec3(.263,.173,.174),grazing);
 vec3 water=mix(blue,rose,sunset);
 // Optical path of the sun, feathered to a continuous band at the horizon.
 float facing=max(0.,dot(ray.xz,light.xz)/max(.001,length(ray.xz)*length(light.xz)));
 float visible=smoothstep(-.024,.032,light.y)*(1.-smoothstep(.15,.44,light.y));
 // Sample continuous sky directions on the same spindrift field as the
 // foreground. The compressed vertical detail fades into the marine layer.
 vec2 swellUV=.096*ray.xz+ray.y*vec2(.277,.715)+vec2(-.0017,.0028)*oceanTime;
 vec2 glints=texture2D(ripples,swellUV).rb-.5;
 float sheen=dot(glints,vec2(.058,.106))*(1.-haze)*(.48+.52*daylight);
 float path=pow(facing,17.)*.18+pow(facing,264.)*.51+pow(facing,1784.)*.53;
 water+=vec3(1.32,.584,.225)*path*visible*(1.+sheen);
 water=mix(water,mix(vec3(.072,.113,.142),vec3(.269,.342,.385),grazing),cover*.93);
 vec3 dark=mix(vec3(.002,.006,.015),vec3(.01,.021,.042),grazing);
 float lunar=pow(max(0.,dot(ray.xz,normalize(vec2(-.84,.38)))),56.);
 dark+=vec3(.009,.014,.026)*lunar*(1.-cover)*(1.+sheen);
 return mix(dark,water,daylight)*(1.+.34*sheen);
}`
export function atmosphere(scene, material, sea, hemi, light, cube, renderer) {
  const daylight = { value: 1 },
    dusk = { value: 1 }
  material.uniforms.altitude = { value: 0 }
  material.uniforms.day = daylight
  material.uniforms.dusk = dusk
  material.uniforms.skyVisibility = {value:1}
  material.fragmentShader =
    farWater +
    'uniform float altitude,day,dusk,skyVisibility;\n' +
    material.fragmentShader.replace('gl_FragColor=vec4(c,1.);',skyRadiance)
  const shore = new T.Vector4()
  sea.material.uniforms.shore = { value: shore }
  sea.material.uniforms.tidalMap = { value: tidalMap }
  sea.material.uniforms.day = daylight
  sea.material.uniforms.dusk = dusk
  const optics = coastalOptics(sea.material)
  material.uniforms.oceanTime = sea.material.uniforms.oceanTime = sea.material.uniforms.time
  breakers(sea.material)
  material.uniforms.ripples = sea.material.uniforms.ripples
  sea.material.fragmentShader = farWater + sea.material.fragmentShader
  const beam = new T.SpotLight(0xffefd1, 0, 94, 0.54, 0.71, 1.24)
  beam.map = lampPattern()
  beam.color.set(0xfff6e6)
  scene.add(beam, beam.target)
  const cabin = new T.PointLight(0xffaf62, 0, 19, 1.6)
  scene.add(cabin)
  scene.userData.beam = beam
  scene.userData.cabin = cabin
  skyCapture(material)
  skyCapture(sea.material)
  sea.material.uniforms.malibu = { value: 0 }
  sea.material.fragmentShader =
    'uniform float malibu;\n' + sea.material.fragmentShader
  const sun = material.uniforms.sun.value
  scene.userData.sun = sun
  const weather = forecast(scene, material, sea.material, hemi, beam)
  const alignShadow = followSun(light)
  const probeScene = new T.Scene()
  probeScene.add(new T.Mesh(new T.SphereGeometry(80, 24, 16), material))
  const daylightSky = new T.Color(0xc2dbff),
    sunsetSky = new T.Color(0xabbfee)
  const sandBounce = new T.Color(0xc89c72),
    warmHaze = new T.Color(0xd99b82)
  const haze = new T.Color(),
    skyTint = new T.Color()
  let previousZone = -1
  material.needsUpdate = true
  let previousCover = -1,
    captured = -1
  return (p, hour, vehicle) => {
    material.uniforms.altitude.value = Math.max(0, p.y - sea.position.y)
    material.uniforms.chainage.value = vehicle.district
      ? -1
      : vehicle.coastline?.s || 0
    const s = material.uniforms.chainage.value
    optics(p, s, vehicle.trip.graphics === 2)
    const local = (sea.material.uniforms.malibu.value =
      T.MathUtils.smoothstep(s, 13700, 14000) *
      (1 - T.MathUtils.smoothstep(s, 20300, 20700)))
    sea.material.uniforms.malibu.value = Math.max(local, s >= 0 ? 0.87 : 0)
    if (vehicle.coastline) {
      const { x, z, angle, coast } = vehicle.coastline
      const w = vehicle.coastline.beach ?? Math.max(32, coast) - 10
      const u = Math.cos(angle),
        v = -Math.sin(angle)
      shore.set(x - u * w, z - v * w, u, v)
    } else shore.set(0, 0, 0, 0)
    sunPosition(sun, hour, vehicle.latitude, vehicle.rotation)
    const alt = sun.y
    const day = (daylight.value = T.MathUtils.smoothstep(alt, -0.188, 0.086))
    const sunset = (dusk.value = 1 - T.MathUtils.smoothstep(alt, 0.072, 0.46))
    const mask = s < 0 ? 0 : weather.ridgeAt(s, Math.atan2(sun.x, sun.z))
    const visibility = (material.uniforms.skyVisibility.value = ridgeLight(sun, mask))
    shoreSun.copy(sun)
    skyTint.copy(daylightSky).lerp(sunsetSky, sunset)
    hemi.color.set(0x89acf5).lerp(skyTint, day)
    hemi.groundColor.set(0x493e5c).lerp(sandBounce, day)
    hemi.intensity = 0.28 + day * (1.02 - 0.27 * sunset)
    scene.fog.color
      .set(0x101d34)
      .lerp(haze.set(0x799dbe).lerp(warmHaze, sunset), day)
    scene.fog.density = 0.00130 + 0.00019 * local + (1 - day) * 0.00166 + 0.00015 * sunset
    scene.environmentIntensity =
      0.073 + day * (0.59 - 0.29 * (vehicle.district ? 1 : local))
    nighttime.value = 1 - day
    const { x, z, angle, walking } = vehicle
    const dx = -Math.sin(angle),
      dz = -Math.cos(angle)
    const high = vehicle.trip.high
    beam.angle = high ? 0.415 : 0.59
    beam.distance = high ? 151 : 84
    beam.position.set(x + dx * 2.36, 0.87, z + dz * 2.36)
    beam.target.position.set(x + dx * 26, high ? 1.14 : 0.21, z + dz * 26)
    beam.intensity = walking
      ? 0
      : (vehicle.trip.lamps || vehicle.covered ? 1 : 1 - day) * (high ? 1250 : 506)
    cabin.position.set(x, 1.28, z)
    cabin.intensity = walking
      ? 0
      : (scene.userData.cockpit ? 0.285 : 1.4) * (1 - day)
    vehicle.trip.rain = weather(
      p,
      vehicle.time,
      vehicle.trip.weather,
      vehicle.sheltered,
      day,
      walking,
    )
    const cloud = cover.value
    // Taper the clear-air change toward dusk and during precipitation.
    // FogExp2 still closes the horizon before the streamed terrain ends.
    const clearDay = day * (1 - cloud) * (1 - 0.64 * sunset)
    scene.fog.density *= 1 - .13 * clearDay
    scene.environmentIntensity *= 1 - .1 * clearDay
    hemi.intensity *= 1 - .115 * clearDay
    const direct = solarLight(sun.y, cloud)
    light.color.setRGB(1, direct.green, direct.blue)
    light.intensity = direct.intensity * visibility
    scene.userData.skyState = { day, sunset, cloud, direct: direct.direct * visibility }
    alignShadow(sun, p, cloud, vehicle.forward)
    // Capture the current sky only once per lighting change. The player
    // camera must not share the live reflection camera's origin or shadows.
    if (
      material.uniforms.skyGold.value.image &&
      material.uniforms.skyDay.value.image &&
      material.uniforms.skyMoon.value.image &&
      material.uniforms.skyDusk.value.image &&
      material.uniforms.storm.value.image &&
      (Math.abs(captured - hour) > (sunset > 0.5 ? 0.21 : 0.53) ||
        Math.abs(cloud - previousCover) > 0.23 ||
        Math.abs(previousZone - local) > 0.3)
    ) {
      cube.update(renderer, probeScene)
      cube.renderTarget.texture.needsPMREMUpdate = true
      captured = hour
      previousCover = cloud
      previousZone = local
    }
  }
}

// Soft pools of reflected light on the pavement under vehicles at night.
export function drivingLights(root, index = 0) {
  const ev = index === 3,
    k = (index - 4) % 3
  const length = ev ? 2.401 : ([2.321, 2.353, 2.048][k] ?? 2.27)
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = 96
  const context = canvas.getContext('2d')
  const wash = context.createRadialGradient(48, 48, 1, 48, 48, 47)
  wash.addColorStop(0, '#ffffffee')
  wash.addColorStop(0.34, '#ffffff74')
  wash.addColorStop(1, '#ffffff00')
  context.fillStyle = wash
  context.fillRect(0, 0, 96, 96)
  const texture = new T.CanvasTexture(canvas)
  const red = new T.MeshBasicMaterial({
    map: texture,
    depthWrite: false,
    transparent: true,
    color: 0xff2811,
    blending: T.AdditiveBlending,
  })
  const head = red.clone()
  head.color.set(0xffe3a0)
  for (const [material, z, w, d] of [
    [red, 2.5, 3.5, 2.6],
    [head, -5.2, 4.8, 9.2],
  ]) {
    const mesh = new T.Mesh(new T.PlaneGeometry(w, d), material)
    mesh.rotation.x = -Math.PI / 2
    mesh.position.set(0, 0.057, z)
    root.add(mesh)
  }
  const tail = new T.SpriteMaterial({
    map: texture,
    color: 0xff1704,
    transparent: true,
    depthWrite: false,
    blending: T.AdditiveBlending,
  })
  const front = tail.clone()
  front.color.set(0xffebc5)
  for (const side of [-1, 1]) {
    for (const [material, z] of [
      [tail, length],
      [front, -length],
    ]) {
      const sprite = new T.Sprite(material)
      sprite.position.set(
        side * 0.675,
        z > 0
          ? ev
            ? 0.957
            : 0.798
          : ev
            ? 0.605
            : ([0.67, 0.743, 0.631][k] ?? 0.633),
        z,
      )
      sprite.scale.set(0.54, z > 0 ? 0.13 : 0.22, 1)
      root.add(sprite)
    }
  }
  return (active) => {
    red.opacity = nighttime.value * (root.userData.braking ? 0.28 : 0.11)
    head.opacity = nighttime.value * 0.34
    tail.opacity = nighttime.value * (root.userData.braking ? 0.42 : 0.18)
    front.opacity = nighttime.value * 0.86
    root.children
      .filter(
        (o) =>
          o.material === head ||
          o.material === red ||
          o.material === tail ||
          o.material === front,
      )
      .forEach((o) => (o.visible = active && nighttime.value > 0.01))
  }
}

// Lane-specific rubber wear and aggregate. District streets use the base material.
export const highwayAsphalt = pavement.clone()
highwayAsphalt.color.set(0x9da1a5)
highwayAsphalt.roughness = 0.79
highwayAsphalt.normalMap = roadNTex
roadNTex.repeat.setScalar(0.31)
highwayAsphalt.normalScale.set(0.34, 0.34)
const repairs = maintenance()
const basalt = texture(basaltURL),
  grainN = texture(grainURL)
basalt.colorSpace = grainN.colorSpace = T.NoColorSpace
highwayAsphalt.onBeforeCompile = (shader) => {
  shader.uniforms.wet = wet
  shader.uniforms.aggregate = { value: basalt }
  shader.uniforms.grainN = { value: grainN }
  shader.uniforms.cracks = { value: repairs }
  shader.uniforms.patched = { value: patchTex }
  shader.uniforms.worn = { value: wornTex }
  shader.fragmentShader =
    'uniform sampler2D patched,worn,cracks,aggregate,grainN;uniform float wet;\n' +
    shader.fragmentShader
  shader.vertexShader =
    'attribute vec4 paveMetric,paveFinish,paveRepair; varying vec4 roadCoord,roadFinish,roadRepair;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\n roadCoord=paveMetric; roadFinish=paveFinish; roadRepair=paveRepair; vMapUv=paveMetric.xy*vec2(.135,311./2304.); vNormalMapUv=paveMetric.xy*vec2(.31,714./2304.);',
    )
  shader.fragmentShader =
    'varying vec4 roadCoord,roadFinish,roadRepair;\n' +
    shader.fragmentShader
      .replace('#include <map_fragment>', roadSurface)
      .replace(
        '#include <normal_fragment_maps>',
        T.ShaderChunk.normal_fragment_maps.replace(
          'mapN.xy *= normalScale;',
          'mapN.xy *= normalScale; mapN.xy+=(texture2D(grainN,pebbleUv).xy-.5)*(.49-.28*wet);',
        ),
      )
      .replace(
        '#include <roughnessmap_fragment>',
        '#include <roughnessmap_fragment>\n roughnessFactor=mix(clamp(roughnessFactor-.16*rubber+grain.r*.17-.33*fissure.g-.054*trench-.21*seal+.12*dustBand,.39,.95),.084,clamp(.56*wet+.59*puddles,0.,1.));',
      )
}

// Abraded thermoplastic with exposed aggregate. Use metre coordinates
// across boundaries so abrasion and hairline cracks join across tiles.
export const striping = new T.MeshStandardMaterial({
  map: wornTex,
  vertexColors: true,
  side: T.DoubleSide,
  roughness: 0.59,
})
striping.onBeforeCompile = (s) => {
  s.uniforms.wet = wet
  s.fragmentShader =
    'uniform float wet;\n' +
    s.fragmentShader
      .replace(
        '#include <map_fragment>',
        `
    float fleck=texture2D(map,vMapUv*1.13).r;
    float wear=texture2D(map,vMapUv*.176).r;
    float grit=texture2D(map,vMapUv*4.6).r;
    float abrasion=clamp(.92+.81*grit+1.8*fleck-.31*smoothstep(.025,.18,wear),.48,1.12);
    abrasion*=.56+.44*smoothstep(.008,.038,fleck*1.3+grit);
    diffuseColor.rgb*=abrasion*(1.-wet*.22);
  `,
      )
      .replace(
        '#include <roughnessmap_fragment>',
        `
    #include <roughnessmap_fragment>
    roughnessFactor-=wet*.27;
  `,
      )
}
