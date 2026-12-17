import * as T from 'three'
import { wet, seconds } from './weather'
import { nighttime } from './environment'

// Two expanding ribbons of mist per axle. All nearby vehicles share one batch.
export function wheelSpray(scene, capacity) {
  const count = 28,
    quad = new T.PlaneGeometry(1, 1)
  const g = new T.InstancedBufferGeometry()
  g.index = quad.index
  g.setAttribute('position', quad.attributes.position)
  g.setAttribute('uv', quad.attributes.uv)
  const attr = (size) =>
    new T.InstancedBufferAttribute(
      new Float32Array(capacity * count * size),
      size,
    ).setUsage(T.DynamicDrawUsage)
  const track = attr(4),
    flow = attr(2)
  g.setAttribute('track', track)
  g.setAttribute('flow', flow)
  const material = new T.ShaderMaterial({
    uniforms: { seconds, wet, night: nighttime },
    transparent: true,
    depthWrite: false,
    vertexShader: `
 attribute vec4 track;
 attribute vec2 flow;
 uniform float seconds,wet,night;
 varying vec2 mistUV;
 varying vec4 tint;
 void main(){
 float n=float(gl_InstanceID);
 vec3 seed=fract(sin((n+2.)*vec3(39.876,8.319,16.114))*6758.);
 float age=fract(seconds*(1.95-.54*flow.x)+floor(n*.5)/14.+.051*seed.z);
 float side=mod(n,2.)*2.-1.;
 vec2 axis=track.zw;
 vec2 at=track.xy+axis*(1.66+age*(1.55+flow.x*5.9));
 at+=vec2(axis.y,-axis.x)*(side*(.79+age*.61)+(seed.x-.5)*(.29+age*1.63));
 float size=.48+age*1.78;
 vec4 eye=modelViewMatrix*vec4(at.x,.13+age*(.31+.36*seed.y),at.y,1.);
 eye.xy+=position.xy*size*vec2(1.35,.66);
 gl_Position=projectionMatrix*eye;
 mistUV=uv*2.-1.;
 vec3 col=mix(vec3(.75,.80,.84),vec3(.21,.26,.32),night)+night*(.24+.55*flow.y)*exp(-age*5.)*vec3(1.,.055,.017);
 tint=vec4(col,wet*flow.x*.155*(1.-age)*smoothstep(.0,.07,age)*(1.-smoothstep(45.,78.,-eye.z)));
 }
 `,
    fragmentShader: `
 varying vec2 mistUV;
 varying vec4 tint;
 void main(){
 float mask=max(0.,1.-dot(mistUV,mistUV));
 gl_FragColor=vec4(tint.rgb,tint.a*mask*mask);
 #include <tonemapping_fragment>
 #include <colorspace_fragment>
 }
 `,
  })
  const haze = new T.Mesh(g, material)
  haze.frustumCulled = false
  haze.visible = false
  scene.add(haze)
  return (player, speed, traffic, eye) => {
    let j = 0
    function add(root, v) {
      if (v < 3 || root.position.distanceToSquared(eye) > 6400) return
      const a = root.rotation.y,
        power = T.MathUtils.smoothstep(v, 3, 32)
      const x = Math.sin(a),
        z = Math.cos(a)
      for (let k = 0; k < count; k++, j++) {
        track.setXYZW(j, root.position.x, root.position.z, x, z)
        flow.setXY(j, power, root.userData.braking ? 1 : 0)
      }
    }
    if (wet.value > 0.045) {
      if (player) add(player, speed)
      for (const t of traffic) if (t.root.visible) add(t.root, t.speed)
    }
    haze.visible = j > 0
    g.instanceCount = j
    if (j) track.needsUpdate = flow.needsUpdate = true
  }
}
