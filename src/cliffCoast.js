import * as T from 'three'
import { Batch, rand } from './geometry.js'
import { seaArch, sandstone } from './parkArt.js'
import { coastalScan } from './headlands.js'
import { terrainFor } from './cliffGrade.js'
import { ramp } from './swell.js'
import {
  section,
  surfBreak,
  breakWidth,
  waveCount,
  edgeDistance,
} from './cliffBreak.js'
import sandMap from './assets/coast_sand_02.webp?inline'
import lace from './assets/spindrift.webp?inline'

const water = -0.32
const texture = (file) => {
  const tex = new T.TextureLoader().load(file)
  tex.wrapS = tex.wrapT = T.RepeatWrapping
  tex.anisotropy = 4
  return tex
}
const beach = texture(sandMap)
beach.colorSpace = T.SRGBColorSpace
const sand = new T.MeshStandardMaterial({
  map: beach,
  vertexColors: true,
  side: T.DoubleSide,
  roughness: 0.76,
})
const foam = texture(lace)

// The terrain scan is mossy. Keep its fissures, then tint the stone in
// horizontal beds and desaturate vegetation patches under the salt spray.
const beds = sandstone.clone()
beds.onBeforeCompile = (shader) => {
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <map_fragment>',
    `
    #include <map_fragment>
    float r=dot(diffuseColor.rgb,vec3(.29,.57,.14));
    float shell=vMapUv.y*32.+sin(vMapUv.x*2.4)*.37+.8*r;
    float seam=sin(shell)+.6*sin(2.3*shell+.7*r)+.33*cos(5.21*shell);
    float stratum=1.+.16*seam*(1.-smoothstep(.9,3.,fwidth(shell)));
    diffuseColor.rgb=mix(diffuseColor.rgb,vec3(1.41,1.09,.77)*r,.95)*stratum;
  `,
  )
}
beds.customProgramCacheKey = () => 'stratified-bluff-v1'

// Reuse the through-arch control mesh. Give this remnant a broad blocky
// shoulder, a low round opening, a salt-white crown and a dark wave cut.
function remnant(
  parent,
  [x, z],
  { angle, width, depth, height },
  low,
  clock,
  night,
) {
  const group = new T.Group()
  group.position.set(x, water, z)
  group.rotation.y = angle
  parent.add(group)
  const mesh = seaArch(
    group,
    0,
    ({ cs, sn, c, s, layers, fissure, u, h, w }) => {
      // An eroded rectangular cap surrounds a smaller offset oval tunnel.
      const front = (1 + c) * 0.5,
        shoulder = Math.sign(cs) * Math.abs(cs) ** 0.42
      const upper = 11.8 * sn ** 0.41 - 2.0
      const a =
        (13.6 * shoulder + 0.46 * sn) * front +
        (-3.53 + 3.08 * cs) * (1 - front)
      const y = upper * front + (4.91 * sn - 1.68) * (1 - front)
      const chip =
        0.18 * Math.sin(4.7 * u + 2 * w) + 0.142 * Math.sin(7 * w + 3 * h)
      const shelf = 0.93 * ramp(3.3, 1.4, y) * Math.sign(cs)
      return [
        a + fissure + chip + 1.05 * layers + shelf,
        y + 0.92 * layers + chip + 0.36 * cs,
        w - 17 + s * 0.52 * chip + fissure,
      ]
    },
  )
  mesh.material = beds
  mesh.name = 'Sea arch'
  const g = mesh.geometry,
    { position: p, color: c, uv } = g.attributes
  for (let i = 0; i < p.count; i++) {
    const h = p.getY(i),
      a = p.getX(i),
      w = p.getZ(i)
    const lichen =
      1 + 3.36 * ramp(6.55, 8.24, h + 0.43 * Math.cos(0.9 * a + 0.32 * w))
    const tint =
      (0.68 + 0.16 * Math.sin(h * 3.6 + 0.28 * a)) *
      (0.24 + 0.76 * ramp(0.26, 1.77, h)) *
      lichen
    uv.setXY(i, 0.14 * a + 0.085 * w, 0.136 * h + 0.005 * a)
    c.setXYZ(i, tint, tint * 1.19, tint * 1.9)
  }
  g.computeBoundingBox()
  const bounds = g.boundingBox
  const ctr = bounds.getCenter(new T.Vector3())
  const d = bounds.getSize(new T.Vector3())
  g.translate(-ctr.x, 0, -ctr.z)
  g.scale(width / d.x, (height ?? 8) / bounds.max.y, depth / d.z)
  g.computeVertexNormals()
  // Contact shadow and advected backwash around the two abutments.
  const contact = new T.Mesh(
    new T.PlaneGeometry(width * 2.1, depth * 2.82),
    new T.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      uniforms: { foam: { value: foam }, clock, night },
      vertexShader: `
      varying vec2 p;
      void main(){
        p=(uv-.5)*vec2(2.1,2.82);
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
      fragmentShader: `
      uniform sampler2D foam;
      uniform float clock,night;
      varying vec2 p;
      void main(){
        vec3 lace=texture2D(foam,p*vec2(2.1,1.1)+vec2(clock*.014,clock*.11)).rgb;
        float n=texture2D(foam,p*8.+.18*lace.rg+vec2(-.1*clock,.054*clock)).g;
        float a=length((p-vec2(-.34,.19))*vec2(4.9,2.32));
        float b=length((p-vec2(.25,-.13))*vec2(3.1,2.08));
        float q=min(a,b)+.33*(lace.r-.5)+.06*n;
        float shade=(1.-smoothstep(.76,1.67,q))*.87;
        float foamLine=smoothstep(.6,1.11,lace.r+.42*n+.14*sin(clock*1.4+q*3.));
        vec3 rgb=mix(vec3(.002,.028,.036),vec3(.72,.81,.83)*(1.-night*.96),foamLine);
        gl_FragColor=vec4(rgb,shade);
        #include <colorspace_fragment>
      }`,
    }),
  )
  contact.rotation.x = -Math.PI * 0.5
  contact.position.y = 0.146
  group.add(contact)
  if (low) return
  const rng = rand(12344),
    b = new Batch()
  // Pick the highest sampled point in a cell instead of raycasting
  // against the complete arch once per bird on the main thread.
  const top = new Map()
  for (let i = 0; i < p.count; i++) {
    const h = p.getY(i)
    if (h < height * 0.81) continue
    const cell =
      Math.round(p.getX(i) * 0.81) + 100 * Math.round(p.getZ(i) * 0.83)
    const old = top.get(cell)
    if (!old || old[1] < h) top.set(cell, [p.getX(i), h, p.getZ(i)])
  }
  for (const [u, h, v] of top.values()) {
    if (rng() > 0.58) continue
    const sign = rng() < 0.38 ? 1 : -1,
      tone = rng() > 0.21 ? 0x242126 : 0xdad6c4
    b.pole(
      [u - 0.18 * sign, h + 0.056, v],
      [u + 0.12 * sign, h + 0.22, v],
      0.056,
      0.11,
      tone,
      5,
    )
    b.pole(
      [u + 0.1 * sign, h + 0.16, v],
      [u + 0.16 * sign, h + 0.34, v],
      0.07,
      0.054,
      tone,
      5,
    )
    b.pole(
      [u + 0.16 * sign, h + 0.34, v],
      [u + 0.28 * sign, h + 0.32, v],
      0.04,
      0.014,
      0xa4783a,
      4,
    )
  }
  b.mesh(group)
}

// d is continuous along the walked lip. Subdivide every survey span and
// share its end frame with the next band to prevent holes at chunk seams.
function edgeFrames(site, step, cap) {
  const frames = []
  const sandDist = edgeDistance(site.beaches ?? [], 14, true)
  const pocket = (x, z) => ramp(14, 1, sandDist(x, z))
  let base = 0
  for (let i = 1; i < site.coast.length; i++) {
    const [x, z] = site.coast[i - 1],
      [u, v] = site.coast[i]
    const l = Math.hypot(u - x, v - z),
      n = Math.ceil(l / step)
    for (let j = 0; j < n; j++)
      frames.push({
        x: x + ((u - x) * j) / n,
        z: z + ((v - z) * j) / n,
        d: base + (l * j) / n,
      })
    base += l
  }
  const [x, z] = site.coast.at(-1)
  frames.push({ x, z, d: base })
  if (cap) {
    // Suppress open cliff faces beyond a clipped terrain cap, e.g. where a
    // neighbouring strand takes over. The cap and this layer use local XZ.
    if (!cap.boundingBox) cap.computeBoundingBox()
    const { min, max } = cap.boundingBox
    for (const sign of [1, -1]) {
      const i = sign === 1 ? 0 : frames.length - 1
      let j = i
      while (frames[j] && (frames[j].x < min.x || frames[j].x > max.x))
        j += sign
      if (j === i || !frames[j]) continue
      const p = frames[j - sign],
        q = frames[j]
      const clip = p.x < min.x ? min.x : max.x
      const f = (clip - p.x) / (q.x - p.x)
      p.x = clip
      p.z += f * (q.z - p.z)
      p.d += f * (q.d - p.d)
      if (sign === 1) frames.splice(0, j - 1)
      else frames.splice(j + 2)
    }
  }
  const terrain = terrainFor(site),
    seaward = -(site.seaSide ?? -1)
  frames.forEach((p, i) => {
    const a = frames[i - 1] ?? p,
      b = frames[i + 1] ?? p
    const norm = Math.hypot(a.z - b.z, b.x - a.x) || 1
    p.nx = (seaward * (b.z - a.z)) / norm
    p.nz = (seaward * (a.x - b.x)) / norm
    p.h = terrain(p.x - 0.02 * p.nx, p.z - 0.02 * p.nz) + 0.015
    p.beach = pocket(p.x, p.z)
  })
  return frames
}

// Distance from rim / outward relief / ambient light. Narrow dark grooves
// alternate with sunlit shelves over a wider marine terrace.
const profile = [
  [0, 0, 1.03],
  [0.035, 0.31, 1.07],
  [0.05, 0.28, 0.43],
  [0.061, 0.26, 0.55],
  [0.16, 0.71, 1.13],
  [0.21, 0.42, 0.51],
  [0.238, 0.59, 1.12],
  [0.3, 0.41, 0.68],
  [0.42, 0.96, 1.06],
  [0.45, 0.48, 0.43],
  [0.52, 0.42, 0.66],
  [0.58, 0.63, 0.92],
  [0.62, 0.53, 0.48],
  [0.68, 1.13, 1.18],
  [0.755, 0.9, 0.55],
  [0.84, 0.65, 0.34],
  [0.87, 1.81, 0.74],
  [0.89, 2.26, 0.62],
  [0.946, 2.55, 0.29],
  [1.23, 2.84, 0.18],
]

function exposedBand(group, rows, low, shore, style) {
  const p = [],
    c = [],
    uv = [],
    idx = []
  let levels = shore
    ? [0, 0.27, 0.57, 0.76, 0.93, 1.22]
    : low
      ? profile.filter((_, i) => [0, 1, 4, 6, 9, 13, 15, 17, 19].includes(i))
      : profile
  if (!shore && style.cliffProfile) levels = style.cliffProfile(low)
  const stride = levels.length
  let visible = false
  for (let i = 0; i < rows.length; i++) {
    const { x, z, d, nx, nz, h, beach } = rows[i]
    if (beach > 0.01) visible = true
    const joint =
      0.55 * Math.sin(d * 0.47 + 0.78 * Math.cos(0.079 * d)) +
      0.37 * Math.sin(d * 1.71) +
      0.46 * Math.sin(d * 0.181)
    const notch =
      1 - Math.pow(Math.max(0, Math.cos(d * 0.62 + 0.48 * joint)), 12)
    for (let j = 0; j < stride; j++) {
      if (i && j) {
        const k = i * stride + j
        idx.push(k - stride - 1, k - 1, k, k, k - stride, k - stride - 1)
      }
      if (shore) {
        const f = levels[j]
        const r =
          -0.33 + f * beach * (9.8 + 1.37 * Math.sin(d * 0.094) + 0.82 * joint)
        const y = water - 1.1 + beach * (2.75 - 2.12 * f + 0.072 * joint)
        const tint =
          (0.58 + 0.73 * ramp(0, 1.2, y - water)) *
          (0.58 + 0.54 * ramp(1.8, 5, r))
        p.push(x + r * nx, y, z + r * nz)
        c.push(1.38 * tint, 1.41 * tint, 1.5 * tint)
        uv.push(0.127 * d, 0.127 * r)
      } else {
        const [f, a, shade] = levels[j],
          g = ramp(0, 0.24, f)
        const crack =
          0.23 * Math.sin(0.91 * d + f * 7) + 0.17 * Math.sin(2.7 * d + f * 38)
        const r =
          (a * (1 + 0.42 * joint) + g * (crack + 0.86 * notch)) *
          (1 - 0.72 * beach)
        const y =
          h -
          f * (h - water) +
          g *
            (0.18 * joint +
              0.24 * Math.sin(0.13 * d + f) +
              0.41 * Math.sin(0.033 * d) +
              0.11 * crack)
        const tint = shade * (0.54 + 0.41 * notch + 0.26 * joint + 0.31 * crack)
        p.push(x + nx * r, y, z + nz * r)
        c.push(1.28 * tint, 1.27 * tint, 1.88 * tint)
        uv.push(
          0.187 * d + 0.094 * r + 0.22 * Math.cos(0.27 * d),
          0.295 * y - 0.004 * d + 0.06 * Math.cos(0.064 * d),
        )
      }
    }
  }
  if (shore && !visible) return
  const g = new T.BufferGeometry()
  if (style.flipWinding) idx.reverse()
  g.setIndex(idx)
  for (const [name, array, n] of [
    ['position', p, 3],
    ['color', c, 3],
    ['uv', uv, 2],
  ])
    g.setAttribute(name, new T.Float32BufferAttribute(array, n))
  g.computeVertexNormals()
  const m = new T.Mesh(g, shore ? (style.sand ?? sand) : (style.rock ?? beds))
  m.name = shore ? 'Cove apron' : 'Bluff beds'
  m.receiveShadow = true
  group.add(m)
}

function reef(group, rows, low) {
  const { g, mat } = coastalScan('reef')
  if (!g.boundingBox) g.computeBoundingBox()
  const bounds = g.boundingBox,
    size = bounds.getSize(new T.Vector3())
  const rng = rand(3245 + Math.floor(rows[0].d))
  const items = []
  let last = -1e3
  for (const { x, z, d, nx, nz, beach } of rows) {
    if (d - last < (low ? 56 : 24) || beach > 0.16 || rng() > 0.28) continue
    last = d
    const h = 0.82 + 3.81 * rng() ** 3,
      w = 6.4 + 12 * rng(),
      r = 3.8 + 6.9 * rng()
    const s = new T.Vector3(
      w / size.x,
      (h + 0.95) / size.y,
      (w * 0.76) / size.z,
    )
    const angle = Math.atan2(nx, nz) + 0.8 * (rng() - 0.5)
    items.push(
      new T.Matrix4()
        .makeRotationY(angle)
        .scale(s)
        .setPosition(x + nx * r, water - 0.95 - bounds.min.y * s.y, z + nz * r),
    )
  }
  if (items.length) {
    const rocks = new T.InstancedMesh(g, mat, items.length)
    items.forEach((m, i) => rocks.setMatrixAt(i, m))
    rocks.name = 'Intertidal reef'
    rocks.receiveShadow = true
    group.add(rocks)
  }
}

function train(group, center, low) {
  const n = low ? 36 : 72,
    stride = section.length,
    count = (n + 1) * stride * waveCount
  const pos = new T.BufferAttribute(new Float32Array(count * 3), 3).setUsage(
    T.DynamicDrawUsage,
  )
  const uv = new T.BufferAttribute(new Float32Array(count * 2), 2)
  const density = new T.BufferAttribute(
    new Float32Array(count * 2),
    2,
  ).setUsage(T.DynamicDrawUsage)
  const index = []
  for (let k = 0, i = 0; k < waveCount; k++)
    for (let a = 0; a <= n; a++)
      for (let j = 0; j < stride; j++, i++) {
        uv.setXY(i, (a / n) * 16 + k * 3, section[j][0] * 0.14)
        if (a && j)
          index.push(i - stride - 1, i - 1, i, i, i - stride, i - stride - 1)
      }
  const g = new T.BufferGeometry()
  g.setAttribute('position', pos)
  g.setAttribute('uv', uv)
  g.setAttribute('foamFade', density)
  g.setIndex(index)
  g.boundingSphere = new T.Sphere(
    new T.Vector3(center[0], water, center[1]),
    105,
  )
  const m = new T.ShaderMaterial({
    uniforms: {
      foam: { value: foam },
      clock: { value: 0 },
      night: { value: 0 },
    },
    transparent: true,
    side: T.DoubleSide,
    depthWrite: false,
    forceSinglePass: true,
    vertexShader: `
     varying vec2 ripple,visibility;
     attribute vec2 foamFade;
     varying float mist;
     void main(){
       ripple=uv;
       visibility=foamFade;
       vec4 v=modelViewMatrix*vec4(position,1.);
       mist=1.-smoothstep(186.,398.,-v.z);
       gl_Position=projectionMatrix*v;
     }`,
    fragmentShader: `
     varying vec2 ripple,visibility;
     varying float mist;
     uniform sampler2D foam;
     uniform float clock,night;
     void main(){
       vec3 f=texture2D(foam,ripple+vec2(.08,-.16)*clock).rgb;
       vec3 n=texture2D(foam,3.21*ripple+f.br*.14+vec2(-.21,.32)*clock).rgb;
       float a=visibility.x+.5*(f.r-.5)+.34*(n.r-.5)+.12*(f.g+n.g-.7);
       float spray=smoothstep(.41,.98,a);
       vec3 face=mix(vec3(.005,.046,.067),vec3(.032,.304,.247),smoothstep(.1,.88,a+.3*f.g));
       vec3 c=mix(face,vec3(.78,.91,.93)*(.7+.45*n.r),spray);
       c*=mix(vec3(1.),vec3(.036,.07,.119),night);
       gl_FragColor=vec4(c,visibility.y*mist*(.59+.31*spray));
       #include <colorspace_fragment>
     }`,
  })
  const mesh = new T.Mesh(g, m)
  mesh.name = 'Point break'
  group.add(mesh)
  return (x, z, t, night) => {
    mesh.visible = Math.hypot(x - center[0], z - center[1]) < 488
    if (!mesh.visible) return
    m.uniforms.clock.value = t
    m.uniforms.night.value = night
    for (let k = 0, i = 0; k < waveCount; k++)
      for (let a = 0; a <= n; a++) {
        const u = (a / n - 0.5) * breakWidth
        const wave = surfBreak(center, t, u, k)
        const white = ramp(-7, 5, breakWidth * (wave.age - 0.5) - u)
        const jitter =
          0.12 * Math.sin(0.9 * u - 2 * t) + 0.08 * Math.sin(3 * u + 3.5 * t)
        for (const [f, h, v] of section) {
          const foaminess = v + (f >= 0 ? 0.33 : 0.13) * white + jitter
          pos.setXYZ(
            i,
            wave.x + 0.169182 * f,
            water + (wave.y - water) * h + jitter * 0.25,
            wave.z - 0.985585 * f,
          )
          density.setXY(i++, foaminess, wave.fade * ramp(0.02, 0.38, h))
        }
      }
    pos.needsUpdate = density.needsUpdate = true
  }
}

// Short veils of spray follow the swell clock and shear along the cliff
// tangent. A single instanced batch across the route, transparent at range.
function spindrift(root, frames, site, clock, night) {
  const unit = new T.PlaneGeometry(1, 1),
    g = new T.InstancedBufferGeometry()
  g.index = unit.index
  for (const name of ['position', 'uv'])
    g.setAttribute(name, unit.attributes[name])
  const at = [],
    dynamics = [],
    rng = rand(372971)
  let previous = -1e3
  for (const { x, z, d, nx, nz, beach } of frames) {
    if (d - previous < 19 || beach > 0.42 || rng() > 0.11) continue
    previous = d
    const p = x + 4.32 * nx,
      q = z + 4.32 * nz,
      u = 0.963 * (site.anchor.x + p) - 0.27 * (site.anchor.z + q)
    for (let i = 0; i < 8; i++) {
      const j = rng() * 5 - 2.5
      at.push(p + nz * j, q - nx * j, nx, nz)
      dynamics.push(u * 0.073, u * 0.194, rng(), rng())
    }
  }
  g.setAttribute(
    'edge',
    new T.InstancedBufferAttribute(new Float32Array(at), 4),
  )
  g.setAttribute(
    'seed',
    new T.InstancedBufferAttribute(new Float32Array(dynamics), 4),
  )
  g.instanceCount = at.length / 4
  const m = new T.ShaderMaterial({
    uniforms: { clock, night, foam: { value: foam } },
    transparent: true,
    depthWrite: false,
    vertexShader: `
      uniform float clock;
      attribute vec4 edge,seed;
      varying vec3 mist;
      void main(){
        float phase=.985*clock+1.49+.54*sin(seed.x+.27*clock)+.23*sin(seed.y-.39*clock);
        float age=fract(phase*.15915494+.12*seed.z)*2.9;
        float life=1.-smoothstep(.13,1.,age);
        vec2 d=edge.xy+edge.zw*age*seed.w+vec2(.46,.18)*age;
        vec4 p=modelViewMatrix*vec4(d.x,age*(1.-age)*(5.+7.*seed.w),d.y,1.);
        life*=1.-smoothstep(85.,240.,-p.z);
        p.xy+=position.xy*(.62+2.82*age)*vec2(1.56,1.);
        mist=vec3(uv,life*.72);
        gl_Position=life<.001?vec4(2.):projectionMatrix*p;
      }`,
    fragmentShader: `
      uniform sampler2D foam;
      uniform float clock,night;
      varying vec3 mist;
      void main(){
        float n=texture2D(foam,mist.xy*.62+vec2(.033*clock,-.17*clock)).r;
        float alpha=mist.z*(1.-smoothstep(.08,.52,length(mist.xy-.5)))*n;
        gl_FragColor=vec4(vec3(.73,.82,.85)*(1.-.95*night),alpha);
        #include <colorspace_fragment>
      }`,
  })
  const mesh = new T.Mesh(g, m)
  mesh.name = 'Impact mist'
  mesh.frustumCulled = false
  root.add(mesh)
}

// An orientation and scale wrap the shared crest shape without changing
// the controller on the original surfing routes. Local Z points offshore.
function orientedTrain(group, spec, low) {
  const {
    center: [x, z],
    angle,
    width,
    height,
  } = spec
  const local = new T.Group()
  local.position.set(x, water, z)
  local.rotation.y = angle
  local.scale.set(width / breakWidth, height, width / breakWidth)
  group.add(local)
  const shift = new T.Group()
  shift.position.y = -water
  local.add(shift)
  const update = train(shift, [0, 0], low)
  return (u, v, t, night) => update(u - x, v - z, t, night)
}

export function cliffCoast(root, site, low = false, overrides = {}) {
  const style = { flipWinding: site.seaSide === 1, ...overrides }
  const frames = edgeFrames(
    site,
    low ? (style.lowStep ?? 3.6) : (style.step ?? 1.32),
    root.userData.terrainCap,
  )
  const tiles = []
  for (let i = 0; i < frames.length - 1;) {
    let j = i + 1
    while (j < frames.length - 1 && frames[j].d - frames[i].d < 268) j++
    const rows = frames.slice(i, j + 1),
      group = new T.Group()
    group.name = 'Wave-cut shelf'
    exposedBand(group, rows, low, false, style)
    exposedBand(group, rows, low, true, style)
    const update = (style.reef ?? reef)(group, rows, low, site)
    root.add(group)
    const center = rows[rows.length >> 1]
    tiles.push({
      group,
      center,
      update,
      rocks: group.getObjectByName('Intertidal reef'),
    })
    i = j
  }
  const clock = { value: 0 },
    dark = { value: 0 }
  if (site.archProfile)
    remnant(root, site.points.arch, site.archProfile, low, clock, dark)
  if (!low) spindrift(root, frames, site, clock, dark)
  const breaks = (site.surf ?? []).map((id) =>
    train(root, site.points[id], low),
  )
  for (const spec of style.sets ?? [])
    breaks.push(orientedTrain(root, spec, low))
  return (x, z, time, night = 0) => {
    clock.value = time
    dark.value = night
    for (const { group, center, rocks, update } of tiles) {
      const range = Math.hypot(center.x - x, center.z - z)
      group.visible = range < (low ? 800 : 1110)
      if (group.visible) update?.(range, time, night)
      if (rocks) rocks.visible = range < (low ? 332 : 516)
    }
    for (const advance of breaks) advance(x, z, time, night)
  }
}
