import { metering, contact } from './optics'
import { puddles } from './puddles'
import { wet } from './weather'
import { glassShader } from './rain'
import * as T from 'three'

// Depth-aware contact shading, reduced-resolution optical bloom and a film response curve.
// Keep the UI outside the render pass so map text and the player stay sharp.
export function photography(renderer) {
  const size = new T.Vector2(),
    texel = new T.Vector2()
  const sunPoint = new T.Vector3()
  const hdr = renderer.extensions.has('EXT_color_buffer_float')
  const frame = new T.WebGLRenderTarget(1, 1, {
    samples: 2,
    type: hdr ? T.HalfFloatType : T.UnsignedByteType,
    depthTexture: new T.DepthTexture(1, 1, T.UnsignedIntType),
  })
  const highlights = new T.WebGLRenderTarget(1, 1, {
    depthBuffer: false,
    generateMipmaps: true,
    minFilter: T.LinearMipmapLinearFilter,
  })
  const meters = Array.from(
    { length: 2 },
    () =>
      new T.WebGLRenderTarget(1, 1, {
        depthBuffer: false,
        type: hdr ? T.HalfFloatType : T.UnsignedByteType,
        minFilter: T.NearestFilter,
        magFilter: T.NearestFilter,
      }),
  )
  let meterIndex = 0,
    reading = false
  const camera = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1)
  const pass = new T.Scene()
  const quad = new T.Mesh(new T.PlaneGeometry(2, 2))
  quad.frustumCulled = false
  pass.add(quad)
  const previous = new T.Matrix4(),
    lastEye = new T.Vector3()
  let sampled = -1,
    previousFov = 0
  const uniforms = {
    meter: { value: null },
    lastMeter: { value: null },
    deltaTime: { value: -1 },
    climate: { value: new T.Vector3() },
    sunAxis: { value: new T.Vector3() },
    shutter: { value: 0 },
    previousClip: { value: new T.Matrix4() },
    carFromEye: { value: new T.Matrix4() },
    worldFromEye: { value: new T.Matrix4() },
    wetRoad: { value: 0 },
    inputColor: { value: frame.texture },
    depth: { value: frame.depthTexture },
    glow: { value: highlights.texture },
    texel: { value: texel },
    optics: { value: new T.Vector2() },
    sunPoint: { value: new T.Vector3() },
    rain: { value: 0 },
    blade: { value: new T.Vector4() },
    previousSweep: { value: new T.Vector2(20, 1) },
    fovScale: { value: new T.Vector2() },
    glassFromEye: { value: new T.Matrix4() },
    time: { value: 0 },
  }
  const program = (body) =>
    new T.ShaderMaterial({
      uniforms,
      depthWrite: false,
      depthTest: false,
      vertexShader:
        'varying vec2 uv0; void main(){uv0=uv;gl_Position=vec4(position.xy,0.,1.);}',
      fragmentShader:
        `
 varying vec2 uv0;
 uniform sampler2D inputColor,depth,glow;
 uniform vec2 texel,optics;
 uniform float rain,time; uniform vec3 sunPoint;
 float coastLuma(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
 ` + body,
    })
  const meterPass = program(metering)
  const down = program(`
 void main(){
   vec2 d=texel*1.34;
   vec3 c=(texture2D(inputColor,uv0+d).rgb+texture2D(inputColor,uv0-d).rgb+
    texture2D(inputColor,uv0+vec2(d.x,-d.y)).rgb+texture2D(inputColor,uv0+vec2(-d.x,d.y)).rgb)*.25;
   float y=coastLuma(c);
   gl_FragColor=vec4(sqrt(min(c*.18,vec3(1.)))*smoothstep(.68,1.55,y),1.);
 }`)
  const opticalPass = `
 float zAt(vec2 uv){float z=texture2D(depth,uv).x;return optics.x*optics.y/(optics.y-z*(optics.y-optics.x));}
 ${glassShader}
 ${puddles}
 uniform mat4 previousClip,carFromEye;
 uniform float shutter;
 // Approximate a short exposure using the last rendered pose. Depth
 // rejection keeps objects from bleeding across silhouettes.
 vec3 exposure(vec3 rgb,vec2 uv,float z){
   if(shutter<=0.||z<1.8||z>156.)return rgb;
   vec4 p=vec4(vec3((uv*2.-1.)*fovScale,-1.)*z,1.);
   vec3 local=(carFromEye*p).xyz;
   if(abs(local.x)<1.25&&abs(local.z)<2.59&&local.y>-.045&&local.y<2.25)return rgb;
   vec4 prior=previousClip*p;
   if(prior.w<.1)return rgb;
   vec2 motion=((prior.xy/prior.w)*.5+.5-uv)*shutter;
   float pixels=length(motion/texel);
   if(pixels<.68)return rgb;
   motion*=min(1.,12./pixels);
   float weight=1.;
   for(int j=0;j<6;j++){
     vec2 at=uv+(float(j)-2.5)*motion*.16667;
     float w=1.-smoothstep(.041,.167,abs(zAt(at)-z)/z);
     rgb+=texture2D(inputColor,at).rgb*w;
     weight+=w;
   }
   return rgb/weight;
 }
 uniform vec3 climate,sunAxis;
 vec3 film(vec3 c){
   vec3 x=max(vec3(0.),c-.0012);
   return x*(1.12*x+.129)/(x*(1.062*x+.48)+.144);
 }
 ${contact}
 uniform sampler2D meter;
 void main(){
   vec2 uv=uv0;
   float z=zAt(uv);
   vec3 col=texture2D(inputColor,uv).rgb;
   col=exposure(col,uv,z);
   if(wetRoad>.045&&z>1.26&&z<103.)col=pavementLight(col,uv,z);
   if(rain>.025) col=glazing(col,uv,z);
  `
  const grade = program(
    opticalPass +
      `
   // Protect bright specular highlights from screen-space contact shading.
   // Diffuse interreflection keeps ochre sand warm and shaded walls
   // cool. Work in linear light and preserve specular reflections.
   float obscurance=1.-contactShade(uv,z);
   vec3 bounce=clamp(col/(.13+coastLuma(col)),0.,1.65);
   col*=1.-obscurance*(1.-.22*bounce)*(1.-smoothstep(.37,1.72,coastLuma(col)));
   // Aerial perspective: light scattered toward the eye increases in
   // the direction of the low sun, strongest just above the ocean.
   vec3 axis=normalize(mat3(worldFromEye)*vec3((uv*2.-1.)*fovScale,-1.));
   float solar=pow(max(0.,dot(axis,sunAxis)),5.);
   float marine=exp(-max(axis.y,0.)*6.);
   // Scene fog already attenuates surfaces with distance. Clear air adds
   // much less veiling light across the sun than it does looking into it.
   float forwardAir=smoothstep(.16,1.,solar);
   float clearDay=climate.x*(1.-climate.z);
   float aerosol=mix(.00071,.00016+.00034*forwardAir,clearDay);
   float air=1.-exp(-max(z-7.,0.)*(aerosol+.0008*climate.z));
   vec3 tint=mix(vec3(.37,.53,.72),vec3(.96,.52,.24),climate.x*climate.y*(.19+.81*solar)*(1.-climate.z));
   float range=air*marine*(1.-smoothstep(250.,700.,z));
   col=mix(col,tint*(.036+.964*climate.x),range*(.69+.32*solar));

   // Cool sky bounce on the unlit side of distant ridges. A forward
   // scattering phase picks up the marine layer around a low sun.
   float backlit=clamp(dot(axis,sunAxis),0.,1.);
   float aureole=.066/pow(max(.15,1.54-1.48*backlit),1.5);
   float layer=marine*climate.x*smoothstep(8.,135.,z)*(1.-smoothstep(430.,940.,z));
   col+=layer*(vec3(.002,.004,.008)*(1.-solar)+vec3(.23,.127,.061)*climate.y*aureole*(1.-climate.z));
   // Warm inscattering on long sunset sight lines, masked by near geometry.
   float amber=climate.x*climate.y*(1.-climate.z)*smoothstep(-.04,.07,sunAxis.y);
   float slant=smoothstep(9.,165.,z)*(1.-smoothstep(280.,750.,z));
   col+=vec3(.085,.032,.009)*amber*slant*marine*solar;
   // Sample the filtered highlight pyramid instead of visible rings of taps.
   vec3 core=textureLod(glow,uv,1.1).rgb;
   vec3 halo=textureLod(glow,uv,2.6).rgb;
   vec3 veil=textureLod(glow,uv,4.1).rgb;
   col+=core*core*.14+halo*halo*.22+veil*veil*.16;
   if(sunPoint.z>0.){
     vec2 dist=(sunPoint.xy-uv)*vec2(texel.y/texel.x,1.);
     float lux=sunPoint.z*smoothstep(.29,.91,textureLod(glow,sunPoint.xy,0.).r);
     // Integrate light through gaps in trees, the roof and windscreen pillars.
     float haze=0.;
     if(length(dist)<.85){
       vec2 march=(sunPoint.xy-uv)*.0625;
       for(int j=1;j<=16;j++){
         vec2 sampleUv=uv+march*float(j);
         float sky=smoothstep(130.,710.,zAt(sampleUv));
         haze+=sky*float(j)*.00735;
       }
       col+=vec3(1.,.42,.148)*sunPoint.z*.16*haze*exp(-length(dist)*4.8);
     }
     vec2 ghost=(uv-.5)*vec2(texel.y/texel.x,1.)-.39*dist;
     float flare=1.-smoothstep(.0,.055,length(ghost));
     float shaft=exp(-abs(dist.y)*250.-abs(dist.x)*4.8);
     col+=lux*(vec3(.064,.105,.137)*flare*.54+vec3(.29,.128,.035)*(shaft+.31*exp(-length(dist)*4.5)));
   }
   // Broad red-channel bleed at high-contrast edges. Keep sky highlights clean.
   vec3 scatter=max(vec3(0.),halo*halo-core*core*.6);
   col+=vec3(.082,.021,.008)*scatter*(1.-smoothstep(.09,.86,coastLuma(col)));
   float ev=texture2D(meter,vec2(.5)).r*2.-1.;
   float low=1.-smoothstep(.028,.34,coastLuma(col));
   vec3 balance=mix(vec3(.841,.968,1.086),vec3(1.052,1.009,.952),1.-low);
   // Use one shoulder for highlights. Independent per-channel clipping
   // had made white concrete, skin and warm stucco almost identical.
   vec3 exposed=col*balance*exp2(ev)*mix(1.34,1.025,climate.x);
   float gray=max(.0001,coastLuma(exposed));
   vec3 stock=film(exposed);
   vec3 developed=exposed*film(vec3(gray)).x/gray;
   col=mix(stock,min(developed,vec3(1.)),.38*clearDay*(1.-smoothstep(.65,2.2,gray)));
   col*=1.-clearDay*.093*(1.-smoothstep(.045,.42,gray));
   // A film print shoulder with a cooler toe. Limit the slope on the
   // night drive and preserve the chroma of bright reflections.
   float printY=coastLuma(col);
   float shoulder=smoothstep(.10,.81,printY);
   col*=mix(1.,.933+.104*shoulder,climate.x);
   float l=coastLuma(col);
   col=mix(vec3(l),col,1.094-.18*smoothstep(.73,1.,l));
   col+=vec3(.0013,.0027,.0049)*pow(max(1.-l,0.),3.);
   vec2 corner=uv-.5;
   col*=1.02-.57*dot(corner,corner);
   gl_FragColor=vec4(col,1.);
   #include <colorspace_fragment>
 }`,
  )
  const lightRain = program(
    opticalPass +
      `
   gl_FragColor=vec4(film(col*mix(1.34,1.04,climate.x)),1.);
   #include <colorspace_fragment>
 }`,
  )
  // Start linking while the detached scenery is still outside the active
  // ring. Compile against the actual lighting and render target, then let
  // Three upload one ready image per frame without waiting for a draw.
  let preparing
  const uploads = new Set()
  function warm(root, scene, eye) {
    if (root !== preparing) {
      preparing = root
      uploads.clear()
      if (!root) return
      const materials = renderer.compile(root, eye, scene)
      for (const material of materials)
        for (const map of [
          material.map,
          material.normalMap,
          material.roughnessMap,
        ])
          if (map) uploads.add(map)
      return
    }
    for (const map of uploads) {
      if (!map.image?.width || !map.version) continue
      uploads.delete(map)
      renderer.initTexture(map)
      break
    }
  }
  return (scene, eye, mode, upcoming) => {
    scene.userData.selectSun?.(mode)
    scene.userData.capture?.(scene, eye, mode)
    scene.userData.mirror?.(renderer, scene.userData.time, eye, mode)
    const state = scene.userData.skyState
    uniforms.climate.value.set(state.day, state.sunset, state.cloud)
    const sun = scene.userData.sun
    if (sun) {
      eye.updateMatrixWorld()
      uniforms.sunAxis.value.copy(sun)
      sunPoint.copy(sun).multiplyScalar(660).add(eye.position).project(eye)
      uniforms.sunPoint.value.set(
        sunPoint.x * 0.5 + 0.5,
        sunPoint.y * 0.5 + 0.5,
        sunPoint.z < 1 &&
          sun.y > 0 &&
          Math.max(Math.abs(sunPoint.x), Math.abs(sunPoint.y)) < 1
          ? state.direct
          : 0,
      )
    }
    uniforms.rain.value = scene.userData.cockpit ? scene.userData.rain : 0
    const glass = scene.userData.windshield
    const now = scene.userData.time,
      elapsed = now - sampled
    const vehicle = scene.userData.shutterCar
    const continuous =
      elapsed > 0 &&
      elapsed < 0.21 &&
      Math.abs(previousFov - eye.fov) < 0.75 &&
      eye.position.distanceTo(lastEye) <
        0.59 + elapsed * (scene.userData.speed + 8)
    uniforms.shutter.value = 0
    if (mode !== 2 && vehicle && continuous && scene.userData.speed > 6) {
      uniforms.shutter.value =
        Math.min(0.82, 0.009 / elapsed) *
        T.MathUtils.smoothstep(scene.userData.speed, 6, 26)
      uniforms.previousClip.value.copy(previous).multiply(eye.matrixWorld)
      vehicle.updateWorldMatrix(true, false)
      uniforms.carFromEye.value
        .copy(vehicle.matrixWorld)
        .invert()
        .multiply(eye.matrixWorld)
    }
    previous.multiplyMatrices(eye.projectionMatrix, eye.matrixWorldInverse)
    previousFov = eye.fov
    lastEye.copy(eye.position)
    sampled = now
    uniforms.wetRoad.value = mode === 2 ? 0 : wet.value
    uniforms.worldFromEye.value.copy(eye.matrixWorld)
    uniforms.fovScale.value.set(
      1 / eye.projectionMatrix.elements[0],
      1 / eye.projectionMatrix.elements[5],
    )
    if (uniforms.rain.value > 0.025 && glass) {
      glass.root.updateMatrixWorld()
      eye.updateMatrixWorld()
      uniforms.glassFromEye.value
        .copy(glass.root.matrixWorld)
        .invert()
        .multiply(eye.matrixWorld)

      uniforms.previousSweep.value.set(glass.parkAge ?? 20, glass.lastRate || 1)
      uniforms.blade.value.set(
        glass.phase,
        glass.hz,
        glass.open,
        scene.userData.speed,
      )
    }
    uniforms.time.value = scene.userData.time
    if (mode === 2) reading = false
    if (mode === 2 && uniforms.rain.value <= 0.025) {
      renderer.render(scene, eye)
      warm(upcoming, scene, eye)
      return
    }
    renderer.getDrawingBufferSize(size)
    if (size.x !== frame.width || size.y !== frame.height) {
      frame.setSize(size.x, size.y)
      highlights.setSize(Math.ceil(size.x / 5), Math.ceil(size.y / 5))
      texel.set(1 / size.x, 1 / size.y)
    }
    uniforms.optics.value.set(eye.near, eye.far)
    renderer.setRenderTarget(frame)
    renderer.render(scene, eye)
    warm(upcoming, scene, eye)
    if (mode === 2) {
      renderer.setRenderTarget(null)
      quad.material = lightRain
      renderer.render(pass, camera)
      return
    }
    uniforms.lastMeter.value = meters[meterIndex].texture
    uniforms.deltaTime.value = reading && continuous ? elapsed : -1
    meterIndex = 1 - meterIndex
    quad.material = meterPass
    renderer.setRenderTarget(meters[meterIndex])
    renderer.render(pass, camera)
    uniforms.meter.value = meters[meterIndex].texture
    reading = true
    renderer.setRenderTarget(highlights)
    quad.material = down
    renderer.render(pass, camera)
    renderer.setRenderTarget(null)
    quad.material = grade
    renderer.render(pass, camera)
  }
}
