import { coastalSun } from './coastalSun'
import { configureDaylight } from './sunlight'
import { ridge } from './highland'
import { coastElevation } from './stops'
import { atmosphere } from './environment'
import * as T from 'three'
export const sunDir = new T.Vector3(-0.875, 0.216, -1).normalize()
export function sky(scene, renderer, mapped = false) {
  const data = new Uint8Array(256 * 256)
  for (let i = 0; i < data.length; i++) data[i] = Math.random() * 256
  const noise = new T.DataTexture(data, 256, 256, T.RedFormat)
  noise.wrapS = noise.wrapT = T.RepeatWrapping
  noise.minFilter = noise.magFilter = T.LinearFilter
  noise.needsUpdate = true
  const material = new T.ShaderMaterial({
    side: T.BackSide,
    depthWrite: false,
    uniforms: { sun: { value: sunDir }, tex: { value: noise } },
    vertexShader: `varying vec3 v;
    void main(){v=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
    fragmentShader: `varying vec3 v;
    uniform vec3 sun;
    uniform sampler2D tex;
    float clouds(vec2 p){
      return texture2D(tex,p*.003).r*.5+texture2D(tex,p*.007).r*.25+texture2D(tex,p*.015).r*.14+texture2D(tex,p*.033).r*.07+texture2D(tex,p*.08).r*.04;
    }
    void main(){
      vec3 d=normalize(v);
      float dist=distance(d,sun);
      float h=max(0.,d.y);
      vec3 c=mix(vec3(1.,.58,.47),vec3(.31,.52,.83),smoothstep(.0,.23,h));
      c=mix(c, vec3(.038,.25,.55),smoothstep(.10,.5,h));
      c=mix(c,vec3(1.,.47,.235),.84*exp(-2.8*dist));
      vec2 p=d.xz/(.02+h)*vec2(5.,14.);
      float cloud=smoothstep(.49,.73,clouds(p))*smoothstep(.001,.14,h);
      c=mix(c,mix(vec3(1.,.66,.59),vec3(1.,.93,.85),h),cloud*.72);
      c+=vec3(1.,.5,.18)*exp(-5.*dist)*.8+vec3(1.,.72,.28)*exp(-16.*dist)*1.7;
      c+=vec3(1.,1.,.85)*(1.-smoothstep(.029,.031,dist))*3.;
      c=mix(c,vec3(.13,.084,.075),1.-smoothstep(-.07,.0,d.y));
      gl_FragColor=vec4(c,1.);
      #include <colorspace_fragment>
    }`,
  })
  const dome = new T.Mesh(new T.SphereGeometry(850, 40, 24), material)
  dome.renderOrder = -10
  scene.add(dome)
  const target = new T.WebGLCubeRenderTarget(128, {
    type: renderer.extensions.has('EXT_color_buffer_float')
      ? T.HalfFloatType
      : T.UnsignedByteType,
    generateMipmaps: true,
    minFilter: T.LinearMipmapLinearFilter,
  })
  const cube = new T.CubeCamera(1, 1000, target)
  cube.update(renderer, scene)
  scene.environment = target.texture
  scene.environmentIntensity = 0.65
  scene.fog = new T.FogExp2(0xffc6aa, 0.00545)
  const hemi = new T.HemisphereLight(0xfff4ff, 0xc29a9a, 1.45)
  scene.add(hemi)
  const light = new T.DirectionalLight(0xffdeab, 2.45)
  light.castShadow = true
  const s = light.shadow
  s.mapSize.set(2048, 2048)
  Object.assign(s.camera, {
    left: -50,
    right: 50,
    top: 42,
    bottom: -42,
    near: 1,
    far: 265,
  })
  s.normalBias = 0.035
  s.bias = -0.00016
  s.radius = 1.6
  scene.add(light, light.target)
  const sea = new T.Mesh(
    new T.PlaneGeometry(1700, 1700, mapped ? 208 : 1, mapped ? 208 : 1),
    new T.ShaderMaterial({
      uniforms: {
        time: { value: 0 },
        tex: { value: noise },
        sun: { value: sunDir },
      },
      vertexShader: `varying vec3 w;void main(){w=(modelMatrix*vec4(position,1.)).xyz;gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);}`,
      fragmentShader: `varying vec3 w;uniform sampler2D tex;uniform float time;uniform vec3 sun;
    void main(){
      vec2 p=w.xz;
      float a=texture2D(tex,p*vec2(.017,.004)-time*.003).r;
      float b=texture2D(tex,p*vec2(.038,.012)+time*.005).r;
      float c=texture2D(tex,p*vec2(.074,.02)-time*.007).r;
      vec3 eye=normalize(cameraPosition-w);
      vec3 n=normalize(vec3((a+b+c-1.5)*.19,1.,(c-a)*.21));
      vec3 r=reflect(-eye,n);
      float spec=pow(max(0.,dot(r,sun)),140.);
      vec3 col=mix(vec3(.035,.29,.35),vec3(.07,.20,.33),a*.6+b*.4);
      col+=vec3(1.,.56,.18)*(spec*.69+pow(max(0.,dot(r,sun)),18.)*.45);
      col=mix(col,vec3(1.,.59,.45),smoothstep(65.,620.,length(cameraPosition-w))*.92);
      float beach= -51.+13.*(cos(p.y/83.)-1.)+6.*sin(p.y/149.);
      float edge=p.x-beach+.75*sin(time*1.2+p.y*.14)+a+b;
      col=mix(col,vec3(1.,.91,.8),smoothstep(-3.,.1,edge)*.8);
      if(edge>0.)discard;
      gl_FragColor=vec4(col,1.);
      #include <colorspace_fragment>
    }`,
    }),
  )
  if (mapped) {
    sea.material.fragmentShader = sea.material.fragmentShader.replace(
      /float beach=[^]*?discard;/,
      '',
    )
    scene.fog.density = 0.0046
    configureDaylight(s, renderer.capabilities.maxTextureSize)
    scene.userData.sunShadow = s
    scene.userData.selectSun = coastalSun(scene, light, renderer.capabilities.maxTextureSize)
  }
  if (mapped) {
    // A dense centre patch pushes the triangles out towards the horizon.
    const grid = sea.geometry.attributes.position
    for (let i = 0; i < grid.count; i++) {
      const scale = (v) => v * (0.036 + 0.964 * (v / 850) ** 2)
      grid.setXY(i, scale(grid.getX(i)), scale(grid.getY(i)))
    }
    sea.material.side = T.DoubleSide
    scene.userData.water = sea.material
  }
  sea.rotation.x = -Math.PI / 2
  scene.add(sea)
  const cycle = mapped
    ? atmosphere(scene, material, sea, hemi, light, cube, renderer)
    : null
  return (p, t, hour, vehicle) => {
    dome.position.copy(p)
    sea.position.set(
      mapped ? p.x : -490,
      -0.32 -
        (vehicle?.coastline
          ? ridge.height(vehicle.s) || coastElevation(vehicle.s)
          : 0),
      p.z,
    )
    sea.material.uniforms.time.value = t
    light.target.position.set(Math.round(p.x), 0, Math.round(p.z))
    if (mapped) cycle(p, hour, vehicle)
    else
      light.position
        .copy(light.target.position)
        .addScaledVector(new T.Vector3(-0.83, 0.51, -1), 98)
  }
}
