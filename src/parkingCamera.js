import * as T from 'three'
import { driverOptics } from './cabinSystems.js'

// Dedicated tailgate view. Only rasterize it in reverse, on the same clock
// as the mirrors. Guide lines are ground-plane distances in camera space.
export function parkingCamera(scene, screen, optics = driverOptics.parking) {
  const width = 480,
    height = 320
  const target = new T.WebGLRenderTarget(width, height)
  const lens = new T.PerspectiveCamera(optics.fov, width / height, 0.12, 1100)
  const tilt = -optics.tilt,
    heightM = optics.center[1]
  const flip = new T.Quaternion().setFromEuler(
    new T.Euler(-tilt, Math.PI, 0, 'YXZ'),
  )
  const uniforms = {
    backup: { value: target.texture },
    backing: { value: 0 },
    curvature: { value: 0 },
    optics: {
      value: new T.Vector4(
        Math.tan((lens.fov * Math.PI) / 360),
        Math.sin(tilt),
        Math.cos(tilt),
        heightM,
      ),
    },
  }
  screen.material.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uniforms)
    s.fragmentShader =
      'uniform sampler2D backup; uniform float backing, curvature; uniform vec4 optics;\n' +
      s.fragmentShader.replace(
        '#include <map_fragment>',
        `
     #include <map_fragment>
     // The feed occupies the navigation pane. Retain speed and PRND.
     vec2 viewUV=(vMapUv-vec2(.358,.149))/vec2(.635,.697);
     if(backing>.5&&all(greaterThanEqual(viewUV,vec2(0.)))&&all(lessThanEqual(viewUV,vec2(1.)))){
       vec3 image=texture2D(backup,vec2(1.-viewUV.x,viewUV.y)).rgb;
       vec2 ray=(viewUV*2.-1.)*optics.x*vec2(1.5,1.);
       float down=optics.y-ray.y*optics.z;
       vec2 p=vec2(ray.x,optics.z+ray.y*optics.y)*optics.w/max(.001,down);
       float d=p.y+.8;
       float x=p.x+curvature*d*d/(1.+sqrt(max(.01,1.-curvature*curvature*d*d)));
       float rail=abs(abs(x)-.99);
       float rung=min(abs(p.y-1.),min(abs(p.y-2.),abs(p.y-3.)));
       float path=min(rail,max(rung,abs(abs(x)-.85)-.14));
       float line=1.-smoothstep(.026,.046+max(.0,p.y)*.004,path);
       float mask=smoothstep(.48,.61,p.y)*(1.-smoothstep(3.7,4.,p.y));
       vec3 dye=p.y<1.12?vec3(1.,.08,.04):vec3(1.,.94,.79);
       diffuseColor.rgb=mix(image,dye,line*mask*.92);
     }
   `,
      )
  }
  screen.material.customProgramCacheKey = () => 'tailgate-v1'
  return {
    update(reverse, angle) {
      uniforms.backing.value = reverse ? 1 : 0
      uniforms.curvature.value = Math.tan(angle) / optics.wheelbase
    },
    render(renderer, root) {
      if (!uniforms.backing.value) return
      lens.position
        .fromArray(optics.center)
        .applyQuaternion(root.quaternion)
        .add(root.position)
      lens.quaternion.copy(root.quaternion).multiply(flip)
      renderer.setRenderTarget(target)
      renderer.render(scene, lens)
    },
  }
}
