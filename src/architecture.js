import { lotGardens } from './lotGardens.js'
import { coffeeByLot, coffeeLots } from './coffeeStops.js'
import { lotHit, townLots, replacedBuilding } from './townBlocks.js'
import { blockFaces } from './blockFaces.js'
import frontagePack from './builder/blockFaces.json'
import tenants from './data/townTenants.json'
import {
  roadParcel,
  priority,
  fitGrade,
  supportsLot,
} from './builder/roadFronts.js'
import { frontage } from './roadFront.js'
import { Lettering } from './shopfront.js'
import { WallBatch } from './wallBatch.js'
import {
  districtAt,
  localEnd,
  surveyGrid,
  sectionAt,
  routeSurvey,
} from './mileGround'
import { ridge } from './highland'
import { nearestVista, excursions } from './stops'
import { opening } from './approaches'
import { surfaces } from './surfaces'
import { villa, frontFrame } from './villas'
import { planting, pruneFlowers } from './planting'
import { furnishBays, panes } from './glazing'
import * as T from 'three'
import { Batch, rand } from './geometry'
import sectors from './data/sectorKeys.json'
import { buildings } from './environment'
import { nearestLodge } from './lodges.js'
import { nearestStop } from './serviceLayout.js'
import { approaching, advanceBuild } from './streaming.js'

const reserves = excursions.filter((s) => s.wetland)

// Shell and glass batches plus one lettering draw for sectors with signs.
// Share the exact streamed, rotated foundation bounds with vehicle and foot movement.
const footprints = new Map()
export function facadeBlocked(x, z, r, s) {
  if (lotHit(x, z, r, s)) return true
  const center = Math.floor(s / 600)
  for (let i = center - 1; i <= center + 1; i++) {
    for (const b of footprints.get(i) || []) {
      const dx = x - b.x,
        dz = z - b.z
      if (
        Math.abs(dx * b.c - dz * b.t) < b.w + r &&
        Math.abs(dx * b.t + dz * b.c) < b.d + r
      )
        return true
    }
  }
  return false
}
function house(solid, glass, x, y, z, w, d, angle, levels, detail, r) {
  const cs = Math.cos(angle),
    sn = Math.sin(angle),
    height = 3.21 * levels
  const cream = [0xe6dacc, 0xddd7c8, 0xcaa899, 0xefe8d9, 0xc3ac91, 0xaca7a1][
    Math.floor(r() * 6)
  ]
  const teak = r() > 0.5 ? 0xae734a : 0x865646,
    black = 0x282b30,
    light = 0xdb845f
  const add = (dx, dy, dz, a, b, c, m, target = solid) =>
    target.box(
      x + cs * dx + sn * dz,
      y + dy,
      z + cs * dz - sn * dx,
      a,
      b,
      c,
      m,
      angle,
    )
  add(0, -5.8, 0, w - 0.15, 12, d - 0.2, 0x837468)
  add(0, height / 2, 0, w - 0.46, height, d - 0.46, cream)
  const fascia = r() > 0.5 ? black : cream
  for (let j = 0; j < levels; j++) {
    const base = 3.21 * j
    add(0, base + 0.19, 0, w + 0.3, 0.32, d + 0.26, fascia)
    for (const side of [-1, 1]) {
      const face = side * (d / 2 - 0.17)
      if (detail) {
        add(0, base + 1.65, face, w - 0.83, 2.42, 0.14, black)
        const count = Math.min(14, Math.max(2, Math.round(w / 2.3)))
        const bay = (w - 1.08) / count
        for (let k = 0; k < count; k++) {
          const u = bay * (k + 0.5 - count / 2)
          if (k === 0 && side > 0) {
            add(
              u,
              base + 1.62,
              face + side * 0.12,
              bay - 0.04,
              2.52,
              0.16,
              teak,
            )
            for (let n = 0; n < 10; n++)
              add(
                u,
                base + 0.52 + n * 0.235,
                face + side * 0.209,
                bay - 0.06,
                0.016,
                0.015,
                black,
              )
          } else if (r() > 0.8)
            add(
              u,
              base + 1.62,
              face + side * 0.132,
              bay - 0.064,
              2.27,
              0.076,
              light,
            )
          else
            add(
              u,
              base + 1.62,
              face + side * 0.126,
              bay - 0.064,
              2.32,
              0.075,
              0xffffff,
              glass,
            )
        }
        for (const k of [-1, 1]) {
          add(k * (w * 0.5 - 0.2), base + 1.68, face, 0.52, 3, 0.61, cream)
          if (side === 1) {
            add(
              k * (w * 0.5 - 0.18),
              base + 1.71,
              0,
              0.31,
              2.28,
              d * 0.71,
              black,
            )
            for (let m = 0; m < 5; m++)
              add(
                k * (w * 0.5 - 0.004),
                base + 1.71,
                (m - 2) * d * 0.14,
                0.07,
                2.11,
                d * 0.14 - 0.078,
                0xffffff,
                glass,
              )
          }
        }
        if (j > 0) {
          add(0, base + 0.14, face + side * 0.85, w + 0.38, 0.22, 2.18, cream)
          for (let h of [0.6, 0.84, 1.15])
            add(0, base + h, face + side * 1.84, w, 0.044, 0.044, black)
          for (let u = -w / 2; u <= w / 2; u += 1.7)
            add(u, base + 0.72, face + side * 1.84, 0.058, 0.89, 0.058, black)
          for (let k of [-1, 1]) {
            add(
              k * (w * 0.5 - 0.87),
              base + 0.49,
              face + side * 1.12,
              1.04,
              0.52,
              0.77,
              teak,
            )
            add(
              k * (w * 0.5 - 0.87),
              base + 0.93,
              face + side * 1.12,
              0.89,
              0.49,
              0.64,
              0x455934,
            )
          }
        }
      } else {
        add(
          0,
          base + 1.68,
          face,
          w * 0.78,
          1.99,
          0.18,
          r() > 0.83 ? light : 0x35444a,
        )
        add(
          side * (w / 2 - 0.14),
          base + 1.77,
          0,
          0.24,
          1.84,
          d * 0.62,
          0x40515c,
        )
      }
    }
  }
  add(0, height, 0, w + 0.86, 0.34, d + 0.94, cream)
  add(0, height + 0.21, 0, w + 0.96, 0.117, d + 1.05, black)
  // Vary roof silhouettes without moving the mapped footprint. Keep
  // the same massing at both streaming resolutions.
  const roof = Math.abs(Math.floor(13 * x + 5 * z)) % 7
  const deck = height + 0.275
  if (roof < 3) {
    const eave = d * 0.5 + 0.53,
      span = w * 0.5 + 0.51,
      rise = Math.min(2.1, d * 0.157)
    const point = (a, b, c) => [
      x + a * cs + c * sn,
      y + deck + b,
      z - a * sn + c * cs,
    ]
    const tiles = [0x834a37, 0x564d48, 0x725548][roof]
    const peak = span * 0.64
    for (const sign of [-1, 1]) {
      solid.quad(
        point(-span, 0, sign * eave),
        point(span, 0, sign * eave),
        point(peak, rise, 0),
        point(-peak, rise, 0),
        tiles,
      )
      solid.tri(
        point(span * sign, 0, -eave),
        point(span * sign, 0, eave),
        point(peak * sign, rise, 0),
        tiles,
      )
      if (detail) {
        const rows = Math.ceil(eave / 0.42)
        for (let row = 1; row < rows; row++) {
          const u = row / rows
          add(
            0,
            deck + rise * u,
            sign * eave * (1 - u),
            2 * (span * (1 - u) + peak * u),
            0.041,
            0.071,
            roof === 0 ? 0xa96547 : 0x4b413b,
          )
        }
      }
    }
    add(0, deck + rise, 0, 2 * peak, 0.11, 0.19, tiles)
    if (roof !== 2) {
      add(-w * 0.25, deck + 0.62 * rise, 0, 0.68, rise * 1.28, 0.87, cream)
      add(-w * 0.25, deck + 1.26 * rise, 0, 0.78, 0.135, 0.96, black)
    }
  } else {
    add(-w * 0.16, height + 0.53, -0.11 * d, w * 0.33, 0.54, d * 0.33, 0x857d75)
    if (detail && w > 7 && d > 6) {
      if (roof === 3) {
        const cx = 0.236 * w
        for (const side of [-1, 1]) {
          for (const sign of [-1, 1])
            add(
              cx + side * w * 0.13,
              deck + 1.12,
              sign * d * 0.26,
              0.126,
              2.25,
              0.126,
              teak,
            )
          add(cx + side * w * 0.13, deck + 2.22, 0, 0.18, 0.25, d * 0.59, teak)
        }
        for (let k = -5; k <= 5; k++)
          add(cx, deck + 2.38, k * d * 0.055, 0.32 * w, 0.126, 0.1, teak)
      } else if (roof === 4) {
        for (let a = 0; a < 3; a++)
          for (let b = 0; b < 4; b++) {
            const cx = w * (0.12 + a * 0.103),
              cz = d * (0.17 * b - 0.26)
            add(cx, deck + 0.167, cz, w * 0.1, 0.093, d * 0.159, 0x646977)
            add(cx, deck + 0.22, cz, w * 0.096, 0.02, d * 0.154, 0x1a2a3a)
          }
      } else {
        for (let i = 0; i < 3; i++) {
          add(
            w * 0.21,
            deck + 0.23,
            d * (i - 1) * 0.18,
            1.01,
            0.47,
            0.89,
            0xb2afa0,
          )
          add(
            w * 0.21,
            deck + 0.48,
            d * (i - 1) * 0.18,
            0.72,
            0.044,
            0.65,
            0x515459,
          )
        }
      }
    }
  }
  if (detail) {
    // Sliding screens, side vents, downspouts and a shaded entrance.
    for (const side of [-1, 1]) {
      const bay = d * 0.33
      add(
        side * (w * 0.5 - 0.23),
        height * 0.51,
        d * 0.45,
        0.105,
        height,
        0.101,
        black,
      )
      add(side * (w * 0.5 + 0.045), 2.72, -d * 0.065, 0.43, 0.12, bay, fascia)
      for (let j = 0; j < 6; j++)
        add(
          side * w * 0.5,
          1.03 + j * 0.084,
          d * 0.37,
          0.14,
          0.058,
          0.58,
          0x5d6061,
        )
      const face = side * d * 0.5
      for (let j = 0; j < 7; j++)
        add(
          -w * 0.5 + 0.65 + j * 0.131,
          1.57,
          face + side * 0.22,
          0.058,
          2.72,
          0.123,
          teak,
        )
      for (let j = 0; j < 3; j++)
        add(
          0.08 * w,
          -0.15 - j * 0.156,
          face + side * (0.246 + j * 0.258),
          w * 0.45,
          0.24,
          0.37,
          cream,
        )
      for (let j = 0; j < 4; j++)
        add(
          0.14 * w,
          2.89,
          face + side * (0.47 + j * 0.217),
          w * 0.59,
          0.113,
          0.142,
          teak,
        )
      for (let n of [-1, 1])
        add(
          n * w * 0.414,
          2.28,
          face + side * 0.238,
          0.164,
          0.27,
          0.19,
          0xdb845f,
        )
    }
    for (let k = 0; k < 10; k++)
      add(
        w * 0.17 + k * 0.25,
        height + 1.93,
        -d * 0.12,
        0.12,
        0.117,
        d * 0.63,
        teak,
      )
    for (let i of [0, 1])
      for (let k of [-1, 1])
        add(
          w * 0.17 + i * 2.26,
          height + 1.09,
          -0.12 * d + k * d * 0.3,
          0.13,
          1.8,
          0.14,
          teak,
        )
  }
}
function flushBuilding(node, s, g, labels) {
  // Keep centimetre detail at the northern end of long drives.
  for (const batch of [s, g, labels]) {
    if (!batch.p.length) continue
    const x0 = Math.floor(batch.p[0]),
      z0 = Math.floor(batch.p[2])
    for (let i = 0; i < batch.p.length; i += 3) {
      batch.p[i] -= x0
      batch.p[i + 2] -= z0
    }
    const mesh =
      batch === labels
        ? labels.flush(node)
        : batch.mesh(node, batch === s ? buildings : panes, batch === s)
    mesh.position.set(x0, 0, z0)
  }
}

// Highway sectors are indexed by distance along the route. Beyond the first
// block that coordinate no longer predicts which shopfront is at eye level.
// Keep the building rings and colliders fixed and swap detail by planar cell.
const cityCells = new Map()
const width = 124
for (const lot of townLots) {
  const i = Math.floor(lot.x / width),
    j = Math.floor(lot.z / width)
  const key = i + ':' + j
  if (!cityCells.has(key))
    cityCells.set(key, {
      key,
      x: (i + 0.5) * width,
      z: (j + 0.5) * width,
      lots: [],
    })
  cityCells.get(key).lots.push(lot)
}
function townBuildings(group, project, sample) {
  const active = new Map()
  let lastX = -Infinity,
    lastZ = -Infinity,
    low
  function draw(cell, near) {
    const s = new WallBatch(furnishBays),
      g = new Batch(),
      labels = new Lettering(),
      node = new T.Group()
    for (const lot of cell.lots) {
      const { street } = lot
      const accented = frontagePack.frontages[lot.id] || tenants.byId[lot.id]
      const detail = !!accented || (near && lot.gap < 43)
      const portal = coffeeByLot.get(lot.id)
      const y =
        portal?.y ??
        (lot.gap < 32
          ? (street.deck ?? ridge.height(street.s)) + 0.1
          : sample(lot.x, lot.z, project(lot.x, lot.z, lot.s, 550)) + 0.23)
      blockFaces({
        portal: near && portal,
        lot,
        y,
        street,
        style: districtAt(lot.s, routeSurvey.road(lot.s)[3], 0.5),
        shell: s,
        glass: g,
        labels,
        detail,
      })
    }
    if (near)
      lotGardens({ group: node, lots: cell.lots, exclude: coffeeLots, low })
    flushBuilding(node, s, g, labels)
    node.name = 'Street fronts ' + cell.key
    group.add(node)
    active.set(cell, { node, near })
  }
  return (x, z, economy) => {
    if (low === economy && Math.hypot(x - lastX, z - lastZ) < 9) return
    low = economy
    lastX = x
    lastZ = z
    for (const cell of cityCells.values()) {
      const slot = active.get(cell)
      const d = Math.hypot(
        Math.max(0, Math.abs(x - cell.x) - width / 2),
        Math.max(0, Math.abs(z - cell.z) - width / 2),
      )
      const visible = d < (economy ? 310 : 508) + (slot ? 58 : 0)
      const near = d < (economy ? 70 : 114) + (slot?.near ? 45 : 0)
      if (slot) {
        if (visible && slot.near === near) continue
        group.remove(slot.node)
        slot.node.traverse((o) => {
          if (!o.geometry?.userData.shared) o.geometry?.dispose()
          if (o.isInstancedMesh) o.dispose()
        })
        active.delete(cell)
      }
      if (visible) draw(cell, near)
    }
  }
}
export function hillsides(group, project, along, sample) {
  const blocks = townBuildings(group, project, sample)
  const loaded = (group.userData.sectors = new Map())
  let active = -1,
    previous,
    pending
  function* buildSector(rows, index) {
    const s = new WallBatch(furnishBays),
      g = new Batch(),
      labels = new Lettering(),
      r = rand(456 + index),
      node = new T.Group()
    const masonry = surfaces(),
      garden = planting(node, 9223 + index)
    let count = 0
    const bounds = [],
      places = []
    const grade = (x, z, at) => sample(x, z, project(x, z, at, 130))
    for (const [x, z, w, d, angle, h, at, measured] of rows) {
      yield
      if (replacedBuilding(x, z, w, d, angle, at)) continue
      const p = project(x, z, at, 500)
      if (p.side > 0 && opening(p.s, 208)) continue
      const local = at > 13900 && at < 20200
      const beachfront = local && p.side < 0
      if (
        p.side < 0 &&
        reserves.some(
          (v) =>
            Math.abs(p.s - v.s) < v.wetland.clearance + Math.hypot(w, d) * 0.5,
        )
      )
        continue
      if (
        beachfront &&
        (Math.abs(at - 15330) < 145 || Math.abs(at - 17700) < 52)
      )
        continue
      if (p.side < 0 && p.d + Math.min(w, d) * 0.42 > p.coast) continue
      const offset = angle - along(at).angle
      const radius =
        (w * Math.abs(Math.cos(offset)) + d * Math.abs(Math.sin(offset))) * 0.5
      if (
        p.d < (local ? radius + 9 : Math.hypot(w, d) * 0.47 + 14) ||
        p.d > 340
      )
        continue
      if (Math.abs(at - nearestStop(at)) < 42 && p.d < 49) continue
      // Source station tags can be tens of metres off the rounded road.
      // Protect the motel apron and roof on the actual projected side.
      if (p.side > 0) {
        const reach = Math.hypot(w, d) * 0.5
        if (
          p.d < 24 + reach &&
          Math.abs(p.s - nearestLodge(p.s).s) < 16 + reach
        )
          continue
      }

      const y = sample(x, z, p)
      if (y < -0.24 || (nearestVista(p.s, 75) && p.d < 95) || ridge.active(p.s))
        continue
      if (!local && y > 4 && !supportsLot(x, z, w, d, angle, y, p.s, grade))
        continue
      if (p.d - radius < 62)
        bounds.push({
          x,
          z,
          c: Math.cos(angle),
          t: Math.sin(angle),
          w: w * 0.5,
          d: d * 0.5,
        })
      if (!local && at > localEnd) {
        const parcel = roadParcel(
          { x, y, z, w, d, angle, h: measured || h, measured },
          p,
          along(p.s).angle,
          sectionAt(p.s),
          routeSurvey.road(p.s),
          surveyGrid.cover(x, z),
          districtAt,
        )
        if (parcel.town || parcel.warehouse || p.d > 115 || parcel.shops) {
          places.push(parcel)
          continue
        }
      }
      const detail = p.d < 89 && w > 6 && d > 5 && count++ < 48
      if (local && detail && p.d - radius < 29) {
        const frame = frontFrame(w, d, angle, along(at).angle, p.side)
        const levels = T.MathUtils.clamp(
          Math.round((measured || h) / 3.22),
          measured ? 1 : 2,
          4,
        )
        villa(
          s,
          g,
          masonry,
          garden,
          frame,
          x,
          y + (beachfront ? 0.28 : 0.55),
          z,
          levels,
          p.d - radius - 9,
        )
        continue
      }
      house(
        s,
        g,
        x,
        y + (beachfront ? 0.28 : 0.55),
        z,
        w,
        d,
        angle,
        T.MathUtils.clamp(
          Math.round((measured || h) / 3.22),
          detail && !measured ? 2 : 1,
          4,
        ),
        detail,
        r,
      )
    }
    // Prioritise the first row of buildings even if the geodata happens to
    // list sheds and apartments several blocks back first.
    for (const parcel of priority(places, 52 - count)) {
      yield
      if (parcel.detail) fitGrade(parcel, grade)
      frontage(
        s,
        parcel,
        null,
        parcel.town,
        parcel.warehouse,
        parcel.detail,
        g,
        labels,
      )
    }
    yield
    masonry.build(node)
    yield
    garden.build()
    yield
    flushBuilding(node, s, g, labels)
    node.name = 'Coastal sector ' + index
    return { node, bounds, rows }
  }
  function skip(slot, err) {
    if (slot.request.signal.aborted) return
    if (loaded.get(slot.index) === slot) loaded.delete(slot.index)
    slot.failed = true
    slot.build = null
    console.warn('Sector skipped', slot.index, err.message)
  }
  function advanceSector(slot) {
    try {
      if (loaded.get(slot.index) !== slot) return advanceBuild(slot)
      const { node, bounds, rows } = advanceBuild(slot, true)
      slot.rows = rows
      slot.node = node
      footprints.set(slot.index, bounds)
      group.add(node)
    } catch (err) {
      // Detached steps run outside the fetch promise. Keep the same failure
      // boundary for malformed scenery without interrupting driving.
      skip(slot, err)
    }
  }
  function requestSector(k) {
    const request = new AbortController()
    const slot = { request, index: k }
    const file = document.getElementById('block-' + k)
    const ready = file
      ? Promise.resolve(JSON.parse(file.textContent))
      : fetch('/geo/' + k + '.json', { signal: request.signal }).then(
          (resp) => {
            if (!resp.ok) throw Error(resp.status)
            return resp.json()
          },
        )
    ready
      .then((rows) => {
        if (request.signal.aborted) return
        slot.build = buildSector(rows, k)
        if (loaded.get(k) === slot) advanceSector(slot)
      })
      .catch((err) => skip(slot, err))
    return slot
  }
  return (s, x, z, economy) => {
    blocks(x, z, economy)
    for (const { node } of loaded.values())
      if (node) pruneFlowers(node, x, z, economy)
    const center = Math.floor(s / 600)
    const next = approaching(s, previous, 600, 1)
    previous = s
    if (center === active) {
      if (next != null && pending?.index !== next && sectors.includes(next)) {
        pending?.request.abort()
        pending = requestSector(next)
      }
      if (pending?.build) advanceSector(pending)
      return
    }
    active = center
    for (const [k, slot] of loaded)
      if (Math.abs(k - center) > 1) {
        slot.request.abort()
        if (slot.node) {
          group.remove(slot.node)
          slot.node.traverse((o) => o.geometry?.dispose())
        }
        loaded.delete(k)
        footprints.delete(k)
      }
    for (let k = center - 1; k <= center + 1; k++) {
      if (loaded.has(k) || !sectors.includes(k)) continue
      if (pending?.index === k && !pending.failed) {
        loaded.set(k, pending)
        if (pending.build || pending.ready) advanceSector(pending)
        pending = null
      } else loaded.set(k, requestSector(k))
    }
    pending?.request.abort()
    pending = null
  }
}
