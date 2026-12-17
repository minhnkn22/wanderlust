// Coffee shop shell, in local metres. +Z looks out through the storefront.
// Both serving equipment and furniture stay in their original actor frames.
import * as T from 'three'
import roomPack from './builder/coffeehouses.json' with { type: 'json' }
import { Batch, paint, plane, rand } from './geometry.js'
import { swatch } from './textiles.js'
import { placeProps } from './coastProps.js'
import { espresso } from './coffeeBar.js'
import { coastalPrint, pottedFern } from './rooms.js'
import { money } from './goods.js'

const bronze = 0xc28c52,
  brass = 0xe3b971,
  ink = 0x1e2524,
  porcelain = 0xf4e6cf,
  linen = 0xffe8b7
const sides = [-1, 1]
const {
  tables,
  counter: [left, back, right, front],
} = roomPack.room
const counter = { left, back, right, front, top: 1.02 }
const tableX = Math.abs(tables[0][0]),
  near = tables[0][1],
  far = tables.at(-1)[1]
const gl = (n) => Number(n).toFixed(4)
const planX = (counter.left + counter.right) / 2
const [machineX,machineZ] = roomPack.room.machine
const glow = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })
const glass = new T.MeshStandardMaterial({
  roughness: 0.12,
  metalness: 0.23,
  transparent: true,
  opacity: 0.135,
  color: 0xb6dfdd,
  depthWrite: false,
  forceSinglePass: true,
  side: T.DoubleSide,
})
const steel = new T.MeshStandardMaterial({
  vertexColors: true,
  side: T.DoubleSide,
  roughness: 0.27,
  metalness: 0.64,
})
const signs = new Map()

// Three clusters of fixtures are built once. Reuse their actual hang
// points to shade the floor and walls. The room needs no additional shadow
// passes. A low highlight at the front lip softens the transition outside.
const barLamps = [-2.87, -0.96, 0.95]
function surface(type, roughness) {
  const material = new T.MeshStandardMaterial({
    ...(type ? swatch(type) : {}),
    side: T.DoubleSide,
    vertexColors: true,
    roughness,
    normalScale: new T.Vector2(0.36, 0.36),
  })
  material.onBeforeCompile = (shader) => {
    shader.vertexShader =
      'varying vec3 shopPosition;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nshopPosition=position;',
      )
    shader.fragmentShader =
      'varying vec3 shopPosition;\n' +
      shader.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
    vec3 r=shopPosition;
    vec2 table=vec2(abs(r.x)-${gl(tableX)},abs(r.z+${gl(-(near + far) / 2)})-${gl((near - far) / 2)});
    vec2 counter=vec2(abs(r.x+${gl(-planX)})-${gl((right - left) / 2)},abs(r.z+${gl(-(front + back) / 2)})-${gl((front - back) / 2)});
    vec2 pen=vec2(r.x+.96-1.91*clamp(floor((r.x+.96)/1.91+.5),-1.,1.),r.z+5.27);
    float ledge=max(0.,min(4.-abs(r.x),7.+r.z));
    float falloff=1.-smoothstep(.0,.92,ledge);
    float floorShade=1.-smoothstep(.0,.042,r.y);
    float under=1.-smoothstep(.1,.89,length(table));
    float shadow=(1.-smoothstep(.0,.53,length(max(vec2(0.),counter))))*.72 + under*.5;
    float ambient=(1.-floorShade*shadow)*(1.-.52*falloff*(.32+.68*floorShade));
    ambient*=.72+.28*smoothstep(.0,.39,3.24-r.y);
    float barLight=.47/(1.+dot(pen,pen)*1.44);
    float seatingLight=.27/(1.+dot(table,table)*.74);
    float shelfLight=.38*(1.-smoothstep(.0,.78,7.+r.z))*(1.-smoothstep(.0,1.25,abs(r.y-1.57)));
    vec3 fill=vec3(1.,.736,.48)*(.30+seatingLight+barLight+shelfLight);
    outgoingLight=ambient*(outgoingLight+diffuseColor.rgb*fill);
    #include <opaque_fragment>
   `,
      )
  }
  return material
}
const ceramic = surface(null, 0.48),
  oak = surface('oak', 0.53),
  walnut = surface('walnut', 0.41),
  stone = surface('stone', 0.72)

// Stock textures use metric planar UVs with a consistent grain direction.
function finish(parent, batch, mat, scale, cast = false) {
  const mesh = batch.mesh(parent, mat, cast)
  if (!scale) return
  const g = mesh.geometry
  const { position: p, normal: n } = g.attributes
  const uv = new Float32Array(2 * p.count)
  for (let i = 0; i < p.count; i++) {
    const across = Math.abs(n.getX(i)) > 0.7 ? p.getZ(i) : p.getX(i)
    const along = Math.abs(n.getY(i)) > 0.7 ? p.getZ(i) : p.getY(i)
    uv[2 * i] = across / scale
    uv[2 * i + 1] = along / scale
  }
  g.setAttribute('uv', new T.BufferAttribute(uv, 2))
}

// The short chalkboard always reflects items actually offered here.
function slate(group, spec, wood) {
  const selection = Array.isArray(spec.menu)
    ? spec.menu
        .filter((row) => row?.name && Number.isSafeInteger(row.price))
        .slice(0, 8)
    : []
  const key = JSON.stringify([
    spec.name,
    spec.accent,
    selection.map((r) => [r.name, r.price]),
  ])
  if (!signs.has(key)) {
    const map = paint(1536, 512, (c, w, h) => {
      const accent = new T.Color(spec.accent).lerp(new T.Color(0x111a16), 0.84)
      c.fillStyle = '#' + accent.getHexString()
      c.fillRect(0, 0, w, h)
      const rng = rand(91)
      for (let i = 0; i < 28000; i++) {
        c.fillStyle = i % 2 ? '#ffffd90b' : '#0d12120f'
        c.fillRect(w * rng(), h * rng(), 1 + rng() * 10, 1 + rng() * 2)
      }
      const paper = '#fff1d2',
        gold = '#e5b575'
      c.strokeStyle = gold
      c.lineWidth = 2
      c.strokeRect(16, 16, w - 32, h - 32)
      c.textAlign = 'center'
      c.fillStyle = paper
      c.font = 'italic bold 99px Georgia,serif'
      c.fillText(spec.name, w / 2, selection.length ? 129 : 281, w * 0.56)
      for (const dx of [-1, 1]) {
        c.save()
        c.translate(w / 2 + dx * 499, selection.length ? 85 : 240)
        c.strokeStyle = gold
        c.lineWidth = 4
        c.beginPath()
        c.arc(0, 0, 36, Math.PI, 2 * Math.PI)
        c.stroke()
        c.fillStyle = gold
        for (let j = 0; j < 5; j++)
          c.fillRect(-62 + j * 8, 5 + j * 6, 124 - j * 16, 2.4)
        for (let i = 0; i < 13; i++) {
          c.save()
          c.rotate(((i - 6) * Math.PI) / 12)
          c.fillRect(-1, -63, 3, i % 2 ? 9 : 15)
          c.restore()
        }
        c.restore()
      }
      if (!selection.length) return
      c.fillStyle = gold
      c.fillRect(64, 156, w - 128, 2)
      const rows = Math.ceil(selection.length / 2)
      for (let j = 0; j < selection.length; j++) {
        const item = selection[j],
          left = selection.length > 1 ? 74 + 733 * (j % 2) : 445
        const y = 180 + 298 * ((Math.floor(j / 2) + 0.5) / rows) + 16
        c.textAlign = 'left'
        c.fillStyle = paper
        c.font = '500 46px Georgia,serif'
        c.fillText(item.name, left, y, 491)
        c.textAlign = 'right'
        c.fillStyle = gold
        c.font = 'bold 42px Arial,sans-serif'
        c.fillText(money(item.price), left + 645, y, 142)
      }
    })
    signs.set(key, new T.MeshBasicMaterial({ map }))
  }
  wood.box(-0.98, 2.2, -6.9, 3.82, 1.322, 0.113, brass)
  plane(group, signs.get(key), -0.98, 2.2, -6.838, 3.75, 1.25)
}

function hang({ m, metal, lit }, x, z, height, size, accent) {
  const y = height
  const hoop = (a, b, r, s, tone, batch = metal) =>
    batch.pole([x, a, z], [x, b, z], size * r, size * s, tone, 20)
  hoop(3.18, 3.225, 0.105, 0.105, ink)
  m.pole([x, 3.21, z], [x, y + 0.32 * size, z], 0.008, 0.008, ink)
  hoop(y + 0.285 * size, y + 0.36 * size, 0.036, 0.036, brass)
  hoop(y + 0.265 * size, y + 0.311 * size, 0.071, 0.071, bronze)
  hoop(y + 0.207 * size, y + 0.272 * size, 0.155, 0.071, accent, m)
  hoop(y + 0.108 * size, y + 0.207 * size, 0.222, 0.155, accent, m)
  hoop(y + 0.015 * size, y + 0.108 * size, 0.253, 0.222, accent, m)
  hoop(y, y + 0.017 * size, 0.253, 0.253, brass)
  hoop(y + 0.001, y + 0.091 * size, 0.246, 0.072, linen, lit)
  hoop(y - 0.044 * size, y + 0.094 * size, 0.015, 0.093, 0xfff4d6, lit)
}

function shell(group, b, spec) {
  const { m, wood, timber, rock, lit, metal } = b
  const accent = spec.accent
  // Internal faces at the true wall and floor dimensions. A thick skirting
  // occludes the join, even at grazing angles from the opposite table.
  timber.box(0, -0.041, -3.5, 8, 0.082, 7, 0xffe5cb)
  rock.box(0, 1.62, -7.05, 8, 3.24, 0.1, 0xfff2dd)
  m.box(0, 3.218, -3.5, 8, 0.044, 7, 0xe8d0b4)
  for (let i = 0; i < 7; i++)
    wood.box(0, 3.115, -0.38 - 1.01 * i, 8, 0.17, 0.118, 0xffdfb0)
  for (const side of sides) {
    rock.box(4.045 * side, 1.62, -3.5, 0.09, 3.24, 7, 0xffedcf)
    m.box(3.98 * side, 0.48, -3.5, 0.04, 0.96, 7, accent)
    wood.box(3.951 * side, 0.97, -3.5, 0.1, 0.046, 7, 0xffedc9)
    m.box(3.946 * side, 0.928, -3.5, 0.047, 0.014, 7, brass)
    m.box(3.944 * side, 0.057, -3.5, 0.062, 0.114, 7, ink)
    for (let i = 0; i < 38; i++)
      m.box(3.954 * side, 0.51, -0.12 - 0.18 * i, 0.024, 0.81, 0.027, accent)
    const seating = tables.filter(([x]) => Math.sign(x) === side)
    for (const [i, [x, z]] of seating.entries()) {
      const idx = side < 0 ? i : i + 1
      wood.box(3.953 * side, 1.932, z, 0.093, 0.972, 1.432, 0xedb275)
      m.box(3.903 * side, 1.932, z, 0.015, 0.926, 1.388, ink)
      coastalPrint(
        group,
        3.891 * side,
        1.932,
        z,
        1.33,
        0.887,
        idx,
        (-side * Math.PI) / 2,
      )
      // Slim library picture lights.
      for (const off of [-0.31, 0.31])
        metal.box(3.844 * side, 2.559, z + off, 0.314, 0.017, 0.02, bronze)
      metal.box(3.693 * side, 2.559, z, 0.074, 0.061, 0.87, brass)
      lit.box(3.693 * side, 2.523, z, 0.064, 0.014, 0.828, linen)
      hang(b, x, z, 2.056, 1.18, accent)
    }
  }
  for (const x of barLamps) hang(b, x, -5.27, 2.17, 0.95, accent)
  slate(group, spec, wood)
}

// The pump is the shared roadside fixture. Turn the operator's -X side
// toward +Z and scale the whole rig to this shallower work surface.
function pump(b, accent) {
  const body = new Batch(),
    lamps = new Batch()
  espresso(body, lamps, 0, 0, 0, accent)
  for (const [source, dest] of [
    [body, b.metal],
    [lamps, b.lit],
  ]) {
    for (let i = 0; i < source.p.length; i += 3) {
      dest.p.push(
        machineX + 0.706 * source.p[i + 2],
        counter.top + 0.706 * source.p[i + 1],
        machineZ - 0.706 * source.p[i],
      )
    }
    dest.c.push(...source.c)
  }
}

function display(group, b) {
  const { m, wood, clear, metal, lit } = b
  const x = 1.16,
    z = -5.28
  const y = counter.top
  wood.box(x, y + 0.041, z, 1.25, 0.082, 0.62, 0xffe1a8)
  const tray = []
  for (const s of sides) {
    const t = x + s * 0.601
    for (const d of [-0.256, 0.256]) {
      metal.box(t, y + 0.329, z + d, 0.021, 0.51, 0.023, brass)
      metal.box(x, y + 0.57, z + d, 1.215, 0.019, 0.024, brass)
    }
    metal.box(t, y + 0.57, z, 0.023, 0.019, 0.52, brass)
    clear.quad(
      [t, y + 0.081, z - 0.25],
      [t, y + 0.081, z + 0.25],
      [t, y + 0.562, z + 0.25],
      [t, y + 0.562, z - 0.25],
      porcelain,
    )
  }
  clear.quad(
    [x - 0.601, y + 0.081, z + 0.25],
    [x + 0.601, y + 0.081, z + 0.25],
    [x + 0.601, y + 0.56, z + 0.25],
    [x - 0.601, y + 0.56, z + 0.25],
    porcelain,
  )
  clear.quad(
    [x - 0.601, y + 0.568, z + 0.25],
    [x + 0.601, y + 0.568, z + 0.25],
    [x + 0.601, y + 0.568, z - 0.25],
    [x - 0.601, y + 0.568, z - 0.25],
    porcelain,
  )
  lit.box(x, y + 0.556, z + 0.24, 1.15, 0.012, 0.013, linen)
  for (let row = 0; row < 2; row++) {
    const base = y + 0.095 + row * 0.237
    m.box(x, base, z, 1.174, 0.022, 0.494, porcelain)
    for (let j = -1; j <= 1; j++)
      tray.push([
        x + 0.34 * j,
        base + 0.012,
        z + 0.056 * Math.sin(row + 3 * j),
        0.22 * Math.cos(row + 4 * j),
      ])
    m.box(x, base + 0.028, z + 0.244, 0.205, 0.062, 0.016, ink)
    for (let j = 0; j < 2; j++)
      lit.box(
        x,
        base + 0.017 + 0.019 * j,
        z + 0.253,
        0.112 + 0.04 * j,
        0.003,
        0.002,
        porcelain,
      )
  }
  placeProps(group, 'cafe-pastry', tray)
}

function cabinet(group, b, spec) {
  const { m, wood, rock, metal, lit } = b
  const { accent } = spec
  const width = counter.right - counter.left
  // Recessed toe kick, walnut ribs and a thin stone cap with brass reveal.
  m.box(planX, 0.52, -5.29, width - 0.07, 0.99, 0.69, ink)
  rock.box(planX, counter.top - 0.029, -5.28, width, 0.058, 0.72, 0xfff1d5)
  for (let i = 0; i < 91; i++)
    wood.box(
      planX + (i - 45) * 0.062,
      0.537,
      -4.936,
      0.049,
      0.825,
      0.032,
      i % 3 === 1 ? 0xf6decc : (spec.wood ?? 0xfff2e7),
    )
  metal.box(planX, 0.952, -4.932, width - 0.06, 0.013, 0.013, bronze)
  lit.box(planX, 0.96, -4.933, width - 0.071, 0.009, 0.01, linen)
  for (const x of [counter.left + 0.03, counter.right - 0.03])
    wood.box(x, 0.541, -5.285, 0.056, 0.84, 0.692, 0xffe5bd)
  pump(b, accent)
  display(group, b)
  // Paper cups nested beside grinder; exposed rim, inner coffee and lids.
  const cyl = (x, z, y, h, r, s, c, n = 12) =>
    m.pole([x, y, z], [x, y + h, z], r, s, c, n)
  for (let i = 0; i < 3; i++) {
    const x = -1.918 + i * 0.148
    const z = -5.16
    const top = 1.205 + 0.054 * i
    cyl(x, z, 1.02, top - 1.02, 0.039, 0.057, porcelain)
    for (let j = 0; j < 4 + 3 * i; j++)
      cyl(x, z, top - 0.018 * j, 0.006, 0.059, 0.059, j ? accent : porcelain)
    cyl(x, z, top - 0.015, 0.02, 0, 0.056, 0x724731)
  }
  for (let i = 0; i < 2; i++) {
    const x = -1.884 + 0.232 * i
    const z = -5.435
    m.box(x, 1.204, z, 0.212, 0.362, 0.218, ink)
    metal.box(x, 1.293, z + 0.106, 0.15, 0.071, 0.018, brass)
    cyl(x, z, 1.379, 0.148, 0.057, 0.107, 0x40281c)
    cyl(x, z, 1.527, 0.016, 0.112, 0.111, ink)
    cyl(x, z, 1.543, 0.001, 0.106, 0, ink)
  }
  // Counter terminal with lit contactless mark.
  metal.box(-0.027, 1.114, -5.186, 0.045, 0.19, 0.065, bronze)
  m.box(-0.027, 1.208, -5.166, 0.419, 0.259, 0.038, ink)
  m.box(-0.027, 1.208, -5.145, 0.39, 0.218, 0.008, accent)
  for (let i = 1; i <= 3; i++)
    for (let j = 0; j < 5; j++) {
      const p = (k) => [
        -0.08 + i * 0.033 * Math.cos(k * 0.37 - 0.925),
        1.208 + i * 0.033 * Math.sin(k * 0.37 - 0.925),
        -5.137,
      ]
      lit.pole(p(j), p(j + 1), 0.004, 0.004, porcelain, 5)
    }
}

// Mortared staggered tile; use a single quad per tile and vary the tint
// in linear space. The shelves flank the real menu.
function backBar({ m, wood, rock, lit, metal }, spec) {
  const random = rand(91)
  for (let side of sides) {
    const x = side < 0 ? -3.45 : 2.494
    const width = side < 0 ? 0.96 : 2.63
    for (let j = 0; j < 2; j++) {
      const base = 1.576 + j * 0.546
      wood.box(x, base, -6.77, width, 0.052, 0.389, 0xfae5bf)
      lit.box(x, base - 0.027, -6.636, width - 0.08, 0.008, 0.011, linen)
      for (let s of sides)
        metal.box(
          x + s * (width * 0.5 - 0.057),
          base - 0.139,
          -6.875,
          0.027,
          0.245,
          0.032,
          brass,
        )
      const n = side < 0 ? 4 : 10
      for (let i = 0; i < n; i++) {
        const u = x + (i - (n - 1) * 0.5) * 0.213
        if (i === 1 && (j === 1 || side < 0)) {
          pottedFern(m, u, base + 0.026, -6.732, 0.335, 5 + i + j)
          continue
        }
        const c = [spec.accent, 0xd49e66, 0xdfd6b6, 0xad6138][
          Math.floor(random() * 4)
        ]
        const z = -6.716 + 0.08 * random()
        const h = 0.18 + random() * 0.074
        m.box(u, base + 0.026 + h / 2, z, 0.155, h, 0.124, c)
        m.box(u, base + 0.026 + h, z, 0.145, 0.033, 0.061, c)
        m.box(u, base + 0.029 + h, z, 0.136, 0.008, 0.075, ink)
        m.box(u, base + 0.113, z + 0.063, 0.104, 0.072, 0.007, porcelain)
        m.box(u, base + 0.123, z + 0.068, 0.068, 0.014, 0.004, ink)
      }
    }
  }
  wood.box(0, 0.509, -6.798, 7.956, 1.018, 0.348, 0xffecd5)
  rock.box(0, 1.04, -6.777, 7.976, 0.052, 0.425, 0xf9efd4)
  for (let i = 0; i < 13; i++) {
    const x = (i - 6) * 0.6
    m.box(x, 0.54, -6.614, 0.588, 0.864, 0.035, spec.accent)
    metal.box(x, 0.896, -6.584, 0.128, 0.017, 0.032, brass)
  }
  pottedFern(m, 3.515, 1.066, -6.761, 0.91, 383)
  for (let row = 0; row < 5; row++) {
    const y = 1.064 + row * 0.09
    for (let i = -16; i <= 16; i++) {
      const x = 0.233 * i + (row % 2) * 0.1165
      const tint = new T.Color(spec.accent).multiplyScalar(
        0.76 + 0.46 * random(),
      )
      m.quad(
        [x - 0.113, y, -6.991],
        [x + 0.113, y, -6.991],
        [x + 0.113, y + 0.085, -6.991],
        [x - 0.113, y + 0.085, -6.991],
        tint,
      )
    }
  }
}

export function coffeeRoom(group, spec) {
  const b = {
    m: new Batch(),
    timber: new Batch(),
    wood: new Batch(),
    rock: new Batch(),
    metal: new Batch(),
    clear: new Batch(),
    lit: new Batch(),
  }
  shell(group, b, spec)
  cabinet(group, b, spec)
  backBar(b, spec)
  finish(group, b.timber, oak, 2.88)
  finish(group, b.wood, walnut, 1.67)
  finish(group, b.rock, stone, 2.26, true)
  finish(group, b.m, ceramic)
  finish(group, b.metal, steel)
  finish(group, b.lit, glow)
  finish(group, b.clear, glass)
}
