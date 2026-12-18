import * as T from 'three'
import gold from './assets/wasteland_clouds_puresky.webp?inline'
import twilight from './assets/belfast_sunset_puresky.webp?inline'
import blue from './assets/kloofendal_48d_partly_cloudy_puresky.webp?inline'
import moon from './assets/kloppenheim_02_puresky.webp?inline'

const loader = new T.TextureLoader()
function dome(url) {
  const map = loader.load(url)
  map.wrapS = T.RepeatWrapping
  map.colorSpace = T.SRGBColorSpace
  return { value: map }
}
const uniforms = {
  skyDay: dome(blue),
  skyGold: dome(gold),
  skyMoon: dome(moon),
  skyDusk: dome(twilight),
}
export function skyCapture(material) {
  Object.assign(material.uniforms, uniforms)
  material.fragmentShader =
    `
    uniform sampler2D skyDay,skyGold,skyMoon,skyDusk;
    // The one moon: its disc, the photographed glow and the path on the water.
    const vec3 moonDir=vec3(-.8457,.3725,.3826);
    float moonYaw(vec3 d){return atan(d.x,d.z)-atan(moonDir.x,moonDir.z);}
    // Reconstruct scene-linear radiance from the bounded HDR exports.
    vec3 radiance(vec3 v){return v/max(1.-v,vec3(.025));}
    // A monotonic vertical remap anchors the photographed sun to its
    // simulated elevation without folding cloud layers over one another.
    float skyPitch(float h,float actual,float measured,float focus){
      float a=clamp(actual,.024,1.545);
      float below=h*measured/a;
      float above=measured+(h-a)*(1.571-measured)/(1.571-a);
      return mix(h,h<a?below:above,focus);
    }
    vec3 panorama(float yaw,float height,float altitude,float dusk,float day,float lunar){
      float a=asin(clamp(altitude,-1.,1.));
      float focus=pow(max(0.,cos(yaw)),3.);
      float u=-yaw/6.283185;
      float sunset=skyPitch(height,a,.135,focus);
      float noon=skyPitch(height,a,.836,focus);
      vec3 warm=radiance(textureLod(skyGold,vec2(.59961+u,.00775+.6317*sunset),0.).rgb);
      vec3 late=radiance(textureLod(skyDusk,vec2(.6001+u,.01538+.6268*height),0.).rgb);
      vec3 daylit=radiance(textureLod(skyDay,vec2(.59497+u,.00775+.6317*noon),0.).rgb);
      // Turn the night photograph so its moon stands behind the drawn disc,
      // and roll off its overexposed core so the disc still reads.
      float facing=pow(max(0.,cos(lunar)),3.);
      float moonrise=skyPitch(height,asin(moonDir.y),.305,facing);
      vec3 night=radiance(textureLod(skyMoon,vec2(.5986-lunar/6.283185,.015+.626*moonrise),0.).rgb);
      night/=1.+.75*facing*max(night.r,max(night.g,night.b));
      float belt=smoothstep(.0,.49,height);
      vec3 evening=warm*mix(vec3(1.51,.69,.36),vec3(.63,.80,1.17),belt);
      evening+=vec3(.54,.132,.056)*exp(-height*8.)*(.35+focus);
      // At the horizon the solar disk gives way to an afterglow.
      late*=mix(vec3(1.62,.59,.39),vec3(.48,.62,1.04),smoothstep(.0,.32,height));
      evening=mix(late,evening,smoothstep(.016,.108,a));
      vec3 sky=mix(daylit*vec3(.87,1.05,1.31),evening,dusk);
      return mix(night*vec3(.018,.039,.08),sky,day);
    }
  ` + material.fragmentShader
}
