import * as T from 'three'
import { unpack } from './unpack'
import data from './assets/ranges.bin?inline&url'
import pack from './data/ranges.json'
import { rangeGrid, rangePatch } from './rangeGrid'
export const rangeState = { value: 0 }
let grid
const uniforms = {
  rangeSun: { value: new T.Vector3() },
  air: { value: new T.Color() },
  climate: { value: new T.Vector4() },
  extinction: { value: 0 },
}
const ridges = new T.ShaderMaterial({
  uniforms,
  side: T.DoubleSide,
  vertexShader: `
    varying vec3 slope,ray,geo;
    attribute float nearHeight;
    void main(){
      vec4 wp=modelMatrix*vec4(position,1.);
      ray=wp.xyz-cameraPosition;
      float edge=max(abs(ray.x),abs(ray.z));
      // Feather into the streamed contact tiles. No hard rim crossing the road.
      // The same fixed location always has the same height at the same
      // viewing distance, including the frames either side of a cell swap.
      float heightOffset=(nearHeight-position.y)*(1.-smoothstep(662.,942.,edge));
      ray.y+=heightOffset;
      float inset=1.-smoothstep(400.,555.,edge);
      ray.y-=inset*inset*112.;
      slope=normal;
      geo=vec3(mod(modelMatrix[3].x,8192.)+position.x,position.y+heightOffset,mod(modelMatrix[3].z,8192.)+position.z);
      vec4 mv=vec4(mat3(viewMatrix)*ray,1.);
      gl_Position=projectionMatrix*mv;
      // Reserve the last part of the depth buffer for distant relief. This
      // keeps the near projection and all vehicle/cabin precision untouched.
      if(-mv.z>820.){
        float t=-mv.z-820.;
        mv.z=-820.-272.*t/(t+540.);
        vec4 depth=projectionMatrix*mv;
        gl_Position.z=depth.z/depth.w*gl_Position.w;
      }
    }`,
  fragmentShader: `
    varying vec3 slope,ray,geo;
    uniform vec3 rangeSun,air;
    uniform vec4 climate;
    uniform float extinction;
    float hash(vec2 a){
      vec3 p=fract(vec3(a.xyx)*vec3(.1031,.1030,.0973));
      p+=dot(p,p.yzx+33.33);
      return fract((p.x+p.y)*p.z);
    }
    float noiseR(vec2 p,float cells){
      vec2 g=floor(p),w=fract(p);w=w*w*(3.-2.*w);
      vec4 uv=mod(vec4(g,g+1.),cells);
      return mix(mix(hash(uv.xy),hash(uv.zy),w.x),mix(hash(uv.xw),hash(uv.zw),w.x),w.y);
    }
    void main(){
      float d=length(ray);
      float edge=max(abs(ray.x),abs(ray.z));
      if(edge<386.||geo.y<.1||d>5350.)discard;
      vec3 n=normalize(slope);
      float day=climate.x, warm=climate.y, cloud=climate.z;
      vec2 uv=(geo.xz+geo.y*vec2(.27,-.36))/8192.;
      float soft=noiseR(uv*32.,32.);
      float detail=noiseR(uv*184.,184.);
      float grain=noiseR(uv*728.,728.);
      float scrub=smoothstep(.22,.69,soft*.55+.18*detail+.2*n.z+.25*(1.-n.y)+.15);
      vec3 rock=mix(vec3(.27,.214,.129),vec3(.063,.095,.049),scrub);
      rock=mix(rock,vec3(.204,.172,.146),1.-smoothstep(.53,.86,n.y));
      rock*=.52+.49*detail+.38*grain;
      float direct=max(0.,dot(n,rangeSun))*climate.w;
      vec3 sun=mix(vec3(1.24,1.14,1.02),vec3(1.9,.94,.46),warm);
      vec3 land=rock*((.08+.42*day)*vec3(.72,.84,1.)+sun*direct)*(.11+.89*day);
      // Distant ridges in marine air lose contrast from the foot up.
      float mist=day*(1.-smoothstep(25.,360.,geo.y))*smoothstep(540.,2250.,d);
      land*=mix(vec3(.77,.83,.88),vec3(1.08,1.04,.97),smoothstep(.25,.73,soft+.13*detail));
      land=mix(land,air*(.86+.11*warm),mist*(.14+.25*cloud));
      float scatter=pow(max(0.,dot(ray/d,rangeSun)),5.)*(1.-cloud);
      float path=(.88+scatter*.46)*d;
      float veil=1.-exp(-path*.000424-max(0.,extinction-.0016)*d);
      vec3 haze=air*(.88+.12*smoothstep(400.,3200.,d))+day*scatter*vec3(.106,.063,.035);
      vec3 color=mix(land,haze,min(.994,veil));
      gl_FragColor=vec4(color,1.);
      #include <colorspace_fragment>
    }`,
})
export function mountains(i, j, ground, near) {
  grid ??= rangeGrid(pack, unpack(data))
  const cx = i * 320,
    cz = j * 320
  const { points, fine, indices } = rangePatch(grid, ground, cx, cz, near)
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.BufferAttribute(points, 3))
  g.setAttribute('nearHeight', new T.BufferAttribute(fine, 1))
  g.setIndex(new T.BufferAttribute(indices, 1))
  g.computeVertexNormals()
  const mesh = new T.Mesh(g, ridges)
  mesh.name = near ? 'Foothills' : 'Coastal ranges'
  mesh.position.set(cx, 0, cz)
  mesh.frustumCulled = false
  mesh.onBeforeRender = (_, scene) => {
    const light = scene.userData.skyState
    if (!light || !scene.fog) return
    uniforms.rangeSun.value.copy(scene.userData.sun)
    uniforms.climate.value.set(
      light.day,
      light.sunset,
      light.cloud,
      light.direct,
    )
    uniforms.air.value.copy(scene.fog.color)
    uniforms.extinction.value = scene.fog.density
  }
  return mesh
}
