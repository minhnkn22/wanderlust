import * as T from 'three'
import { wet } from './weather'

// A live, car-centred reflection capture. Prioritize the sky above the
// roof and the four lateral faces. The underside only sees asphalt.
const ready = new Float32Array(6)
const uniforms = {
  roadScene: { value: null },
  captured: { value: ready },
  drizzle: wet,
}
export function reflections(renderer, vehicle) {
  const target = new T.WebGLCubeRenderTarget(192, {
    type: renderer.extensions.has('EXT_color_buffer_float')
      ? T.HalfFloatType
      : T.UnsignedByteType,
    generateMipmaps: true,
    minFilter: T.LinearMipmapLinearFilter,
  })
  const cube = new T.CubeCamera(0.8, 1024, target)
  cube.coordinateSystem = renderer.coordinateSystem
  cube.updateCoordinateSystem()
  uniforms.roadScene.value = target.texture
  const order = [2, 0, 1, 4, 5]
  let last = -10,
    face = 0
  return (scene, camera, mode) => {
    const { time, speed } = scene.userData
    if (
      !vehicle.visible ||
      !vehicle.parent ||
      mode === 2 ||
      camera.position.distanceToSquared(vehicle.position) > 32 * 32
    ) {
      ready.fill(0)
      face = 0
      return
    }
    if (
      cube.position.distanceToSquared(vehicle.position) > 38 * 38 ||
      time - last > 0.8
    ) {
      ready.fill(0)
      face = 0
    }
    // One small face per refresh. Slow down at rest. Never recurse into
    // a reflective vehicle or re-render the shadow maps for these views.
    if (
      time - last <
      (face < 5 ? 0.016 : mode === 1 ? 0.033 : 0.072) +
        (face >= 5 && speed < 0.4 ? 0.047 : 0)
    )
      return
    cube.position.copy(vehicle.position)
    cube.position.y += 1.39
    cube.updateMatrixWorld()
    const prev = renderer.getRenderTarget(),
      shadows = renderer.shadowMap.autoUpdate
    const index = order[face % order.length]
    try {
      // Keep the shadow shader variant enabled in all views. Disabling it
      // here can cache shadowless materials for the main camera.
      renderer.shadowMap.autoUpdate = !scene.userData.sunShadow?.map
      vehicle.visible = false
      renderer.setRenderTarget(target, index)
      renderer.render(scene, cube.children[index])
      ready[index] = 1
      face++
      last = time
    } finally {
      renderer.setRenderTarget(prev)
      renderer.shadowMap.autoUpdate = shadows
      vehicle.visible = true
    }
  }
}
export function clearFinish(shader, glass = false) {
  Object.assign(shader.uniforms, uniforms)
  shader.vertexShader =
    'varying vec3 shellXYZ;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\n shellXYZ=position;',
    )
  shader.fragmentShader =
    `
 uniform samplerCube roadScene;
 uniform float captured[6],drizzle;
 varying vec3 shellXYZ;
 float seed(vec2 p){
   vec3 s=fract(p.xyx*.1031);
   s+=dot(s,s.yzx+33.33);
   return fract((s.x+s.y)*s.z);
 }
 ` +
    shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
   vec3 sight=normalize(vViewPosition);
   float grazing=pow(1.-clamp(dot(normal,sight),0.,1.),4.);
   vec3 outsideRay=inverseTransformDirection(reflect(-sight,normal),viewMatrix);
   ${
     glass
       ? ''
       : `vec2 pearlUV=(shellXYZ.xy+shellXYZ.z*vec2(.47,.82))*240.;
   float visibleGrain=1.-smoothstep(.65,1.65,length(fwidth(pearlUV)));
   float pearl=seed(floor(pearlUV))-.5;
   outgoingLight*=1.+pearl*.075*visibleGrain*(1.-drizzle);
   outgoingLight+=outgoingLight*vec3(.012,.023,.04)*grazing;`
   }
   float bead=0.;
   if(drizzle>.025){
     vec2 st=(shellXYZ.xz+shellXYZ.y*vec2(.63,1.1))*78.;
     vec2 tile=floor(st);
     float n=seed(tile);
     vec2 d=fract(st)-.17-.65*vec2(n,seed(tile+35.));
     d.y*=.78;
     bead=drizzle*(1.-smoothstep(.04,.19,length(d)))*smoothstep(.17,.47,n);
     outsideRay.xz+=bead*d*2.4;
   }
   vec3 v=abs(outsideRay);
   int k=v.x>v.y&&v.x>v.z?(outsideRay.x>0.?0:1):v.y>v.z?(outsideRay.y>0.?2:3):(outsideRay.z>0.?4:5);
   if(captured[k]>.5){
     // Wet clearcoat sharpens the image. Fade flakes before their
     // projected period becomes too fine to sample.
     vec3 mirror=textureLod(roadScene,outsideRay,${glass ? '.28' : 'mix(1.48,.81,drizzle)'}).rgb;
     ${
       glass
         ? 'outgoingLight=outgoingLight*.49+mirror*(vec3(.076,.089,.098)+.49*grazing+.15*bead);'
         : 'outgoingLight=mix(outgoingLight,mirror,(.064+.32*grazing+.058*drizzle));'
     }
   }
   outgoingLight=outgoingLight*(1.-.33*bead)+vec3(.087,.109,.13)*bead*bead;
   #include <opaque_fragment>
 `,
    )
}
