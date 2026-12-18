import { bodyFrame, fitGarment } from './bodyFrame'
import head4 from './assets/head4.bin?inline&url'
import head5 from './assets/head5.bin?inline&url'
import face4 from './assets/face4.webp?inline'
import face5 from './assets/face5.webp?inline'
import cutA from './assets/cut0.bin?inline&url'
import cutB from './assets/cut1.bin?inline&url'
import dyeA from './assets/cut0.webp?inline'
import dyeB from './assets/cut1.webp?inline'
import { hairSet } from './hairSet'
import * as T from 'three'
import { sculpted } from './sculpt'
import { unpack } from './meshkit'
import file from './assets/portrait.bin?inline&url'
import moves from './assets/express.bin?inline&url'
import mouthFile from './assets/mouth.bin?inline&url'
import eyeImage from './assets/eye.webp?inline'
import express from './data/express.json' with { type: 'json' }
import face0 from './assets/face0.webp?inline'
import face1 from './assets/face1.webp?inline'
import face2 from './assets/face2.webp?inline'
import face3 from './assets/face3.webp?inline'
import { paint } from './geometry'
import cast from './data/rocketbox.json' with { type: 'json' }
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
const maps = [face0, face1, face2, face3, face4, face5].map((f) => {
  const tex = new T.TextureLoader().load(f)
  tex.colorSpace = T.SRGBColorSpace
  return tex
})
export const skinTones = [
  0xaf7352, 0x764735, 0xe4aa8c, 0xc58c69, 0xe7bba2, 0xf2c8b3,
]
export const fabric = new T.Color(0x34455c),
  jeans = new T.Color(0.107, 0.16, 0.215)
export const pigment = new T.Color(skinTones[0])
const leather = new T.MeshStandardMaterial({ color: 0x181513, roughness: 0.82 })
const face = new T.MeshStandardMaterial({ map: maps[0], roughness: 0.64 })
// The fourth atlas includes a painted black eye. Blend the unmarked
// socket across the sagittal UV seam on this material only.
const breeze = { value: new T.Vector3() }
function complexion(shader) {
  shader.vertexShader =
    'attribute vec3 rest; attribute float lid; varying vec3 headPoint,restPoint; varying float lidEdge;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\nheadPoint=position; restPoint=rest; lidEdge=lid;',
    )
  shader.fragmentShader =
    'varying vec3 headPoint,restPoint; varying float lidEdge; uniform vec3 browTint;\n' +
    shader.fragmentShader
  shader.uniforms.browTint = { value: this.userData.brow ?? browHair.color }

  shader.uniforms.evenTone = { value: this.map === maps[3] ? 1 : 0 }
  this.userData.tone = shader.uniforms.evenTone
  shader.fragmentShader =
    'uniform float evenTone;\n' +
    shader.fragmentShader.replace(
      '#include <map_fragment>',
      `
    #include <map_fragment>
    vec2 delta=(vMapUv-vec2(.841,.516))/vec2(.036,.032);
    float repair=evenTone*(1.-smoothstep(.57,1.13,length(delta)));
    diffuseColor.rgb=mix(diffuseColor.rgb,texture2D(map,vec2(vMapUv.x,.96633-vMapUv.y)).rgb,repair);
    vec2 faceUV=vec2(abs(headPoint.x),headPoint.y);
    float skinMask=smoothstep(.047,.09,headPoint.z);
    vec2 blush=(faceUV-vec2(.042,.075))/vec2(.026,.017);
    vec2 lipTone=(faceUV-vec2(.004,.042))/vec2(.022,.009);
    vec2 socketTone=(faceUV-vec2(.032,.115))/vec2(.022,.008);
    vec2 chin=(faceUV-vec2(.0,.026))/vec2(.019,.005);
    diffuseColor.rgb*=1.+skinMask*(vec3(.061,-.056,-.046)*exp(-dot(blush,blush))
      + vec3(.045,-.148,-.097)*exp(-dot(lipTone,lipTone))-.23*exp(-dot(socketTone,socketTone))-.12*exp(-dot(chin,chin)));
    // Brows and lash line are painted in the unsculpted head's coordinates,
    // so they travel with the skin through sculpting and expressions.
    vec2 b=vec2(abs(restPoint.x),restPoint.y);
    float along=clamp((b.x-.0105)/.0445,0.,1.);
    float ridge=.1212+.0068*sin(along*2.75)-.0012*along;
    float girth=.0036*(1.-.5*along)*smoothstep(0.,.1,along);
    float across=(b.y-ridge)/max(girth,1e-5);
    float strand=.5+.5*sin(b.x*4300.-b.y*2600.+2.6*sin(b.y*1300.+b.x*700.));
    float brow=exp(-across*across)*smoothstep(0.,.05,along)*(1.-smoothstep(.86,1.,along))
      *step(.06,restPoint.z)*(.62+.38*strand);
    diffuseColor.rgb=mix(diffuseColor.rgb,browTint,clamp(1.25*brow,0.,.93));
    diffuseColor.rgb*=1.-.85*smoothstep(.5,.92,lidEdge);
    `,
    )
    // Skin is glossier on the forehead, nose and cheekbones, and its surface
    // carries fine pores that break up the highlight.
    .replace(
      '#include <roughnessmap_fragment>',
      `
    #include <roughnessmap_fragment>
    vec2 zone=(vec2(abs(restPoint.x),restPoint.y)-vec2(0.,.1))/vec2(.03,.065);
    float oil=skinMask*exp(-dot(zone,zone));
    roughnessFactor=mix(roughnessFactor,.4,.62*oil);
    `,
    )
    .replace(
      '#include <normal_fragment_maps>',
      `
    #include <normal_fragment_maps>
    {
      vec3 q=restPoint*2600.;
      float pore=sin(q.x+1.7*sin(q.y*.61))*sin(q.y+1.3*sin(q.z*.53))*sin(q.z+1.9*sin(q.x*.47));
      float fine=sin(q.x*2.9+q.z)*sin(q.y*3.1-q.x);
      float h=.6*pore+.4*fine;
      vec3 bump=vec3(dFdx(h),dFdy(h),0.);
      float fade=1.-smoothstep(.0002,.0009,length(fwidth(restPoint)));
      normal=normalize(normal-.055*fade*bump*smoothstep(.02,.07,restPoint.z));
    }
    `,
    )
}
face.onBeforeCompile = complexion
const shade = new T.MeshStandardMaterial({ color: 0x171617, roughness: 0.31 })
const lens = new T.MeshStandardMaterial({
  color: 0x151d21,
  metalness: 0.57,
  roughness: 0.35,
})
const cap = new T.MeshStandardMaterial({ color: 0x192937, roughness: 0.8 })
const gold = new T.MeshStandardMaterial({
  color: 0xd8ab68,
  metalness: 0.65,
  roughness: 0.22,
})
const eyeMap = new T.TextureLoader().load(eyeImage)
eyeMap.colorSpace = T.SRGBColorSpace
// One textured globe per eye. The iris keeps the photographed fibres and
// takes the chosen colour; the cornea carries a small fixed catch light.
function globe(tint) {
  const m = new T.MeshStandardMaterial({ map: eyeMap, roughness: 0.16 })
  m.customProgramCacheKey = () => 'globe'
  m.onBeforeCompile = (shader) => {
    shader.uniforms.irisTint = { value: tint }
    shader.vertexShader =
      'varying vec3 eyeP;\n' +
      shader.vertexShader
        .replace('#include <uv_vertex>', '#include <uv_vertex>\n vMapUv=position.xy*.5+.5;')
        .replace('#include <begin_vertex>', '#include <begin_vertex>\n eyeP=position;')
    shader.fragmentShader =
      'varying vec3 eyeP; uniform vec3 irisTint;\n' +
      shader.fragmentShader
        .replace(
          '#include <color_fragment>',
          `
      #include <color_fragment>
      float r=length(eyeP.xy);
      if(eyeP.z<0.)diffuseColor.rgb=vec3(.86,.8,.77);
      float ring=(1.-smoothstep(.36,.425,r))*smoothstep(.1,.15,r)*step(0.,eyeP.z);
      float fibre=dot(diffuseColor.rgb,vec3(.6,.3,.1));
      diffuseColor.rgb=mix(diffuseColor.rgb,irisTint*(.9+9.*fibre),ring);
      diffuseColor.rgb*=1.-.45*smoothstep(.33,.42,r)*(1.-smoothstep(.42,.46,r));
      // The lids shade the top of the globe.
      diffuseColor.rgb*=1.-.3*smoothstep(.1,.75,eyeP.y);`,
        )
        .replace(
          '#include <emissivemap_fragment>',
          `
      #include <emissivemap_fragment>
      vec2 glint=(eyeP.xy-vec2(.13,.17))/vec2(.05,.04);
      totalEmissiveRadiance+=vec3(1.,.96,.88)*.85*exp(-dot(glint,glint))*step(0.,eyeP.z);`,
        )
  }
  return m
}
const iris = { color: new T.Color(0x241811) },
  staffIris = { color: new T.Color(0x241811) }
const playerEye = globe(iris.color),
  staffEye = globe(staffIris.color)
// Teeth and tongue from art/mouth.py. The lower set follows the jaw unit.
const enamel = new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.38 })
// The helper's root blocks sit above the gum line and would show at the nostrils.
enamel.onBeforeCompile = (shader) => {
  shader.vertexShader =
    'varying float gum;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\n gum=position.y; transformed.z-=.0015;',
    )
  shader.fragmentShader =
    'varying float gum;\n' +
    shader.fragmentShader.replace(
      '#include <color_fragment>',
      'if(gum>.0515)discard;\n#include <color_fragment>',
    )
}
let mouthShape
function mouthGeometry() {
  if (mouthShape) return mouthShape
  const a = unpack(mouthFile),
    [n, k] = new Uint32Array(a.buffer, 0, 2),
    data = new Int16Array(a.buffer, 8, n * 6),
    part = new Uint8Array(a.buffer, 8 + n * 12, n),
    p = new Float32Array(n * 3),
    move = new Float32Array(n * 3),
    tint = new Float32Array(n * 3)
  for (let i = 0; i < n; i++) {
    for (let c = 0; c < 3; c++) {
      p[i * 3 + c] = data[i * 6 + c] / 1e5
      move[i * 3 + c] = data[i * 6 + 3 + c] / 1e5
    }
    // Shaded as the inside of a mouth, which room light barely reaches.
    tint.set(part[i] ? [0.4, 0.17, 0.17] : [0.62, 0.58, 0.5], i * 3)
  }
  const g = (mouthShape = new T.BufferGeometry())
  g.setAttribute('position', new T.BufferAttribute(p, 3))
  g.setAttribute('color', new T.BufferAttribute(tint, 3))
  g.morphAttributes.position = [new T.BufferAttribute(move, 3)]
  g.morphTargetsRelative = true
  g.setIndex(
    new T.BufferAttribute(
      new Uint16Array(a.buffer, 8 + n * 12 + ((n + 3) & ~3), k),
      1,
    ),
  )
  g.computeVertexNormals()
  g.userData.shared = true
  return g
}
const units = new Int16Array(unpack(moves).buffer)
export const expressions = Object.fromEntries(express.units.map((k, i) => [k, i]))
let portrait
function headGeometry(source = file) {
  const a = unpack(source)
  const [n, k] = new Uint32Array(a.buffer, 0, 2)
  const packed = new Int16Array(a.buffer, 8, n * 5)
  const p = [],
    uv = []
  for (let i = 0; i < n * 5; i += 5) {
    p.push(packed[i] / 1e5, packed[i + 1] / 1e5, packed[i + 2] / 1e5)
    uv.push(packed[i + 3] / 30000, packed[i + 4] / 30000)
  }
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(p, 3))
  g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  g.setIndex(new T.BufferAttribute(new Uint16Array(a.buffer, 8 + n * 10, k), 1))
  g.computeVertexNormals()
  if (n === express.vertices) {
    // Shared facial movement from art/expressions.py, in the same vertex order.
    g.morphAttributes.position = express.units.map((_, u) => {
      const a = new Float32Array(n * 3)
      for (let i = 0; i < n * 3; i++) a[i] = units[u * n * 3 + i] / 1e5
      return new T.BufferAttribute(a, 3)
    })
    g.morphTargetsRelative = true
    const own = source === file
    g.setAttribute(
      'rest',
      own
        ? new T.Float32BufferAttribute(p, 3)
        : (portrait ??= headGeometry()).attributes.rest,
    )
    // How far the blink moves each vertex marks the lash line.
    const lid = new Float32Array(n),
      blink = g.morphAttributes.position[0].array
    for (let i = 0; i < n; i++)
      lid[i] = Math.hypot(blink[i * 3], blink[i * 3 + 1], blink[i * 3 + 2]) / 0.0105
    g.setAttribute('lid', new T.BufferAttribute(lid, 1))
  }
  return g
}
const shapes = [headGeometry(head4), headGeometry(head5)]
// Style 0 is the cropped cap; the rest are fitted cuts.
export const hairStyles = 3 + hairSet.length
const hair = [[cutA, dyeA], [cutB, dyeB], ...hairSet].map(([source, dye]) => {
  const map = new T.TextureLoader().load(dye)
  return [
    headGeometry(source),
    new T.MeshStandardMaterial({
      map,
      color: 0x35251d,
      side: T.DoubleSide,
      alphaTest: 0.23,
      roughness: 0.62,
    }),
  ]
})
import { locks as styleLocks } from './locks'
const gloss = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.61,
  side: T.DoubleSide,
})
// Root-pinned lengths follow the stride with progressively delayed ends.
gloss.onBeforeCompile = (shader) => {
  shader.uniforms.breeze = breeze
  shader.vertexShader =
    'uniform vec3 breeze;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      `
  #include <begin_vertex>
  float strand=smoothstep(.022,.36,.117-position.y);
  float sway=breeze.x-2.7*strand;
  transformed.x+=strand*(.014*breeze.y*sin(sway)+.036*breeze.z);
  transformed.z-=strand*(.008+.033*breeze.y*(.68+.32*cos(2.*sway))); `,
    )
}
const browHair = { color: new T.Color(0x2a1d18) }
const people = []
const brows = new T.MeshStandardMaterial({ color: 0x4a342d, roughness: 0.88 })
export function portraitRig(fixed = null) {
  const joint = new T.Group()
  joint.name = 'Driver'
  function part(parent, m, g, x, y, z) {
    const o = new T.Mesh(g, m)
    o.position.set(x, y, z)
    o.receiveShadow = true
    parent.add(o)
    return o
  }
  const ball = (parent, m, x, y, z, rx, ry, rz) => {
    const o = part(
      parent,
      m,
      new T.SphereGeometry(
        1,
        fixed === null ? 32 : 16,
        fixed === null ? 22 : 10,
      ),
      x,
      y,
      z,
    )
    o.scale.set(rx, ry, rz)
    return o
  }
  const skull = part(joint, face, (portrait ??= headGeometry()), 0, 0, 0)
  skull.name = 'Portrait'
  const teeth = part(joint, enamel, mouthGeometry(), 0, 0, 0)
  skull.castShadow = true
  const glasses = new T.Group(),
    hat = new T.Group()
  joint.add(glasses, hat)
  const eyePairs = []
  for (const d of [-1, 1]) {
    const socket = new T.Group()
    joint.add(socket)
    socket.position.set(d * 0.0317, 0.1075, 0.0768)
    const gaze = new T.Group()
    socket.add(gaze)
    ball(gaze, fixed === null ? playerEye : staffEye, 0, 0, -0.0006, 0.0129, 0.0129, 0.0129)
    eyePairs.push({ socket, gaze, d })
    const frame = part(
      glasses,
      shade,
      new RoundedBoxGeometry(0.061, 0.041, 0.006, 5, 0.003),
      d * 0.035,
      0.106,
      0.101,
    )
    frame.rotation.y = d * 0.27
    for (const [mat, w, h, z] of [
      [shade, 0.032, 0.023, 0.102],
      [lens, 0.029, 0.02, 0.105],
    ]) {
      const pane = ball(glasses, mat, d * 0.035, 0.106, z, w, h, 0.004)
      pane.rotation.y = d * 0.27
    }
    part(
      glasses,
      shade,
      new T.BoxGeometry(0.004, 0.006, 0.112),
      d * 0.072,
      0.115,
      0.041,
    ).rotation.y = -d * 0.08
    ball(glasses, gold, d * 0.066, 0.114, 0.096, 0.002, 0.002, 0.002)
  }
  part(glasses, gold, new T.BoxGeometry(0.02, 0.003, 0.004), 0, 0.115, 0.111)
  const crop = ball(joint, leather, 0, 0.162, -0.019, 0.082, 0.079, 0.104)
  crop.rotation.x = -0.22
  ball(hat, cap, 0, 0.169, -0.01, 0.091, 0.089, 0.122)
  const bill = ball(hat, cap, 0, 0.155, 0.115, 0.083, 0.005, 0.07)
  bill.rotation.x = 0.125
  ball(hat, cap, 0, 0.258, 0.003, 0.007, 0.003, 0.007)
  const badge = paint(128, 128, (c) => {
    c.fillStyle = '#f4ddb7'
    c.font = 'italic bold 100px serif'
    c.fillText('C', 22, 99)
  })
  part(
    hat,
    new T.MeshBasicMaterial({ map: badge, transparent: true }),
    new T.PlaneGeometry(0.041, 0.041),
    0,
    0.191,
    0.111,
  ).rotation.x = -0.23
  const cuts = (fixed === null ? [] : hair).map(([g, m]) =>
    part(joint, m, g, 0, 0, 0),
  )
  // Quick saccades, longer fixations and a paired eyelid closure.
  const mood = [0.18, 0, 0]
  joint.userData.look = (t, turn, stride, step, action, effort = 0) => {
    if (fixed === null) {
      breeze.value.set(step, stride, turn)
      const bite = action?.kind === 'meal' || action?.kind === 'food'
      const eat = bite
        ? Math.max(0, Math.sin((action.pct - 0.24) * Math.PI * 1.2))
        : 0
      mood[0] = 0.1 + 0.07 * Math.sin(t * 0.95) - 0.1 * stride
      mood[1] = 0.22 * eat * (0.55 + 0.45 * Math.sin(t * 16))
      mood[2] = 0.5 * effort
    } else t += fixed * 0.74
    const phase = (t + 0.36 * Math.sin(0.91 * t)) % 3.89
    const blink =
      1 - T.MathUtils.smoothstep(Math.abs(phase - 0.54), 0.022, 0.107)
    const look = 0.043 * Math.tanh(5 * Math.sin(1.78 * t)) + 0.12 * turn
    for (const { gaze, d } of eyePairs)
      gaze.rotation.set(
        -0.013 + 0.017 * Math.sin(0.94 * t),
        look - d * 0.018,
        0,
      )
    const f = skull.morphTargetInfluences
    if (f) {
      const warm = joint.userData.smile?.value ?? 0
      f[expressions.blink] = blink
      f[expressions.smile] = fixed === null ? mood[0] : 0.06 + 0.4 * warm
      f[expressions.jaw] = teeth.morphTargetInfluences[0] = mood[1]
      f[expressions.squint] = 0.5 * mood[2] + 0.25 * (fixed === null ? 0 : warm)
      f[expressions.browDown] = 0.6 * mood[2]
      // Brows drift a little between fixations.
      f[expressions.browUp] = Math.max(0, 0.16 * Math.sin(0.37 * t + 1.3 * Math.sin(0.11 * t)))
    }
  }
  if (fixed === null)
    people.push({
      skull,
      glasses,
      crop,
      hat,
      cuts,
      eyePairs,
      coiffure: part(joint, gloss, styleLocks(2), 0, 0, 0),
    })
  else {
    // Staff have a fixed look independent of the player's saved profile.
    skull.material = face.clone()
    skull.material.map = skull.material.bumpMap = maps[fixed]
    const smile = (joint.userData.smile = { value: 0 })
    skull.material.userData.brow = brows.color
    skull.material.onBeforeCompile = complexion
    skull.material.bumpScale = 0.00024
    skull.material.userData.local = true
    // Simulate diffuse bounce under the brow in shaded interiors.
    skull.material.emissiveMap = maps[fixed]
    skull.material.emissive.set(0xffcfbd)
    skull.material.emissiveIntensity = 0.085
    crop.material = brows
    joint.userData.detail = (level) => {
      for (const { socket } of eyePairs) socket.visible = level < 2
      teeth.visible = !level
    }
    skull.geometry.userData.shared = true
    for (const item of cuts) {
      item.geometry.userData.shared = true
      item.visible = false
    }
    joint.userData.cut = (style, tint) => {
      crop.visible = style === 0
      cuts.forEach((mesh, i) => (mesh.visible = style === i + 1))
      const worn = cuts[style - 1]
      if (worn && tint != null) {
        // A person's own hair colour, without touching the shared material.
        if (worn.material === hair[style - 1][1]) worn.material = worn.material.clone()
        worn.material.color.set(tint)
      }
    }
    crop.visible = false
    for (const extra of [glasses, hat]) {
      extra.traverse((o) => {
        o.geometry?.dispose()
        if (o.material?.map === badge) o.material.dispose()
      })
      joint.remove(extra)
    }
    badge.dispose()
  }
  return joint
}
// Hip, waist, chest, shoulder multipliers in the rig's bind frame.
const proportions = [
  [1, 1, 1, 1],
  [0.935, 0.89, 0.976, 1.014],
  [1.06, 1.11, 1.19, 1.15],
  [1.16, 0.9, 1.11, 0.98],
  [1.18, 1.28, 1.24, 1.09],
]
export const fit = new T.Vector4(1, 1, 1, 1),
  cut = { value: 0 },
  wardrobe = []
// Whether the player's arms are bare, for the first-person cabin body.
export const sleeves = { bare: false, wearers: new Set() }
// Which ready-made character the player wears; 'classic' is the generated
// figure with its own wardrobe. Player figures subscribe through `wearers`.
export const persona = { key: null, wearers: new Set() }
export function dress(o) {
  if (o.character && o.character !== persona.key) {
    persona.key = o.character
    for (const wear of persona.wearers) wear(persona.key)
  }
  fit.fromArray(proportions[o.body ?? 0])
  o.build?.forEach((v, i) =>
    fit.setComponent(
      i,
      fit.getComponent(i) * (1 + v * [0.00115, 0.00133, 0.00115, 0.00084][i]),
    ),
  )
  cut.value = o.top ?? 0
  if (o.gender === 1) fit.multiply(new T.Vector4(1.1, 0.965, 1.01, 0.91))
  if (o.gender === 2) fit.multiply(new T.Vector4(1.01, 1.105, 1.01, 1.01))
  const frame = bodyFrame(o.gender, fit)
  for (const [coat, crew, blazer, sport, skin, base, trimmed] of wardrobe) {
    // Ready-made avatars hide the legacy figure's skin material; keep its
    // garments hidden too when dress() runs again after the avatar loads.
    const shown = skin.material.visible
    coat.visible = shown && !cut.value
    crew.visible = shown && cut.value > 0 && cut.value < 4
    blazer.visible = shown && cut.value === 4
    sport.visible = shown && cut.value === 5
    const garment =
      cut.value === 4
        ? blazer
        : cut.value === 5
          ? sport
          : cut.value
            ? crew
            : coat
    fitGarment(garment.geometry, cut.value, frame, fit)
    for (const side of ['Left', 'Right']) {
      const arm = skin.skeleton.getBoneByName(side + 'Arm')
      arm.position.x = (side === 'Left' ? 1 : -1) * (frame.shoulder - 0.034)
    }
    skin.geometry = cut.value >= 4 ? trimmed : base
    skin.scale.setScalar(
      o.gender === 2 ? 1.122 : o.gender === 1 ? 1.036 : 1.038,
    )
  }
  iris.color.set(o.eyes ?? '#241811')
  face.color.set(o.tone ?? '#ffffff')
  face.map = maps[o.face]
  if (face.userData.tone) face.userData.tone.value = o.face === 3 ? 1 : 0
  face.bumpMap = face.map
  face.bumpScale = 0.000105
  fabric.set(o.jacket)
  jeans.set(o.denim)
  pigment.set(skinTones[o.face]).multiply(face.color)
  if (o.face === 5) pigment.multiply(new T.Color(0.87, 0.812, 0.724))
  // A ready-made character brings the colours its first-person body shows.
  const worn = cast.variants[o.character]?.cabin
  if (worn) {
    fabric.set(worn.top)
    jeans.set(worn.legs)
    pigment.set(worn.skin)
  }
  if (sleeves.bare !== !!worn?.bare) {
    sleeves.bare = !!worn?.bare
    for (const wear of sleeves.wearers) wear(sleeves.bare)
  }
  cap.color.set(o.jacket)
  leather.color.set(o.hairColor)

  gloss.color.copy(leather.color)
  for (const {
    skull,
    glasses,
    crop,
    hat,
    cuts,
    eyePairs,
    coiffure,
  } of people) {
    skull.parent.scale.setScalar(o.gender === 2 ? 0.9 : 0.925)
    skull.parent.position.y = 0.008
    coiffure.visible = o.hair !== 0 && o.hair !== 3
    if (coiffure.visible) coiffure.geometry = styleLocks(o.hair)
    cuts.forEach((item) => (item.visible = false))
    skull.geometry = sculpted(shapes[o.face - 4] || portrait, o)
    skull.scale.x =
      o.face >= 4
        ? 1
        : (o.face % 2 ? 1.055 : 0.99) * [1, 0.965, 1.04, 1][o.gender ?? 0]
    for (const { socket, d } of eyePairs)
      socket.position.x = d * 0.0317 * skull.scale.x
    browHair.color.copy(leather.color).lerp(brows.color, 0.35)
    glasses.visible = o.shades
    crop.visible = false
    coiffure.scale.set(Math.max(1, skull.scale.x), 1, o.face < 4 ? 1.055 : 1)
    hat.visible = o.hair === 3
  }
}
