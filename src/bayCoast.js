import * as T from 'three'
import { cliffCoast } from './cliffCoast.js'
import { sandstone } from './parkArt.js'
import { iceplant } from './iceplant.js'
import { rand, tau } from './geometry.js'
import { ramp } from './swell.js'
import style from './builder/bayCoast.json' with { type: 'json' }

// Jointed granodiorite has a pale, quartz-rich crown and an intertidal
// band of iron stain and kelp. Texture coordinates on the rock objects
// use metres in the local survey, keeping the grain consistent in scale.
function granite(instanced) {
  const mat = sandstone.clone()
  mat.bumpScale = 0.14
  if (instanced) {
    mat.side = T.FrontSide
    mat.bumpMap = null
    mat.vertexColors = false
  }
  mat.onBeforeCompile = (s) => {
    s.vertexShader =
      'varying vec3 stone;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nstone=' +
          (instanced
            ? '(instanceMatrix * vec4(position,1.)).xyz;'
            : 'position;'),
      )
    s.fragmentShader =
      'varying vec3 stone;\n' +
      s.fragmentShader.replace(
        '#include <map_fragment>',
        `

      vec3 N=cross(dFdx(stone),dFdy(stone));
      N=N/max(1e-7,length(N));
      vec3 weight=N*N*N*N;
      weight/=max(.00001,dot(weight,vec3(1.)));
      vec3 chip=stone*.26;
      float quartz=dot(weight, vec3(texture2D(map,chip.zy).g,texture2D(map,chip.xz).g,texture2D(map,chip.xy).g));
      float flake=texture2D(map,vec2(chip.y+.42*chip.x,chip.z-.81*chip.x)*4.67).g;
      float fleck=clamp(.86*quartz+.32*flake+.093,.1,.72);
      float joint=abs(sin(dot(stone,vec3(.71,-1.6,.3))+.62*flake+.56*quartz+.25*sin(dot(stone.xz,vec2(1.5,2.6)))));
      float scale=1.-smoothstep(.015,.21,fwidth(joint));
      fleck*=1.-.49*scale*(1.-smoothstep(.008,.09,joint));
      float cut=stone.y+quartz*.82+.19*cos(dot(chip.xz,vec2(2.67,-1.35)));
      vec3 oxide=mix(vec3(.105,.085,.046),vec3(.62,.37,.16),smoothstep(.1,1.2,cut));
      vec3 salt=mix(vec3(.69,.49,.31),vec3(.97,.77,.57),smoothstep(2.1,4.,cut));
      float light= .72+.28*max(0.,N.y);
      diffuseColor.rgb*=fleck*light*mix(oxide,salt,smoothstep(1.35,1.86,cut));
        `,
      )
  }
  mat.customProgramCacheKey = () =>
    instanced ? 'granite-blocks-v1' : 'granite-lip-v1'
  return mat
}
const wall = granite(false),
  stones = granite(true)
const talus = [
  [0, 0, 1],
  [0.05, 0.27, 0.89],
  [0.16, 0.41, 0.72],
  [0.28, 0.86, 0.84],
  [0.38, 0.59, 0.55],
  [0.41, 1.38, 0.91],
  [0.65, 1.89, 0.69],
  [0.72, 1.48, 0.51],
  [0.82, 2.21, 0.93],
  [1.25, 3.5, 0.7],
]

// Rounded fractured blocks. Pose, extent, tone and geological cuts vary
// per instance, with three pronounced joint directions in the parent slab.
function block(detail) {
  const g = new T.IcosahedronGeometry(1, detail)
  const p = g.attributes.position
  const f = (a) => Math.sign(a) * Math.abs(a) ** 0.71
  for (let i = 0; i < p.count; i++) {
    const x = f(p.getX(i)),
      y = f(p.getY(i)),
      z = f(p.getZ(i))
    const q =
      1 +
      0.093 * Math.cos(5 * x + 3 * z - 2 * y) +
      0.046 * Math.sin(8 * y - x + 4 * z)
    p.setXYZ(
      i,
      q * x + 0.09 * y,
      q * Math.min(y, 0.93 + 0.23 * x - 0.21 * z),
      q * z,
    )
  }
  const smoothed = g.attributes.normal.clone()
  g.computeVertexNormals()
  const normals = g.attributes.normal
  for (let i = 0; i < normals.array.length; i++)
    normals.array[i] = normals.array[i] * 0.64 + smoothed.array[i] * 0.36
  g.normalizeNormals()
  g.userData.shared = true
  return g
}
const cobble = block(0),
  slab = block(1),
  tors = block(3)
function pack(group, list, g, name) {
  if (!list.length) return
  const o = new T.Object3D(),
    color = new T.Color()
  const mesh = new T.InstancedMesh(g, stones, list.length)
  mesh.name = name
  for (const [i, [x, y, z, w, h, l, angle, tilt, tone]] of list.entries()) {
    o.scale.set(w, h, l)
    o.position.set(x, y, z)
    o.rotation.set(0.36 * tilt, angle, tilt, 'YXZ')
    o.updateMatrix()
    mesh.setMatrixAt(i, o.matrix)
    mesh.setColorAt(i, color.setRGB(tone, tone * 0.97, tone * 0.92))
  }
  mesh.receiveShadow = true
  mesh.computeBoundingSphere()
  group.add(mesh)
  return mesh
}

// Keep reef outcrops on the published bare-rock polygons, including the
// low skerries beyond the headland. Assign each patch to its nearest tile.
function reefs(site) {
  const out = []
  for (const ring of site.rocks ?? []) {
    const shape = ring.map(([x, z]) => new T.Vector2(x, z))
    const faces = T.ShapeUtils.triangulateShape(shape, [])
    const rng = rand(style.seed + out.length)
    for (const [i, j, k] of faces) {
      const a = shape[i],
        b = shape[j],
        c = shape[k]
      const count =
        Math.abs((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 21
      for (let t = rng(); t < count; t++) {
        const v = Math.sqrt(rng()),
          u = rng() * v
        const x = a.x * (1 - v) + b.x * u + c.x * (v - u),
          z = a.y * (1 - v) + b.y * u + c.y * (v - u)
        const d = site.coastAt(x, z).d
        out.push({ d, x, z })
      }
    }
  }
  return out
}

// Cascade the same flowering ice plant that covers the bluff over its edge.
function curtain(group, rows, site) {
  const pos = [],
    rgb = [],
    uv = [],
    index = []
  let last = -1
  const bands = site.grove?.bands ?? []
  for (const { x, z, d, nx, nz, h, beach } of rows) {
    const u = site.roadAt(x, z).d
    const cover = bands.find(([a, b]) => u >= a && u <= b)?.[3] ?? 0
    const depth =
      cover *
      (1 - beach) *
      (0.96 + 0.59 * Math.cos(d * 0.34) + 0.44 * Math.sin(d * 1.8))
    if (cover < 0.5 || depth < 0.3) {
      last = -1
      continue
    }
    const i = pos.length / 3
    for (const [q, y, tone] of [
      [-0.65, 0.05, 1],
      [0.23, 0.13, 0.95],
      [0.71, -0.24 * depth, 0.81],
      [1.17, -depth, 0.62],
    ]) {
      pos.push(x + nx * q, h + y, z + nz * q)
      uv.push(d * 0.54, (q - y) * 0.55)
      rgb.push(tone, tone * 0.96, tone * 0.87)
    }
    if (last >= 0)
      for (let j = i; j < i + 3; j++)
        index.push(j - 4, j, j + 1, j + 1, j - 3, j - 4)
    last = i
  }
  if (!index.length) return
  const g = new T.BufferGeometry()
  g.setIndex(index)
  g.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(rgb, 3))
  g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  g.computeVertexNormals()
  const m = new T.Mesh(g, iceplant())
  m.name = 'Trailing ice plant'
  m.receiveShadow = true
  group.add(m)
  return m
}

function intertidal(site) {
  const chart = reefs(site)
  const caps = style.seaStacks.map(([x, z, scale, angle]) => ({
    x,
    z,
    d: site.coastAt(x, z).d,
    scale,
    angle,
  }))
  return (group, rows, low) => {
    const [first] = rows,
      last = rows.at(-1)
    const rng = rand(style.seed + Math.floor(first.d)),
      blocks = [],
      pebbles = [],
      pillars = []
    const put = (x, y, z, w, h, l, a, tilt = 0) => {
      const list = w < 1.35 ? pebbles : blocks
      list.push([x, y, z, w, h, l, a, tilt, 0.68 + 0.57 * rng()])
    }
    let prev = -1e3,
      pool = -1e3
    for (const { x, z, d, nx, nz, h, beach } of rows) {
      if (d - prev < (low ? 7 : 4) || beach > 0.52) continue
      prev = d
      let focus = 0
      for (const [key, r, intensity] of style.promontories) {
        const [u, v] = site.points[key]
        focus = Math.max(
          focus,
          ramp(r, 0, Math.hypot(x - u, z - v)) * intensity,
        )
      }
      const scale = (0.45 + 0.55 * ramp(-4250, -5590, z)) * (1 - 0.88 * beach)
      const ridge =
        0.48 + 0.28 * Math.sin(0.21 * d) + 0.24 * Math.sin(0.057 * d)
      const angle = Math.atan2(nx, nz)
      const at = (p, q) => [x + nx * p + nz * q, z + nz * p - nx * q]
      const radius = (2.15 + 2.4 * ridge) * scale
      const summit =
        h * Math.min(1.23, (0.17 + 0.74 * ridge + 0.32 * focus) * scale)
      const [a, b] = at(1.28 + radius * 0.59, 0)
      put(
        a,
        summit * 0.33 - 0.25,
        b,
        radius * 1.23,
        summit * 0.72 + 0.49,
        radius,
        angle + rng(),
        0.15 * (rng() - 0.5),
      )
      if (focus > 0.55 && ridge > 0.52 && rng() > 0.36) {
        const [u, v] = at(0.18 * radius, 1)
        put(
          u,
          h * 0.77,
          v,
          1.21 + radius * 0.49,
          h * 0.27 + 1.17 * focus,
          1.64 + radius * 0.25,
          angle - 0.83,
          0.54 * rng() - 0.27,
        )
      }
      const count = low ? 1 : Math.floor(2 + 3 * scale + focus * 2)
      for (let j = 0; j < count; j++) {
        const dist = 3.8 + 11.4 * rng() * scale
        const [u, v] = at(dist, (rng() - 0.5) * 8)
        const r = (0.37 + 2.78 * rng() ** 2) * scale
        put(
          u,
          -0.29,
          v,
          r * 1.35,
          r * (0.42 + rng()),
          r * 0.92,
          angle + rng(),
          0.54 * rng() - 0.28,
        )
      }
      // Jointed ledges form irregular enclosed pools of the actual ocean.
      // A low rim lets the passing swell wash over at its highest phase.
      if (scale > 0.87 && ridge > 0.35 && d - pool > 38 && rng() < 0.43) {
        pool = d
        const radius = 2.1 + 2.67 * rng()
        for (let j = 0; j < 12; j++) {
          const theta = (j * tau) / 12
          const [u, v] = at(
            10 + 0.8 * radius * Math.sin(theta),
            1.2 * radius * Math.cos(theta),
          )
          put(
            u,
            -0.3,
            v,
            1.22 + 0.24 * radius,
            0.5 + rng() * 0.92,
            0.93 + 1.2 * rng(),
            angle + theta,
            rng() * 0.32,
          )
        }
      }
    }
    for (const { x, z, d } of chart)
      if (d >= first.d && d < last.d) {
        const r = 1.63 + 1.84 * rng()
        put(
          x,
          -0.32,
          z,
          r,
          r * (0.39 + 0.55 * rng()),
          r * 0.82,
          rng() * tau,
          rng() * 0.34,
        )
      }
    for (const { x, z, d, scale, angle } of caps)
      if (d >= first.d && d < last.d) {
        const h = site.terrainHeight(x, z)
        const c = Math.cos(angle),
          s = Math.sin(angle)
        // Leaning joints and a parted crown form a distinct skyline.
        for (const [u, v, y, radius, depthRise, lean] of [
          [0, 0, -1.1, 4.9, 3.7, 0.06],
          [2.6, -0.21, 0.5, 2.4, 3.6, 0.23],
          [0.3, 0.52, 2.8, 2.68, 3.3, -0.23],
          [-2.6, -0.4, 1.6, 1.8, 2.8, -0.42],
          [-1.46, 0.25, 2.36, 1.45, 2.81, -0.41],
          [0.94, -0.6, 4.79, 1.65, 1.75, -0.33],
          [-4.2, -0.76, 0.07, 2.11, 2, -0.21],
          [4, -0.56, -0.53, 1.8, 2, 0.13],
        ]) {
          pillars.push([
            x + scale * (u * c + v * s),
            h + scale * y,
            z + scale * (v * c - u * s),
            scale * radius,
            scale * depthRise,
            scale * radius * 0.9,
            angle + 0.32 * rng(),
            lean,
            0.65 + 0.45 * rng(),
          ])
        }
      }
    pack(group, pillars, low ? slab : tors, 'Cleft pinnacle')
    const fine = pack(group, pebbles, cobble, 'Granite cobbles')
    const far = pack(group, blocks, low ? cobble : slab, 'Granite tors')
    const drape = !low && curtain(group, rows, site)
    return (distance) => {
      if (fine) fine.visible = distance < 383
      if (far) {
        far.visible = distance < (low ? 514 : 778)
        far.geometry = low || distance > 374 ? cobble : slab
      }
      if (drape) drape.visible = distance < 425
    }
  }
}

export function bayCoast(root, site, low = false) {
  return cliffCoast(root, site, low, {
    step: 1.74,
    lowStep: 3.85,
    sets: style.sets,
    rock: wall,
    cliffProfile: (cheap) =>
      cheap ? talus.filter((_, i) => i % 2 === 0 || i === 9) : talus,
    reef: intertidal(site),
  })
}

export { block as graniteBlock, pack as granitePack }
