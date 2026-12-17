import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { Batch, paint, plane } from './geometry.js'
import { coffeeTables } from './coffeeTables.js'
import { money } from './goods.js'
import { pottedFern, coastalPrint, floorPool } from './rooms.js'
import { milled } from './textiles.js'
import { longboard } from './shoreGear.js'

const gold = 0xd7a360,
  dark = 0x242b2d,
  pine = 0x53362a,
  sand = 0xffecd2
const palette = [0xb8492b, 0xe6ae55, 0x157072, 0xe4d0b9, 0x344967]
const led = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })

// Give surfaces a little bounce from the warm pendants. No interior point
// lights or extra shadow passes. The boards use the existing scanned oak.
function material(type) {
  const m = type
    ? milled(type, 1, 1)
    : new T.MeshStandardMaterial({ roughness: 0.64 })
  m.vertexColors = true
  m.side = T.DoubleSide
  m.onBeforeCompile = (shader) => {
    shader.vertexShader =
      'varying vec3 localMetres;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nlocalMetres=position;',
      )
    shader.fragmentShader =
      'varying vec3 localMetres;\n' +
      shader.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
      vec3 p=localMetres;
      vec2 beam=vec2(abs(p.x)-3.35, abs(p.z+3.19)-1.45);
      float lamps=.33/(1.+dot(beam,beam));
      float desk=.38/(1.+pow(abs(p.z+6.44),2.));
      float edge=min(6.-abs(p.x),p.z+9.5);
      outgoingLight+=diffuseColor.rgb*vec3(1.,.78,.53)*(.29+lamps+desk);
      outgoingLight*=.63+.37*smoothstep(.0,.61,edge);
      #include <opaque_fragment>
    `,
      )
  }
  return m
}
const oak = material('oak'),
  enamel = material(),
  fabric = material('jersey')
function surface(batch, parent, material, scale) {
  const mesh = batch.mesh(parent, material, false)
  if (!mesh || !scale) return
  const { position: p, normal: n } = mesh.geometry.attributes
  const uv = new Float32Array(2 * p.count)
  for (let i = 0; i < p.count; i++) {
    uv[2 * i] = (Math.abs(n.getX(i)) > 0.67 ? p.getZ(i) : p.getX(i)) / scale
    uv[2 * i + 1] = (Math.abs(n.getY(i)) > 0.67 ? p.getZ(i) : p.getY(i)) / scale
  }
  mesh.geometry.setAttribute('uv', new T.BufferAttribute(uv, 2))
}

// Upholstery shares a single fabric batch across both sides of the lobby.
function soft(batch, x, y, z, w, h, d, color) {
  const g = new RoundedBoxGeometry(w, h, d, 1, Math.min(0.08, h * 0.45))
  const p = g.attributes.position
  const point = (i) => [p.getX(i) + x, p.getY(i) + y, p.getZ(i) + z]
  for (let i = 0; i < p.count; i += 3)
    batch.tri(point(i), point(i + 1), point(i + 2), color)
  g.dispose()
}

function notice(group, shop) {
  const list = shop.menu ?? shop.inventory
  const map = paint(768, 320, (c, w, h) => {
    c.fillStyle = shop.accent
    c.fillRect(0, 0, w, h)
    c.strokeStyle = '#edc289'
    c.lineWidth = 3
    c.strokeRect(8, 8, w - 16, h - 16)
    c.textAlign = 'center'
    c.font = 'bold italic 61px Georgia,serif'
    c.fillStyle = '#fff2d9'
    c.fillText(shop.name, w / 2, list ? 72 : 133, 675)
    c.font = 'bold 28px Arial,sans-serif'
    if (!list) c.fillText([...shop.subtitle].join(' '), w / 2, 208, 660)
    else
      list.forEach((r, i) => {
        c.textAlign = 'left'
        c.fillText(r.name, 51, 123 + i * 41, 490)
        c.textAlign = 'right'
        c.fillStyle = '#ffdb95'
        c.fillText(money(r.price), 712, 123 + i * 41)
        c.fillStyle = '#fff2d9'
      })
  })
  plane(group, new T.MeshBasicMaterial({ map }), 0, 2.31, -9.16, 3.41, 1.42)
}

function pendant(m, lit, x, z, accent) {
  m.pole([x, 3.54, z], [x, 2.71, z], 0.012, 0.011, dark)
  m.pole([x, 2.71, z], [x, 2.59, z], 0.051, 0.059, gold, 12)
  m.pole([x, 2.61, z], [x, 2.39, z], 0.103, 0.289, accent, 22)
  m.pole([x, 2.39, z], [x, 2.36, z], 0.292, 0.292, gold, 22)
  lit.pole([x, 2.36, z], [x, 2.322, z], 0.287, 0.034, 0xffdc9a, 22)
}

function lobby({ group, m, lit, timber, textile }, shop) {
  const {
    accent,
    wood,
    room: {
      suite,
      queen: [x, z, w, d],
      lounge: [lx, lz, lw, ld],
    },
  } = shop
  // Guest room with a private entry beside reception.
  for (const [px, pz, pw, pd] of suite) {
    m.box(px, 1.78, pz, pw, 3.56, pd, sand)
    m.box(px, 0.52, pz, pw + 0.044, 1.04, pd + 0.044, accent)
    timber.box(px, 1.05, pz, pw + 0.078, 0.048, pd + 0.078, wood)
  }
  m.box(3.41, 2.93, -4.84, 1.22, 1.19, 0.22, accent)
  timber.box(x, 0.31, z, w, 0.45, d, wood)
  timber.box(x, 0.83, z - d / 2, w + 0.65, 1.57, 0.141, 0xffdbac)
  for (let i = -7; i <= 7; i++)
    timber.box(
      x + i * 0.161,
      1.05,
      z - d / 2 + 0.08,
      0.113,
      1.05,
      0.064,
      0xffeda8,
    )
  soft(textile, x, 0.548, z, w + 0.03, 0.227, d, 0xfff7e8)
  soft(textile, x, 0.663, z + 0.26, w + 0.054, 0.132, d - 0.48, 0xfffcea)
  soft(textile, x, 0.739, z + 0.702, w + 0.072, 0.061, 0.451, accent)
  for (const s of [-1, 1]) {
    soft(textile, x + 0.43 * s, 0.758, z - 0.699, 0.792, 0.219, 0.561, 0xfff6f1)
    const nx = x + s * 1.218
    timber.box(nx, 0.374, z - 0.771, 0.436, 0.748, 0.448, 0xffde9f)
    m.pole([nx, 0.751, z - 0.74], [nx, 1.162, z - 0.74], 0.047, 0.029, gold)
    lit.pole(
      [nx, 1.077, z - 0.74],
      [nx, 1.343, z - 0.74],
      0.168,
      0.121,
      0xffdba2,
      14,
    )
  }
  coastalPrint(group, x, 2.372, -9.279, 1.953, 1.302, 2, 0)
  floorPool(group, x, 0.009, z, w + 0.91, d + 0.863)
  timber.box(lx, 0.219, lz, lw, 0.316, ld, wood)
  soft(textile, lx - 0.443, 0.693, lz, 0.243, 0.865, ld, accent)
  for (let i = -1; i <= 1; i++) {
    const p = lz + i * 1.11
    soft(textile, lx, 0.426, p, 0.97, 0.162, 1.09, 0xc48b66)
    soft(textile, lx - 0.265, 0.704, p, 0.242, 0.563, 1.05, 0xce9671)
    soft(
      textile,
      lx - 0.101,
      0.717,
      p + 0.193,
      0.196,
      0.45,
      0.46,
      i === 0 ? sand : accent,
    )
  }
  floorPool(group, lx, 0.01, lz, lw + 0.8, ld + 0.45)
}

let board
function surf({ group, m, timber }, shop) {
  const { accent, room } = shop
  for (const [x, z, w, d] of room.stacks) {
    timber.box(x, 0.372, z, w, 0.739, d, 0xf4b988)
    timber.box(x, 0.758, z, w + 0.06, 0.05, d + 0.053, 0xffdfa8)
    for (let row = 0; row < 2; row++)
      for (let col = 0; col < 5; col++) {
        const u = x + (col - 2) * 0.472,
          v = z + (row - 0.5) * 0.462
        for (let i = 0; i < 4; i++) {
          const y = 0.825 + i * 0.081
          m.box(u, y, v, 0.422, 0.079, 0.395, palette[(i + col + row) % 5])
          m.box(u, y, v + 0.197, 0.184, 0.039, 0.009, sand)
        }
        m.box(u, 1.117, v, 0.082, 0.014, 0.095, accent)
      }
    floorPool(group, x, 0.008, z, w + 1.29, d + 1)
  }
  for (const [x, z, w, d] of room.boards) {
    timber.box(x, 0.122, z, w, 0.231, d, 0xd9a276)
    timber.box(x, 1.08, z - 0.147, w, 0.106, 0.171, 0xf5be8a)
    for (const i of [-1, 0, 1]) {
      const u = x + i * 0.808
      for (const dir of [-1, 1])
        m.box(u + dir * 0.297, 0.529, z, 0.036, 0.664, 0.112, dark)
      const b = board ? board.clone() : longboard(group)
      if (!board) board = b
      else group.add(b)
      b.position.set(u, 1.395, z + 0.159)
      b.rotation.x = -Math.PI / 2
      b.rotation.z = i * 0.032
      b.scale.set(1, 0.94, 1 + i * 0.059)
      b.position.y += i * 0.069
    }
    floorPool(group, x, 0.008, z, w + 0.786, d + 0.81)
  }
}

function galley({ group, m, timber, lit }, shop) {
  coffeeTables(group, shop)
  for (const [x, z] of shop.room.tables)
    floorPool(group, x, 0.007, z, 2.43, 3.04)
  // Exposed tiled galley, copper pots, service ledge and plate stacks.
  for (const [x, z, width, depth] of shop.room.galley) {
    const s = Math.sign(x)
    timber.box(x, 0.506, z, width, 1.012, depth, 0xaf7553)
    m.box(x, 1.047, z, 3.231, 0.089, 0.952, 0xc9d2d0)
    for (let i = 0; i < 4; i++) {
      const u = x + (i - 1.5) * 0.72
      m.box(u, 0.55, z + 0.47, 0.694, 0.798, 0.058, shop.accent)
      m.box(u, 0.81, z + 0.514, 0.24, 0.043, 0.062, gold)
      if (s < 0) {
        m.pole([u, 1.096, z], [u, 1.141, z], 0.27, 0.26, dark, 14)
        m.pole([u, 1.133, z], [u, 1.413, z], 0.18, 0.23, 0xb36c45, 16)
        m.pole([u, 1.413, z], [u, 1.446, z], 0.237, 0, 0xe8ad74, 16)
        m.box(u, 1.457, z, 0.092, 0.042, 0.031, dark)
      } else
        for (let j = 0; j < 7; j++)
          m.pole(
            [u, 1.1 + j * 0.037, z],
            [u, 1.133 + j * 0.037, z],
            0.13,
            0.159,
            sand,
            14,
          )
    }
    m.box(x, 2.46, z, 3.207, 0.44, 0.852, 0x7a8584)
    for (let i = -9; i <= 9; i++)
      m.box(x + i * 0.156, 2.334, z + 0.441, 0.094, 0.139, 0.027, 0x354045)
    lit.box(x, 2.221, z + 0.208, 2.74, 0.059, 0.158, 0xffdb8c)
  }
}

function register({ m, lit, timber, group }, shop) {
  const {
    accent,
    room: {
      counter: [x, z, w, d],
    },
  } = shop
  timber.box(x, 0.503, z, w, 1.006, d, 0xd8a779)
  for (let i = -18; i <= 18; i++)
    m.box(x + i * 0.113, 0.478, z + d / 2, 0.044, 0.931, 0.076, accent)
  m.box(x, 1.054, z, w + 0.08, 0.103, d + 0.114, 0xe8ddd4)
  m.box(x, 0.922, z + d / 2 + 0.043, w, 0.026, 0.067, gold)
  lit.box(x, 1.005, z + d / 2 + 0.038, w, 0.023, 0.024, 0xffe2a4)
  m.box(x - 0.48, 1.2, z, 0.224, 0.203, 0.179, dark)
  m.box(x - 0.48, 1.407, z, 0.467, 0.295, 0.083, dark)
  lit.box(x - 0.48, 1.407, z + 0.042, 0.412, 0.256, 0.004, 0x8cbabb)
  for (let i = 0; i < 4; i++)
    m.box(x - 0.52, 1.491 - i * 0.051, z + 0.051, 0.286, 0.018, 0.009, sand)
  m.box(x + 0.103, 1.166, z + 0.27, 0.149, 0.119, 0.149, dark)
  lit.box(x + 0.103, 1.229, z + 0.27, 0.122, 0.012, 0.097, 0xa7e0dc)
  pottedFern(m, x + 1.67, 1.111, z, 0.591, 31)
  for (const dx of [-1.399, 0, 1.399]) pendant(m, lit, x + dx, z, accent)
  floorPool(group, x, 0.007, z, w + 1, d + 1)
  timber.box(0, 2.31, -9.239, 3.55, 1.55, 0.118, 0xf4c287)
  notice(group, shop)
}

function walls({ m, lit, timber, group }, shop) {
  const {
    accent,
    room: { width: w, height: h, depth: d },
  } = shop
  timber.box(0, -0.038, -d / 2, w - 0.37, 0.076, d - 0.12, 0xffe4cf)
  m.box(0, h - 0.077, -d / 2, w - 0.24, 0.142, d, sand)
  for (let i = 0; i < 9; i++)
    timber.box(0, h - 0.219, -i - 1, w - 0.26, 0.17, 0.13, 0xe0aa76)
  for (const s of [-1, 1]) {
    const u = s * (w / 2 - 0.21)
    m.box(u, 1.76, -d / 2, 0.085, 3.49, d - 0.18, 0xffe6cc)
    m.box(u, 0.511, -d / 2, 0.143, 1.022, d - 0.18, accent)
    timber.box(u, 1.038, -d / 2, 0.192, 0.081, d - 0.18, 0xffdaa8)
    m.box(u, 0.087, -d / 2, 0.171, 0.15, d - 0.18, dark)
    for (let k = 0; k < 3; k++) {
      const z = -1.82 - k * 2.75
      if (shop.kind === 'hotel' && s === 1 && k === 2) continue
      timber.box(u - s * 0.063, 2.115, z, 0.082, 1.144, 1.65, 0xffc775)
      coastalPrint(
        group,
        u - s * 0.132,
        2.115,
        z,
        1.54,
        1.027,
        k,
        (-s * Math.PI) / 2,
      )
      m.box(u - s * 0.179, 2.744, z, 0.281, 0.045, 0.812, gold)
      lit.box(u - s * 0.249, 2.717, z, 0.09, 0.023, 0.747, 0xffd393)
    }
    for (const z of [-1.74, -4.64]) pendant(m, lit, s * 3.35, z, accent)
    pottedFern(m, s * 5.354, 0, -1.02, 1.11, s * 169)
  }
  m.box(0, 1.81, -9.314, 11.718, 3.62, 0.039, sand)
}

export function fitSeafront(group, shop) {
  const parts = {
    group,
    m: new Batch(),
    lit: new Batch(),
    timber: new Batch(),
    textile: new Batch(),
  }
  walls(parts, shop)
  register(parts, shop)
  const furnish = { kitchen: galley, surf, hotel: lobby }
  furnish[shop.kind](parts, shop)
  surface(parts.m, group, enamel)
  surface(parts.timber, group, oak, 2.26)
  surface(parts.textile, group, fabric, 0.541)
  parts.lit.mesh(group, led, false)
}
