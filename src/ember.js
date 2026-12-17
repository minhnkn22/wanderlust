import { smokePose } from './rituals'
import * as T from 'three'
import { paint } from './geometry'

// A standard 84 mm cylinder. The mouth end is along the palm normal.
// Both index and middle fingers close over the same point on the filter.
export function cigarette(hand, item) {
  const group = new T.Group()
  hand.add(group)
  if (!item) {
    item = (geometry, material, x, y, z, parent) => {
      const mesh = new T.Mesh(geometry, material)
      parent.add(mesh)
      mesh.position.set(x, y, z)
      return mesh
    }
    group.rotation.x = Math.PI / 2
  } else {
    group.position.set(0.019, 0.0095, -0.146)
    group.rotation.z = Math.PI / 2 - 0.1
  }
  const paper = paint(128, 512, (c) => {
    c.fillStyle = '#eae7db'
    c.fillRect(0, 0, 128, 512)
    for (let i = 0; i < 512; i += 5) {
      c.fillStyle = 'rgba(122,99,75,.16)'
      c.fillRect(0, i, 128, 1)
    }
    c.fillStyle = '#bf8347'
    c.fillRect(0, 365, 128, 147)
    for (let i = 0; i < 900; i++) {
      c.fillStyle = i % 3 ? '#fed28a88' : '#6f3a1877'
      c.fillRect(
        Math.random() * 128,
        365 + Math.random() * 147,
        1 + Math.random() * 4,
        2,
      )
    }
    c.fillStyle = '#9a7437'
    c.fillRect(0, 348, 128, 6)
  })
  const body = item(
    new T.CylinderGeometry(0.00395, 0.00395, 0.081, 26),
    new T.MeshStandardMaterial({ map: paper }),
    0,
    0.019,
    0,
    group,
  )
  const ember = new T.MeshStandardMaterial({
    color: 0x482016,
    emissive: 0xff4909,
  })
  const coal = item(
    new T.CylinderGeometry(0.0035, 0.004, 0.003, 22),
    ember,
    0,
    0.06,
    0,
    group,
  )
  const ash = item(
    new T.IcosahedronGeometry(0.0038, 1),
    new T.MeshStandardMaterial({ color: 0x766e68, flatShading: true }),
    0,
    0.062,
    0,
    group,
  )
  return (c) => {
    group.visible = !!c
    const age = c?.age || 0,
      { draw: lift, ember: heat } = smokePose(c)
    coal.visible = ash.visible = heat > 0.02
    const burnt = (c?.burn || 0) * 0.053
    // Keep the filter its real length as the unburnt paper recedes.
    paper.repeat.y = 1 - burnt / 0.081
    body.scale.y = 1 - burnt / 0.081
    body.position.y = 0.019 - burnt * 0.5
    coal.position.y = 0.06 - burnt
    ember.emissiveIntensity =
      heat * (0.32 + lift * 2.8 + 0.09 * Math.sin(14 * age))
    ash.scale.y = 0.36 + (burnt % 0.005) * 145
    ash.position.y = coal.position.y + 0.0024
    return new T.Vector3(0, ash.position.y, 0)
      .applyQuaternion(group.quaternion)
      .add(group.position)
  }
}

// An expanding translucent ribbon. Two turbulent filaments split and
// reconnect in the wake, with drift toward the open driver's window.
export function vapor(root) {
  const uniforms = {
    fade: { value: 1 },
    age: { value: 0 },
    breeze: { value: 0 },
  }
  const m = new T.ShaderMaterial({
    uniforms,
    transparent: true,
    depthWrite: false,
    side: T.DoubleSide,
    vertexShader: `varying vec2 v;uniform float breeze;
      void main(){
       v=uv;
       vec4 o=modelViewMatrix*vec4(-.22*breeze*uv.y,.262*uv.y,.12*breeze*uv.y*uv.y,1.);
       o.x+=(uv.x-.5)*(.036+.128*uv.y);
       gl_Position=projectionMatrix*o;
      }`,
    fragmentShader: `varying vec2 v;uniform float age,breeze,fade;
      void main(){
        float h=v.y,t=age*(1.8+breeze*2.);
        float a=h*14.-t;
        float q=(v.x-.5)*17.-1.6*sin(a)*sin(h*4.)-.76*sin(2.15*a)*h-.48*sin(h*36.-t*1.8)*h;
        float width=.29+h*1.38;
        float cloud=.17*exp(-q*q/(width*width))+.047*exp(-abs(q)*.72);
        q+=sin(h*19.-t*1.62)*3.*h;
        cloud+=.11*exp(-q*q/(width*width))*(.64+.36*cos(h*34.-t));
        gl_FragColor=vec4(.67,.72,.79,fade*cloud*pow(1.-h,1.55)*smoothstep(0.,.022,h));
        #include <colorspace_fragment>
      }`,
  })
  const plume = new T.Mesh(new T.PlaneGeometry(1, 1, 1, 12), m)
  root.add(plume)
  return (t, time, p) => {
    plume.visible = !!t.smoking && !!p && (!t.cig || t.cig.age > 1)
    if (!plume.visible) return
    plume.position.copy(p)
    uniforms.fade.value = t.opacity ?? 1
    uniforms.age.value = time
    uniforms.breeze.value = t.aperture
  }
}

export function lighter(parent) {
  const group = new T.Group()
  parent.add(group)
  group.visible = false
  const metal = new T.MeshStandardMaterial({
    color: 0xb1ad9d,
    roughness: 0.31,
    metalness: 0.82,
  })
  function add(geo, y, mat) {
    const m = new T.Mesh(geo, mat)
    group.add(m)
    m.position.y = y
    return m
  }
  const body = add(
    new T.CylinderGeometry(0.012, 0.012, 0.061, 22),
    -0.041,
    new T.MeshStandardMaterial({ color: 0x9d3312, roughness: 0.32 }),
  )
  body.scale.z = 0.64
  add(new T.CylinderGeometry(0.012, 0.012, 0.011, 20), -0.01, metal).scale.z =
    0.67
  add(
    new T.CylinderGeometry(0.004, 0.004, 0.009, 22),
    -0.003,
    metal,
  ).rotation.x = Math.PI / 2
  const flame = [0xff9024, 0xffffbb, 0x52bfff].map((color, i) => {
    const m = add(
      new T.SphereGeometry(0.006 - i * 0.0014, 14, 12),
      0.012 - i * 0.004,
      new T.MeshBasicMaterial({
        color,
        toneMapped: false,
        transparent: true,
        opacity: i ? 0.88 : 0.65,
        depthWrite: false,
        blending: T.AdditiveBlending,
      }),
    )
    m.renderOrder = 5 + i
    return m
  })
  return (c, tip) => {
    const { light, flame: f } = smokePose(c)
    group.visible = light > 0.001
    if (!group.visible) return
    group.position.copy(tip)
    group.position.y -= 0.021 + 0.21 * (1 - light)
    group.rotation.z = -0.09
    for (const [i, m] of flame.entries()) {
      m.visible = f > 0.01
      m.scale.y = f * (2.44 + 0.4 * Math.sin(c.age * 65) - i * 0.4)
      m.rotation.z = 0.18 * Math.sin(c.age * 42)
    }
    return group.position.clone().add(new T.Vector3(0, -0.044, 0))
  }
}
