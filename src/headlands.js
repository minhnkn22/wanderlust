import { coastBand } from './coastBands.js'
import { terrainSample } from './parkGround'
import { scenicGround, nearestVista } from './stops'
import { opening } from './approaches'
import distantSage from './assets/shrub_02_far.bin?inline&url'
import distantSprig from './assets/shrub_03_far.bin?inline&url'
import distantBrush from './assets/shrub_04_far.bin?inline&url'
import { agave } from './agave'
import { coastDrop } from './tide'
import { palmGrove } from './palms'
export { palmGrove }
import { ridge } from './highland'
import { localEnd, surveyGrid, sectionAt } from './mileGround'
import { swellAt } from './swell'
import { seconds, seaWind } from './weather'
import { swayShrub } from './leafLight'
import { grove } from './chaparral'
import { coverage } from './survey'
import flora42 from './assets/coastal_cliff_04_n.webp?inline&url'
import flora41 from './assets/coastal_cliff_04.webp?inline&url'
import flora40 from './assets/coastal_cliff_04.bin?inline&url'
import flora32 from './assets/coast_land_rocks_04_n.webp?inline&url'
import flora31 from './assets/coast_land_rocks_04.webp?inline&url'
import flora30 from './assets/coast_land_rocks_04.bin?inline&url'
import flora22 from './assets/sand_rocks_small_01_n.webp?inline&url'
import flora21 from './assets/sand_rocks_small_01.webp?inline&url'
import flora20 from './assets/sand_rocks_small_01.bin?inline&url'
import flora11 from './assets/shrub_04.webp?inline&url'
import flora10 from './assets/shrub_04.bin?inline&url'
import flora01 from './assets/shrub_03.webp?inline&url'
import flora00 from './assets/shrub_03.bin?inline&url'
import * as T from 'three'
import { kit, unpack } from './meshkit'
import { paint, rand, tau, Batch } from './geometry'
import heights from './assets/malibu.bin?inline&url'
import wall from './assets/coastal_cliff_01.bin?inline&url'
import face from './assets/coastal_cliff_02.bin?inline&url'
import reef from './assets/coast_rocks_02.bin?inline&url'
import tuft from './assets/grass_bermuda_01.bin?inline&url'
import bush from './assets/shrub_02.bin?inline&url'
import wallMap from './assets/coastal_cliff_01.webp?inline'
import wallN from './assets/coastal_cliff_01_n.webp?inline'
import faceMap from './assets/coastal_cliff_02.webp?inline'
import faceN from './assets/coastal_cliff_02_n.webp?inline'
import reefMap from './assets/coast_rocks_02.webp?inline'
import reefN from './assets/coast_rocks_02_n.webp?inline'
import tuftMap from './assets/grass_bermuda_01.webp?inline'
import bushMap from './assets/shrub_02.webp?inline'
import { heightField } from './terrainGrid'
import highland from './data/palisades.json'
import ridgeData from './assets/palisades.bin?inline&url'
const palisades = heightField(
  highland,
  new Int16Array(unpack(ridgeData).buffer),
)
const terrain = new Uint16Array(unpack(heights).buffer)
const { smoothstep, lerp } = T.MathUtils
// Census coordinates -> pixel centres in two Terrarium tiles.
export function relief(x, z, d, fallback) {
  const base = westernRelief(x, z, d, fallback)
  if (x <= -13400 || x >= 600 || z <= -4200 || z >= 680) return base
  const h = palisades(x / 90600 - 118.497, 34.011 - z / 111100, base + 5)
  return lerp(base, Math.max(0, h - 5), smoothstep(d, 26, 74))
}
function westernRelief(x, z, d, fallback) {
  if (x < -18200 || x > -9800 || z < -4750 || z > -300) return fallback
  const u = (((x / 90600 - 118.497 + 180) / 360) * 8192 - 1395) * 256 - 0.5
  const v =
    ((1 -
      Math.asinh(Math.tan(((34.011 - z / 111100) * Math.PI) / 180)) / Math.PI) *
      4096 -
      3271) *
      256 -
    0.5
  const edge = Math.min(u, v, 511 - u, 255 - v)
  if (edge < 0) return fallback
  const i = (u | 0) + (v | 0) * 512
  const sample = (n) => lerp(terrain[n], terrain[n + 1], u % 1)
  const h = lerp(sample(i), sample(i + 512), v % 1) * 0.25
  return lerp(
    fallback,
    Math.max(0, h - 5) * smoothstep(d, 25, 92),
    smoothstep(edge, 1, 26),
  )
}
const loader = new T.TextureLoader()
function scan(source, img, norm) {
  const g = Object.values(kit(source))[0]
  g.computeBoundingBox()
  const center = g.boundingBox.getCenter(new T.Vector3())
  g.translate(-center.x, 0, -center.z)
  const map = loader.load(img)
  map.colorSpace = T.SRGBColorSpace
  map.anisotropy = 4
  const mat = norm
    ? new T.MeshStandardMaterial({
        map,
        normalMap: loader.load(norm),
        roughness: 1,
        side: T.DoubleSide,
      })
    : new T.MeshLambertMaterial({ map, alphaTest: 0.42, side: T.DoubleSide })
  return { g, mat }
}
const models = [
  scan(wall, wallMap, wallN),
  scan(face, faceMap, faceN),
  scan(reef, reefMap, reefN),
  scan(tuft, tuftMap),
  scan(bush, bushMap),
]
const shadowTex = paint(96, 96, (c) => {
  const g = c.createRadialGradient(48, 48, 0, 48, 48, 47)
  g.addColorStop(0, '#150e06fa')
  g.addColorStop(0.53, '#190e0777')
  g.addColorStop(1, '#1a0d0500')
  c.fillStyle = g
  c.fillRect(0, 0, 96, 96)
})
const shade = new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2)
shade.userData.shared = true
models.push({
  g: shade,
  mat: new T.MeshBasicMaterial({
    map: shadowTex,
    transparent: true,
    depthWrite: false,
    opacity: 0.65,
  }),
})
const accents = [
  scan(flora00, flora01),
  scan(flora10, flora11),
  scan(flora20, flora21, flora22),
  scan(flora30, flora31, flora32),
  scan(flora40, flora41, flora42),
]
for (const { g } of accents) {
  g.computeBoundingBox()
  g.translate(0, -g.boundingBox.min.y, 0)
}
models.push(...accents, agave)
for (const [type, asset] of [
  [4, distantSage],
  [6, distantSprig],
  [7, distantBrush],
]) {
  const g = Object.values(kit(asset))[0]
  g.computeBoundingBox()
  const center = g.boundingBox.getCenter(new T.Vector3())
  g.translate(-center.x, type === 4 ? 0 : -g.boundingBox.min.y, -center.z)
  models[type].far = g
  const full = models[type].g
  full.computeBoundingBox()
  swayShrub(models[type].mat, full.boundingBox.max.y, seconds, seaWind)
}
export function bluffs(group, start, along, stop, ground) {
  const r = rand(start + 97),
    loose = rand(start + 5231)
  const props = new Map(),
    dummy = new T.Object3D(),
    col = new T.Color()
  const { palm, build } = palmGrove(group, r)
  const seedlings = grove(group, rand(start + 283), true),
    cover = grove(group, rand(start + 619), true)
  function add(type, s, x, y, z, angle, w, h, d, tone = 1) {
    const bucket = Math.floor(
      s /
        (type === 4 || (type >= 6 && type <= 8) || type === 11
          ? 22
          : type === 3
            ? 36
            : 288),
    )
    const key = type + '/' + bucket
    if (!props.has(key)) props.set(key, { s, type, list: [] })
    dummy.position.set(x, y + ridge.height(s), z)
    dummy.scale.set(w, h, d)
    dummy.rotation.y = angle
    dummy.updateMatrix()
    props.get(key).list.push([dummy.matrix.clone(), tone])
  }
  // Beyond the mown strip the verge carries rougher grass, set on the terrain
  // so it follows cuts, banks and surveyed ground. Card clumps read from the
  // driving seat for a few triangles each.
  function rough(s, a, side, from) {
    if (!ground) return
    for (let n = 0; n < 6; n++) {
      const w = side * (from + loose() * loose() * (19.8 - from)),
        x = a.x + Math.cos(a.angle) * w,
        z = a.z - Math.sin(a.angle) * w,
        y = ground(x, z, s),
        h = 0.32 + loose() * loose() * 0.9,
        hue = 0.62 + loose() * 0.5,
        kind = loose() < 0.8 ? 5 : 4
      if (y !== null) cover.at(x, y + ridge.height(s) - 0.1 * h, z, h, hue, kind)
    }
  }
  for (let s = start; s < start + 288; s += 6) {
    if (opening(s) || nearestVista(s, 34)) continue
    if (scenicGround(s)) {
      // Surveyed ground has its own datum, so only terrain-following cover runs.
      for (const side of [-1, 1]) rough(s, along(s), side, 7.4)
      continue
    }
    const a = along(s),
      near = Math.abs(s - stop(s)) < 31
    const local = (w) => [
      a.x + Math.cos(a.angle) * w,
      a.z - Math.sin(a.angle) * w,
    ]
    const sea = a.coast < 210
    const localPCH = coverage(a.x, a.z) > 0.45
    const pier = Math.abs(s - 17698) < 32
    if (localPCH && !near && !pier) {
      // Groups of drought-tolerant shrubs and fallen rocks around the road cut.
      const patch = 0.5 + 0.27 * Math.cos(s * 0.116) + 0.21 * Math.sin(s * 0.33)
      const curb = s > 15480 && s < 18030
      const off = (curb ? 10.5 : 8.1) + 2.1 * r()
      const cover = rand(2011 + s)
      const verge = s >= 15276 && s < 15410
      const wide = verge ? 16 : curb ? 11.61 : 9.52 + cover() * 4.5
      for (let i = 0; i < (verge ? 13 : 5); i++) {
        const t = cover() * 6
        const [x, z] = local(wide + cover() * 3.6 - (verge ? 2.21 : 1.55))
        const h = (0.41 + cover() * 0.61) * (verge ? 1.37 : 0.91)
        const X = x - Math.sin(a.angle) * t,
          Z = z - Math.cos(a.angle) * t
        add(
          11,
          s,
          X,
          -0.13,
          Z,
          cover() * tau,
          h,
          h * 1.1,
          h,
          0.71 + cover() * 0.63,
        )
        add(5, s, X, -0.086, Z, cover() * tau, h * 2.6, 1, h * 2.68)
        // Small tussocks between agaves, rooted on the same side of the curb.
        if (i === 0 && patch > 0.21) {
          const seed = rand(s + 121901)
          const count = Math.floor(4 + patch * 12)
          for (let n = 0; n < count; n++) {
            const u = seed() * 1.28 - 0.31,
              v = (seed() - 0.5) * 3.5
            seedlings.at(
              X + Math.cos(a.angle) * u - Math.sin(a.angle) * v,
              -0.13,
              Z - Math.sin(a.angle) * u - Math.cos(a.angle) * v,
              0.24 + seed() * 0.47,
              0.78 + seed() * 0.45,
              seed() > 0.38 ? 5 : 4,
            )
          }
        }
      }
      if (verge || patch > 0.55) {
        const [x, z] = local(wide - 0.52)
        const h = 0.83 + cover() * 1.02
        add(4, s, x, -0.21, z, cover() * tau, h, h * 1.27, h, 0.98)
        add(5, s, x, -0.077, z, cover() * tau, h * 2.9, 1, h * 2.68)
      }
      for (let j = 0; j < Math.ceil(5 * patch); j++) {
        const [x, z] = local(off + 11 * r())
        const h = 0.48 + r() * 1.25,
          t = r() * 6
        const which = r() > 0.53 ? 6 : 7
        add(
          which,
          s,
          x - Math.sin(a.angle) * t,
          -0.16,
          z - Math.cos(a.angle) * t,
          r() * tau,
          h * 2.64,
          h * 2.28,
          h * 2.51,
          0.62 + r() * 0.61,
        )
        add(
          5,
          s,
          x - Math.sin(a.angle) * t,
          -0.082,
          z - Math.cos(a.angle) * t,
          r() * tau,
          h * 1.5,
          1,
          h * 1.43,
        )
      }
      if (s % 12 === 0) {
        const [x, z] = local((curb ? 11 : 9.25) + r() * 5.4)
        add(
          8,
          s,
          x,
          -0.18,
          z,
          r() * tau,
          0.43 + r() * 0.43,
          0.31 + r() * 0.56,
          0.47 + r() * 0.56,
          0.79,
        )
      }
      if (patch > 0.65 && s % 36 === 0) {
        const [x, z] = local(20)
        add(9, s, x, -0.35, z, r() * tau, 0.85, 2.15, 1.16)
      }
      if (s % 96 === 0 && s < 16150) {
        const [x, z] = local(35 + r() * 5)
        add(
          10,
          s,
          x,
          -4.55,
          z,
          a.angle - Math.PI * 0.5 + r() * 0.17,
          0.45 + r() * 0.27,
          0.62 + r() * 0.51,
          0.69,
        )
      }
    }
    if (pier) continue
    const kind = sectionAt(s)[2]
    if (s > localEnd && kind === 'urban') continue
    const reach = coastBand(s)
    const palms =
      (localPCH || kind === 'urban' || kind === 'shore') &&
      (!reach || rand(104729 * s + 9581)() < reach.palms)
    if (palms && s < 140000 && s % 48 === 0 && !near) {
      palm(...local(10 + r() * 5), 8 + r() * 5, ridge.height(s))
      if (r() > 0.44) palm(...local(15 + r() * 3), 7 + r() * 5, ridge.height(s))
    }
    if (palms && s < 90000 && sea && s % 120 === 24)
      palm(...local(-10 - r() * 5), 9 + r() * 5, ridge.height(s))
    if (!localPCH && s % 48 === 0 && (!near || Math.abs(s - stop(s)) > 25)) {
      let [x, z] = local(39 + r() * 3)
      // Test the entire road bend, including the return leg of a hairpin.
      let clearance = Infinity
      for (let ds = -190; ds <= 190; ds += 5) {
        const q = along(s + ds)
        clearance = Math.min(clearance, Math.hypot(q.x - x, q.z - z))
      }
      const big = s > 385000 && s < 531000
      if (
        (s < localEnd ||
          (surveyGrid.ground(x, z) > ridge.height(s) + 9 &&
            kind === 'scrub')) &&
        clearance > 36
      ) {
        const t = s % 144 === 0 ? 0 : 1
        add(
          t,
          s,
          x,
          -3.1,
          z,
          a.angle - Math.PI / 2 + r() * 0.18 - 0.09,
          t ? 0.98 : 0.73,
          (0.85 + r() * 0.55) * (big ? 1.85 : 1),
          1.17,
          0.94 + r() * 0.35,
        )
      }
    }
    if (sea && s < localEnd && s % 60 === 0 && r() > 0.39) {
      const [x, z] = local(-Math.max(31, a.coast) - r() * 14)
      add(
        2,
        s,
        x,
        -0.78 - coastDrop(x),
        z,
        a.angle + r(),
        0.34 + r() * 0.31,
        0.46 + r() * 0.83,
        0.43 + r() * 0.36,
      )
    }
    for (let side of [-1, 1]) {
      if (near && side === 1) continue
      if ((side === 1 && s % 12 === 0) || (side === -1 && s % 24 === 0)) {
        const [x, z] = local(
            side * ((localPCH && s > 15480 && s < 18030 ? 9.3 : 7.3) + r() * 3),
          ),
          h = 0.34 + r() * 0.68
        add(4, s, x, -0.15, z, r() * tau, h, h, h, 1.08)
        add(5, s, x, -0.094, z, r() * tau, 2.7 * h, 1, 2.5 * h)
      }
      if (localPCH && s > 15480 && s < 18030) continue
      rough(s, a, side, 8.8)
      for (let n = 0; n < 5; n++) {
        const [x, z] = local(side * (5.95 + r() * 2.95)),
          sc = 2.4 + r() * 3
        add(
          3,
          s,
          x + r() - 0.5,
          -0.12,
          z + r() - 0.5,
          r() * tau,
          sc,
          sc,
          sc,
          2.1 + r() * 0.6,
        )
      }
    }
  }
  build()
  seedlings.build()
  cover.build()
  const batches = []
  for (const { s, type, list } of props.values()) {
    const { g, mat } = models[type],
      mesh = new T.InstancedMesh(g, mat, list.length)
    mesh.receiveShadow = true
    mesh.castShadow =
      type === 4 || type === 6 || type === 7 || type === 10 || type === 11
    list.forEach(([m, tone], i) => {
      mesh.setMatrixAt(i, m)
      mesh.setColorAt(i, col.setScalar(tone))
    })
    group.add(mesh)
    batches.push({
      mesh,
      type,
      s: s + (models[type].far ? 10 : 0),
      range: [503, 503, 448, 64, 66, 270, 64, 62, 85, 270, 480, 171][type],
    })
  }
  group.userData.lod = (pos, economy) => {
    for (const { mesh, s, range, type } of batches) {
      const d = Math.abs(pos - s)
      const near = d < (economy ? 13 : 29)
      const model = models[type]
      mesh.visible =
        d <
        range * (economy && (type === 3 || type === 11 || model.far) ? 0.67 : 1)
      if (model.far) {
        mesh.geometry = near ? model.g : model.far
        mesh.castShadow = near && !economy && type === 4
      }
      if (type === 11) mesh.castShadow = near && !economy
    }
  }
}

export function sloop(group) {
  const b = new Batch(),
    h = 0xf9e9d1
  b.pole([0, 0, 0], [0, 14.7, 0], 0.084, 0.044, 0x5a4a38)
  b.pole([0, 1.96, 0], [5, 1.93, 0], 0.069, 0.069, 0x433f35)
  for (const side of [-1, 1]) {
    const path = [
      [6, 0.76, 0.38],
      [4, 0.81, 1.37],
      [0, 0.96, 1.78],
      [-4, 0.99, 0.87],
      [-6, 1.31, 0],
    ]
    for (let i = 0; i < path.length - 1; i++) {
      const point = (i, t) => [
        path[i][0] * (0.81 + t * 0.19),
        -0.39 + t * (0.39 + path[i][1]),
        path[i][2] * side * (0.56 + 0.44 * t),
      ]
      for (const [u, v, c] of [
        [0, 0.67, 0x273f52],
        [0.67, 0.8, 0xc15c35],
        [0.8, 1, h],
      ])
        b.quad(point(i, u), point(i + 1, u), point(i + 1, v), point(i, v), c)
    }
    const sail = (u, v) => [
      side * ((side > 0 ? 5.3 : 4.8) * u + 0.17) * (1 - v),
      1.99 + v * (side > 0 ? 12.54 : 10.5),
      Math.sin(u * Math.PI) * (1 - v) * 1.13 - 0.14 * v,
    ]
    for (let k = 0; k < 7; k++)
      for (let l = 0; l < 12; l++) {
        b.quad(
          sail(k / 7, l / 12),
          sail((k + 1) / 7, l / 12),
          sail((k + 1) / 7, (l + 1) / 12),
          sail(k / 7, (l + 1) / 12),
          l === 8 && side < 0 ? 0x894539 : h,
        )
      }
  }
  b.box(1, 0.99, 0, 4.4, 0.81, 1.94, h)
  b.box(1, 1.37, 0, 3.7, 0.39, 1.96, 0x1a3041)
  return b.mesh(group, undefined, false)
}

// Moorings are anchored to the road chunk, so the boats stay put as you pass.
export function harbor(group, start, along) {
  const r = rand(start + 133)
  const boats = []
  for (let i = 0; i < 2; i++) {
    const a = along(start + (i === 0 ? 134 : 212) + r() * 38)
    if (
      scenicGround(a.s) ||
      a.s > localEnd ||
      Math.abs(a.s - 17698) < 145 ||
      a.coast > 132 ||
      r() < 0.25
    )
      continue
    const distance = Math.max(64, a.coast) + 48 + i * 85
    const patch = terrainSample(
      a.x - distance * Math.cos(a.angle),
      a.z + distance * Math.sin(a.angle),
    )
    if (patch && patch.shore > -24) continue
    const mesh = sloop(group)
    mesh.position.set(
      a.x - distance * Math.cos(a.angle),
      -0.3,
      a.z + distance * Math.sin(a.angle),
    )
    mesh.rotation.y = a.angle - Math.PI / 2 + r() * 0.8 - 0.4
    mesh.scale.setScalar(0.87 + r() * 0.5)
    boats.push(mesh)
    group.userData.boats = boats
  }
  group.userData.swell = (t, drop = 0) =>
    boats.forEach((b, i) => {
      const phase = t * 0.84 + b.position.x + i
      const { x, z } = b.position
      const swell = (u, v) => swellAt(x + u, z + v, 65, t, seaWind.value).height
      const c = Math.cos(b.rotation.y),
        sn = Math.sin(b.rotation.y)
      b.rotation.order = 'YXZ'
      b.rotation.z = Math.atan2(
        swell(4 * c, -4 * sn) - swell(-4 * c, 4 * sn),
        8,
      )
      b.rotation.x =
        Math.sin(phase) * 0.042 + Math.atan2(swell(-sn, -c) - swell(sn, c), 2)
      b.position.y = -0.45 - coastDrop(x) - drop + swell(0, 0)
    })
}

// Reuse the same cached scans for the walkable reserves and highway.
export function coastalScan(kind) {
  return models[
    { stack: 10, reef: 9, pebbles: 8, sage: 6, grass: 3, succulent: 11 }[kind]
  ]
}
