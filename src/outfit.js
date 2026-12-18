import { measured } from './measured'
import { tailored } from './tailoring'
import { swatch } from './textiles'
import { fabric, jeans, pigment, fit, cut, wardrobe } from './identity'
import * as T from 'three'
import { paint, rand } from './geometry'

// Pattern pieces share the walking skeleton. U runs around each panel,
// the bottom half of the atlas contains both sleeves and the rolled collar.
function tailor(s) {
  s.uniforms.profileFit = { value: fit }
  s.vertexShader =
    'uniform vec4 profileFit;\n' +
    s.vertexShader.replace(
      '#include <begin_vertex>',
      `
 #include <begin_vertex>
 float fitY=position.y;
 float girth=mix(profileFit.x,profileFit.y,smoothstep(.92,1.105,fitY));
 girth=mix(girth,profileFit.z,smoothstep(1.105,1.212,fitY));
 girth=mix(girth,profileFit.w,smoothstep(1.22,1.279,fitY));
 float weight=smoothstep(.36,.86,fitY)*(1.-smoothstep(1.28,1.334,fitY))*(1.-smoothstep(.195,.413,abs(position.x)));
 transformed.xz*=mix(1.,girth,weight);`,
    )
}
function cloth() {
  const albedo = paint(1024, 1024, (c) => {
    c.fillStyle = '#34455c'
    c.fillRect(0, 0, 1024, 1024)
    c.fillStyle = '#253145'
    c.fillRect(0, 76, 1024, 56)
    c.fillRect(0, 472, 1024, 40)
    c.fillRect(0, 940, 1024, 84)
    for (const y of [104, 484, 965]) {
      c.fillStyle = '#e2be8b'
      c.fillRect(0, y, 1024, 6)
      c.fillStyle = '#c45937'
      c.fillRect(0, y + 10, 1024, 10)
    }
    for (const x of [0, 242, 782, 1019]) {
      c.fillStyle = '#202a37'
      c.fillRect(x, 0, 5, 512)
      c.fillStyle = '#b6b8b8'
      for (let y = 0; y < 508; y += 7) c.fillRect(x + 5, y, 1, 3)
    }
    // Sun-faded screen print on the back.
    c.save()
    c.translate(512, 281)
    c.scale(1.06, 0.94)
    c.fillStyle = '#ffdfaa'
    c.textAlign = 'center'
    c.font = 'italic bold 53px Georgia,serif'
    c.fillText('Malibu', 0, -51)
    c.save()
    c.beginPath()
    c.arc(0, 36, 74, 0, Math.PI * 2)
    c.clip()
    for (let i = 0; i < 11; i++) {
      c.fillStyle = ['#ffd488', '#ffbc6b', '#ed8456', '#d16543'][
        Math.min(3, i >> 1)
      ]
      c.fillRect(-86, -39 + 13 * i, 172, 11 - i * 0.38)
    }
    c.restore()
    for (let i = 0; i < 5; i++) {
      c.beginPath()
      c.moveTo(-112, 58 + i * 11)
      c.bezierCurveTo(-23, 100 + i * 11, -10, 12 + i * 11, 112, 47 + i * 11)
      c.strokeStyle = '#34455c'
      c.lineWidth = 13
      c.stroke()
      c.strokeStyle = i < 2 ? '#ffe1b1' : '#86bbbf'
      c.lineWidth = 6
      c.stroke()
    }
    c.font = 'bold 17px Arial'
    c.fillStyle = '#ffdfaa'
    c.fillText('S U R F   C L U B', 0, 149)
    c.restore()
    const rng = rand(4532),
      im = c.getImageData(0, 0, 1024, 1024)
    for (let i = 0; i < im.data.length; i += 4) {
      const noise = (rng() - 0.5) * 21 + ((i / 4 + (i >> 12)) % 4 < 2 ? 3 : -3)
      for (let j = 0; j < 3; j++) im.data[i + j] += noise
    }
    c.putImageData(im, 0, 0)
  })
  const m = new T.MeshStandardMaterial({
    map: albedo,
    normalMap: swatch('jersey', 3.45, 3.6).normalMap,
    normalScale: new T.Vector2(0.6, 0.6),
    side: T.DoubleSide,
    roughness: 0.74,
  })
  m.onBeforeCompile = (s) => {
    s.uniforms.cutMode = cut
    s.uniforms.stitch = { value: swatch('jersey', 3.45, 3.6).map }
    s.uniforms.fabric = { value: fabric }
    s.fragmentShader =
      'uniform float cutMode;uniform sampler2D stitch;uniform vec3 fabric;\n' +
      s.fragmentShader.replace(
        '#include <map_fragment>',
        `
       #include <map_fragment>
       float ink=smoothstep(.005,.03,diffuseColor.b-diffuseColor.r);
       diffuseColor.rgb=mix(diffuseColor.rgb, fabric*diffuseColor.g/.0595,ink);
       vec2 at=vMapUv*vec2(3.45,3.6);
       diffuseColor.rgb*=.32+texture2D(stitch,at).g*1.66;
       if(cutMode>.5){
         float band=1.-smoothstep(.45,.51,abs(fract(vMapUv.y*12.)-.5)*2.);
         float torso=step(.5,vMapUv.y);
         vec3 wool=fabric;
         if(cutMode>1.5&&cutMode<2.5)wool=mix(wool,vec3(.905,.835,.706),band*.91*smoothstep(.105,.205,abs(vMapUv.y-.5)));
         if(cutMode>2.5)wool=mix(vec3(.825,.718,.56),wool,torso);
         diffuseColor.rgb=wool*(.32+texture2D(stitch,at).g*1.66);
       }
       if(cutMode<.5||cutMode>2.5){
       float hem=1.-smoothstep(.004,.018,abs(vMapUv.y-.529));
       float placket=(1.-smoothstep(.003,.011,min(vMapUv.x,1.-vMapUv.x)))*step(.5,vMapUv.y);
       diffuseColor.rgb*=1.-.36*hem-.47*placket;
       diffuseColor.rgb+=vec3(.058)*placket*step(.5,fract(vMapUv.y*158.));}`,
      )
    s.fragmentShader = s.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
       float rim=1.-max(dot(normal,normalize(vViewPosition)),0.);
       outgoingLight+=diffuseColor.rgb*(.086+rim*rim*.45);
       #include <opaque_fragment>`,
    )
  }
  return m
}

// Identical skeleton ordering allows one bind mesh per garment cut.
const garments = new Map()
export function windbreaker(skin, bones, material, uniform = false) {
  let geo = garments.get(uniform)
  if (!geo) {
    const p = [],
      piece = [],
      uv = [],
      joints = [],
      weights = [],
      index = []
    const blend = T.MathUtils.smoothstep
    const joint = (b) => skin.skeleton.bones.indexOf(bones[b])
    function panel(profile, steps, rings, side = 0, hood = false) {
      const begin = p.length / 3
      const path = new T.CatmullRomCurve3(
        profile.map((v) => new T.Vector3(...v)),
      )
      for (let k = 0; k <= rings; k++) {
        const t = k / rings,
          { x: h, y: r, z: d } = path.getPoint(t)
        for (let i = 0; i <= steps; i++) {
          const u = i / steps,
            a = 2 * Math.PI * u
          const seam = Math.cos(a),
            sa = Math.sin(a)
          const ripples =
            Math.sin(87 * h + 3 * Math.sin(3 * a + 11 * h)) +
            0.35 * Math.sin(153 * h + 3 * sa) +
            0.4 * Math.cos(9 * a + 12 * h)
          let pos, from, to, f
          if (side) {
            const left = side > 0 ? 'Left' : 'Right'
            const fold = 1 + 0.048 * ripples
            pos = [side * h, 1.272 + r * fold * seam, d * sa * fold]
            from = joint(left + 'Arm')
            to = joint(left + 'ForeArm')
            f = blend(h, 0.305, 0.379)
            uv.push(u, 0.492 - t * 0.492)
          } else {
            const fold = 1 + (hood ? 0.065 : 0.026) * ripples
            pos = [
              r * sa * fold,
              h + (hood ? -0.018 * seam : 0.004 * Math.sin(3 * a)),
              0.011 + d * seam * fold,
            ]
            from = joint('Hips')
            to = joint('Spine2')
            f = blend(h, 1.005, 1.223)
            uv.push(u, hood ? 0.24 + 0.11 * t : 0.5 + 0.5 * t)
          }
          p.push(...pos)
          piece.push(side ? 1 : hood ? 4 : 0)
          joints.push(from, to, 0, 0)
          weights.push(1 - f, f, 0, 0)
          if (i && k) {
            const j = begin + k * (steps + 1) + i,
              b = j - steps - 1
            index.push(b - 1, b, j, j, j - 1, b - 1)
          }
        }
      }
    }
    panel(
      [
        [0.919, 0.141, 0.113],
        [0.946, 0.142, 0.118],
        [0.971, 0.153, 0.127],
        [1.032, 0.136, 0.107],
        [1.124, 0.129, 0.097],
        [1.194, 0.141, 0.124],
        [1.247, 0.154, 0.101],
        [1.282, uniform ? 0.173 : 0.15, 0.081],
        [uniform ? 1.32 : 1.315, uniform ? 0.122 : 0.096, 0.064],
        [uniform ? 1.331 : 1.324, 0.042, 0.042],
      ],
      48,
      53,
    )
    if (!uniform)
      panel(
        [
          [1.216, 0.127, 0.094],
          [1.267, 0.145, 0.136],
          [1.289, 0.152, 0.141],
          [1.302, 0.14, 0.127],
          [1.312, 0.115, 0.103],
          [1.32, 0.077, 0.075],
          [1.306, 0.049, 0.052],
        ],
        48,
        22,
        0,
        true,
      )
    for (const d of [-1, 1])
      panel(
        [
          [0.046, 0, 0],
          [0.065, 0.054, 0.055],
          [0.08, 0.066, 0.069],
          [0.112, 0.073, 0.076],
          [0.164, 0.069, 0.065],
          [0.224, 0.061, 0.063],
          [0.303, 0.056, 0.058],
          [0.342, 0.057, 0.055],
          [0.381, 0.057, 0.057],
          [0.443, 0.051, 0.051],
          [0.477, 0.045, 0.044],
          [0.483, 0.039, 0.037],
          [0.508, 0.038, 0.037],
          [0.51, 0.032, 0.03],
        ],
        26,
        46,
        d,
      )
    geo = new T.BufferGeometry()
    for (const [key, data, n] of [
      ['position', p, 3],
      ['piece', piece, 1],
      ['uv', uv, 2],
      ['skinWeight', weights, 4],
    ])
      geo.setAttribute(key, new T.Float32BufferAttribute(data, n))
    geo.setAttribute('skinIndex', new T.Uint16BufferAttribute(joints, 4))
    geo.setIndex(index)
    geo.computeVertexNormals()
    geo.userData.shared = true
    garments.set(uniform, geo)
  }
  // The crew sweater shares a source pattern with NPC uniforms.
  const coat = new T.SkinnedMesh(
    material?.userData.playerCut ? (garments.get('crew') ?? geo.clone()) : geo,
    material ?? cloth(),
  )
  if (material?.userData.playerCut) garments.set('crew', coat.geometry)
  coat.bind(skin.skeleton, skin.bindMatrix)
  coat.bindMode = skin.bindMode
  coat.castShadow = coat.receiveShadow = true
  coat.frustumCulled = false
  skin.add(coat)
  if (!material) {
    coat.material.userData.playerCut = true
    const crew = windbreaker(skin, bones, coat.material, true)
    const base = skin.geometry,
      trimmed = new T.BufferGeometry(),
      ids = []
    for (const [name, a] of Object.entries(base.attributes))
      trimmed.setAttribute(name, a)
    const a = base.index.array,
      v = base.attributes.position
    for (let i = 0; i < (measured ? 0 : a.length); i += 3) {
      const x = Math.abs(v.getX(a[i])),
        y = v.getY(a[i])
      if (y < 0.13 || (x > 0.48 && y > 1.15)) ids.push(a[i], a[i + 1], a[i + 2])
    }
    trimmed.setIndex(measured ? base.index : ids)
    const blazer = tailored(skin, bones, false),
      sport = tailored(skin, bones, true)
    wardrobe.push([coat, crew, blazer, sport, skin, base, trimmed])
    blazer.visible = cut.value === 4
    sport.visible = cut.value === 5
    if (cut.value >= 4) skin.geometry = trimmed
    coat.visible = !cut.value
    crew.visible = cut.value > 0 && cut.value < 4
  }
  return coat
}

// Use bind-space coordinates for wear, stitching and the water-darkened
// fabric. This keeps the weave attached even with fully bent knees.
// One material covers the measured figure. The part attribute selects skin,
// knit, twill, shoe upper or sole. Coordinates stay in pattern space.
export function attire(material, look) {
  const soak = { value: 0 }
  const color = (c) => (c?.isColor ? c : new T.Color(c ?? 0))
  const uniforms = {
    soak,
    twillTex: { value: swatch('blue').map },
    twillN: { value: swatch('blue').normalMap },
    jeans: { value: color(look.dye) },
    pigment: { value: color(look.skin) },
    knit: { value: color(look.shirt) },
    shoe: { value: color(look.shoe ?? 0xe9e6df) },
    knitOn: { value: look.shirt == null ? 0 : 1 },
    cutMode: look.fit ? cut : { value: 0 },
  }
  material.customProgramCacheKey = () => (look.fit ? 'figureFit' : 'figure')
  material.onBeforeCompile = (s) => {
    if (look.fit) tailor(s)
    Object.assign(s.uniforms, uniforms)
    s.vertexShader =
      'attribute float part; varying float vPart; varying vec3 restCloth;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\n restCloth=position; vPart=part;',
      )
    s.fragmentShader =
      'varying float vPart; varying vec3 restCloth; uniform sampler2D twillTex,twillN; uniform float soak,knitOn,cutMode; uniform vec3 jeans,pigment,knit,shoe;\n' +
      s.fragmentShader.replace(
        '#include <color_fragment>',
        `
     vec3 p=restCloth;
     float thread=sin((p.x+p.y)*1346.)*sin((p.z-p.y)*1201.);
     if(vPart<.5){
       if(p.y>.93 && p.y<1.338+.03*smoothstep(.04,.075,abs(p.x)) && abs(p.x)<.483)discard;
       diffuseColor.rgb=pigment*vec3(1.1,1.,.95);
     }else if(vPart<1.5){
       if(knitOn<.5)discard;
       float rib=.5+.5*sin(p.y*900.);
       diffuseColor.rgb=knit*(.9+.05*thread+.05*rib);
       diffuseColor.rgb*=1.-.1*exp(-abs(p.y-.955)*90.);
     }else if(vPart<2.5){
       // A worn top always covers the seat. Hiding it there stops a stride
       // pushing trouser cloth through the back of a jacket.
       if(knitOn<.5 && p.z<.01 && p.y>(cutMode>3.5&&cutMode<4.5?.872:.965))discard;
       float crease=sin(94.*p.y+5.*sin(p.z*21.+p.y*6.))+.5*sin(p.y*133.+p.x*34.);
       float welt=exp(-abs(p.z+.006)*410.)*smoothstep(.11,.15,abs(p.x));
       vec3 twill=jeans*(.35+.68*.72)*(.96+.064*thread+.05*crease-.4*welt);
       vec2 weave=vec2(abs(p.x)*2.54+.117,p.y*3.08+p.z*.29);
       vec3 tint=texture2D(twillTex,weave).rgb;
       vec2 nap=texture2D(twillN,weave).xy-.5;
       twill*=clamp(.41+2.97*tint.g+dot(nap,vec2(.573,.346)),.48,1.72);
       diffuseColor.rgb=twill;
     }else if(vPart<3.5){
       diffuseColor.rgb=shoe*(.93+.05*thread);
     }else diffuseColor.rgb=vec3(.86,.85,.82);
     if(vPart>.5)diffuseColor.rgb*=1.-.64*(1.-smoothstep(soak-.06,soak+.016,p.y));
     #include <color_fragment>`,
      )
  }
  return soak
}
export function denim(material, dye = jeans, complexion = pigment) {
  if (material.userData.measured)
    return attire(material, {
      dye,
      skin: complexion,
      shirt: null,
      fit: dye === jeans,
      shoe: dye === jeans ? 0xe9e6df : 0x23242a,
    })
  const soak = { value: 0 }
  material.customProgramCacheKey = () =>
    dye === jeans ? 'playerFit' : 'crewFit'
  material.onBeforeCompile = (s) => {
    if (dye === jeans) tailor(s)
    s.uniforms.soak = soak
    s.uniforms.twillTex = { value: swatch('blue').map }
    s.uniforms.twillN = { value: swatch('blue').normalMap }
    s.uniforms.jeans = { value: dye }
    s.uniforms.pigment = { value: complexion }
    s.vertexShader =
      'varying vec3 restCloth;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\n restCloth=position;',
      )
    s.fragmentShader =
      'varying vec3 restCloth; uniform sampler2D twillTex,twillN; uniform float soak; uniform vec3 jeans,pigment;\n' +
      s.fragmentShader.replace(
        '#include <color_fragment>',
        `
     vec3 p=restCloth;
     if(p.y>.946 && p.y<1.338 && abs(p.x)<.483)discard;
     float dyed=smoothstep(.11,.23,diffuseColor.r-diffuseColor.b)*smoothstep(.1,.26,diffuseColor.g-diffuseColor.b);
     if(p.y>.274&&p.y<.943&&abs(p.x)<.26){dyed=1.;diffuseColor.r=clamp(diffuseColor.r,.52,.84);}
     float thread=sin((p.x+p.y)*1346.)*sin((p.z-p.y)*1201.);
     float crease=sin(94.*p.y+5.*sin(p.z*21.+p.y*6.))+.5*sin(p.y*133.+p.x*34.);
     float welt=exp(-abs(p.z+.006)*410.)*smoothstep(.11,.15,abs(p.x));
     vec3 twill=jeans*(.35+.68*diffuseColor.r)*(.96+.064*thread+.086*crease-.4*welt);
     twill+=vec3(.081,.094,.101)*exp(-abs(p.y-.59)*17.);
     vec2 weave=vec2(abs(p.x)*2.54+.117,p.y*3.08+p.z*.29);
     vec3 tint=texture2D(twillTex,weave).rgb;
     vec2 nap=texture2D(twillN,weave).xy-.5;
     twill*=clamp(.41+2.97*tint.g+dot(nap,vec2(.573,.346)),.48,1.72);
     float seam=1.-smoothstep(.0007,.0027,abs(p.z-.004));
     twill=mix(twill,vec3(.38,.223,.096),seam*step(.47,fract(p.y*235.))*smoothstep(.111,.16,abs(p.x)));
     diffuseColor.rgb=mix(diffuseColor.rgb,twill,dyed);
     if(abs(p.x)>.49 && p.y>1.17)diffuseColor.rgb=pigment*vec3(1.14,1.02,.94)*clamp(.79+diffuseColor.r*1.7,.79,1.25);
     if(p.y>1.34 && dot(diffuseColor.rgb,vec3(.33))<.04)diffuseColor.rgb+=.006+.004*thread;
     diffuseColor.rgb*=1.-.64*(1.-smoothstep(soak-.06,soak+.016,p.y));
     diffuseColor.rgb*=1.-.28*(1.-smoothstep(0.,.14,p.y));
     #include <color_fragment>`,
      )
  }
  return soak
}
