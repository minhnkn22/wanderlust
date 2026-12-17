import { bodyFrame, fitGarment } from './bodyFrame'
import head4 from './assets/head4.bin?inline&url'
import head5 from './assets/head5.bin?inline&url'
import face4 from './assets/face4.webp?inline'
import face5 from './assets/face5.webp?inline'
import cutA from './assets/cut0.bin?inline&url'
import cutB from './assets/cut1.bin?inline&url'
import dyeA from './assets/cut0.webp?inline'
import dyeB from './assets/cut1.webp?inline'
import * as T from 'three'
import { sculpted, eyebrow } from './sculpt'
import { unpack } from './meshkit'
import file from './assets/portrait.bin?inline&url'
import face0 from './assets/face0.webp?inline'
import face1 from './assets/face1.webp?inline'
import face2 from './assets/face2.webp?inline'
import face3 from './assets/face3.webp?inline'
import { paint } from './geometry'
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
const expression = { value: new T.Vector2(0.18, 0) }
function complexion(shader) {
  shader.vertexShader =
    'varying vec3 headPoint;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\nheadPoint=position;',
    )
  shader.fragmentShader = 'varying vec3 headPoint;\n' + shader.fragmentShader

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
    `,
    )
}
face.onBeforeCompile = function (shader) {
  complexion.call(this, shader)
  shader.uniforms.expression = expression
  shader.vertexShader =
    'uniform vec2 expression;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      `
  #include <begin_vertex>
  vec2 mouth=(vec2(abs(position.x),position.y)-vec2(.021,.043))/vec2(.015,.014);
  float corner=exp(-dot(mouth,mouth))*expression.x;
  float jaw=expression.y*(1.-smoothstep(.039,.057,position.y));
  float frontFace=smoothstep(.05,.091,position.z);
  transformed.y+=frontFace*(.005*corner-.0037*jaw);
  transformed.x+=frontFace*sign(position.x)*.002*corner;
  transformed.z+=frontFace*.0012*jaw;`,
    )
}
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
const eyes = new T.MeshStandardMaterial({ color: 0xf4e9de, roughness: 0.31 })
const iris = new T.MeshStandardMaterial({ color: 0x241811, roughness: 0.23 })
iris.onBeforeCompile = (shader) => {
  shader.vertexShader =
    'varying vec3 eyeP;\n' +
    shader.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\n eyeP=position;',
    )
  shader.fragmentShader =
    'varying vec3 eyeP;\n' +
    shader.fragmentShader.replace(
      '#include <color_fragment>',
      `
    #include <color_fragment>
    float a=atan(eyeP.y,eyeP.x), r=length(eyeP.xy);
    float fibers=.16*sin(83.*a+r*11.)+.09*cos(51.*a-r*6.);
    diffuseColor.rgb*=(1.12+fibers-.33*eyeP.y)*(1.-.84*smoothstep(.78,.96,r));
  `,
    )
}
const staffIris = iris.clone()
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
  return g
}
const shapes = [headGeometry(head4), headGeometry(head5)]
const hair = [cutA, cutB].map((source, i) => {
  const map = new T.TextureLoader().load([dyeA, dyeB][i])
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
const browHair = new T.MeshStandardMaterial({
  side: T.DoubleSide,
  roughness: 0.84,
})
const people = []
const catchLight = new T.MeshBasicMaterial({ color: 0xfff4db })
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
  skull.castShadow = true
  const glasses = new T.Group(),
    hat = new T.Group()
  joint.add(glasses, hat)
  const eyePairs = []
  for (const d of [-1, 1]) {
    // Follow the brow ridge even with a wider skull.
    const points = []
    for (let i = 0; i <= 10; i++) {
      const u = i / 10
      const ray = new T.Raycaster(
        new T.Vector3(
          d * (0.013 + 0.039 * u),
          0.122 + 0.005 * Math.sin(u * 3.9),
          0.2,
        ),
        new T.Vector3(0, 0, -1),
      )
      const hit = ray.intersectObject(skull, false)[0]
      if (hit) points.push(hit.point)
    }
    if (points.length > 2) {
      const line = part(
        joint,
        fixed === null ? leather : brows,
        new T.TubeGeometry(new T.CatmullRomCurve3(points), 14, 0.00235, 6),
        0,
        0,
        0.00035,
      )
      line.name = 'Brow'
    }
    const socket = new T.Group()
    joint.add(socket)
    socket.position.set(d * 0.0317, 0.1075, 0.0768)
    ball(socket, eyes, 0, 0, 0, 0.0136, 0.01355, 0.0135)
    const gaze = new T.Group()
    socket.add(gaze)
    ball(
      gaze,
      fixed === null ? iris : staffIris,
      0,
      0,
      0.01248,
      0.00642,
      0.00642,
      0.0024,
    )
    ball(gaze, shade, 0, 0, 0.01457, 0.00275, 0.00275, 0.00064)
    ball(gaze, catchLight, 0.0018, 0.0021, 0.01518, 0.00072, 0.00072, 0.00045)
    const lid = new T.MeshStandardMaterial({ roughness: 0.73 })
    if (fixed !== null) {
      lid.color.set(skinTones[fixed])
      lid.userData.local = true
    } else lid.color = pigment
    const upper = ball(
      joint,
      lid,
      d * 0.0317,
      0.1151,
      0.0881,
      0.013,
      0.004,
      0.002,
    )
    eyePairs.push({ socket, gaze, upper, d })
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
  joint.userData.look = (t, turn, stride, step, action, effort = 0) => {
    if (fixed === null) {
      breeze.value.set(step, stride, turn)
      const bite = action?.kind === 'meal' || action?.kind === 'food'
      const eat = bite
        ? Math.max(0, Math.sin((action.pct - 0.24) * Math.PI * 1.2))
        : 0
      expression.value.set(
        0.18 + 0.11 * Math.sin(t * 0.95) - 0.21 * stride,
        eat * (0.55 + 0.45 * Math.sin(t * 16)) + 0.35 * effort,
      )
    } else t += fixed * 0.74
    const phase = (t + 0.36 * Math.sin(0.91 * t)) % 3.89
    const blink =
      1 - T.MathUtils.smoothstep(Math.abs(phase - 0.54), 0.022, 0.107)
    const look = 0.043 * Math.tanh(5 * Math.sin(1.78 * t)) + 0.12 * turn
    for (const { socket, gaze, upper, d } of eyePairs) {
      gaze.rotation.set(
        -0.013 + 0.017 * Math.sin(0.94 * t),
        look - d * 0.018,
        0,
      )
      socket.scale.y = 1 - 0.94 * blink
      upper.position.y = 0.1162 - 0.009 * blink
      upper.scale.y = 0.0038 + 0.003 * blink
      upper.visible = socket.visible && blink > 0.07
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
    skull.material.onBeforeCompile = function (shader) {
      complexion.call(this, shader)
      shader.uniforms.smile = smile
      // Lift the corners of the lips and cheek pads in head-local metres.
      shader.vertexShader =
        'uniform float smile;\n' +
        shader.vertexShader.replace(
          '#include <begin_vertex>',
          `
        #include <begin_vertex>
        vec2 lip=(vec2(abs(position.x),position.y)-vec2(.024,.043))/vec2(.016,.019);
        vec2 cheek=(vec2(abs(position.x),position.y)-vec2(.038,.068))/vec2(.023,.023);
        float lift=smile*smoothstep(.048,.091,position.z);
        transformed.y+=lift*(.0062*exp(-dot(lip,lip))+.0027*exp(-dot(cheek,cheek)));
        transformed.x+=lift*sign(position.x)*.0022*exp(-dot(lip,lip));`,
        )
    }
    skull.material.bumpScale = 0.00024
    skull.material.userData.local = true
    // Simulate diffuse bounce under the brow in shaded interiors.
    skull.material.emissiveMap = maps[fixed]
    skull.material.emissive.set(0xffcfbd)
    skull.material.emissiveIntensity = 0.085
    crop.material = brows
    joint.userData.detail = (level) => {
      for (const { socket, upper, gaze } of eyePairs) {
        socket.visible = level < 2
        upper.visible = false
        gaze.children[1].visible = gaze.children[2].visible = !level
      }
      for (const o of joint.children)
        if (o.name === 'Brow') o.visible = level < 2
    }
    skull.geometry.userData.shared = true
    for (const item of cuts) {
      item.geometry.userData.shared = true
      item.visible = false
    }
    joint.userData.cut = (style) => {
      crop.visible = style === 0
      cuts.forEach((mesh, i) => (mesh.visible = style === i + 1))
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
export function dress(o) {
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
    coat.visible = !cut.value
    crew.visible = cut.value > 0 && cut.value < 4
    blazer.visible = cut.value === 4
    sport.visible = cut.value === 5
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
    for (const { socket, upper, d } of eyePairs)
      socket.position.x = upper.position.x = d * 0.0317 * skull.scale.x
    browHair.color.copy(leather.color).lerp(brows.color, 0.35)
    const pair = skull.parent.children.filter((child) => child.name === 'Brow')
    pair.forEach((b, i) => {
      b.scale.x = skull.scale.x
      if (b.material !== browHair) b.geometry.dispose()
      b.material = browHair
      b.geometry = eyebrow(skull.geometry, i ? 1 : -1, o)
    })
    glasses.visible = o.shades
    crop.visible = false
    coiffure.scale.set(Math.max(1, skull.scale.x), 1, o.face < 4 ? 1.055 : 1)
    hat.visible = o.hair === 3
  }
}
