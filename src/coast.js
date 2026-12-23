import { countryEdge } from './countryArt.js'
import { routeSites } from './corridorSites.js'
import { tunnelBatch, amber } from './gorge.js'
import { sandstone } from './parkArt.js'
import { channel } from './channelRoad.js'
import { guideBridge, campers, gardenEdge, stoneScreen } from './channelArt.js'
import { railBuilder, trackFloor } from './channelTrack.js'
import { palmGrove } from './palms.js'
import { coastBand } from './coastBands.js'
import { pouredRail, vergeBanks } from './coastDetail.js'
import { cliffAt, cliffCover } from './cliffAccess.js'
import { cliffScene } from './cliffScene.js'
import { waterfrontAt } from './waterfronts.js'
import {
  strandSurface,
  strandInland,
  strandAt,
  strandSync,
  shoreFor,
} from './strandWalk.js'
import { strandScene, wetShore } from './strandScene.js'
import { waterfrontScene } from './waterfrontScene.js'
import { coffeeScene } from './coffeeScene.js'
import { coffeeAt, coffeeFloor } from './coffeeStops.js'
import { blockAt, deckLevel, blockLevel } from './blockGraph.js'
import { streamRoads } from './blockRoads.js'
import { sidewalkLife } from './sidewalkLife.js'
import { townParking } from './curbBays.js'
import { curbView } from './curbView.js'
import { isControlled } from './junctionCycle.js'
import { crossRoads, armLevel, crossGrade } from './crossRoads.js'
import {
  nearNodes,
  crossingAt,
  branchAt,
  straightCorner,
  cornerRow,
  cornerOffset,
} from './townNetwork.js'
import { lotHit } from './townBlocks.js'
import { townWalk } from './townWalks.js'
import { mountains, rangeState } from './rangeScene'
import { valleyLight } from './valleyLight'
import { coverWeights } from './terrainRelief'
import { fieldLayer } from './fields'
import { viaduct } from './viaduct'
import { waymarker } from './waymarkers'
import {
  edgeType,
  furnishEdge,
  verge,
  chevron,
  stud,
  delineator,
} from './roadEdges'
import { bendBoard, wornStrip } from './roadFinish'
import {
  localEnd,
  districtAt,
  surveyGrid,
  sectionAt,
  farCoast,
  routeSurvey,
} from './mileGround'
import { parkDatum, reserveBed } from './reserves'
import { ridge } from './highland'
import { roadside, houses } from './highlandScenery'
import { nearestVista, surveyGround, scenicGround } from './stops'
import { lookouts } from './lookouts'
import { opening } from './approaches'
import { beachLife } from './beachLife'
import { beachPlants } from './sandscape'
import {
  sandbanks,
  terrainTile,
  terrainFringe,
  sameTerrainWindow,
} from './terrain'
import { landmarks, sites } from './corridor'
import { dunes } from './dunes'
import { pruneFlowers } from './planting'
import { chainage, steelwork } from './highway'
import { streetLights } from './illumination'
import { grove } from './chaparral'
import { woodland, growStand } from './woodland'
import habitat from './builder/pacificHabitat.json'
import { leafTint } from './leafTint'
import { bankPlant, scrubCoverage, understory } from './canopyRecipe'
import { furniture } from './roadFurniture'
import { surf, coastDrop, bedAt } from './tide'
import { gateAt, beachReach } from './swell'
import { approach, buildPier, pierStation } from './pier'
import { approaching, advanceBuild } from './streaming.js'
import { coverage, absoluteRise, rise, crowns } from './survey'
import { strand } from './strand'
import { hillsides } from './architecture'
import { branches } from './foliage'
import { terrainSample, reserveAt } from './parkGround'
import { furnishPark } from './parkArt'
import { landscape, highwayAsphalt, striping } from './environment'
import { station, nearestStop } from './services'
import { apronHalfLength } from './serviceLayout.js'
import { nearestPad, nearestLodge, lodgeFloor } from './lodges'
import { motorLodge } from './motorLodge'
import * as T from 'three'
import { Batch, rand } from './geometry'
import { gulls, tireTracks } from './effects'
import { nighttime } from './environment'
import { bluffs, relief, harbor } from './headlands'
import { paving, sign } from './world'

import { points, length, along, project, rawPoint, stops } from './drivePath.js'
export { points, length, along, project, stops }

// Standard PCH steelwork is built in six-metre spans. Read the same cell
// for contact so there is no invisible beam across an open city approach.
// The presenter omits gate cells, while movement accounts for body radius.
export function railSpan(station) {
  const s = Math.floor(station / 6) * 6
  return (
    !channel.camp(s) &&
    s % 144 > 12 &&
    Math.min(s, length - s) >= 548 &&
    !opening(s + 3) &&
    !crossingAt(s + 3, 6) &&
    !nearestVista(s + 3, 31) &&
    !approach(s) &&
    along(s).coast < 205 &&
    Math.abs(s - nearestStop(s)) >= 26
  )
}
const chunk = 288
function insideCorner(n, side) {
  return (
    n?.bend &&
    n.arms.length === 2 &&
    side === Math.sign(Math.sin(n.entries[1].angle - n.entries[0].angle))
  )
}
function* highway(i, group = new T.Group()) {
  const start = i * chunk,
    m = new Batch(),
    surface = new Batch()
  const r = rand(i * 197 + 34),
    malibu = start >= 13700 && start <= 20400,
    native = rand(i * 87 + 410),
    shrubs = grove(group, rand(i * 59 + 677)),
    vergeSeed = rand(i * 193 + 201)
  const gorge = tunnelBatch()
  const rail = steelwork()
  group.userData.streetObstacles = []
  const paint = new Batch()
  const row = (s) => {
    const a = along(s),
      cs = Math.cos(a.angle),
      sn = Math.sin(a.angle)
    const rise = ridge.height(s),
      taper = ridge.strength(s),
      shrink = 6.38 - ridge.width(s)
    return (w, y) => {
      if (Math.abs(w) > 5)
        w -= Math.sign(w) * (shrink + (Math.abs(w) < 6 ? 0.38 * taper : 0))
      return [a.x + cs * w, y + rise, a.z - sn * w]
    }
  }
  const palms = palmGrove(group, rand(start + 24457))
  const beds = (group.userData.railBeds = [])
  const track = railBuilder(
    channel,
    row,
    (x, z, s) => sample(x, z, project(x, z, s, 600)),
    (s, d) =>
      d > 65 ||
      (!crossingAt(s, 22) &&
        !opening(s, 45) &&
        !nearestVista(s, 65) &&
        !approach(s) &&
        Math.abs(s - nearestPad(s)) > 53),
  )
  for (let s = start; s < start + chunk; s += 6) {
    if (s % 24 === 0) yield
    if (s < -6 || s > length) continue
    const tube = routeSites.tunnel(s)
    if (tube) gorge.slice(m, tube, s, row, shrubs)
    const span = routeSurvey.road(s)
    const freeway = span[1] === 'motorway'
    const townscape = districtAt.street(s, span) ? 'urban' : sectionAt(s)[2]
    const urban = Math.min(s, length - s) < 548
    const intersection = crossingAt(s + 3)
    const near = intersection || urban || Math.abs(s - nearestPad(s)) < 26
    if (!urban && s === nearestLodge(s).s) {
      motorLodge(
        group,
        along(s),
        ridge.height(s),
        nearestLodge(s),
        ridge.width(s),
      )
    }
    if (!urban && s === nearestStop(s)) {
      const q = along(s)
      station(group, q, q.angle, ridge.height(s))
    }
    const a = row(s),
      b = row(s + 6)
    function line(batch, l, h, y, color) {
      batch.quad(a(l, y), b(l, y), b(h, y), a(h, y), color)
    }
    if (
      !near &&
      !opening(s, 48) &&
      Math.abs(s - nearestPad(s)) > 46 &&
      !nearestVista(s, 78) &&
      !ridge.bridge(s) &&
      !approach(s) &&
      !scenicGround(s)
    )
      for (const mark of routeSurvey.signs.get(s) ?? [])
        if (!ridge.entrance(s, mark.dir))
          waymarker(group, m, a, along(s).angle, mark)
    line(surface, -6.38, 6.38, 0, 0xffffff)
    const limit = crossingAt(s + 3, 6)
    const crossing =
      intersection || (limit && isControlled(limit)) || opening(s + 3, 10)
    const bridge = ridge.bridge(s + 3)
    const marks = wornStrip(s, townscape, freeway, !!bridge)
    const angle = along(s).angle
    if (!crossing && s % 12 === 0) stud(m, a, angle, 0, true)
    const board = bendBoard(
      s,
      along,
      !freeway &&
        !near &&
        !bridge &&
        !scenicGround(s) &&
        !tube &&
        townscape !== 'urban' &&
        !approach(s) &&
        !nearestVista(s, 54) &&
        !opening(s, 27) &&
        !ridge.entrance(s, -1) &&
        !ridge.entrance(s, 1) &&
        !gateAt(s) &&
        !ridge.bay(s, -1) &&
        !ridge.bay(s, 1) &&
        !routeSurvey.signs.has(s),
    )
    if (board) chevron(m, a, angle, board)
    for (let side of [-1, 1]) {
      if (crossing) continue
      line(paint, 0.17 * side - 0.065, 0.17 * side + 0.065, 0.022, marks.center)
      const access =
        ridge.entrance(s + 3, side) ||
        (side > 0 && Math.abs(s + 3 - nearestStop(s + 3)) < apronHalfLength)
      if (!access) {
        line(paint, 5.83 * side, 5.96 * side, 0.021, marks.outer)
        if (s % marks.reflector === 0 && !near && (freeway || ridge.active(s)))
          stud(m, a, angle, 6.08 * side)
      } else {
        // Short skip lines instead of carrying the fog line across a
        // mapped driveway. Clip each stripe to the actual six-metre slab.
        const mid = (x, t) =>
          a(x, 0.021).map((v, i) => v + (b(x, 0.021)[i] - v) * t)
        const l = side * 5.83,
          h = side * 5.96
        for (const t of [0, 0.5])
          paint.quad(
            mid(l, t),
            mid(l, t + 0.235),
            mid(h, t + 0.235),
            mid(h, t),
            marks.outer,
          )
      }
      if (s % 12 === 0 && !ridge.active(s) && !scenicGround(s)) {
        const end = (x, y) =>
          a(x, y).map((v, i) => v + ((b(x, y)[i] - v) * 3.56) / 6)
        paint.quad(
          a(side * 2.93, 0.018),
          end(side * 2.93, 0.018),
          end(side * 3.06, 0.018),
          a(side * 3.06, 0.018),
          marks.outer,
        )
        if (!opening(s + 7.83, 10) && !ridge.active(s + 7.83))
          stud(m, row(s + 7.83), along(s + 7.83).angle, 2.995 * side)
      }
      if (
        !near &&
        !ridge.bridge(s) &&
        !ridge.entrance(s, side) &&
        !ridge.bay(s, side) &&
        !freeway &&
        townscape !== 'urban' &&
        s % 18 === 0 &&
        !tube &&
        !(side < 0 && nearestVista(s, 27)) &&
        !(malibu && (side < 0 || (s >= 15480 && s <= 18030)))
      ) {
        if (side !== board) delineator(m, a, angle, side, townscape === 'wood')
      }
    }
    const band = coastBand(s + 3)
    const site = routeSites.reach(s)
    const garden = channel.garden(s)
    const camp = channel.camp(s)
    if (s % 12 === 0) track(m, s, beds)
    const open =
      band &&
      !near &&
      !bridge &&
      !crossingAt(s + 3, 16) &&
      !opening(s + 3, 22) &&
      !nearestVista(s + 3, 45) &&
      !approach(s) &&
      !gateAt(s) &&
      Math.abs(s - nearestPad(s)) > 43
    if (tube) continue
    if (open) {
      const allow = (side) => {
        if (
          ridge.entrance(s + 3, side) ||
          ridge.bay(s + 3, side) ||
          camp?.[4] === side
        )
          return false
        const railAt = channel.track.get(Math.floor(s / 12) * 12)
        if (railAt && railAt.x * side > 0 && railAt.x * side < 21) return false
        if (s < localEnd) return true
        const [x, , z] = a(18 * side, 0)
        return ![5, 6, 8].includes(surveyGrid.cover(x, z))
      }
      if (freeway || townscape !== 'urban')
        vergeBanks(band, s, a, b, shrubs, allow, freeway ? 7.99 : 7.12)
      if (site && townscape !== 'urban')
        for (const side of [-1, 1]) {
          if (!allow(side)) continue
          const [x, , z] = a(14 * side, 0)
          if (!blockAt(x, z, 8) && !branchAt(s, x, z, 8))
            countryEdge(
              site,
              s,
              side,
              m,
              a,
              angle,
              shrubs,
              group.userData.streetObstacles,
            )
        }
      const wall = channel.screen(s)
      if (wall && freeway) {
        const [x, , z] = a(wall * 10.9, 0)
        if (!blockAt(x, z, 9) && !branchAt(s, x, z, 9))
          stoneScreen(m, a, b, wall, s, group.userData.streetObstacles, shrubs)
      }
      if (garden && (freeway || span[1] === 'trunk'))
        gardenEdge(
          s,
          garden,
          a,
          shrubs,
          palms,
          (side) => {
            const [X, , Z] = a(15 * side, 0)
            return (
              side !== wall &&
              !blockAt(X, Z, 10) &&
              !branchAt(s, X, Z, 9) &&
              surveyGrid.cover(X, Z) !== 8
            )
          },
          group.userData.streetObstacles,
        )
      if (camp) campers(group, m, a, b, s, angle, camp)
      if (channel.board(s) && span[2])
        guideBridge(group, m, a, angle, s, span[2])
    }
    if (ridge.active(s + 3)) {
      roadside(m, rail, a, b, s, along(s).angle, shrubs, r)
      continue
    }
    if (urban || opening(s + 3) || nearestVista(s + 3, 31)) continue
    if (malibu && !near && !approach(s)) {
      const town = s >= 15480 && s <= 18030
      // Ornamental trees behind the privacy walls. Keep the seaward
      // overlook and the entrances to the roadside businesses open.
      if (!town && native() < 0.43 && Math.abs(s - nearestPad(s)) > 36) {
        const [x, y, z] = a(19.7 + native() * 3, -0.28)
        shrubs.at(x, y, z, 5.6 + native() * 6.4, 1.04, Math.floor(native() * 4))
      }
      if (!town) {
        for (const side of [-1, 1]) {
          const n = native() * (side < 0 ? 8 : 22)
          const base = side < 0 ? 7.2 : 7.1 + native() * 5.8
          for (let k = 0; k < n; k++) {
            const width = side * (base + native() * 2.14)
            const A = a(width, 0),
              B = b(width, 0),
              u = native()
            const x = A[0] + u * (B[0] - A[0]),
              z = A[2] + u * (B[2] - A[2])
            shrubs.at(
              x,
              -0.127,
              z,
              0.18 + native() ** 2 * 0.51,
              0.76 + native() * 0.68,
              5,
            )
          }
        }
      }
    }
    // Shrubs on both verges, gravel shoulders and steel barriers.
    for (let side of [-1, 1]) {
      if (intersection) {
        // Carry the sidewalk around the inside of the steering curve.
        // Reserve the outer corner for the two intersecting streets.
        if (insideCorner(intersection, side)) {
          furnishEdge(m, a, b, side, 'street', s, angle, shrubs, native, false)
          continue
        }
        if (
          intersection.bend ||
          intersection.arms.some(
            (a) => side * (a.dx * Math.cos(angle) - a.dz * Math.sin(angle)) > 0,
          )
        )
          continue
      } else if ((near && side > 0) || approach(s)) continue
      if (s > localEnd) {
        const [x, , z] = a(41 * side, 0)
        const code = surveyGrid.cover(x, z)
        const street =
          (code === 5 || code === 6) && districtAt.street(s, span, true)
        const profile = freeway
          ? null
          : edgeType(code, street ? 'urban' : townscape)
        const clear = !crossingAt(s + 3, 13)
        verge(
          m,
          a,
          b,
          side,
          profile,
          code,
          townscape,
          s,
          shrubs,
          vergeSeed,
          routeSurvey.riparian(s),
          freeway,
          clear,
        )
        if (profile) {
          const bend = profile === 'street' && crossingAt(s + 3, 19)
          const outer = straightCorner(bend, side)
          furnishEdge(
            m,
            outer ? cornerRow(bend, s, a) : a,
            outer ? cornerRow(bend, s + 6, b) : b,
            side,
            profile,
            s,
            along(s).angle,
            shrubs,
            native,
            clear,
          )
          if (profile === 'street') {
            if (clear && Math.abs(s - nearestPad(s)) > 46) {
              const prop = townWalk(
                m,
                a,
                b,
                side,
                s,
                angle,
                districtAt(s, span[3], 0.5),
              )
              if (prop) group.userData.streetObstacles.push(prop)
            }
            continue
          }
        }
      }
      const n =
        coverage(along(s).x, along(s).z) > 0.2
          ? r() < 0.68
            ? 1
            : 0
          : side < 0
            ? 1
            : 3
      for (let j = 0; j < n; j++) {
        const w = side * (9 + r() * (side < 0 ? 10 : 12)),
          t = r()
        const A = a(w, 0),
          B = b(w, 0)
        const x = A[0] + t * (B[0] - A[0]),
          z = A[2] + t * (B[2] - A[2]),
          h = 0.26 + r() * (side < 0 ? 0.85 : 1.7)
        const base = T.MathUtils.lerp(A[1], B[1], t)
        shrubs.at(x, base - 0.13, z, h * 1.34, 0.61 + r() * 0.83)
        if (j % 2 === 1)
          shrubs.at(x + 1.33, base - 0.13, z + 0.6, h * 0.9, 0.7 + r() * 0.93)
      }
    }
    if (
      s % 48 === 0 &&
      !freeway &&
      !scenicGround(s) &&
      ['shore', 'farm'].includes(townscape)
    ) {
      const cablePoint = (t, w, h) => {
        const dest = along(s + t * 48),
          off =
            w +
            ((1 - t) * (Math.abs(s - nearestPad(s)) < 32 ? 23 : 9) +
              t * (Math.abs(s + 48 - nearestPad(s + 48)) < 32 ? 23 : 9))
        const from = along(s),
          to = along(s + 48)
        return [
          from.x * (1 - t) + to.x * t + off * Math.cos(dest.angle),
          h +
            T.MathUtils.lerp(ridge.height(s), ridge.height(s + 48), t) -
            3.6 * t * (1 - t),
          from.z * (1 - t) + to.z * t - off * Math.sin(dest.angle),
        ]
      }
      m.pole(
        cablePoint(0, 0, -0.2),
        cablePoint(0, 0, 9.4),
        0.154,
        0.096,
        0x664831,
      )
      m.pole(
        cablePoint(0, -1.46, 8.83),
        cablePoint(0, 1.46, 8.83),
        0.074,
        0.074,
        0x544234,
        4,
      )
      for (let k of [-1.22, -0.71, 1.14]) {
        m.pole(
          cablePoint(0, k, 8.84),
          cablePoint(0, k, 9.11),
          0.09,
          0.057,
          0x4d5350,
          6,
        )
        for (let j = 0; j < 10; j++)
          m.pole(
            cablePoint(j / 10, k, 9.09),
            cablePoint((j + 1) / 10, k, 9.09),
            0.018,
            0.018,
            0x33292a,
            3,
          )
      }
    }
    if (railSpan(s) && !gateAt(s)) {
      if (band?.concrete) pouredRail(m, a, b, s, angle)
      else rail.rail(a, b, angle, s)
    }
    if (!(s > 13900 && s < 20100) && !near && s % 4032 === 0 && s > 0) {
      const [x, , z] = a(8.4, 0)
      m.box(x, ridge.height(s) + 1.31, z, 0.13, 3.1, 0.13, 0x666962)
      const label = (stops.find((p) => p[1] > s + 10) || stops.at(-1))[0]
      sign(
        group,
        label.toUpperCase(),
        x,
        ridge.height(s) + 2.52,
        z,
        4.8,
        1,
        '#166553',
        '#fff5de',
        along(s).angle,
      )
    }
  }

  const canopyStart = group.children.length
  yield
  palms.build()
  const streetPalms = group.children.slice(canopyStart)
  crossRoads(group, m, start, start + chunk, shrubs)
  yield
  lookouts(group, start, along)
  gorge.flush(group, sandstone, amber)
  rail.flush(group)
  if (ridge.active(start + chunk / 2, chunk / 2)) {
    group.userData.lod = viaduct(group, start, start + chunk, along)
    houses(m, start, start + chunk, project, sample, r)
  } else {
    landmarks(group, start, chunk, along)
    furniture(group, start, along)
    if (Math.min(start, length - start) > 565)
      bluffs(group, start, along, nearestPad, (x, z, at) => {
        // Height above the road datum, or null where the spot is built on,
        // paved, or well below the road toward the shore.
        if (blockAt(x, z, 6) || branchAt(at, x, z, 6) || lotHit(x, z, 2, at))
          return null
        const y = sample(x, z, project(x, z, at, 600)) - ridge.height(at)
        return y > -1.6 && y < 9 ? y : null
      })
    else group.userData.lod = () => {}
    harbor(group, start, along)
    yield
    if (start === Math.floor(pierStation / chunk) * chunk)
      yield* buildPier(group)
    else if (start !== 16416) strand(group, start, along, (x, z) =>
        sample(x, z, project(x, z, start + 113, 600)),
      )
    if (malibu) dunes(start, along, m, shrubs)
  }
  if (streetPalms.length) {
    const other = group.userData.lod
    group.userData.lod = (at, low) => {
      other(at, low)
      for (const mesh of streetPalms)
        mesh.castShadow = !low && Math.abs(at - start - chunk * 0.5) < chunk
    }
  }
  yield
  shrubs.build()
  if (surface.p.length) {
    const road = paving(surface, group, highwayAsphalt)
    chainage(
      road.geometry,
      start,
      ridge,
      routeSurvey,
      sectionAt,
      (s) =>
        !ridge.bridge(s) &&
        !opening(s, 12) &&
        !approach(s) &&
        Math.abs(s - nearestPad(s)) > 32,
    )
  }
  if (paint.p.length) paving(paint, group, striping)
  if (m.p.length) {
    // This batch carries sub-inch poles, painted islands and crossing lines.
    const x0 = Math.floor(m.p[0]),
      z0 = Math.floor(m.p[2])
    for (let i = 0; i < m.p.length; i += 3) {
      m.p[i] -= x0
      m.p[i + 2] -= z0
    }
    m.mesh(group).position.set(x0, 0, z0)
  }
  return group
}
// A common terrain grid avoids cracks where the road doubles back.
const ripple = (x, z) => Math.sin(x * 0.21 + z * 0.32) * 1.65
// Avoid flipping inland when the nearest raw PCH segment is a survey jog.
function parkSide(park, p, x, z) {
  if (p.side < 0) return true
  if (p.d < 64) return false
  const a = along(park.r.station)
  return (x - a.x) * Math.cos(a.angle) - (z - a.z) * Math.sin(a.angle) < -32
}
function surveyWeight(p, x, z) {
  const s = p.s
  if (ridge.active(s)) return 1 - ridge.strength(s)
  if (scenicGround(s) || s < localEnd || length - s < 580 || opening(s, 215))
    return 0
  const a = T.MathUtils.smoothstep(
    Math.min(s - localEnd, length - s - 580),
    0,
    680,
  )
  return a * (1 - coverage(x, z))
}
function sample(x, z, p, park = terrainSample(x, z)) {
  const { s, d, side } = p
  const weight = surveyWeight(p, x, z)
  let h = weight < 1 ? original(x, z, p) : 0
  if (weight > 0) {
    const datum = ridge.height(s)
    const raw = surveyGrid.shoreGround(x, z)
    if (raw == null) h = original(x, z, p)
    else {
      // Only the road cut and service pads override the cross-section.
      const pad =
        side > 0 && Math.abs(s - nearestPad(s)) < 40
          ? 39
          : side < 0 && nearestVista(s, 54)
            ? 41
            : 22
      const fine = pad === 22 ? ridge.survey.interior(x, z) : 0
      const cut = T.MathUtils.smoothstep(
        d,
        pad - 10 * fine,
        pad + 34 - 25 * fine,
      )
      const coast = side < 0 ? Math.max(32, p.coast) : 1000
      const low =
        T.MathUtils.smoothstep(d - coast, 0, 16) *
        (1 - T.MathUtils.smoothstep(raw, 1, 3))
      const base =
        raw +
        T.MathUtils.clamp(raw * 0.05, 0, 1) *
          0.44 *
          (ripple(x, z) + ripple(z, x))
      const bed = ridge.survey.height(x, z, T.MathUtils.lerp(base, -4, low))
      const section = T.MathUtils.lerp(
        datum - 0.19,
        reserveBed(s, bed, side),
        cut,
      )
      h = T.MathUtils.lerp(h, section, weight)
    }
  }
  // The older offshore shelf is only 4 m below the road. At the edge of
  // a high bluff that would protrude above the Pacific like a sandbar.
  if (weight < 1 && p.side < 0 && h < -0.2) {
    const drop = Math.max(
      parkDatum(p.s),
      parkDatum(p.s + 475),
      parkDatum(p.s - 475),
    )
    h -= drop * T.MathUtils.smoothstep(-h, 0.2, 2)
  }
  if (!park || !parkSide(park, p, x, z)) return h
  const a = T.MathUtils.smoothstep(p.d, 19, park.path < 8 ? 32 : 54)
  const bed = T.MathUtils.lerp(-0.11, park.y, a)
  return T.MathUtils.lerp(
    h,
    bed,
    park.shore < 0
      ? Math.max(park.weight, T.MathUtils.smoothstep(park.edge, 0, 32))
      : park.weight,
  )
}
function original(x, z, p) {
  const s = p.s
  if (ridge.active(s)) {
    // DEM ocean pixels are often 1–2 m above datum. The local seabed
    // must clear both the wave troughs and the edge of the finite mesh.
    // sample() already weights the broad and local beds in the transition.
    const y = ridge.surface(x, z, p, 0, 1)
    if (p.d < 24 || y > 7) return y
    const water = surveyGrid.cover(x, z) === 8
    const offshore = p.side < 0 && p.d > p.coast
    if (!water && !offshore) return y
    const sink =
      (1 - T.MathUtils.smoothstep(y, 2, 7)) *
      T.MathUtils.smoothstep(p.d, 24, 48)
    // A LiDAR shoreline already follows the hydro-flattened water edge.
    return T.MathUtils.lerp(y, -6, sink * (1 - ridge.survey.blend(x, z)))
  }
  if (Math.min(s, length - s) < 550) return -0.16
  if (p.side > 0 && opening(s, 215) && p.d < 289) return -0.12
  const width = p.side < 0 ? Math.max(32, p.coast) : 1000
  const fade = T.MathUtils.smoothstep(p.d, 30, 215)
  const wave =
    (Math.sin(x * 0.016) +
      Math.sin(z * 0.028) +
      Math.cos(x * 0.047 + z * 0.052)) *
      0.13 +
    0.55
  const ridgeHeight =
    (s > 387000 && s < 529000 ? 133 : 77) *
    fade *
    wave *
    (p.side < 0 ? 0.33 : 1)
  let h =
    p.d > width
      ? -4
      : -0.11 + ridgeHeight * T.MathUtils.smoothstep(width - p.d, 0, 95)
  if (p.side > 0 && p.d > 24) {
    h = -0.11 + relief(x, z, p.d, h + 0.11)
    if (p.coast < 215) h = Math.max(h, 16 * T.MathUtils.smoothstep(p.d, 22, 41))
    h += T.MathUtils.smoothstep(p.d, 30, 90) * (ripple(x, z) + ripple(z, x))
  } else if (p.side < 0 && width < 230)
    h =
      -0.11 -
      3.4 * T.MathUtils.smoothstep(p.d, Math.max(21, width - 12), width + 10)
  if (p.side < 0) {
    const t = coverage(x, z)
    if (t > 0) {
      if (beachReach(s) && p.d > 32) return bedAt(x, z)
      const depth = surf(x, z) + 0.62 * Math.cos(z * 0.52 + x * 0.45)
      const slope =
        T.MathUtils.smoothstep(depth, -16, 10) *
        T.MathUtils.smoothstep(p.d, 20, 32)
      h = T.MathUtils.lerp(h, -0.11 - (coastDrop(x) + 1.73) * slope, t)
    }
  }
  if (p.side > 0) {
    const t = coverage(x, z)
    if (t > 0)
      h = T.MathUtils.lerp(
        h,
        -0.11 +
          Math.max(-0.035, rise(x, z, s)) * T.MathUtils.smoothstep(p.d, 24, 42),
        t,
      )
  }
  // Keep the full 10 m terrain cells beneath the roadside shop at road level.
  if (p.side > 0 && p.d < 47) {
    const edge = Math.max(p.d - 36, Math.abs(s - nearestPad(s)) - 25)
    h = T.MathUtils.lerp(-0.11, h, T.MathUtils.smoothstep(edge, 0, 11))
  }
  return ridge.surface(
    x,
    z,
    p,
    T.MathUtils.lerp(
      -0.16,
      surveyGround(x, z, p, h),
      T.MathUtils.smoothstep(Math.min(s, length - s), 550, 730),
    ),
  )
}

const banks = sandbanks(sites, along)
const treeRegion = (s) => Math.sign(s - 210000)
function* hills(i, j, s, group) {
  const native = rand(876 + i * 731 + j * 55)
  const x0 = i * 160,
    z0 = j * 160,
    r = rand(867 + i * 365 + j * 678)
  const dense = x0 >= -19200 && x0 <= -12480 && z0 >= -4160 && z0 <= -2080
  const naturalHeight = (x, z) => sample(x, z, project(x, z, s, 2200))
  const trees = dense
    ? grove(group, native, false, naturalHeight)
    : branches(group, treeRegion(s) > 0)
  const canopy = grove(group, native, false, naturalHeight)
  const lowCover = [],
    bank = []
  const reserve = reserveAt(x0 + 80, z0 + 80)
  const littoral = shoreFor(x0 + 80, z0 + 80, 115)
  const scan = ridge.survey.detailed(i, j)
  const standard =
    reserve || dense
      ? 40
      : ridge.active(project(x0 + 80, z0 + 80, s, 2200).s, 950)
        ? 32
        : 16
  const detailed = scan || (!!littoral && standard !== 40)
  const n = detailed ? 64 : standard
  const step = 160 / n
  const plantingStep = 160 / standard
  const plantingStride = n / standard
  const xyz = [],
    weight = [],
    surveyData = [],
    parkData = []
  // Indexed vertices keep the scan smooth across each cell. Fade out the
  // high resolution grid before the return to 10 m terrain.
  for (let k = 0; k <= n; k++) {
    if (k % 4 === 0) yield
    for (let l = 0; l <= n; l++) {
      const x = x0 + step * k,
        z = z0 + step * l,
        p = project(x, z, s, 2200)
      const park = reserve ? terrainSample(x, z) : null
      let y = sample(x, z, p, park)
      const local = blockAt(x, z, 21)
      if (local) {
        const delta = local.distance - local.edge.width * 0.5
        const y0 = deckLevel(local.edge, local.d) - 0.42
        y = T.MathUtils.lerp(y0, y, T.MathUtils.smoothstep(delta, 12, 21))
      }
      if (p.d < 100 && nearNodes(p.s).length && branchAt(p.s, x, z, 13))
        y = Math.min(y, ridge.height(p.s) - 0.28)
      if (p.d < 105) {
        const entry = coffeeAt(x, z, 22)
        if (
          entry &&
          Math.abs(entry.u) < 14 &&
          entry.v > -17 &&
          entry.v < entry.shop.apron + 10
        )
          y = Math.min(y, entry.shop.y - 0.33)
      }
      const coastSite = strandSurface(x, z)
      const hinterland =
        !local && !coastSite?.sand && p.d > 60 && strandInland(x, z)
      if (hinterland) {
        const { height, channel, weight } = hinterland
        const raised = channel < 39 ? height : Math.max(y, height)
        y += (raised - y) * weight
      }
      if (coastSite) {
        const surface =
          coastSite.sand || coastSite.grade
            ? coastSite.base
            : Math.min(y, coastSite.base)
        y += (surface - y) * coastSite.weight
      }
      const bluffCover = p.d > 10 && cliffCover(x, z)
      if (bluffCover) y += (bluffCover.y - y) * bluffCover.weight
      const inside = park && parkSide(park, p, x, z) && p.d > 17
      parkData.push(
        coastSite?.sand
          ? Math.min(12, -coastSite.water)
          : inside
            ? park.shore
            : 150,
        coastSite?.beach ? 76 : inside ? park.path : 32,
        coastSite?.sand ? coastSite.weight : inside ? park.weight : 0,
      )
      const label = surveyGrid.cover(x, z)
      const terrainWeight =
        surveyWeight(p, x, z) * (inside ? 1 - park.weight : 1)
      if (ridge.survey.material(surveyData, x, z)) {
        // Prevent the roadway at deck level from texturing the creek below.
        if (p.d < 24 && ridge.bridge(p.s))
          surveyData[surveyData.length - 1] =
            T.MathUtils.smoothstep(ridge.height(p.s) - y, 2, 8) *
            (1 - T.MathUtils.smoothstep(p.d, 8, 24))
      } else coverWeights(surveyData, terrainWeight, label)
      xyz.push(x, y, z)
      const survey = coverage(x, z)
      const cover = ridge.strength(p.s)
      weight.push(
        coastSite?.beach ? -Math.max(36, p.d) : inside ? -p.d : p.d * p.side,
        cover > 0 ? -cover * (1 + ridge.forest(x, z)) : survey,
      )
      if (
        local ||
        lotHit(x, z, 2, p.s) ||
        (p.d < 155 && branchAt(p.s, x, z, 4))
      )
        continue
      if (coastSite || bluffCover) continue
      // Keep planting density independent of the contact mesh resolution.
      if (detailed && (k % plantingStride || l % plantingStride)) continue
      if (
        dense &&
        survey > 0.32 &&
        k < n &&
        l < n &&
        p.side > 0 &&
        p.d > 10 &&
        p.d < 38 &&
        !inside &&
        !hinterland &&
        !nearestVista(p.s, 110) &&
        Math.abs(p.s - nearestPad(p.s)) >= 48
      )
        bank.push(x, z)
      if (
        k < n &&
        l < n &&
        p.side > 0 &&
        p.d > 26 &&
        p.d < 200 &&
        y > 0.6 &&
        !hinterland &&
        !nearestVista(p.s, 105) &&
        !(p.d < 45 && Math.abs(p.s - nearestPad(p.s)) < 42)
      )
        lowCover.push(x, z, p.d)
      if (hinterland && y > 1 && k < n && l < n) {
        // The estuary's outer bank and the gaps between streets support
        // low wind-trained trees. Keep the active terraces and lanes open.
        const fringe = hinterland.channel < 63
        const density = fringe
          ? 0.62
          : 0.18 + 0.17 * Math.sin(x * 0.061 - z * 0.054)
        if (native() < density * (plantingStep / 10) ** 2) {
          const h = (fringe ? 2.3 : 4.6) + native() * 6.7
          canopy.at(
            x,
            y - 0.78,
            z,
            h,
            0.64 + native() * 0.45,
            Math.floor(native() * 3),
          )
        }
        continue
      }
      if (inside && park.weight > 0.1) {
        if (
          k < n &&
          l < n &&
          park.shore > 23 &&
          park.path > 4.4 &&
          native() < 0.34 &&
          p.d > 23 &&
          park.r.id !== 'ventura'
        ) {
          const h = 0.5 + 1.4 * native()
          canopy.at(x, y - 0.3 * h, z, h, 1 + native() * 0.6, 4)
        }
        continue
      }
      if (cover > 0) {
        if (
          k < n &&
          l < n &&
          y > 2 &&
          p.d > 17 &&
          p.d < 410 &&
          !nearestVista(p.s, 115) &&
          !(Math.abs(p.s - nearestPad(p.s)) < 43 && p.d < 45)
        ) {
          const woods = ridge.forest(x, z)
          if (r() < cover * (woods ? 0.27 : 0.009)) {
            const h = woods ? 7 + r() * 14 : 3 + r() * 4
            if (woods && r() < 0.46)
              trees.at(x, y - 1.22, z, h * 1.19, 0.31 + r() * 0.31)
            else
              canopy.at(
                x,
                y - 1.35,
                z,
                h * 0.89,
                0.42 + r() * 0.4,
                Math.floor(r() * 4),
              )
          }
        }
        if (
          k < n &&
          l < n &&
          p.d > 14 &&
          p.d < 345 &&
          y > 3 &&
          !nearestVista(p.s, 105) &&
          !(p.d < 45 && Math.abs(p.s - nearestPad(p.s)) < 42) &&
          r() < scrubCoverage(x, z, p.d) * cover
        )
          canopy.at(
            x,
            y - 0.66,
            z,
            1.41 + 2.72 * r(),
            0.44 + r() * 0.49,
            r() < 0.7 ? 4 : 5,
          )
        continue
      }
      if (k < n && l < n) {
        if (survey > 0.32 && y > 0.37 && p.side > 0 && p.d < 300 && p.d > 28) {
          const patch =
            Math.sin(0.107 * x + 0.051 * z) + Math.cos(0.18 * z - 0.19 * x)
          if (p.d < 145 && native() < 0.13 + 0.087 * patch) {
            const ht = 2.64 + native() * 2.52
            trees.at(x, y - 1.22, z, ht, 0.54 + native() * 0.34, 4)
          }
          if (native() < 0.42 + 0.21 * patch) {
            const h = 1.2 + native() * 2.5
            trees.at(x, y - 0.32 * h, z, h, 0.69 + native() * 0.54, 4)
            if (p.d < 90 && native() < 0.5)
              trees.at(
                x + 0.51,
                y - 0.31,
                z - 0.27,
                0.92 + native() * 0.67,
                1.3,
                5,
              )
          }
        }
        if (terrainWeight > 0.1) {
          const zone = woodland(p.s)
          if (
            p.d < (zone ? 13 : 29) ||
            p.d > 414 ||
            y < 0.3 ||
            label === 8 ||
            label === 7 ||
            label === 6 ||
            label === 4 ||
            label === 5 ||
            (p.d < 52 && Math.abs(nearestPad(p.s) - p.s) < 50) ||
            nearestVista(p.s, 70)
          )
            continue
          if (zone) {
            growStand(
              canopy,
              trees,
              zone,
              x,
              y,
              z,
              p.d,
              label,
              plantingStep,
              naturalHeight,
              surveyGrid.cover,
              leafTint,
            )
            continue
          }
          const kind = sectionAt(p.s)[2]
          const wooded =
            label === 1 || label === 11 || (kind === 'wood' && !label)
          const density = wooded
            ? 0.47
            : label === 3 || kind === 'farm'
              ? 0.019
              : kind === 'ranch'
                ? 0.057
                : 0.15
          if (native() < density * (plantingStep / 10) ** 2) {
            const ht = wooded
              ? 5.5 + native() * 10
              : kind === 'ranch'
                ? 4 + native() * 5
                : 1.1 + native() * 2.6
            if (wooded && kind === 'wood' && native() < 0.61)
              trees.at(x, y - 1, z, ht * 1.23, 0.55 + native() * 0.2)
            else
              canopy.at(
                x,
                y - 0.22 * ht,
                z,
                ht,
                0.79 + native() * 0.33,
                ht < 4 ? 4 : Math.floor(native() * 4),
              )
          }
          continue
        }
        if (y > 2 && r() < (1 - survey) * 0.12 * (step / 10) ** 2) {
          const h = treeRegion(s) < 0 ? 1 + r() * 3 : 4 + r() * 7
          trees.at(x, y - 1.4, z, h + 1.6, 0.65 + r() * 0.6)
        }
      }
    }
  }
  yield
  for (const [x, z, h] of crowns[i + ':' + j] || []) {
    if (strandSurface(x, z)) continue
    const p = project(x, z, s, 2200)
    if (
      blockAt(x, z, 5) ||
      lotHit(x, z, 2, p.s) ||
      opening(p.s, 210) ||
      p.side < 0 ||
      p.d < 23 ||
      (h < 5 && p.d > 180) ||
      p.d > 500 ||
      (Math.abs(p.s - nearestPad(p.s)) < 36 && p.d < 44)
    )
      continue
    trees.at(x, sample(x, z, p) - 0.63, z, h + 0.65, 0.61 + r() * 0.65)
  }
  canopy.build()
  yield
  const g = new T.BufferGeometry()
  if (detailed) ridge.survey.stitch(xyz, i, j, standard)
  const tile = terrainTile(x0, z0, n, xyz, weight, banks)
  group.userData.height = tile.height
  if (bank.length) {
    // Use the standing grove in both modes. This seed never moves an
    // existing crown. Check the actual scattered root against the streets.
    const fill = rand(9173 + i * 137 + j * 881)
    for (let q = 0; q < bank.length; q += 2) {
      if (q % 64 === 0) yield
      for (let t = 0; t < 4; t++) {
        const x = bank[q] + fill() * plantingStep,
          z = bank[q + 1] + fill() * plantingStep,
          p = project(x, z, s, 2200),
          plant = bankPlant(x, z, p.d, fill(), fill(), habitat.wind)
        if (
          !plant ||
          p.side <= 0 ||
          lotHit(x, z, 2, p.s) ||
          blockAt(x, z, 21) ||
          branchAt(p.s, x, z, 6)
        )
          continue
        const y = tile.height(x, z)
        if (
          y < -0.3 ||
          Math.abs(tile.height(x + (x < x0 + 80 ? 1 : -1), z) - y) > 1 ||
          Math.abs(tile.height(x, z + (z < z0 + 80 ? 1 : -1)) - y) > 1
        )
          continue
        trees.stand(x, y, z, plant)
      }
    }
  }
  trees.build()
  if (lowCover.length) {
    // Placed on the finished triangles, with its own seed so the larger
    // plants keep their positions.
    const fill = rand(4441 + i * 131 + j * 977),
      layer = (group.userData.lowCover = new T.Group()),
      under = grove(layer, fill),
      cell = plantingStep
    for (let q = 0; q < lowCover.length; q += 3) {
      if (q % 192 === 0) yield
      const chance = understory(lowCover[q], lowCover[q + 1], lowCover[q + 2])
      for (let t = 0; t < 4; t++) {
        const u = lowCover[q] + fill() * cell * 0.999,
          v = lowCover[q + 1] + fill() * cell * 0.999,
          h = 0.7 + fill() * fill() * 2.1,
          hue = 0.4 + fill() * 0.45,
          kind = fill() < 0.25 ? 5 : 4
        if (fill() >= chance) continue
        // Scrub thins out on faces too steep to hold soil.
        const ground = tile.height(u, v),
          rise = Math.max(
            Math.abs(tile.height(Math.min(u + 1.2, x0 + 159.9), v) - ground),
            Math.abs(tile.height(u, Math.min(v + 1.2, z0 + 159.9)) - ground),
          )
        if (rise < 1.5 || fill() < 0.1)
          under.at(u, ground - 0.16 * h, v, h, hue, kind)
      }
    }
    yield
    under.build()
    layer.traverse((o) => (o.castShadow = false))
    group.add(layer)
  }
  yield
  if (!reserve && !dense) {
    const centre = project(x0 + 80, z0 + 80, s, 2200)
    if (
      centre.s > localEnd &&
      !ridge.active(centre.s, 110) &&
      centre.s < length - 730 &&
      !opening(centre.s, 310)
    ) {
      const stop = nearestPad(centre.s)
      const reserved =
        Math.abs(stop - centre.s) < 190 || nearestVista(centre.s, 191)
      fieldLayer(group, i, j, tile, n, weight, surveyGrid.cover, (x, z) => {
        if (strandSurface(x, z)) return false
        if (!reserved) return true
        const p = project(x, z, centre.s, 250)
        return p.d > 70 || (Math.abs(p.s - stop) > 61 && !nearestVista(p.s, 69))
      })
    }
  }
  beachPlants(group, x0, z0, tile, banks)
  if (reserve) furnishPark(group, reserve, x0, z0, tile.height, r)
  while (parkData.length < tile.points.length) parkData.push(150, 32, 0)
  // Local high-resolution survey uses a different horizontal origin.
  const absoluteGround = (x, z) => {
    const base = surveyGrid.shoreGround(x, z)
    if (ridge.survey.blend(x, z)) return ridge.survey.height(x, z, base ?? 0)
    const local = coverage(x, z)
    if (!local) return base
    const hi = absoluteRise(x, z)
    return T.MathUtils.lerp(base ?? hi, hi, local)
  }
  g.setAttribute(
    'skySlope',
    new T.BufferAttribute(
      valleyLight(tile.points, x0, z0, absoluteGround),
      4,
      true,
    ),
  )
  g.setAttribute('park', new T.Float32BufferAttribute(parkData, 3))
  while (surveyData.length < (tile.points.length * 4) / 3)
    surveyData.push(0, 0, 0, 0)
  g.setAttribute('mapping', new T.Float32BufferAttribute(surveyData, 4))
  g.setIndex(tile.index)
  // Keep projected vertices close to zero even hundreds of km from the start.
  // Survey, foot contact and atlas lookups still use absolute coordinates.
  const localPoints = tile.points.slice()
  for (let k = 0; k < localPoints.length; k += 3) {
    localPoints[k] -= x0 + 80
    localPoints[k + 2] -= z0 + 80
  }
  g.setAttribute('position', new T.BufferAttribute(localPoints, 3))
  g.setAttribute('region', new T.Float32BufferAttribute(weight, 2))
  // Cells straddling a survey edge need both atlases. Choosing a single
  // frame from the driver's location shifted the colour as tiles streamed.
  const bindAtlas = (name, frame) => {
    if (!frame) return
    const uv = new Float32Array((tile.points.length / 3) * 2)
    for (let k = 0; k < uv.length / 2; k++) {
      uv[2 * k] = frame[0] + (tile.points[k * 3] - x0) * frame[2]
      uv[2 * k + 1] = frame[1] + (tile.points[k * 3 + 2] - z0) * frame[3]
    }
    g.setAttribute(name, new T.BufferAttribute(uv, 2))
  }
  bindAtlas('uv', surveyGrid.frame(x0, z0))
  bindAtlas('localAtlas', ridge.textureFrame(x0, z0))
  g.computeVertexNormals()
  const mesh = new T.Mesh(g, littoral ? littoralMaterial : landscape)
  mesh.position.set(x0 + 80, 0, z0 + 80)
  group.userData.press = (x, z, yaw, tire) => {
    const pos = g.attributes.position
    tile.press(x, z, yaw, tire, (i) => {
      pos.setY(i, tile.points[3 * i + 1])
      pos.addUpdateRange(3 * i + 1, 1)
      pos.needsUpdate = true
    })
  }
  mesh.name = 'Terrain surface'
  mesh.receiveShadow = true
  group.add(mesh)
  return group
}
const littoralMaterial = wetShore(landscape)
export function highwayWorld() {
  const cache = new Map(),
    group = new T.Group()
  const solids = []
  const locals = sidewalkLife(group, crossGrade)
  let budget = false
  const parking = townParking()
  const blockLevelNearCar = (b) => {
    const hit = b.block && blockAt(b.x, b.z, 1)
    return hit ? deckLevel(hit.edge, hit.d) : undefined
  }
  const drawCars = curbView(
    group,
    (b) => (blockLevelNearCar(b) ?? crossGrade(b, b.x, b.z)) + 0.026,
  )
  const lightVerge = streetLights(group)
  const stream = hillsides(group, project, along, sample)
  let lodging = null,
    activeStation = 0
  const sandLife = strandScene(group)
  let previous, pending
  let lastPosition
  const fringe = new Map()
  function terrain(i, j, key, s) {
    const slot = fringe.get(key)
    if (slot) {
      fringe.delete(key)
      if (
        treeRegion(slot.s) === treeRegion(s) &&
        sameTerrainWindow(i, j, slot.s, s, points, rawPoint(slot.s))
      )
        return advanceBuild(slot, true)
      dispose(slot.group)
    }
    return advanceBuild({ build: hills(i, j, s, new T.Group()) }, true)
  }
  function prepareTerrain(x, z, s) {
    const cells = terrainFringe(x, z, lastPosition)
    lastPosition = { x, z }
    if (cells && (cells.length || fringe.size)) {
      const wanted = new Set()
      for (const [i, j] of cells) {
        const key = i + ':' + j
        wanted.add(key)
        if (!fringe.has(key)) {
          const group = new T.Group()
          fringe.set(key, { group, s, build: hills(i, j, s, group) })
        }
      }
      for (const [key, slot] of fringe) {
        if (wanted.has(key)) continue
        dispose(slot.group)
        fringe.delete(key)
      }
    }
    // Spend one streaming slice across the entire fringe per update.
    for (const slot of fringe.values()) {
      if (!slot.build) continue
      advanceBuild(slot)
      break
    }
  }
  function road(i) {
    const slot = pending?.i === i ? pending : { build: highway(i) }
    if (slot === pending) pending = null
    return advanceBuild(slot, true)
  }
  let actor
  const update = (p, economy = false) => {
    const { x, z, s } = p
    actor = p
    strandSync(p)
    activeStation = s
    budget = economy
    drawCars(parking.nearby(s, x, z), x, z, economy)
    const inn = nearestLodge(s)
    lodging = Math.abs(inn.s - s) < 55 ? inn : null
    group.position.y = -ridge.height(s)
    stream(s, x, z, economy)
    const desired = new Set()
    function load(key, create) {
      desired.add(key)
      if (!cache.has(key)) {
        const g = create()
        group.add(g)
        cache.set(key, g)
      }
      return cache.get(key)
    }
    streamRoads(load, x, z, economy, solids)
    const center = Math.floor(s / chunk)
    for (
      let i = Math.max(0, center - 3);
      i <= center + 3 && i * chunk < length;
      i++
    ) {
      load('r' + i, () => road(i))
      cache.get('r' + i).userData.lod(s, economy)
      pruneFlowers(cache.get('r' + i), x, z, economy)
    }
    for (let i = Math.floor(x / 160) - 3; i <= Math.floor(x / 160) + 3; i++) {
      for (let j = Math.floor(z / 160) - 3; j <= Math.floor(z / 160) + 3; j++) {
        const key = i + ':' + j
        load(key, () => terrain(i, j, key, s))
        cache.get(key).userData.updateFields?.(x, z, economy)
        const lowCover = cache.get(key).userData.lowCover
        if (lowCover) lowCover.visible = !economy
      }
    }
    const ix = Math.round(x / 320),
      iz = Math.round(z / 320)
    rangeState.value = economy ? 0 : 1
    if (!economy) {
      for (const near of [true, false]) {
        load((near ? 'foothills' : 'ranges') + ix + ':' + iz, () =>
          mountains(ix, iz, surveyGrid.shoreGround, near),
        )
      }
    } else if (s > localEnd + 1000 && length - s > 860) {
      const u = Math.floor(x / 160),
        v = Math.floor(z / 160)
      load('outer' + u + ':' + v, () => farCoast(u, v))
    }
    const next = approaching(s, previous, chunk, 3)
    previous = s
    if (
      pending &&
      (Math.abs(pending.i - center) !== 4 ||
        (next != null && pending.i !== next))
    ) {
      dispose(pending.group)
      pending = null
    }
    if (!pending && next >= 0 && next * chunk < length) {
      const group = new T.Group()
      pending = { i: next, group, build: highway(next, group) }
    }
    if (pending) advanceBuild(pending)
    prepareTerrain(x, z, s)
    for (const [key, g] of cache)
      if (!desired.has(key)) {
        group.remove(g)
        dispose(g)
        cache.delete(key)
      }
  }
  function dispose(g) {
    g.userData.dismount?.()
    g.traverse((n) => {
      if (n.isInstancedMesh) n.dispose()
      if (n.isSkinnedMesh) n.skeleton.dispose()
      if (!n.geometry?.userData.shared) n.geometry?.dispose()
      if (
        n.material?.userData?.local ||
        (n.material?.vertexColors && n.material.isMeshBasicMaterial)
      )
        n.material.dispose()
    })
  }
  const hulls = []
  const deck = new T.Group()
  group.add(deck)
  const flock = gulls(deck, 0, (station, offset) => {
    if (station < 0 || station > length || scenicGround(station)) return null
    const a = along(station)
    if (a.coast >= 160) return null
    return {
      x: a.x - Math.cos(a.angle) * offset,
      z: a.z + Math.sin(a.angle) * offset,
    }
  })
  const beachgoers = beachLife(group, sites, along, height)
  const lamp = new T.PointLight(0xffce90, 0, 12, 1.42)
  group.add(lamp)
  const floorAt = (x, z) => Math.max(-0.12, height(x, z)) - group.position.y
  function animate(p, time, dt, horn, action) {
    sandLife(p, time)
    flock(p, time, dt, horn, floorAt)
    lightVerge(cache, p, nighttime.value)
    const eye = new T.Vector3(p.x, 0, p.z)
    const passing = locals(p, time, dt, budget, nighttime.value)
    let contact = beachgoers(p, time, dt) ?? passing
    hulls.length = 0
    lamp.intensity = 0
    for (const [key, g] of cache) {
      if (!key.startsWith('r')) continue
      for (const fit of g.userData.canopies || []) fit(p, height)
      g.userData.swell?.(time, parkDatum(p.s))
      g.userData.host?.(p, time)
      g.userData.lightsAt?.(time)
      for (const boat of g.userData.boats || [])
        if (boat.position.distanceToSquared(eye) < 260 ** 2) hulls.push(boat)
      g.userData.breeze?.(time)
      if (g.userData.pier)
        contact = g.userData.pier(time, p, dt, action, lamp) ?? contact
      for (const obj of g.children)
        if (obj.userData.station) {
          const d = Math.hypot(obj.position.x - p.x, obj.position.z - p.z)
          obj.userData.animate(time, d, p, dt)
          obj.visible = d < 360
          if (d < 85) {
            lamp.position
              .set(
                17.45,
                2.79,
                Math.max(
                  -10.42,
                  Math.min(
                    4.4,
                    (p.x - obj.position.x) * Math.sin(obj.rotation.y) +
                      (p.z - obj.position.z) * Math.cos(obj.rotation.y),
                  ),
                ),
              )
              .applyQuaternion(obj.quaternion)
              .add(obj.position)
            lamp.intensity =
              (4.5 + nighttime.value * 14) *
              (1 - T.MathUtils.smoothstep(d, 65, 85))
          }
        }
    }
    return contact
  }
  function height(x, z) {
    const cliff = cliffAt(x, z)
    if (cliff) return cliff.height + group.position.y
    const foot = actor && strandAt(actor, x, z)
    if (foot) {
      if (!foot.sand) return foot.height + group.position.y
      const cell = cache.get(Math.floor(x / 160) + ':' + Math.floor(z / 160))
      const sand = cell?.userData.height(x, z) ?? strandSurface(x, z)?.base
      if (Number.isFinite(sand)) return sand + group.position.y
    }
    const shore = waterfrontAt(x, z)
    if (shore) return shore.height + group.position.y
    const slab = coffeeFloor(x, z)
    if (slab != null) return slab + group.position.y
    const tile = cache.get(Math.floor(x / 160) + ':' + Math.floor(z / 160))
    const raw = tile ? tile.userData.height(x, z) + group.position.y : -0.11
    // The surveyed driveway replaces the generic street curb across its
    // entire width. Otherwise an invisible 9 cm step splits the parking bay.
    if (lodging) {
      const datum = ridge.height(lodging.s) + group.position.y
      const level = lodgeFloor({ x, z, s: lodging.s }, along, raw - datum)
      if (level != null) return level + datum
    }
    if (blockAt(x, z, 5.75)) return blockLevel(x, z) + group.position.y
    if (nearNodes(activeStation).length) {
      const pos = project(x, z, activeStation, 160)
      const level = armLevel(pos, x, z)
      if (level != null) return level + group.position.y
      const bend = crossingAt(pos.s, 19)
      const curb = straightCorner(bend, pos.side)
        ? cornerOffset(bend, x, z)
        : undefined
      if (curb != null && curb > 6.87 && curb < 11.6)
        return ridge.height(pos.s) + group.position.y + 0.09
      if (
        curb == null &&
        pos.d > 6.87 &&
        pos.d < 11.6 &&
        (insideCorner(crossingAt(pos.s), pos.side) ||
          (!crossingAt(pos.s) &&
            districtAt.street(pos.s, routeSurvey.road(pos.s))))
      )
        return ridge.height(pos.s) + group.position.y + 0.09
    }
    if (actor && Math.abs(x - actor.x) < 15 && Math.abs(z - actor.z) < 15) {
      const i = Math.floor(activeStation / chunk)
      for (let k = i - 1; k <= i + 1; k++)
        for (const segment of cache.get('r' + k)?.userData.railBeds || []) {
          const y = trackFloor(segment, x, z)
          if (y != null) return Math.max(raw, y + group.position.y)
        }
    }
    return raw
  }
  function press(x, z, yaw, tire = false) {
    for (
      let i = Math.floor((x - 0.5) / 160);
      i <= Math.floor((x + 0.5) / 160);
      i++
    )
      for (
        let j = Math.floor((z - 0.5) / 160);
        j <= Math.floor((z + 0.5) / 160);
        j++
      )
        cache.get(i + ':' + j)?.userData.press?.(x, z, yaw, tire)
  }
  const rubber = tireTracks(group, false, height, press)
  // Match the deck's six-metre chords, in the highway group's absolute
  // elevation frame. A skipped sample breaks the trail across jumps.
  let skidStation
  const skid = tireTracks(group, false, (x, z) => {
    const t = project(x, z, skidStation, 15).s
    const s = Math.floor(t / 6) * 6
    return T.MathUtils.lerp(ridge.height(s), ridge.height(s + 6), (t - s) / 6) + 0.003
  })
  const quiet = { speed: 0 }
  function tracks(p, slip) {
    const q = project(p.x, p.z, p.s)
    if (beachReach(p.s) && q.side < 0 && q.d > 8.6) rubber(p, slip)
    else rubber(quiet, false)
    skidStation = p.s
    skid(slip && q.d < ridge.width(p.s) - 1 ? p : quiet, slip)
  }
  function sidewalkBlocked(x, z, r, s) {
    for (const b of solids)
      if ((x - b.x) ** 2 + (z - b.z) ** 2 < (r + b.radius) ** 2) return true
    const i = Math.floor(s / chunk)
    for (let k = i - 1; k <= i + 1; k++)
      for (const b of cache.get('r' + k)?.userData.streetObstacles || []) {
        if (b.w != null) {
          const c = Math.cos(b.angle),
            sn = Math.sin(b.angle),
            u = x - b.x,
            v = z - b.z
          if (
            Math.abs(c * u - sn * v) < b.w + r &&
            Math.abs(sn * u + c * v) < b.d + r
          )
            return true
          continue
        }
        if ((x - b.x) ** 2 + (z - b.z) ** 2 < (r + b.radius) ** 2) return true
      }
    return false
  }
  return {
    id: 'route',
    get preparing() {
      return pending?.ready
    },
    group,
    coffee: coffeeScene(group),
    waterfront: waterfrontScene(group),
    byway: cliffScene(group),
    update,
    animate,
    hulls,
    height,
    tracks,
    press,
    sidewalkBlocked,
    ...parking,
  }
}
