import { parkSurface, parkFurniture } from './coastalPark.js'
import { cliffPathLife } from './cliffPathLife.js'
import * as T from 'three'
import { chain, roundCorners } from './cliffRoute.js'
import { coastalRoutes } from './cliffAccess.js'
import { bayLandmarks } from './bayLandmarks.js'
import { bayCoast } from './bayCoast.js'
import { bayLife } from './bayLife.js'
import { Batch } from './geometry.js'
import { paving, sign } from './world.js'
import { StreetSurface, townAsphalt, sidewalk } from './townPaving.js'
import { fixture } from './illumination.js'
import { nighttime } from './environment.js'
import { cliffTrees } from './cliffTrees.js'
import { cliffLight } from './cliffLight.js'
import { cliffHouses } from './cliffHouses.js'
import { cliffCoast } from './cliffCoast.js'
import { cliffLife } from './cliffLife.js'
import grassURL from './assets/grass_path_3.webp?inline'
import dirtURL from './assets/gravel_road.webp?inline'

function bluffTerrain(root, c) {
  const cap = c.cap
  const loader = new T.TextureLoader()
  const tile = (url) => {
    const map = loader.load(url)
    map.wrapS = map.wrapT = T.RepeatWrapping
    map.colorSpace = T.SRGBColorSpace
    map.anisotropy = 4
    return map
  }
  const map = tile(grassURL),
    mix = tile(dirtURL)
  map.repeat.setScalar(0.133)
  const grass = new T.MeshStandardMaterial({
    map,
    roughness: 1,
    side: T.DoubleSide,
    color: 0xd2cb94,
  })
  grass.onBeforeCompile = (s) => {
    s.uniforms.dirt = { value: mix }
    s.fragmentShader =
      'uniform sampler2D dirt;\n' +
      s.fragmentShader.replace(
        '#include <map_fragment>',
        `
    vec2 q=vMapUv;
    vec3 broad=texture2D(map,q*.116).rgb;
    vec3 straw=texture2D(map,q).rgb;
    vec3 loam=texture2D(dirt,vec2(q.y,-q.x)*1.62).rgb;
    float moisture=smoothstep(.05,.34,broad.g+.11*(sin(q.y*.7)+cos(q.x*.56)));
    vec3 turf=mix(straw*vec3(1.27,1.08,.91),straw*vec3(.66,.84,.65),moisture);
    diffuseColor.rgb*=mix(turf,loam,.28*(1.-moisture))*(.79+broad*.88);
  `,
      )
  }
  if (c.park) parkSurface(grass, c)
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.BufferAttribute(c.capPositions(), 3))
  g.setAttribute('uv', new T.Float32BufferAttribute(cap.points.flat(), 2))
  g.setIndex(cap.indices)
  root.userData.terrainCap = g
  g.computeVertexNormals()
  const m = new T.Mesh(g, grass)
  m.receiveShadow = true
  root.add(m)
  return grass
}
import { streetPaint } from './streetPaint.js'
function section(root, path, start, end, link, low, grass, c) {
  const sea = c.seaSide,
    cliffSeats = c.seats
  const road = new StreetSurface(),
    side = new StreetSurface(),
    trim = new Batch(),
    turf = new Batch(),
    rails = new Batch()
  const level = link ? c.link.level : c.profile
  const at = (d, u, h = 0) => {
    const p = path.at(d, u)
    return [p.x, level(d) + h, p.z]
  }
  function stripe(batch, d, e, u, v, y, col = 0xffffff, h = y) {
    batch.patch?.(d, e, u, v, 8.8, 0)
    batch.quad(at(d, u, y), at(e, u, y), at(e, v, h), at(d, v, h), col)
  }
  const cuts = link
    ? []
    : c.cuts
        .map((q) => ({ ...q, d: c.roadAt(q.x, q.z).d }))
        .filter((q) => q.d > start - 12 && q.d < end + 12)
  const markings = !link && streetPaint(c, start, end, trim, stripe, low)
  const step = 2
  for (let d = start; d < end; d += step) {
    const e = Math.min(end, d + step)
    const opening = cuts.some((q) => Math.abs(q.d - d - 1) < 6.5)
    const join = link && d > path.length - 10
    if (!join) stripe(road, d, e, -4.48, 4.48, 0)
    const paint = markings ? markings(d, e) : null
    if (!paint?.gap && !opening && !join && d < path.length - 13) {
      for (const a of [-1, 1]) {
        stripe(trim, d, e, a * 0.073, a * 0.165, 0.014, 0xfac337)
        stripe(trim, d, e, a * 3.63, a * 3.74, 0.013, 0xf7f3de)
      }
      if (d % 12 < 2 && !low)
        trim.box(...at(d, 0, 0.026), 0.103, 0.03, 0.105, 0xffcd34)
    }
    for (const a of [-1, 1]) {
      if (join || (a !== sea && opening)) continue
      const edge = a === sea && !link ? 8.62 : 7.24
      stripe(
        trim,
        d,
        e,
        4.45 * a,
        4.48 * a,
        -0.12,
        paint?.red ?? 0x87837d,
        0.118,
      )
      stripe(trim, d, e, 4.48 * a, 4.73 * a, 0.118, paint?.red ?? 0xd3c9b9)
      stripe(
        side,
        d,
        e,
        4.73 * a,
        edge * a,
        0.114,
        a === sea && !link ? 0xaaa8a1 : 0xfff4df,
      )
      stripe(trim, d, e, edge * a, (edge + 0.12) * a, 0.114, 0x8c8479, -0.26)
      if (link && path.at(d).z < 695)
        stripe(turf, d, e, edge * a, 105 * a, -0.092)
      if (!link && a === sea) {
        stripe(trim, d, e, sea * 4.94, sea * 5, 0.119, 0xeee8d6)
        if (d % 6 < 2)
          stripe(trim, d, e, sea * 6.61, sea * 6.68, 0.119, 0xd1ac69)
        const rail = path.at(d, sea * 9.16)
        const rim = c.shore(rail.x, rail.z)
        if (rim < 9 && d % 60 >= 6) {
          const post = at(d, sea * 8.86, 0.98)
          rails.box(
            post[0],
            post[1] - 0.51,
            post[2],
            0.14,
            1.23,
            0.14,
            0x775a40,
            rail.angle,
          )
          for (const h of [0.46, 0.86])
            rails.pole(
              at(d, sea * 8.86, h),
              at(e, sea * 8.86, h),
              0.061,
              0.061,
              0x947653,
              5,
            )
        }
      }
    }
  }
  // Project the terminating leg and level its mouth where sidewalks open.
  for (const q of cuts) {
    if (q.d < start || q.d >= end) continue
    const p = c.at(q.d)
    const pt = (u, d, h) => {
      const x = p.x - Math.sin(q.angle) * d + Math.cos(q.angle) * u,
        z = p.z - Math.cos(q.angle) * d - Math.sin(q.angle) * u
      return [x, c.ground(x, z) + h, z]
    }
    for (let j = 0; j < 14; j++) {
      const a = 3 + j * 5,
        b = a + 5
      road.patch(a, b, -5.3, 5.3, 10.6, 0)
      road.quad(
        pt(-5.3, a, 0.007),
        pt(-5.3, b, 0.007),
        pt(5.3, b, 0.007),
        pt(5.3, a, 0.007),
        0xffffff,
      )
    }
    trim.quad(
      pt(-4.8, 8, 0.028),
      pt(-4.8, 8.33, 0.028),
      pt(-0.3, 8.33, 0.028),
      pt(-0.3, 8, 0.028),
      0xe9e4d5,
    )
    const post = at(q.d + 8, -sea * 5.19, 2.87)
    trim.pole(at(q.d + 8, -sea * 5.19, 0.05), post, 0.044, 0.044, 0x74817c)
    const label = q.name
      .replace(' Street', ' St')
      .replace(' Avenue', ' Ave')
      .replace(' Boulevard', ' Blvd')
    sign(
      root,
      label,
      post[0],
      post[1] - 0.17,
      post[2],
      1.87,
      0.34,
      '#126750',
      '#f9fff8',
      p.angle,
    )
  }
  for (const q of cliffSeats) {
    if (link || q.d < start || q.d >= end) continue
    const pad = (u, h, d, w, b, l, t) =>
      trim.box(
        ...at(q.d + d, sea * (8.3 - u), h),
        w,
        b,
        l,
        t,
        q.angle + (sea * Math.PI) / 2,
      )
    for (const d of [-0.76, 0.76]) {
      pad(0, 0.33, d, 0.39, 0.42, 0.12, 0x37494d)
      pad(0.26, 0.67, d, 0.06, 0.85, 0.072, 0x37494d)
    }
    for (let j = 0; j < 5; j++)
      pad(0.103 * j - 0.21, 0.56, 0, 0.087, 0.068, 2.05, 0xb87548)
    for (let j = 0; j < 3; j++)
      pad(0.26, 0.76 + j * 0.127, 0, 0.072, 0.105, 2.05, 0x955736)
  }
  for (let d = start + 25; d < end - 5; d += link ? 50 : 72) {
    if (cuts.some((q) => Math.abs(q.d - d) < 9)) continue
    const top = at(d, -sea * 5.05, 7.81)
    trim.pole(at(d, -sea * 5.05, 0), top, 0.094, 0.042, 0x677575)
    const arm = at(d, -sea * 3.7, 8.05),
      lamp = at(d, -sea * 3.04, 8.05)
    trim.pole(top, arm, 0.049, 0.034, 0x536064)
    trim.pole(arm, lamp, 0.041, 0.04, 0x536064)
    trim.box(...lamp, 0.78, 0.125, 0.31, 0x6f7475, path.at(d).angle)
    fixture(root, lamp, path.at(d).angle, false, level(d), 0.69)
  }
  if (road.p.length) paving(road, root, townAsphalt)
  if (side.p.length) paving(side, root, sidewalk)
  if (turf.p.length) paving(turf, root, grass)
  trim.mesh(root, undefined, false)
  rails.mesh(root)
}
// Draw the same approach the guide walks. Fit short strips to the actual
// cap triangles and feather both edges into the dry grass.
function lookoutTrails(root, c) {
  const cliffStops = c.stops,
    terrainHeight = c.terrainHeight
  const walk = new Batch(),
    timber = new Batch()
  for (const stop of cliffStops) {
    if (!stop.trail || stop.parkPath != null || !stop.via?.length) continue
    const center = c.local(stop)
    const path = chain(roundCorners([...stop.via, [center.x, center.z]]))
    function point(d, u, h = 0) {
      const p = path.at(d, u)
      return [p.x, terrainHeight(p.x, p.z) + 0.029 + h, p.z]
    }
    for (let d = 0; d < path.length; d += 0.85) {
      const b = Math.min(path.length, d + 0.85)
      const width = (s) =>
        1.04 +
        0.054 * Math.sin(s * 1.7) +
        0.68 * Math.max(0, 1 - (path.length - s) / 5)
      for (const [u, v, color] of [
        [-1.25, -1, 0x907754],
        [-1, 1, 0xdabf92],
        [1, 1.25, 0x907754],
      ]) {
        walk.quad(
          point(d, width(d) * u),
          point(b, width(b) * u),
          point(b, width(b) * v),
          point(d, width(d) * v),
          color,
        )
      }
    }
    // The trail opens onto a small gravel apron just inland of the lip.
    const edge = (t) => {
      const x = center.x + 2.15 * Math.cos(t),
        z = center.z + 2.15 * Math.sin(t)
      return [x, terrainHeight(x, z) + 0.04, z]
    }
    for (let j = 0; j < 24; j++) {
      const at = (n) => edge((n * Math.PI) / 12)
      walk.tri(
        [center.x, terrainHeight(center.x, center.z) + 0.042, center.z],
        at(j + 1),
        at(j),
        0xdac398,
      )
    }
    for (let d = 5; d + 7 < path.length; d += 2.35) {
      const post = point(d, -1.58, 0.4)
      timber.box(...post, 0.12, 0.94, 0.12, 0x745037, path.at(d).angle)
      if (d + 9.35 >= path.length) break
      for (const y of [0.31, 0.72])
        timber.pole(
          point(d, -1.58, y),
          point(d + 2.35, -1.58, y),
          0.046,
          0.046,
          0xa28158,
          5,
        )
    }
    const p = point(5, 1.8, 0.71)
    timber.box(...p, 0.15, 1.66, 0.15, 0x694930)
    const angle = path.at(5).angle
    sign(
      root,
      stop.name,
      p[0] + Math.sin(angle) * 0.1,
      p[1] + 0.54,
      p[2] + Math.cos(angle) * 0.1,
      2.04,
      0.4,
      '#65432f',
      '#ffe8b6',
      angle,
    )
  }
  if (walk.p.length) {
    const mat = new T.MeshStandardMaterial({
      map: new T.TextureLoader().load(dirtURL),
      roughness: 1,
      vertexColors: true,
      side: T.DoubleSide,
    })
    mat.map.wrapS = mat.map.wrapT = T.RepeatWrapping
    mat.map.colorSpace = T.SRGBColorSpace
    mat.map.repeat.setScalar(0.225)
    paving(walk, root, mat)
  }
  timber.mesh(root)
}
function avenues(root, low, c) {
  const trail = new T.Group()
  root.add(trail)
  if (c.park) parkFurniture(root, c)
  lookoutTrails(trail, c)
  const trailCenter = c.at(c.length)

  const cells = [],
    grass = bluffTerrain(root, c)
  for (const path of [c, c.link].filter(Boolean)) {
    for (let d = path === c ? 0 : path.begin; d < path.length; d += 200) {
      const g = new T.Group()
      root.add(g)
      cells.push({ g, ...path.at(d + 100) })
      section(
        g,
        path,
        d,
        Math.min(path.length, d + 200),
        path !== c,
        low,
        grass,
        c,
      )
    }
  }
  return (x, z, t, night) => {
    trail.visible =
      Math.hypot(x - trailCenter.x, z - trailCenter.z) < (low ? 410 : 720)
    for (const cell of cells) {
      const distance = Math.hypot(x - cell.x, z - cell.z)
      cell.g.visible = distance < (low ? 600 : 950)
      for (const { flare, wash } of cell.g.userData.lamps || []) {
        flare.visible = wash.visible = night > 0.02 && distance < 410
      }
    }
  }
}
const kits = {
  'west-cliff': [
    cliffLight,
    cliffTrees,
    cliffCoast,
    cliffHouses,
    cliffLife,
    cliffPathLife,
  ],
  monterey: [
    bayLandmarks,
    cliffTrees,
    bayCoast,
    (root, c, low) => cliffHouses(root, c, low, c.houses),
    bayLife,
  ],
}
export function cliffScene(parent) {
  const scenes = coastalRoutes.map((site) =>
    buildScene(parent, site, kits[site.id]),
  )
  return (p, time, low) => {
    let boats
    for (const draw of scenes) boats = draw(p, time, low) ?? boats
    return boats
  }
}
function buildScene(parent, c, components) {
  let root, updates
  return (p, time, low) => {
    const { x, z } = c.local(p)
    const live = c.inside(x, z, 900) && Math.abs(p.s - c.s) < 1300
    if (!live) {
      if (root) root.visible = false
      return
    }
    if (!root) {
      root = new T.Group()
      root.position.set(c.anchor.x, 0, c.anchor.z)
      parent.add(root)
      updates = [
        avenues(root, low, c),
        ...components.map((fn) => fn(root, c, low)),
      ]
    }
    root.visible = true
    for (const update of updates) update?.(x, z, time, nighttime.value)
    return root.userData.boats
  }
}
