import { cabinPane } from './cabinGlass.js'
import { driverSeat } from './cabinSystems.js'
import * as T from 'three'

// Analytic sunlight through the raked windshield, two side windows and
// panoramic roof. Each fragment traces a short ray in the moving car frame.
// Existing exterior shadows still determine occlusion by trees and buildings.
const lightPath = `
uniform mat4 carInverse;
uniform vec3 carSun;
uniform vec3 touchLight, screenCenter;
uniform vec3 localEye;
uniform vec4 lightCycle;
uniform vec3 leftVisor,rightVisor;
uniform vec2 visorAngle;
uniform float sideOpen;
float pane(float x,float low,float high){
 return smoothstep(low-.018,low+.014,x)*(1.-smoothstep(high-.014,high+.018,x));
}
float visorShade(vec3 p,vec3 d,float theta,vec3 pivot){
  vec3 normal=vec3(0.,cos(theta),sin(theta));
  float slope=dot(normal,d);
  float t=dot(pivot-p,normal)*sign(slope)/max(.001,abs(slope));
  vec3 offset=p+t*d-pivot;
  float extension=dot(offset,vec3(0.,-normal.z,normal.y));
  return step(.001,t)*pane(offset.x,-.222,.222)*pane(extension,0.,.208);
}
float transmission(vec3 p){
 vec3 d=carSun;
 float roof=(1.69-p.y)/max(.001,d.y);
 vec3 sky=p+roof*d;
 float light=.087*pane(sky.x,-.757,.757)*pane(sky.z,-.38,1.33);
 float side=(sign(d.x)*.88-p.x)/max(.001,abs(d.x))*sign(d.x);
 vec3 w=p+side*d;
 float glass=step(0.,side)*pane(w.y,1.023,1.639)*pane(w.z,-1.29+1.26*(w.y-1.),1.29);
 glass*=1.-pane(w.z,.358,.518);
 float openBand=step(d.x,0.)*step(w.z,.36)*smoothstep(1.67,1.7,w.y+sideOpen*.79);
 light=max(light,glass*mix(.69,1.,openBand));
 float t=(p.z+1.32-1.27*(p.y-1.02))/max(.001,1.27*d.y-d.z);
 vec3 wind=p+t*d;
 float width=.83-.12*(wind.y-1.06);
 float clear=step(0.,t)*pane(wind.x,-width,width)*pane(wind.y,1.05,1.61);
 clear*=1.-.62*smoothstep(1.499,1.618,wind.y);
 light=max(light,.87*clear);
 float tail=(1.74-p.z)/max(.001,d.z);
 vec3 rear=p+tail*d;
 light=max(light,.29*pane(rear.x,-.72,.72)*pane(rear.y,1.12,1.46));
 light*=1.-max(visorShade(p,d,visorAngle.x,leftVisor),visorShade(p,d,visorAngle.y,rightVisor));
 return mix(light,1.,smoothstep(.87,.97,abs(p.x)));
}
`
// Attenuate sunlight before the directional BRDF so the cabin lamps and
// display still reach surfaces in shade. Keep Three's exterior shadow test.
const directLightPath =
  `
vec3 shellCoord=mix((carInverse*vec4(cameraPosition,1.)).xyz,localEye,lightCycle.w)+mat3(carInverse)*(vec4(-vViewPosition,0.)*viewMatrix).xyz;
float glassLight=transmission(shellCoord);
` +
  T.ShaderChunk.lights_fragment_begin.replace(
    'getDirectionalLightInfo( directionalLight, directLight );',
    `getDirectionalLightInfo( directionalLight, directLight );
   directLight.color*=mix(vec3(.034,.043,.059),vec3(.94,.986,1.),glassLight);`,
  )
const irradiance = `
#include <lights_fragment_end>
vec3 nCar=mat3(carInverse)*(vec4(normal,0.)*viewMatrix).xyz;
float upper=smoothstep(.52,1.14,shellCoord.y);
float day=lightCycle.x;
float glassNear=smoothstep(.15,.81,abs(shellCoord.x));
float skylight=.64+.34*max(0.,nCar.y)+.16*glassNear;
float well=1.-.28*exp(-abs(shellCoord.y-.94)*26.)*smoothstep(.34,.60,-shellCoord.z);
float fill=skylight*mix(.27,.97,upper)*well;
vec3 reflectedSky=mix(vec3(.78,.875,1.),vec3(1.),upper);
reflectedLight.indirectDiffuse*=reflectedSky*fill;
reflectedLight.indirectSpecular*=.21+.54*fill;
// Indirect colour from the lower hemisphere and instrument lighting.
float panelBelow=exp(-abs(shellCoord.z+.638)*12.);
float sideNear=exp(-abs(abs(shellCoord.x)-.803)*15.);
float rim=panelBelow*exp(-abs(shellCoord.y-1.029)*30.)
         +sideNear*exp(-abs(shellCoord.y-.978)*28.);
vec3 spill=vec3(1.,.083,.019)*rim*mix(2.15,.14,day);
vec3 towardScreen=screenCenter-shellCoord;
float distanceSq=dot(towardScreen,towardScreen);
float screenBounce=max(0.,dot(nCar,towardScreen*inversesqrt(distanceSq+.0001)))*smoothstep(.0,.15,-towardScreen.z);
spill+=touchLight*screenBounce/(.041+distanceSq);
float dusk=lightCycle.y;
float sunFace=max(0.,dot(nCar,carSun));
vec3 earth=mix(vec3(.13,.088,.063),vec3(.21,.082,.032),dusk);
spill+=earth*day*upper*max(0.,.58-.72*nCar.y)*(1.+.34*sunFace);
reflectedLight.indirectDiffuse+=diffuseColor.rgb*spill;
`
export function glassLighting(scene, root, groups, screen) {
  const visors = ['leftVisor', 'rightVisor'].map((name) =>
    root.getObjectByName(name),
  )
  screen.updateMatrix()
  const { width, height } = screen.geometry.parameters
  const uniforms = {
    panelFromCabin: { value: screen.matrix.clone().invert() },
    screenCenter: { value: screen.position },
    screenSize: { value: new T.Vector2(width, height) },
    carInverse: { value: new T.Matrix4() },
    localEye: { value: new T.Vector3() },
    lightCycle: { value: new T.Vector4(1, 0, 1, 0) },
    visorAngle: { value: new T.Vector2() },
    leftVisor: {value:visors[0]?.position || new T.Vector3(-5,1,0)},
    rightVisor: {value:visors[1]?.position || new T.Vector3(5,1,0)},
    displayMap: { value: screen.material.map },
    outside: { value: scene.environment },
    carSun: { value: new T.Vector3() },
    touchLight: { value: new T.Color() },
    sideOpen: { value: 0 },
  }
  const visited = new Set()
  for (const group of groups)
    group.traverse((o) => {
      const m = o.material
      if (m?.userData.cabinPane) {
        o.material = cabinPane(m.userData.cabinPane === 'front', m, uniforms)
        o.receiveShadow = true
        return
      }
      if (group === groups[1] && !m?.userData.cabinOnly) return
      if (!m?.isMeshStandardMaterial || m.transparent || visited.has(m)) return
      visited.add(m)
      const before = m.onBeforeCompile,
        key = m.customProgramCacheKey()
      m.onBeforeCompile = function (shader, renderer) {
        before.call(this, shader, renderer)
        Object.assign(shader.uniforms, uniforms)
        shader.fragmentShader =
          lightPath +
          shader.fragmentShader
            .replace('#include <lights_fragment_begin>', directLightPath)
            .replace('#include <lights_fragment_end>', irradiance)
      }
      m.customProgramCacheKey = () => key + '-glass-light'
    })
  function tick(t) {
    root.updateWorldMatrix(true, false)
    uniforms.carInverse.value.copy(root.matrixWorld).invert()
    uniforms.carSun.value
      .copy(scene.userData.sun)
      .transformDirection(uniforms.carInverse.value)
    uniforms.touchLight.value
      .setRGB(0.013, 0.019, 0.024)
      .multiplyScalar(t.hour < 6 || t.hour > 18.5 ? 0.29 : 1)
    uniforms.sideOpen.value = t.aperture || 0
    uniforms.visorAngle.value.set(visors[0]?.rotation.x || 0, visors[1]?.rotation.x || 0)
    const sky = scene.userData.skyState
    if (sky) uniforms.lightCycle.value.set(sky.day, sky.sunset, sky.direct, 0)
    // Exterior poses use the world camera. The exact driver's eye is set
    // immediately before the cabin render, after travel and head movement.
    uniforms.localEye.value.fromArray(driverSeat.eye)
    uniforms.lightCycle.value.w = 0
  }
  tick.eye = (eye) => {
    const { day, sunset, direct, cloud } = scene.userData.skyState
    uniforms.lightCycle.value.set(day, sunset, direct, 1)
    uniforms.localEye.value
      .copy(eye.position)
      .applyMatrix4(uniforms.carInverse.value)
    uniforms.carSun.value
      .copy(scene.userData.sun)
      .transformDirection(uniforms.carInverse.value)
    screen.material.color.setScalar(0.32 + 0.39 * day - 0.072 * cloud)
  }
  return tick
}
