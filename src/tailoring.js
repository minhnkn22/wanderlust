import { measured } from './measured'
import * as T from 'three'
import { fabric, jeans, pigment } from './identity'
import { paint, rand } from './geometry'

// A single atlas per cut. Centre front at U=.5, waist to neck V=0..1.
// White wool picks up the selected dye. Shirt, brass, and skin are separate.
function pattern(sport) {
  return paint(1024, 768, (c) => {
    const random = rand(193)
    function shape(color, ...coords) {
      c.fillStyle = color
      c.beginPath()
      for (let i = 0; i < coords.length; i += 2)
        c.lineTo(coords[i], coords[i + 1])
      c.closePath()
      c.fill()
    }
    function stitch(x, y, u, v, w = 2, col = '#535353') {
      c.strokeStyle = col
      c.lineWidth = w
      c.beginPath()
      c.moveTo(x, y)
      c.lineTo(u, v)
      c.stroke()
    }
    c.fillStyle = '#e6e6e6'
    c.fillRect(0, 0, 1024, 768)
    if (sport) {
      for (let x = 0; x < 1024; x += 4) stitch(x, 0, x, 768, 0.9, '#bbbbbb')
      for (const x of [160, 176, 846, 862]) stitch(x, 0, x, 768, 3, '#cccccc')
      stitch(0, 730, 1024, 730, 4)
      stitch(0, 738, 1024, 738, 2)
    } else {
      for (let x = 0; x < 1024; x += 10) stitch(x, 0, x, 768, 1, '#ebebeb')
      shape('#f7f2e5', 351, 0, 673, 0, 512, 449)
      stitch(512, 0, 512, 428, 3, '#dbcbb6')
      shape('#b88d72', 458, 0, 566, 0, 512, 79)
      for (let y = 145; y < 400; y += 104) {
        c.beginPath()
        c.arc(519, y, 6, 0, Math.PI * 2)
        c.fillStyle = '#d5bea1'
        c.fill()
        c.beginPath()
        c.arc(518, y - 2, 5, 0, Math.PI * 2)
        c.fillStyle = '#fff8e8'
        c.fill()
      }
      for (const d of [-1, 1]) {
        const x = (a) => 512 + a * d
        shape('#ded8be', x(45), 0, x(121), 0, x(60), 199, x(9), 113)
        shape('#fffaf2', x(46), 0, x(124), 0, x(58), 182, x(10), 104)
        shape(
          '#777777',
          x(114),
          0,
          x(168),
          130,
          x(135),
          140,
          x(150),
          156,
          x(-4),
          466,
        )
        shape(
          '#fafafa',
          x(109),
          0,
          x(164),
          124,
          x(119),
          136,
          x(145),
          154,
          x(0),
          444,
        )
        stitch(x(117), 145, x(2), 438, 3, '#bcbcbc')
        stitch(x(182), 496, x(94), 512, 7)
        stitch(x(182), 500, x(94), 516, 3, '#fcfcfc')
        stitch(x(194), 339, x(168), 763, 2, '#acacac')
      }
      shape('#fbf7eb', 634, 283, 649, 265, 662, 276, 685, 259, 697, 274)
      stitch(626, 288, 709, 274, 9)
      stitch(626, 291, 709, 277, 5, '#ffffff')
      stitch(512, 445, 512, 768, 4)
      for (const y of [445, 558, 666]) {
        c.beginPath()
        c.arc(524, y, 11, 0, 7)
        c.fillStyle = '#383027'
        c.fill()
        c.beginPath()
        c.arc(524, y - 2, 8, 0, 7)
        c.fillStyle = '#c3a260'
        c.fill()
      }
      stitch(0, 743, 1024, 743, 3, '#bdbdbd')
    }
    for (let i = 0; i < 56000; i++) {
      c.fillStyle = random() < 0.5 ? '#0000000f' : '#ffffff18'
      c.fillRect(random() * 1024, random() * 768, 1, 2)
    }
  })
}
const patterns = [],
  geometry = []
export function tailored(skin, bones, sport) {
  const i = +sport
  if (!geometry[i]) {
    const pos = [],
      uv = [],
      index = [],
      part = [],
      weights = [],
      bone = []
    const smooth = T.MathUtils.smoothstep
    const boneId = (name) => skin.skeleton.bones.indexOf(bones[name])
    function piece(rows, cols, fn) {
      const base = part.length
      for (let r = 0; r <= rows; r++)
        for (let c = 0; c <= cols; c++) {
          const t = r / rows,
            u = c / cols,
            a = (u - 0.5) * Math.PI * 2
          const [x, y, z, id, b, d, w] = fn(t, Math.sin(a), Math.cos(a), a)
          pos.push(x, y, z)
          uv.push(u, id === 0 && !sport ? t * 0.944 : t)
          part.push(id)
          bone.push(boneId(b), boneId(d), 0, 0)
          // Collar pieces ride the neck so the longer chest does not lift them.
          const k = measured && id === 4 ? 0.8 + 0.2 * w : w
          weights.push(1 - k, k, 0, 0)
          const j = base + r * (cols + 1) + c
          if (r && c)
            index.push(j - cols - 2, j - cols - 1, j, j, j - 1, j - cols - 2)
        }
    }
    const curve = (nodes) => {
      const c = new T.CatmullRomCurve3(nodes.map((a) => new T.Vector3(...a)))
      return (t) => c.getPoint(t)
    }
    // Uniform UVs along the torso, including the jacket hem.
    piece(72, 88, (t) => {
      const y = sport ? 0.949 + t * 0.383 : 0.847 + t * 0.493
      return [0, y, 0, 0, 'Hips', 'Spine2', smooth(y, 1.004, 1.23)]
    })
    for (const side of [-1, 1]) {
      const n = side > 0 ? 'Left' : 'Right'
      const arm = curve(
        sport
          ? [
              [0.053, 0, 0],
              [0.062, 0.032, 0.027],
              [0.078, 0.049, 0.044],
              [0.124, 0.062, 0.063],
              [0.173, 0.052, 0.052],
              [0.22, 0.041, 0.045],
              [0.32, 0.033, 0.034],
              [0.369, 0.036, 0.037],
              [0.455, 0.028, 0.029],
              [0.55, 0.019, 0.022],
            ]
          : [
              [0.05, 0, 0],
              [0.056, 0.04, 0.039],
              [0.068, 0.058, 0.058],
              [0.122, 0.071, 0.072],
              [0.164, 0.073, 0.068],
              [0.22, 0.059, 0.06],
              [0.333, 0.049, 0.052],
              [0.39, 0.05, 0.049],
              [0.481, 0.043, 0.04],
              [0.515, 0.04, 0.042],
              [0.522, 0.032, 0.034],
            ],
      )
      piece(44, 30, (t, s, c, a) => {
        const { x, y: r, z: h } = arm(t),
          fold = sport ? 1 : 1 + 0.021 * Math.sin(95 * x + s * 4)
        return [
          x * side,
          1.271 + r * c * fold,
          h * s * fold - 0.003,
          1,
          n + 'Arm',
          n + 'ForeArm',
          smooth(x, 0.298, 0.391),
        ]
      })
      const leg = curve([
        [0.081, 0.047, 0.054],
        [0.116, 0.049, 0.057],
        [0.165, 0.045, 0.05],
        [0.36, 0.058, 0.066],
        [0.5, 0.052, 0.057],
        [0.57, 0.056, 0.063],
        [0.644, 0.062, 0.07],
        [0.765, 0.074, 0.09],
        [0.854, 0.081, 0.106],
        [0.921, 0.082, 0.113],
        [0.974, 0.075, 0.102],
      ])
      piece(78, 38, (t, s, c, a) => {
        const { x: y, y: w, z: h } = leg(t)
        const center = 0.104 - 0.013 * t - 0.023 * smooth(y, 0.6, 0.941)
        const fold =
          (sport ? 0.94 : 1.04) *
          (1 +
            0.043 *
              Math.sin(y * 99 + s * 2) *
              (Math.exp(-Math.abs(y - 0.57) * 18) +
                Math.exp(-Math.abs(y - 0.146) * 17)))
        const knee = y < 0.707
        const taper = sport ? 1 : 1 - 0.29 * smooth(y, 0.78, 0.91)
        return [
          center * side + w * s * fold * taper,
          y,
          0.001 + h * c * fold * taper - 0.005 * smooth(y, 0.51, 0.89),
          2,
          knee ? n + 'Leg' : n + 'UpLeg',
          knee ? n + 'UpLeg' : 'Hips',
          knee ? smooth(y, 0.508, 0.623) : smooth(y, 0.838, 0.967),
        ]
      })
    }
    piece(24, 48, (t, s, c) => [
      s * (0.141 + 0.012 * Math.sin(t * Math.PI)) * (sport ? 1 : 0.83),
      0.801 + 0.177 * t,
      -0.005 + c * (0.084 + 0.031 * Math.sin(t * 1.91)) * (sport ? 1 : 0.79),
      3,
      'Hips',
      'Spine',
      0,
    ])
    if (!sport) {
      // Raised shirt collar wraps the neck. Wings run down the lapel.
      piece(7, 64, (t, s, c) => [
        s * (0.055 + 0.014 * t),
        1.351 - 0.024 * t - 0.042 * Math.max(0, c),
        -0.009 + c * (0.056 + 0.012 * t),
        4,
        'Spine2',
        'Neck',
        0.24,
      ])
      for (const d of [-1, 1])
        piece(10, 14, (t, s, c, a) => {
          const w = a / (Math.PI * 2) + 0.5
          return [
            d * (0.023 + 0.033 * w + 0.021 * t * (1 - w)),
            1.348 - 0.009 * (1 - w) - t * (0.055 - 0.027 * w),
            0.056 -
              0.012 * w +
              t * (0.052 - 0.008 * w) +
              0.005 * Math.sin(w * Math.PI),
            4,
            'Spine2',
            'Neck',
            0.15 * (1 - t),
          ]
        })
    }
    const g = new T.BufferGeometry()
    for (const [name, v, n] of [
      ['position', pos, 3],
      ['uv', uv, 2],
      ['skinWeight', weights, 4],
      ['piece', part, 1],
    ])
      g.setAttribute(name, new T.Float32BufferAttribute(v, n))
    g.setAttribute('skinIndex', new T.Uint16BufferAttribute(bone, 4))
    // The measured figure wears its own trousers and seat.
    g.setIndex(
      measured
        ? index.filter((_, i) => {
            const k = part[index[i - (i % 3)]]
            return k !== 2 && k !== 3
          })
        : index,
    )
    g.computeVertexNormals()
    geometry[i] = g
  }
  const m = new T.MeshStandardMaterial({
    map: (patterns[i] ??= pattern(sport)),
    side: T.DoubleSide,
    roughness: 0.76,
  })
  m.customProgramCacheKey = () => 'tailored' + i
  m.onBeforeCompile = (shader) => {
    Object.assign(shader.uniforms, {
      fabric: { value: fabric },
      trousers: { value: jeans },
      skinColor: { value: pigment },
    })
    shader.vertexShader =
      'attribute float piece; varying float panel; varying vec3 rest;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
    rest=position;panel=piece;
`,
      )
    shader.fragmentShader =
      'varying float panel;varying vec3 rest;uniform vec3 fabric,trousers,skinColor;\n' +
      shader.fragmentShader.replace(
        '#include <map_fragment>',
        `
   #include <map_fragment>
   float u=abs(vMapUv.x-.5), y=rest.y;
   float threads=sin(2450.*rest.x+1510.*y)*.021*(1.-smoothstep(.0002,.002,fwidth(rest.x)));
   float neckShade=1.-.33*smoothstep(1.235,1.335,y)*(1.-smoothstep(.026,.107,abs(rest.x)));
   float crease=.038*sin(88.*y+10.*abs(rest.x)+.42*sin(147.*y))*(1.-smoothstep(1.04,1.20,y));
   vec3 base=fabric;
   if(panel<.5){
     if(${sport}){
       float neckline=1.313-(rest.z>0.? .083:.054)*exp(-pow(abs(rest.x)*14.,2.));
       float armhole=1.19+.064*(1.-smoothstep(.11,.146,abs(rest.x)));
       float edge=max(y-neckline,min(y-armhole,abs(rest.x)-.114));
       float clavicle=abs(y-1.294-.015*smoothstep(.025,.108,abs(rest.x)));
       float contour=1.-.105*exp(-clavicle*440.)+.086*exp(-abs(clavicle-.006)*380.);
       base=edge>0.?skinColor*contour:fabric*(edge>-.007?.57:diffuseColor.g);
     }else{
       bool trim=abs(diffuseColor.r-diffuseColor.b)>.033;
       base=trim?diffuseColor.rgb:fabric*(.16+.93*diffuseColor.g);
     }
   }else if(panel<1.5){
     base=${sport}?skinColor:(abs(rest.x)>.503?vec3(.94,.89,.80):fabric);
   }else if(panel>3.5){
     base=vec3(.94,.90,.82);
   }else{
     float seam=exp(-abs(u-.25)*370.);
     float welt=exp(-abs(y-.955)*240.);
     float fade=${sport}? .2*exp(-abs(y-.55)*10.):0.;
     base=trousers*(.96+fade-.44*seam-.45*welt+.05*sin(94.*y+rest.z*16.));
     if(panel<2.5&&${sport}&&abs(u-.25)<.008&&fract(y*160.)<.47)base+=vec3(.20,.125,.048);
     if(y>.95&&y<.981)base=abs(rest.x)<.023&&rest.z>0.?vec3(.38,.245,.12):vec3(.038,.022,.018);
   }
   diffuseColor.rgb=base*(1.+threads+crease)*neckShade;
   `,
      )
  }
  const mesh = new T.SkinnedMesh(geometry[i], m)
  mesh.bind(skin.skeleton, skin.bindMatrix)
  mesh.bindMode = skin.bindMode
  mesh.frustumCulled = false
  mesh.castShadow = mesh.receiveShadow = true
  skin.add(mesh)
  return mesh
}
