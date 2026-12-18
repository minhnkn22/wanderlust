import { terraceFront } from './terraceFront'
import { streetContact } from './streetContact'
import { layTerrace } from './hillPaving'
import {distantDistrict,hillTower} from './distantDistrict'
import { renderCourt } from './chargeCourtArt'
import { goldenStreets } from './goldenStreets'
import { cityPiers } from './builder/cityPiers.js'
import { pierVisit } from './pierVisit.js'
import { pierScenery } from './pierScenery.js'
import { bikeway } from './bikeway'
import { gallery } from './homeFront.js'
import { corridors, storefront } from './builder/shopfront.js'
import { Lettering, shopfront } from './shopfront.js'
import { elevation, streetTrim } from './facades.js'
import { WallBatch } from './wallBatch.js'
import { parkedVehicles } from './rightOfWay'
import { bluffScenery } from './bluffScenery'
import { avenueFlow } from './avenueFlow'
import { signalStreet } from './signalStreet'
import { streetFace, porch, neighborhood, turf } from './neighborhood'
import { spatialIndex, bounds } from './plots'
import { suspension, embankment } from './span'
import { inCity } from './townDrive'
import { crosswalk } from './crosswalk'
import { retail } from './retail'
import { horizon } from './ridgeline'
import { furnishBays, panes } from './glazing'
import { palmGrove } from './headlands'
import { grove } from './chaparral'
import { streetTreeKind, treeSize } from './builder/trees.js'
import { boulevard } from './boulevard'
import { pruneFlowers } from './planting'
import { buildings } from './environment'
import { StreetSurface, townAsphalt, sidewalk } from './townPaving.js'
import * as T from 'three'
import { districts, geography } from './builder'
import { Batch, rand } from './geometry'
import { palm, lamp, garden, hut, sign, paving, concrete, sand } from './world'
import { gulls, tireTracks } from './effects'
import { residents } from './people'
import { buildVenues } from './venues'

const vector = (x, z) => new T.Vector2(x, z)
export function inside(x, z, points) {
  let hit = false
  for (let k = 2; k < points.length; k += 2) {
    const ax = points[k - 2],
      az = points[k - 1],
      bx = points[k],
      bz = points[k + 1]
    if (az > z !== bz > z && x < ((bx - ax) * (z - az)) / (bz - az) + ax)
      hit = !hit
  }
  return hit
}
function polygon(m, list, y, color, relief) {
  const pts = []
  for (let j = 0; j < list.length - 2; j += 2)
    pts.push(vector(list[j], list[j + 1]))
  for (const tri of T.ShapeUtils.triangulateShape(pts, [])) {
    const [a, b, c] = tri.map((i) => [pts[i].x, y, pts[i].y])
    if (!relief) m.tri(a,b,c,color)
    else hillside(a,b,c)
  }
  function hillside(a,b,c) {
    const d=(p,q)=>Math.max(Math.abs(p[0]-q[0]),Math.abs(p[2]-q[2]))
    const span=Math.max(d(a,b),d(b,c),d(c,a))
    if(span>15 && relief.near(0,Math.max(a[0],b[0],c[0]),Math.min(a[2],b[2],c[2]))) {
      if(span===d(b,c)) [a,b,c]=[b,c,a]
      else if(span===d(c,a)) [a,b,c]=[c,a,b]
      const mid=[(a[0]+b[0])/2,y,(a[2]+b[2])/2]
      hillside(a,mid,c)
      hillside(mid,b,c)
      return
    }
    const vertex=([x,y,z])=>[x,y+relief.height(x,z),z]
    m.tri(vertex(a),vertex(b),vertex(c),color)
  }
}
// Keep long streets that pass through a cell even if their first vertex
// lies outside. Check the padded cell first and fall back in empty areas.
const nameIndices = new WeakMap()
export function streetAt(x, z, labels) {
  let grid = nameIndices.get(labels)
  const size = 100,
    padding = 32,
    cell = (v) => Math.floor(v / size)
  if (!grid) {
    grid = new Map()
    for (const [name, p] of labels) {
      for (let i = 2; i < p.length; i += 2) {
        const a = p[i - 2],
          b = p[i - 1],
          c = p[i],
          d = p[i + 1],
          seg = [name, [a, b, c, d]]
        for (
          let u = cell(Math.min(a, c) - padding);
          u <= cell(Math.max(a, c) + padding);
          u++
        )
          for (
            let v = cell(Math.min(b, d) - padding);
            v <= cell(Math.max(b, d) + padding);
            v++
          ) {
            const key = u + ':' + v
            if (!grid.has(key)) grid.set(key, [])
            grid.get(key).push(seg)
          }
      }
    }
    nameIndices.set(labels, grid)
  }
  const hit = closest(x, z, grid.get(cell(x) + ':' + cell(z)) || [])
  return hit.d <= padding * padding ? hit : closest(x, z, labels)
}
export function closest(x, z, lines) {
  let result = { d: Infinity }
  for (const [name, p] of lines) {
    for (let i = 2; i < p.length; i += 2) {
      let ax = p[i - 2],
        az = p[i - 1],
        dx = p[i] - ax,
        dz = p[i + 1] - az
      const u = T.MathUtils.clamp(
        ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz || 1),
        0,
        1,
      )
      const px = ax + dx * u,
        pz = az + dz * u,
        d = (x - px) ** 2 + (z - pz) ** 2
      if (d < result.d)
        result = { x: px, z: pz, d, name, angle: Math.atan2(-dx, -dz) }
    }
  }
  return result
}
export function addBuilding(
  m,
  poly,
  height,
  r,
  detail,
  windows,
  plot,
  finish,
  shops,
  letters,
) {
  const colors = [
    0xe4c9b0, 0xf2d4c3, 0xd7a188, 0xd4ced2, 0xdabab0, 0xf9e9d1, 0xb5c9cc,
  ]
  const tone = finish?.wall ?? colors[Math.floor(r() * colors.length)]
  const glass = [0x335063, 0x4b6774, 0x50677f, 0x456069][Math.floor(r() * 4)]
  const floors = Math.min(17, Math.max(1, Math.round(height / 3.6))),
    h = Math.min(height, 85)
  polygon(m, poly, h, tone)
  for (let j = 2; j < poly.length; j += 2) {
    const ax = poly[j - 2],
      az = poly[j - 1],
      dx = poly[j] - ax,
      dz = poly[j + 1] - az,
      L = Math.hypot(dx, dz)
    if (L < 0.1) continue
    const point = (u, v, offset = 0) => [
      ax + dx * u + (dz / L) * offset,
      v,
      az + dz * u - (dx / L) * offset,
    ]
    if (shops?.face.i === j) {
      shopfront(m, windows, letters, shops.face, shops.plan, h, finish)
      continue
    }
    // Keep surveyed porch faces, detailed curtain walls and the survey
    // importer. Distant and street-side shells share one procedural grammar.
    const close =
      detail === 2 && L > 3.8 && Math.hypot(ax + dx * 0.5, az + dz * 0.5) < 102
    if (
      finish &&
      plot?.face?.i !== j &&
      detail &&
      detail < 4 &&
      (!close || finish.family === 'sash') &&
      L >= 2.6
    ) {
      m.wall(
        point(0, 0),
        point(0, h),
        point(1, h),
        point(1, 0),
        plot && plot.seed % 2 === 0
          ? { ...finish, family: 'board', surface: 'plain' }
          : finish,
        Math.max(1, Math.round(L / finish.pitch)),
        floors,
        j,
        plot ? 1 : 0,
      )
      if (
        plot &&
        floors > 1 &&
        floors <= 4 &&
        L > 6 &&
        L < 24 &&
        detail !== 4 &&
        j % 4 === 2 &&
        plot.seed % 4 === 0
      ) {
        const [px, , pz] = point(0.5, 0, 0.17),
          dir = inside(px, pz, poly) ? -1 : 1
        gallery(
          m,
          (u, y, t) => point(0.5 + u / L, y, t * dir),
          -2.45,
          2.45,
          h / floors,
          finish.wall,
          finish.cap,
        )
      }
      if (!plot && (detail >= 3 || close)) {
        const [px, , pz] = point(0.5, 0, 0.17),
          dir = inside(px, pz, poly) ? -1 : 1
        streetTrim(m, (u, y, t) => point(u, y, t * dir), L, h, floors, finish)
      }
      continue
    }
    if (finish && m.blank)
      m.blank(point(0, 0), point(0, h), point(1, h), point(1, 0), finish)
    else m.quad(point(0, 0), point(0, h), point(1, h), point(1, 0), tone)
    if (L < 2.6 || !detail) continue
    if (plot?.face?.i === j) {
      porch(plot, m, windows)
      continue
    }
    const count = plot
      ? Math.min(9, Math.max(1, Math.floor(L / 3.1)))
      : Math.min(detail === 4 ? 23 : detail >= 2 ? 12 : 1, Math.ceil(L / 4))
    const gap = plot ? Math.min(0.235 / count, 0.68 / L) : 0.38 / L
    const side = inside(
      ax + dx * 0.5 + (dz / L) * 0.17,
      az + dz * 0.5 - (dx / L) * 0.17,
      poly,
    )
      ? -1
      : 1
    const framed = close
    const frame = (u, y, w, h, d, off, color) => {
      const [x, , z] = point(u, y, side * off)
      m.box(x, y, z, w, h, d, color, Math.atan2(-dz, dx))
    }
    if (!plot && detail >= 3) {
      frame(0.5, h - 0.14, L + 0.18, 0.3, 0.55, 0.2, 0xe9e2d4)
      frame(0.5, 0.23, L, 0.46, 0.23, 0.1, 0x625d56)
      if (L > 6)
        frame(
          0.5,
          h / floors - 0.16,
          L - 0.35,
          0.24,
          1.24,
          0.55,
          [0x355352, 0x824536, 0xc6ab79][Math.abs(Math.round(ax)) % 3],
        )
    }
    if (framed) {
      frame(0.5, h - 0.04, L + 0.16, 0.22, 0.36, 0.08, 0xe6dfcf)
      frame(0.5, 0.228, L, 0.456, 0.12, 0.05, 0x79746b)
      frame(0.5, h - 0.26, L, 0.093, 0.27, 0.07, 0x706557)
    }
    for (let f = 0; f < floors; f++) {
      const low = ((f + 0.17) * h) / floors,
        high = ((f + 0.78) * h) / floors
      for (let k = 0; k < count; k++) {
        const a = k / count + gap,
          b = (k + 1) / count - gap
        const offset = side * 0.076
        if (plot) {
          const btm = Math.max(low, (f * h) / floors + 0.79),
            cap = Math.min(high, btm + 1.61)
          if (cap > btm) {
            windows.quad(
              point(a, btm, offset),
              point(a, cap, offset),
              point(b, cap, offset),
              point(b, btm, offset),
              0xe9e7db,
            )
            m.quad(
              point(a, btm - 0.1, offset),
              point(a, btm, offset),
              point(b, btm, offset),
              point(b, btm - 0.1, offset),
              0x726e66,
            )
          }
          continue
        }
        if (framed && f < 5) {
          const center = (a + b) / 2,
            width = (b - a) * L,
            mid = (low + high) / 2
          windows.quad(
            point(a, low, offset),
            point(a, high, offset),
            point(b, high, offset),
            point(b, low, offset),
            0xe6e5df,
          )
          frame(center, low, width + 0.19, 0.11, 0.39, 0.14, 0xe1d7c7)
          frame(center, high, width + 0.19, 0.095, 0.26, 0.11, 0x60544c)
          for (const u of [a, center, b])
            frame(u, mid, 0.075, high - low, 0.145, 0.112, 0x403b36)
          frame(center, high - 0.43, width, 0.055, 0.098, 0.122, 0x544942)
          if (f === 0) {
            frame(center, high + 0.26, width + 0.41, 0.32, 0.91, 0.4, 0x38494c)
            for (let j = 0; j < 4; j++)
              frame(
                a + (j * 0.041) / L,
                mid,
                0.04,
                high - low,
                0.18,
                0.16,
                0xa66c43,
              )
          }
          continue
        }
        if (!plot && detail >= 3) {
          const pane = (l, r, base, cap, d, c) =>
            m.quad(
              point(l, base, side * d),
              point(l, cap, side * d),
              point(r, cap, side * d),
              point(r, base, side * d),
              c,
            )
          pane(
            a - 0.1 / L,
            b + 0.1 / L,
            low - 0.12,
            high + 0.11,
            0.047,
            0x3c3734,
          )
          if (detail === 4) {
            windows.quad(
              point(a, low, offset),
              point(a, high, offset),
              point(b, high, offset),
              point(b, low, offset),
              r() < 0.3 ? 0xcac3b7 : 0x959c9e,
            )
            if (r() < 0.54)
              pane(
                a,
                b,
                high - 0.25 - r() * 0.77,
                high,
                0.103,
                r() < 0.5 ? 0xe7dbca : 0xabada3,
              )
            if (f > 0 && f < 6 && L > 10 && k % 3 === 1) {
              const width = (b - a) * L
              const mid = (a + b) / 2
              frame(mid, low - 0.36, width + 0.28, 0.17, 1.11, 0.5, 0xe4e0d6)
              for (const v of [0.08, 0.51])
                frame(mid, low + v, width + 0.1, 0.04, 0.046, 0.987, 0x414b51)
              for (let g = 0; g <= 5; g++)
                frame(
                  a + ((b - a) * g) / 5,
                  low + 0.115,
                  0.039,
                  0.86,
                  0.04,
                  0.987,
                  0x394047,
                )
              if (k % 2)
                frame(mid, low - 0.1, width * 0.76, 0.29, 0.36, 0.6, 0x506337)
            }
          } else pane(a, b, low, high, 0.095, r() < 0.08 ? 0xbb9069 : glass)
          pane(
            (a + b) / 2 - 0.04 / L,
            (a + b) / 2 + 0.04 / L,
            low,
            high,
            0.122,
            0xddd4be,
          )
          pane(a, b, high - 0.46, high - 0.4, 0.128, 0xd2c8b8)
          pane(a, b, high - 0.2, high, 0.116, 0x2e3d47)
          if (f < 3)
            frame(
              (a + b) / 2,
              low,
              (b - a) * L + 0.3,
              0.13,
              0.48,
              0.16,
              0xf3dfc3,
            )
          continue
        }
        m.quad(
          point(a, low, offset),
          point(a, high, offset),
          point(b, high, offset),
          point(b, low, offset),
          r() < 0.19 ? 0xdba475 : glass,
        )
      }
    }
    if (detail === 2 && L > 5)
      m.box(
        ax + dx * 0.5,
        3.1,
        az + dz * 0.5,
        L,
        0.18,
        1.31,
        tone,
        Math.atan2(-dz, dx),
      )
  }
}
function decorate(group, m, plan, solids, data, alignment, alongRoad, wallAt) {
  const la = !!plan.beach,
    wharf = !!plan.marina
  const r = rand(plan.seed)
  const living = palmGrove(group, rand(plan.seed + 28)),
    shrubs = grove(group, rand(plan.seed + 83))
  const count = Math.floor(350 / plan.style.palms)
  for (let j = -count; j <= count; j++) {
    const z = plan.style.palms * j + 4
    if (plan.junction && z > plan.junction.z - 12) continue
    for (let s of [-1, 1]) {
      if (s === 1 && plan.venues.some((v) => Math.abs(v.z - z) < 12)) continue
      const x = la
        ? (s === 1 ? 11.4 : -9.6) + z * 0.006
        : s * (wharf ? 8.1 : 9.38)
      if (Math.abs(z) > plan.style.laneLength + 126) continue
      if (Math.abs(z) < 101) {
        if (
          closest(
            x,
            z,
            data.roads.filter(([w]) => w >= 4),
          ).d < 8
        )
          continue
        living.palm(x, z, 9 + r() * 5)
        for (let k = 0; k < 11; k++)
          shrubs.at(
            x + r() - 0.5,
            -0.03,
            z + 3 * r() - 1.5,
            0.45 + r() * 0.89,
            0.77,
            4,
          )
      } else palm(m, x, z, 9 + r() * 6, r, true)
      solids.push([x, z, 0.32, 0.32])
      if (j % 3 === 0) lamp(m, x, z + 3.7, -s)
      if (j % 2 === 1) garden(m, x, z + 5, 3, r)
    }
    if (la && (!plan.mall || Math.abs(plan.mall.front[1] - z) > 22))
      palm(m, -27, z + r() * 7, 7 + r() * 6, r, true)
  }
  // Populate mapped green polygons. Ignore distant parks and reject
  // candidate roots intersecting the primary street or a building.
  const cover = rand(plan.seed + 204)
  const aroundCenter = ([, p]) =>
    p.some((v, i) => i % 2 && Math.abs(v) < 420 && Math.abs(p[i - 1]) < 420)
  const roads = data.roads.filter((r) => r[0] >= 4 && aroundCenter(r))
  const localBlocks = data.blocks.filter(aroundCenter)
  let budget = 420
  for (const poly of [...data.wood, ...data.grass]) {
    const xx = poly.filter((_, i) => i % 2 === 0),
      zz = poly.filter((_, i) => i % 2 === 1)
    const l = Math.max(-225, Math.min(...xx)),
      u = Math.min(225, Math.max(...xx))
    const n = Math.max(-225, Math.min(...zz)),
      b = Math.min(225, Math.max(...zz))
    if (l >= u || n >= b) continue
    for (
      let i = 0;
      i < Math.min(120, (u - l) * (b - n) * 0.16) && budget > 0;
      i++
    ) {
      const x = l + cover() * (u - l),
        z = n + cover() * (b - n)
      if (
        alongRoad(x, x, z, z, 9) ||
        !inside(x, z, poly) ||
        plan.excludes(x - 2, x + 2, z - 2, z + 2) ||
        plan.street?.ground(x, z)
      )
        continue
      const road = closest(x, z, roads)
      if (
        road.d < (road.name / 2 + 1.3) ** 2 ||
        localBlocks.some(([, p]) => inside(x, z, p))
      )
        continue
      const tall = budget % 5 === 0
      shrubs.at(
        x,
        -0.068,
        z,
        tall ? 4.7 + cover() * 4.8 : 0.48 + cover() * 1.75,
        0.64 + cover() * 0.32,
      )
      budget--
    }
  }
  // Cool the hard edges of large mapped blocks with drought-tolerant
  // street trees. Only plant on clear, unoccupied ground.
  const verge = rand(plan.seed + 19)
  for (let i = 0; i < 215; i++) {
    const x = verge() * 140 - 68,
      z = verge() * 185 - 116
    if (x > -6 && x < 28 && z > -64 && z < 12) continue
    if (plan.excludes(x - 3, x + 3, z - 3, z + 3) || plan.street?.ground(x, z))
      continue
    const near = closest(x, z, roads)
    const setback = Math.sqrt(near.d) - near.name * 0.5
    if (
      setback < 1.6 ||
      setback > 5.1 ||
      data.sea.some((p) => inside(x, z, p)) ||
      data.pier.some((p) => inside(x, z, p))
    )
      continue
    if (
      localBlocks.some(
        ([, p]) => inside(x, z, p) || closest(x, z, [[0, p]]).d < 6.25,
      )
    )
      continue
    if (solids.some(([a, b]) => Math.hypot(a - x, b - z) < 4.4)) continue
    shrubs.at(x, -0.06, z, 4.9 + verge() * 5.4, 0.69 + verge() * 0.23, i % 3)
    solids.push([x, z, 0.23, 0.23])
    for (let j = 0; j < 7; j++)
      shrubs.at(
        x + verge() * 2 - 1,
        -0.07,
        z + verge() * 2 - 1,
        0.51 + verge() * 0.71,
        0.72,
        4,
      )
  }
  // Stagger the curb planting on the surveyed alignment. Leave side
  // streets, pedestrian access and parcel entrances open.
  const streetSeed = rand(plan.seed + 621)
  const crossingRoads = data.roads.filter(([w]) => w >= 4)
  for (let i = 9; i < Math.min(134, alignment.length); i += 5) {
    const q = alignment[i]
    for (const sign of [-1, 1]) {
      const off = sign * (sign > 0 ? 12.9 : 9.8)
      const x = q.x + Math.cos(q.angle) * off,
        z = q.z - Math.sin(q.angle) * off
      if (
        plan.excludes(x - 2, x + 2, z - 2, z + 2) ||
        wallAt(
          x,
          z,
          2,
          (b) =>
            x > b.l - 2 && x < b.u + 2 && z > b.top - 2 && z < b.bottom + 2,
        )
      )
        continue
      if (
        crossingRoads.some(([w, line]) => {
          for (let j = 2; j < line.length; j += 2) {
            const dx = line[j] - line[j - 2],
              dz = line[j + 1] - line[j - 1]
            if (
              Math.abs(dx * Math.cos(q.angle) - dz * Math.sin(q.angle)) <
              Math.hypot(dx, dz) * 0.35
            )
              continue
            if (
              Math.min(Math.abs(x - line[j]), Math.abs(x - line[j - 2])) >
              Math.abs(dx) + w + 2
            )
              continue
            if (
              closest(x, z, [[w, line.slice(j - 2, j + 2)]]).d <
              (w * 0.5 + 1.25) ** 2
            )
              return true
          }
        })
      )
        continue
      if (i % 15 === 4) lamp(m, x, z, -sign)
      else if (la) living.palm(x, z, 8 + streetSeed() * 6.7)
      else shrubs.at(x, -0.04, z, 5 + streetSeed() * 3, 0.86, 2)
      solids.push([x, z, 0.27, 0.27])
      m.box(x, 0.063, z, 1.92, 0.17, 6.4, 0xbca999, q.angle)
      m.box(x, 0.155, z, 1.58, 0.042, 6.06, 0x655141, q.angle)
      for (let j = -3; j <= 3; j++) {
        const u = streetSeed() - 0.5,
          d = 0.85 * j
        shrubs.at(
          x + Math.cos(q.angle) * u + Math.sin(q.angle) * d,
          0.13,
          z - Math.sin(q.angle) * u + Math.cos(q.angle) * d,
          0.65 + streetSeed() * 0.65,
          0.85,
          4,
        )
      }
    }
  }
  living.build()
  shrubs.build()
  if (la) {
    // Keep the former pier's draws out of the seeded beach layout.
    for (let i = 0; i < 36; i++) r()
    for (let j = -6; j <= 6; j++) {
      hut(m, -348, j * 112, 0x60b6c6)
      for (let i = 0; i < 8; i++) {
        const X = -314 - r() * 66,
          Z = j * 112 + 24 + r() * 42
        m.pole([X, 0, Z], [X, 1.92, Z], 0.04, 0.04, 0xffeed6)
        m.pole([X, 1.6, Z], [X, 2, Z], 1.36, 0, i % 2 ? 0xf67553 : 0xffb346)
      }
    }
  } else if (wharf) {
    for (let j = -6; j < 7; j++) {
      const Z = j * 13
      m.box(-10, 0.84, Z, 0.15, 0.16, 13, 0x316077)
      for (let i = 0; i < 5; i++)
        m.box(-10, 0.4, Z - 5 + i * 2.6, 0.14, 1.22, 0.14, 0x335060)
    }
    for (let j = 0; j < 6; j++) {
      const x = -25 - (j % 2) * 8,
        z = -12 - j * 13
      m.box(x, 0.31, z, 3.4, 1.2, 9.5, j % 2 ? 0xe48552 : 0x477d8e)
      m.box(x, 1.42, z, 2.92, 1.3, 4.1, 0xf8e8cf)
      m.box(x, 1.66, z, 3, 0.56, 4.15, 0x3d5461)
      m.box(x, 2.18, z, 3.22, 0.19, 4.6, 0xffebca)
      m.pole([x, 2, z], [x, 6.8, z], 0.076, 0.051, 0x474445)
      m.pole([x, 6.7, z], [x, 1, z + 4], 0.03, 0.03, 0x474445)
    }
    for (let j = 0; j < 16; j++) {
      const x = -232 - r() * 260,
        z = -417 + r() * 825
      m.box(x, 0.32, z, 3, 1, 10, 0xffede2)
      m.tri([x, 0.64, z - 4], [x, 14, z], [x, 0.64, z + 0.6], 0xfff4da)
    }
  }
  for (let i = -3; i <= 3; i++) {
    const z = i * 103 - 55
    if (plan.junction && z > plan.junction.z - 18) continue
    m.box(-0.1, 4.72, z, 18, 0.16, 0.2, 0x36414a)
    for (let x of [-9, 9]) m.pole([x, 0, z], [x, 4.8, z], 0.09, 0.07, 0x36414a)
    sign(
      group,
      plan.road.toUpperCase(),
      2,
      4.23,
      z + 0.15,
      la ? 3.85 : 6.6,
      0.75,
      la ? '#166550' : '#974937',
      '#ffffff',
      0,
    )
  }
}
export function district(id, water, alignment = []) {
  const alongRoad = (l, u, top, bottom, r) =>
    alignment.some(
      (q) =>
        q.x >= l - r && q.x <= u + r && q.z >= top - r && q.z <= bottom + r,
    )
  const plan = districts.get(id)
  if (!plan) throw Error('Unknown district ' + id)
  const grade = plan.grade, relief = grade?.grid ? grade : null
  const terraces = plan.terraces ?? plan.venues.filter(v=>v.terrace)
  const la = !!plan.beach,
    data = geography[id]
  const pierSpec = cityPiers.find((s) => s.district === id)
  const boardwalk = pierSpec ? pierVisit(pierSpec, data) : null
  const group = new T.Group(),
    solids = [],
    walls = [],
    m = new Batch(),
    waterBatch = new Batch()
  const floor = new Batch(),
    roads = new StreetSurface(),
    path = new StreetSurface(),
    beach = new Batch()
  const join = plan.junction
  const [west, north, east, south] = data.extent || [-840, -840, 840, 840]
  const boundary = join ? join.z - 6.18 : south
  if (join) {
    const { x, z, route } = join
    roads.box(x, -0.053, z - 10.65, 12, 0.102, 10)
    for (const side of [-1, 1]) {
      m.box(x + side * 0.16, 0.01, z - 11.32, 0.11, 0.012, 6.74, 0xf6b932)
      m.box(x + side * 5.66, 0.01, z - 11.32, 0.13, 0.012, 6.74, 0xf7f2df)
      m.pole(
        [x + side * 8, 0, z - 8.4],
        [x + side * 8, 4.7, z - 8.4],
        0.074,
        0.057,
        0x474345,
      )
      solids.push([x + side * 8, z - 8.4, 0.09, 0.09])
      sign(
        group,
        plan.road.toUpperCase(),
        x + side * 8,
        4.15,
        z - 8.4,
        5.6,
        0.88,
        '#165b44',
        '#fff',
        (side * Math.PI) / 2,
      )
      sign(
        group,
        route.toUpperCase(),
        x + side * 8,
        3.25,
        z - 8.62,
        5.6,
        0.77,
        '#165b44',
        '#fff',
        Math.PI,
      )
    }
    // White ladder crossing between the corners, ahead of the stop bar.
    for (let i = -5; i <= 5; i++)
      m.box(x + i * 1.01, 0.014, z - 7.43, 0.48, 0.01, 2.08, 0xf4f1e6)
    m.box(x - 2.92, 0.014, z - 9.23, 5.38, 0.01, 0.29, 0xfaf5eb)
  }
  // Bound the size of coplanar triangles. A single several-kilometre
  // quad can interpolate through the road when grazing the near plane.
  const inland = plan.streetTrees?.inlandFrom ?? east
  const verge = new Batch()
  for (const [lo, hi, batch] of [
    [west, inland, floor],
    [inland, east, verge],
  ]) {
    for (let x = lo; x < hi; x += 64)
      for (let z = north; z < boundary; z += 64) {
        const a = Math.min(x + 64, hi),
          b = Math.min(z + 64, boundary)
        if(relief?.near(x,a,z,b)) {
          // Keep paving below the road at vertical curves. Use the same
          // grid spacing on opposite sides of each 64 m cell.
          const at=(u,v)=>[u,relief.height(u,v)-.19,v]
          for(let u=x;u<a;u+=8) for(let v=z;v<b;v+=8){
            const U=Math.min(u+8,a),V=Math.min(v+8,b)
            batch.quad(at(u,v),at(u,V),at(U,V),at(U,v),0xffffff)
          }
          continue
        }
        batch.quad(
          [x, -0.08, z],
          [x, -0.08, b],
          [a, -0.08, b],
          [a, -0.08, z],
          0xffffff,
        )
      }
  }
  if (verge.p.length) paving(verge, group, turf)
  for (const v of plan.businesses) {
    if (v.x < inland || v.terrace) continue
    const { x, z, w, d } = v.footprint
    const offset = floor.p.length
    floor.quad(
      [x - w - 3, -0.047, z - d - 3],
      [x - w - 3, -0.047, z + d + 3],
      [x + w + 3, -0.047, z + d + 3],
      [x + w + 3, -0.047, z - d - 3],
      0xffffff,
    )
    if (v.parking) {
      const [a, b] = v.parking
      const angle = Math.atan2(v.z - b, v.x - a),
        u = -1.34 * Math.sin(angle),
        t = 1.34 * Math.cos(angle)
      floor.quad(
        [a + u, -0.045, b + t],
        [a - u, -0.045, b - t],
        [v.x - u, -0.045, v.z - t],
        [v.x + u, -0.045, v.z + t],
        0xffffff,
      )
      floor.quad(
        [a - 5, -0.051, b - 5],
        [a - 5, -0.051, b + 5],
        [a + 5, -0.051, b + 5],
        [a + 5, -0.051, b - 5],
        0xffffff,
      )
    }
    if(relief) for(let j=offset;j<floor.p.length;j+=3)
      floor.p[j+1]+=relief.height(floor.p[j],floor.p[j+2])
  }
  const groundMesh = paving(floor, group, concrete)
  for (let poly of data.sand) polygon(beach, poly, -0.051, 0xffdd99)
  const parks = new Batch()
  for (let poly of [...data.grass, ...data.wood]) {
    if (poly[0] > inland) polygon(parks, poly, -0.05, 0xbadf94)
    else if (pierSpec?.extra) polygon(parks, poly, -0.04, 0xb8ce88)
    else polygon(m, poly, -0.04, 0x819450, relief)
  }
  if (parks.p.length) paving(parks, group, turf)
  for (let poly of data.sea) polygon(waterBatch, poly, -0.025, 0xffffff)
  if (plan.beach) {
    // Carry the water beyond the boundary of the clipped coastal tiles.
    waterBatch.quad(
      [west - 1450, -0.051, north - 760],
      [west - 1450, -0.051, south + 620],
      [west, -0.051, south + 620],
      [west, -0.051, north - 760],
      0xffffff,
    )
  }
  waterBatch.mesh(group, water, false)
  goldenStreets(group, plan, data, solids)
  if (boardwalk) {
    const deck = pierSpec.landing
      ? data.pier.filter((poly) => inside(...pierSpec.landing, poly))
      : data.pier
    for (const poly of data.pier)
      if (!deck.includes(poly)) {
        const basin = pierSpec.extra?.fleet
        const slip =
          basin &&
          poly.some((v, i) => i % 2 && v > basin.start && v < basin.end)
        polygon(m, poly, 0.031, slip ? 0x867e70 : 0xc49163)
      }
    boardwalk.onDeck = ({ x, z }) =>
      boardwalk.near(x, z) && deck.some((poly) => inside(x, z, poly))
    pierScenery(
      group,
      boardwalk,
      pierSpec,
      { pier: deck, platforms: data.pier, data, inside },
      polygon,
    )
  } else for (let poly of data.pier) polygon(m, poly, 0.031, 0xc49163)
  if (beach.p.length) paving(beach, group, sand)
  const blockPaint = plan.gateway && plan.streetTrees
  for (const [w, points, , layer, kind] of data.roads) {
    for (let i = 2; i < points.length; i += 2) {
      const x = points[i - 2],
        z = points[i - 1],
        dx = points[i] - x,
        dz = points[i + 1] - z,
        l = Math.hypot(dx, dz)
      if (join && Math.max(z, z + dz) > boundary) continue
      if (l < 0.08) continue
      const elevated = grade?.near(
        Math.min(x, x + dx),
        Math.max(x, x + dx),
        Math.min(z, z + dz),
        Math.max(z, z + dz),
      )
      const p = (u, v, y) => {
        const px = x + (dx * u - dz * v) / l,
          pz = z + (dz * u + dx * v) / l
        if (elevated && relief && Math.abs(v)<=w/2) {
          // Interpolate across the road so paint cannot sink into the camber.
          const ax=x+dx*u/l, az=z+dz*u/l, rx=-dz*w/(2*l), rz=dx*w/(2*l)
          const left=grade.height(ax-rx,az-rz), right=grade.height(ax+rx,az+rz)
          return [px,y+left+(right-left)*(.5+v/w),pz]
        }
        return [px, y + (elevated ? grade.height(px, pz) : 0), pz]
      }
      const strip = (batch, a, b, y, col, cap = 0) => {
        const n = elevated ? Math.ceil(l / (relief ? 5 : 2.5)) : 1
        for (let k = 0; k < n; k++) {
          const first = k === 0 ? -cap : (k * l) / n,
            last = k === n - 1 ? l + cap : ((k + 1) * l) / n
          batch.patch?.(first, last, a, b, w, (x * 0.481 + z * 0.21) % 61)
          batch.quad(
            p(first, a, y),
            p(last, a, y),
            p(last, b, y),
            p(first, b, y),
            col,
          )
        }
      }
      if (w <= 3) {
        strip(path, -w / 2, w / 2, -0.03, 0xffffff, 0.2)
        continue
      }
      // Highway deck is at zero. Keep town pavement and its paint below the entire merge.
      // Extra asphalt beneath the flared junction at the top of a bluff.
      const crest =
        elevated && Math.abs(z - grade.z) < 29 && Math.abs(x - grade.x) < 52
      strip(roads, -w / 2, w / 2, -0.019, 0xffffff, crest ? w * 0.24 : 0.65)
      if (
        plan.streetTrees &&
        x > plan.streetTrees.inlandFrom &&
        w >= 8 &&
        w < 16
      ) {
        // Slab margins sit beneath crossings and the mapped asphalt.
        for (const side of [-1, 1]) {
          strip(path, side * w * 0.5, side * (w * 0.5 + 2.65), -0.04, 0xffffff)
          strip(
            m,
            side * (w * 0.5 + 0.1),
            side * (w * 0.5 + 0.25),
            -0.035,
            0xe5e2d9,
          )
        }
      }
      if (
        blockPaint &&
        !layer &&
        kind &&
        w >= 8 &&
        w <= 16 &&
        Math.max(x, x + dx) >= inland
      )
        continue
      if (w >= 9) {
        for (const side of [-1, 1]) {
          strip(m, side * 0.17 - 0.067, side * 0.17 + 0.067, -0.009, 0xf8b43a)
          strip(
            m,
            side * (w / 2 - 0.42),
            side * (w / 2 - 0.28),
            -0.008,
            0xffefcc,
          )
        }
      }
    }
  }
  for (const v of terraces) layTerrace(v,grade,roads,path,m)
  const streets = paving(roads, group, townAsphalt)
  const walk = paving(path, group, sidewalk)
  const heightAt = relief
    ? streetContact(grade, plan.businesses, [groundMesh,streets,walk].filter(Boolean).map(mesh=>mesh.geometry.attributes.position.array))
    : grade?.height
  const uv = walk.geometry.attributes.uv
  for (let i = 0; i < uv.count; i++)
    uv.setXY(i, uv.getX(i) * 0.31, uv.getY(i) * 0.31)
  m.mesh(group, undefined, false)
  const activeCells = new Set()
  const zones = new Map(),
    r = rand(plan.seed)
  for (let [height, poly] of data.blocks) {
    const xx = poly.filter((_, i) => i % 2 === 0),
      zz = poly.filter((_, i) => i % 2 === 1)
    const l = Math.min(...xx),
      u = Math.max(...xx),
      top = Math.min(...zz),
      bottom = Math.max(...zz)
    if (
      terraces.some(v=>((v.facing??1)>0 ? u>v.x-1 && l<v.x+9 : l<v.x+1 && u>v.x-9) && bottom>v.z+v.terrace.fronts[0][1] && top<v.z+v.terrace.fronts.at(-1)[2]) ||
      boardwalk?.owns((l + u) / 2, (top + bottom) / 2) ||
      (join && bottom > boundary) ||
      plan.excludes(l, u, top, bottom) ||
      alongRoad(l, u, top, bottom, 7.3)
    )
      continue
    const x = (l + u) / 2,
      z = (top + bottom) / 2
    const i = Math.floor(x / 170),
      j = Math.floor(z / 170),
      key = i + '/' + j
    if (!zones.has(key)) zones.set(key, { i, j, plots: [], meshes: [] })
    const cell = zones.get(key)
    const plot = {
      l,
      u,
      top,
      bottom,
      poly,
      streetSide:
        alongRoad(l, u, top, bottom, 56) ||
        plan.venues.some((v) => v.parking && Math.hypot(x - v.x, z - v.z) < 92),
      x,
      z,
      height,
      seed: Math.floor(r() * 1e9),
    }
    plot.tower = !!plan.lookout && Math.hypot(x-plan.lookout.center[0],z-plan.lookout.center[1]) < plan.lookout.radius*1.6
    cell.plots.push(plot)
    walls.push(plot)
  }
  const wallAt = spatialIndex(walls)
  let blockUpdate
  const corridor = corridors(plan.id)
  const streetIndex = spatialIndex(
    data.roads.map(([w, poly]) => ({ ...bounds(poly), w, poly })),
  )
  // Seed distant mapped parks independently of the high-detail downtown core.
  if (plan.gateway) {
    const roadsAt = streetIndex
    const parks = new Map()
    if (plan.streetTrees) {
      const { inlandFrom, spacing, palmFraction } = plan.streetTrees
      const grow = rand(plan.seed + 5008)
      const palms = palmGrove(group, grow)
      for (const [w, line, , level, kind] of data.roads) {
        if (!kind || level || w < 8 || w >= 16) continue
        for (let k = 2; k < line.length; k += 2) {
          const x = line[k - 2],
            z = line[k - 1],
            dx = line[k] - x,
            dz = line[k + 1] - z
          const l = Math.hypot(dx, dz)
          if (x < inlandFrom || l < 16) continue
          for (let u = 8 + grow() * 8; u < l - 6; u += spacing + grow() * 9) {
            const side = grow() < 0.5 ? 1 : -1,
              off = (w / 2 + 1.52) * side
            const a = x + (dx * u - dz * off) / l,
              b = z + (dz * u + dx * off) / l
            if (
              boardwalk?.reserve(a, b) ||
              plan.venues.some((v) => Math.hypot(a - v.x, b - v.z) < 15) ||
              roadsAt(
                a,
                b,
                18,
                (q) =>
                  q.w > 3 &&
                  closest(a, b, [[q.w, q.poly]]).d < (q.w * 0.5 + 0.92) ** 2,
              ) ||
              wallAt(a, b, 1.5, (q) => inside(a, b, q.poly))
            )
              continue
            const near = plan.venues.some(
              (v) => Math.hypot(a - v.x, b - v.z) < 155,
            )
            let stem = 0.16
            if (near && grow() < palmFraction) palms.palm(a, b, 10 + grow() * 8)
            else {
              const key = Math.floor(a / 285) + '/' + Math.floor(b / 285)
              if (!parks.has(key))
                parks.set(key, grove(group, rand(plan.seed + k)))
              const h = 5 + grow() * 5,
                hue = 0.52 + grow() * 0.42,
                kind = streetTreeKind(
                  plan.streetTrees,
                  a,
                  b,
                  Math.floor(grow() * 4),
                )
              parks.get(key).at(a, -0.16, b, h, hue, kind)
              // A baked species brings its own stem for collisions.
              stem = treeSize(kind, h)?.stem ?? stem
            }
            solids.push([a, b, stem, stem])
          }
        }
      }
      palms.build()
    }
    const seed = rand(plan.seed + 92)
    for (const type of ['wood', 'grass']) {
      for (const poly of data[type]) {
        const { l, u, top, bottom } = bounds(poly)
        const attempts = Math.min(
          2800,
          Math.ceil(((u - l) * (bottom - top)) / (type === 'wood' ? 54 : 96)),
        )
        for (let j = 0; j < attempts; j++) {
          const x = l + seed() * (u - l),
            z = top + seed() * (bottom - top)
          if (
            boardwalk?.reserve(x, z) ||
            Math.hypot(x, z) < 232 ||
            alongRoad(x, x, z, z, 9) ||
            !inside(x, z, poly)
          )
            continue
          const tall = type === 'wood' || seed() < 0.26
          const h = tall ? 4 + seed() * 9 : 0.48 + seed() * 1.35
          const margin = tall ? 3 : 0.96
          if (
            roadsAt(
              x,
              z,
              19,
              (q) => closest(x, z, [[q.w, q.poly]]).d < (margin + q.w / 2) ** 2,
            ) ||
            wallAt(x, z, margin, (q) => inside(x, z, q.poly)) ||
            data.sea.some((p) => inside(x, z, p))
          )
            continue
          const key = Math.floor(x / 285) + '/' + Math.floor(z / 285)
          if (!parks.has(key)) parks.set(key, grove(group, rand(plan.seed + j)))
          parks.get(key).at(x, (relief?.height(x,z)??0)-0.07, z, h, 0.58 + seed() * 0.32)
          if (tall) solids.push([x, z, 0.21, 0.21])
        }
      }
    }
    for (const g of parks.values()) g.build()
    if (plan.streetTrees)
      blockUpdate = neighborhood(
        group,
        plan,
        data,
        solids,
        wallAt,
        roadsAt,
        closest,
      )
  }
  // Keep the collision index resident while nearby facade geometry streams in.
  const skyline = relief && distantDistrict(group,zones,walls,grade)
  hillTower(group,plan)
  let previousCell
  function stream(x, z) {
    blockUpdate?.(x, z)
    const cx = Math.floor(x / 85),
      cz = Math.floor(z / 85)
    if (previousCell === cx + '/' + cz) return
    previousCell = cx + '/' + cz
    for (const cell of zones.values()) {
      const { i, j } = cell
      const d = Math.hypot((i + 0.5) * 170 - x, (j + 0.5) * 170 - z)
      const detailed =
        blockUpdate &&
        i * 170 > plan.streetTrees.inlandFrom - 170 &&
        d < (cell.detailed ? 311 : 232)
      const shopScale = corridor.size > 0 && d < (cell.shopScale ? 315 : 238)
      if (activeCells.has(cell)) {
        if (
          d < 710 &&
          cell.detailed === detailed &&
          cell.shopScale === shopScale
        )
          continue
        for (const m of cell.meshes) {
          group.remove(m)
          m.geometry.dispose()
        }
        cell.meshes = []
        activeCells.delete(cell)
      }
      if (d < 585) {
        cell.detailed = detailed
        cell.shopScale = shopScale
        const shell = new WallBatch(furnishBays),
          glass = new Batch(),
          letters = new Lettering()
        for (const v of cell.plots) {
          if (v.tower) continue
          if ((detailed || shopScale) && v.face === undefined) {
            v.face = streetFace(v, streetIndex, closest)
            if (
              v.face &&
              corridor.size &&
              !grade?.near(v.l, v.u, v.top, v.bottom)
            ) {
              const road = streetAt(v.face.road.x, v.face.road.z, data.labels)
              const kind = road.d < 9 && corridor.get(road.name)
              const seed = elevation(v.x, v.z, {
                district: plan.style.facade,
              }).seed
              const planShop = storefront(v.face, kind, seed, v.height)
              if (planShop) v.shops = { face: v.face, plan: planShop }
            }
          }
          const offsets = [shell.p.length, glass.p.length]
          addBuilding(
            shell,
            v.poly,
            v.height,
            rand(v.seed),
            grade &&
              Math.abs(v.x - grade.x) < 209 &&
              v.z < grade.top &&
              v.z > grade.bz - 235
              ? 4
              : Math.abs(v.x) < 150 && Math.abs(v.z) < 235
                ? 2
                : v.streetSide
                  ? 3
                  : 1,
            glass,
            detailed ? v : null,
            elevation(v.x, v.z, { district: plan.style.facade }),
            shopScale ? v.shops : null,
            letters,
          )
          if (grade?.near(v.l, v.u, v.top, v.bottom)) {
            for (const [k, batch] of [shell, glass].entries()) {
              const lift = grade.height(v.x, v.z)
              for (let j = offsets[k]; j < batch.p.length; j += 3) {
                const foot = grade.height(batch.p[j], batch.p[j + 2])
                batch.p[j + 1] += batch.p[j + 1] < 0.1 ? foot : lift
              }
            }
          }
        }
        cell.meshes = [
          shell.mesh(group, buildings),
          glass.mesh(group, panes, false),
          letters.flush(group),
        ].filter(Boolean)
        for (const m of cell.meshes) m.geometry.computeBoundingSphere()
        activeCells.add(cell)
      }
    }
    skyline?.(x,z)
  }
  embankment(m, data.sea, plan, solids)
  const span = suspension(group, plan.suspension)
  const profile = horizon(group, plan)
  if (plan.court) renderCourt(group,m,plan,solids)
  else decorate(group, m, plan, solids, data, alignment, alongRoad, wallAt)
  m.mesh(group)
  if (grade && !relief) bluffScenery(group, plan, grade, solids)
  const interiors = buildVenues(group, solids, plan)
  const runCars = terraces.map(v=>terraceFront(group,v,heightAt,solids)).filter(Boolean)
  const shopping = retail(group, plan, solids)
  if(!plan.court) bikeway(group, plan, data.roads)
  const illuminate = !plan.court ? boulevard(group, plan, solids) : null
  const crossing = crosswalk(group, plan, solids)
  const avenues = plan.avenues ? avenueFlow(plan.avenues, plan.lanes) : null
  const signals = avenues && signalStreet(group, avenues.nodes, solids)
  const people = residents(group, plan)
  const effects = new T.Group()
  group.add(effects)
  const birds = gulls(effects, plan.style.gullX),
    tracks = la ? tireTracks(effects, true) : null
  group.traverse((o) => {
    if (o.geometry) o.geometry.computeBoundingSphere()
  })
  const propAt = spatialIndex(
    solids.map(([x, z, w, h, bay]) => ({
      bay,
      l: x - w,
      u: x + w,
      top: z - h,
      bottom: z + h,
    })),
  )
  const cars = parkedVehicles(propAt)
  function pushCar(p) {
    return cars.push(p, (q, ignore) => {
      for (const d of [0, 1.34, -1.34]) {
        if (
          blocked(
            q.x + d * Math.sin(q.angle),
            q.z + d * Math.cos(q.angle),
            0.95,
            ignore,
          )
        )
          return false
      }
      return true
    })
  }
  function blocked(x, z, r, ignore) {
    if (boardwalk?.blocked(x, z, r)) return true
    if (plan.gateway) {
      const {
        center: [a, b],
        direction,
      } = plan.gateway
      const d = (b - z) * direction
      if (d >= -4 && d < 72 && Math.abs(x - a) < 11) return false
    }
    if (join && z > join.z - 18) {
      if (Math.abs(x - join.x) < 7 && z < join.z + 18) return false
      if (z >= boundary - r && Math.abs(x - join.x) > 22) return true
    }
    if (!inCity(data, { x, z }, 59)) return true
    if (
      x < 130 &&
      data.sea.some((p) => inside(x, z, p)) &&
      !data.pier.some((p) => inside(x, z, p))
    )
      return true
    if (cars.near(x, z, r, ignore)) return true
    if (r > 0.5 && plan.blocksCar(x, z, r)) return true
    return wallAt(x, z, r, (b) => {
      if (x < b.l - r || x > b.u + r || z < b.top - r || z > b.bottom + r)
        return false
      return inside(x, z, b.poly) || closest(x, z, [[0, b.poly]]).d < r * r
    })
  }
  function update({ x, z }, economy) {
    stream(x, z)
    signals?.(x, z, economy)
    interiors({ x, z }, economy)
    for (const present of runCars) present(x, z, economy)
    shopping({ x, z }, economy)
    illuminate?.({ x, z })
    crossing?.present({ x, z }, economy)
    span?.({ x, z })
    profile?.({ x, z })
    for (const mesh of group.children) {
      if (!mesh.geometry) continue
      const sphere = mesh.geometry.boundingSphere
      mesh.visible =
        Math.hypot(
          sphere.center.x + mesh.position.x - x,
          sphere.center.z + mesh.position.z - z,
        ) <
        sphere.radius + 405
    }
    pruneFlowers(group, x, z, economy)
  }
  return {
    id,
    plan,
    boardwalk,
    height: heightAt,
    crossing,
    pushCar,
    bayAt: cars.bayAt,
    avenues,
    group,
    blocked,
    data,
    update,
    people,
    birds,
    tracks,
  }
}
