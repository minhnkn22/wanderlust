import { chargeCourt } from '../chargeCourt.js'
import { districtGrade } from '../districtGrade.js'
import { bayDepth } from '../parking.js'
import { bluffProfile } from '../bluff.js'
import { placed, dimensions, roomPoint } from './roomFrame.js'
import { validMenu } from '../cafe.js'
import { stock } from '../livelihood.js'
import { streetscape } from './street.js'
// Pure authoring layer. Units are local metres. Each shop faces -X and
// carries its own frame. The legacy shell's threshold lies at local x=14.
import catalog from './catalog.json' with { type: 'json' }
const { rooms, actions, shell } = catalog
const pair = (a) =>
  Array.isArray(a) && a.length === 2 && a.every(Number.isFinite)
const id = (s) => typeof s === 'string' && /^[a-z][a-z0-9-]*$/.test(s)
const label = (s) =>
  typeof s === 'string' && s.trim().length > 0 && !/[<>]/.test(s)
const rgb = (s) => typeof s === 'string' && /^#[0-9a-f]{6}$/i.test(s)
const includes = (box, x, z, r = 0) =>
  Math.abs(x - box.x) < box.w + r && Math.abs(z - box.z) < box.d + r
const overlaps = (a, b) =>
  Math.abs(a.x - b.x) < a.w + b.w - 1e-6 &&
  Math.abs(a.z - b.z) < a.d + b.d - 1e-6
function touchesRoad(box, [width, pts]) {
  // Segment vs footprint expanded by the road half-width. Ignore footpaths.
  if (width < 4) return false
  for (let j = 2; j < pts.length; j += 2) {
    let lo = 0,
      hi = 1
    for (const [delta, v, r] of [
      [pts[j - 2] - box.x, pts[j] - pts[j - 2], box.w + width / 2],
      [pts[j - 1] - box.z, pts[j + 1] - pts[j - 1], box.d + width / 2],
    ]) {
      if (!v) {
        if (Math.abs(delta) >= r) lo = 2
        continue
      }
      const u = (-r - delta) / v,
        b = (r - delta) / v
      lo = Math.max(lo, Math.min(u, b))
      hi = Math.min(hi, Math.max(u, b))
    }
    if (lo < hi) return true
  }
  return false
}
export function compile(spec, region, data, length) {
  const check = (ok, msg) => {
    if (!ok) throw Error('District ' + spec.id + ' / ' + msg)
  }
  check(
    spec.version === 1 &&
      region?.version === 1 &&
      spec.region === region.id &&
      catalog.version === 1,
    'unsupported pack or version',
  )
  check(
    id(spec.id) &&
      spec.id !== 'route' &&
      label(spec.name) &&
      label(spec.tip) &&
      label(spec.road) &&
      Number.isInteger(spec.seed),
    'identity',
  )
  check(region.names?.length && region.names.every(label), 'pedestrian names')
  check(
    Object.entries(region.presents || {}).every(
      ([name, as]) => region.names.includes(name) && (as === 'f' || as === 'm'),
    ),
    'pedestrian presentation',
  )
  check(
    (spec.gardenSites || []).every(
      (p) => p.length === 3 && p.every(Number.isFinite) && p[2] > 0,
    ),
    'planting',
  )
  check(
    !spec.horizon ||
      (spec.horizon === 'coast-dem' &&
        pair(spec.geo?.tile) &&
        pair(spec.geo.origin) &&
        Number.isFinite(spec.geo.rotation)),
    'elevation profile',
  )
  if (spec.avenues) {
    const { routes, intersections, inlandFrom } = spec.avenues
    check(Number.isFinite(inlandFrom), 'traffic boundary')
    check(
      Array.isArray(routes) &&
        routes.length &&
        routes.every(
          (r) =>
            r.length === 4 &&
            r.every(Number.isFinite) &&
            Math.hypot(r[0] - r[2], r[1] - r[3]) > 80,
        ),
      'traffic routes',
    )
    check(
      Array.isArray(intersections) &&
        intersections.length &&
        new Set(intersections.map((i) => i.id)).size === intersections.length,
      'intersection IDs',
    )
    for (const i of intersections)
      check(
        id(i.id) &&
          pair(i.center) &&
          pair(i.widths) &&
          i.widths.every((w) => w >= 6 && w <= 24) &&
          Number.isFinite(i.offset) &&
          i.offset >= 0 &&
          Number.isFinite(i.bearing) &&
          i.roads?.length === 2 &&
          i.roads.every(label),
        'intersection frame',
      )
  }
  if (spec.parking) {
    const { start, end, width, rate, name } = spec.parking
    check(
      pair(start) &&
        pair(end) &&
        label(name) &&
        Number.isSafeInteger(rate) &&
        rate > 0 &&
        Number.isFinite(width) &&
        width > 2 &&
        Math.hypot(start[0] - end[0], start[1] - end[1]) > width,
      'metered curb',
    )
  }
  if (spec.bluff) {
    const b = spec.bluff
    check(
      spec.gateway &&
        pair(b.crest) &&
        pair(b.bottom) &&
        b.bottom[1] < b.crest[1] - 200 &&
        label(b.name) &&
        label(b.direction) &&
        Number.isFinite(b.rise) &&
        b.rise > 0 &&
        b.rise / (b.crest[1] - b.bottom[1] - 64) < 0.08 &&
        Number.isFinite(b.approachRun) &&
        b.rise / b.approachRun < 0.08 &&
        b.width > 8 &&
        b.width < 26,
      'bluff profile',
    )
  }
  if (spec.gateway) {
    const { center, outbound, bearing, direction, route } = spec.gateway
    check(
      !spec.junction &&
        pair(center) &&
        pair(outbound) &&
        label(route) &&
        Number.isFinite(bearing) &&
        Math.abs(direction) === 1,
      'invalid gateway',
    )
    check(
      pair(data.entry) &&
        Math.hypot(data.entry[0] - outbound[0], data.entry[1] - outbound[1]) <
          2,
      'gateway exit mismatch',
    )
  }
  if (spec.lookout) {
    const { center, height, radius } = spec.lookout
    check(
      spec.relief &&
        pair(center) &&
        height > 0 &&
        radius > 0 &&
        height > radius,
      'invalid lookout',
    )
  }
  if (spec.suspension) {
    if (spec.suspension.headlands) {
      const { grid, samples } = spec.suspension.headlands
      check(
        grid.length === 5 &&
          grid.every(Number.isFinite) &&
          grid[4] > 0 &&
          grid[2] > 1 &&
          grid[3] > 1 &&
          samples.length === grid[3] &&
          samples.every(
            (row) => row.length === grid[2] && row.every(Number.isFinite),
          ),
        'invalid headland relief',
      )
    }
    const {
      width,
      tower,
      span,
      clearance,
      start,
      end,
      color,
      view,
      preview,
      sideSpan,
      cableDiameter,
      roadway,
    } = spec.suspension
    check(
      pair(start) &&
        pair(end) &&
        pair(view) &&
        preview?.length === 3 &&
        preview.every(Number.isFinite) &&
        rgb(color) &&
        width > 0 &&
        tower > clearance &&
        (sideSpan == null ||
          (sideSpan > 0 &&
            2 * sideSpan + span <=
              Math.hypot(start[0] - end[0], start[1] - end[1]))) &&
        (cableDiameter == null ||
          (cableDiameter > 0 && cableDiameter < width)) &&
        (roadway == null || (roadway > 0 && roadway < width)) &&
        span > 0 &&
        span < Math.hypot(start[0] - end[0], start[1] - end[1]),
      'invalid suspension bridge',
    )
  }
  if (spec.junction) {
    const { x, z, route } = spec.junction
    check(
      pair(data?.entry) &&
        pair([x, z]) &&
        label(route) &&
        Math.hypot(data.entry[0] - x, data.entry[1] - z) < 14 &&
        spec.station > 300 &&
        spec.station < length - 300,
      'junction alignment',
    )
  }
  const style = region.styles[spec.style]
  check(style && ['pergola', 'balcony', 'bay'].includes(style.facade), 'style')
  check(
    data?.roads?.length &&
      data.labels?.length &&
      pair(data.entry) &&
      ['blocks', 'sand', 'grass', 'wood', 'sea', 'pier'].every((k) =>
        Array.isArray(data[k]),
      ),
    'missing geography',
  )
  check(
    Number.isFinite(style.palms) &&
      style.palms >= 8 &&
      Number.isFinite(style.laneLength) &&
      style.laneLength > 0 &&
      Number.isFinite(style.gullX) &&
      Number.isFinite(style.shore),
    'street profile',
  )
  check(!spec.beach || pair(data.wheel), 'missing pier wheel')
  check(
    !spec.pierSpawn ||
      (spec.pierSpawn.length === 3 && spec.pierSpawn.every(Number.isFinite)),
    'pier spawn',
  )
  check(
    (spec.landmarks || []).every(
      (l) => label(l.name) && pair(l.point) && (!l.pier || spec.pierSpawn),
    ),
    'invalid landmark',
  )
  const station = spec.station === 'end' ? length : spec.station
  check(
    Number.isFinite(station) && station >= 0 && station <= length,
    'station',
  )
  check(
    pair(spec.spawn) && pair(spec.lanes) && spec.lots?.length,
    'spawn or lots',
  )
  const center = spec.centerline || [
    [-style.laneLength, 0],
    [style.laneLength, 0],
  ]
  check(
    center.length > 1 &&
      center.every((p, i) => pair(p) && (!i || p[0] > center[i - 1][0])),
    'lane centerline',
  )
  const ids = new Set(),
    venues = []
  for (const lot of spec.lots) {
    const { kind, front, levels } = lot,
      room = rooms[kind]
    check(id(lot.id) && !ids.has(lot.id), 'duplicate or invalid lot ' + lot.id)
    ids.add(lot.id)
    check(
      Object.hasOwn(rooms, kind) && label(lot.name) && label(lot.staff),
      'invalid room ' + lot.id,
    )
    const palette = region.palettes[lot.palette]
    check(palette?.length === 3 && palette.every(rgb), 'palette ' + lot.id)
    check(
      pair(front) &&
        front.every((v, i) =>
          data.extent
            ? v > data.extent[i] + 24 && v < data.extent[i + 2] - 24
            : Math.abs(v) < 720,
        ) &&
        Number.isInteger(levels) &&
        levels >= 0 &&
        levels <= 10,
      'dimensions ' + lot.id,
    )
    if (lot.gps)
      check(
        pair(lot.gps) &&
          Math.abs(lot.gps[0]) <= 180 &&
          Math.abs(lot.gps[1]) <= 90,
        'location',
      )
    if (lot.breakfast != null)
      check(kind === 'hotel' && typeof lot.breakfast === 'boolean', 'breakfast')
    if (lot.address) check(label(lot.address), 'address')
    if (lot.parking) {
      check(Array.isArray(lot.parking), 'parking')
      check(
        lot.parking.length === 3 &&
          lot.parking.every(Number.isFinite) &&
          Math.hypot(lot.parking[0] - front[0], lot.parking[1] - front[1]) < 22,
        'parking',
      )
    }
    if (lot.terrace) {
      const {grade,axis,curb,span,fronts,trees,bays}=lot.terrace
      check(spec.relief && !lot.turn && lot.parking && Number.isFinite(grade) &&
        Math.abs(grade)<=.15 && Number.isFinite(axis) && axis>curb+3 && axis<14 && Number.isFinite(curb) && curb>=2.6 && curb<=5 &&
        Number.isFinite(span) && span>=12 && span<=32 &&
        [trees,bays].every(list=>Array.isArray(list) && list.every(d=>Number.isFinite(d) && Math.abs(d)<=span)) &&
        Array.isArray(fronts) && fronts.length>0 && fronts.every((f,i)=>Array.isArray(f) && ['apartments','awning','gallery'].includes(f[0]) &&
          Number.isFinite(f[1]) && Number.isFinite(f[2]) && f[2]-f[1]>=4 && (f[2]<=-2 || f[1]>=2) &&
          (!i || f[1]>=fronts[i-1][2]) && Number.isInteger(f[3]) && f[3]>=2 && f[3]<=8 && /^[0-9a-f]{6}$/i.test(f[4])),
        'terraced frontage')
    }
    if (lot.architecture)
      check(
        (['guest-room', 'twin-bay'].includes(lot.architecture) &&
          kind === 'hotel') ||
          (lot.architecture === 'surf-kitchen' && kind === 'cafe'),
        'architecture',
      )
    check(
      !lot.turn ||
        (Number.isInteger(lot.turn) &&
          Math.abs(lot.turn) <= 2 &&
          ['guest-room', 'surf-kitchen'].includes(lot.architecture)),
      'rotation',
    )
    const [x, z] = front,
      offset = x - shell.facadeX
    const frame = { x, z, yaw: ((lot.turn || 0) * Math.PI) / 2 }
    const footprint = {
      ...placed(
        frame,
        (lot.court?.buildingDepth ?? shell.depth) / 2,
        lot.court?.offset ?? 0,
      ),
      ...dimensions(
        frame,
        (lot.court?.buildingDepth ?? shell.depth) / 2,
        (lot.court?.width ?? shell.width) / 2,
      ),
    }
    check(
      !venues.some((v) => overlaps(v.footprint, footprint)),
      'overlapping footprint ' + lot.id,
    )
    check(
      !data.roads.some((line) => touchesRoad(footprint, line)),
      'road through ' + lot.id,
    )
    check(!includes(footprint, ...spec.spawn, 1.2), 'blocked spawn')
    const tables = lot.tables ?? room.tables
    if (tables)
      check(
        kind === 'cafe' &&
          Array.isArray(tables) &&
          tables.length > 0 &&
          tables.every(
            (v, i) =>
              Number.isFinite(v) &&
              v > 15.6 &&
              v < 21 &&
              (!i || v - tables[i - 1] >= 2.2),
          ),
        'table clearance',
      )
    const seed = [...lot.id].reduce(
      (n, c) => Math.imul(n ^ c.charCodeAt(0), 16777619) >>> 0,
      spec.seed,
    )
    const seats = []
    for (const s of [-1, 1]) {
      for (const a of tables || [])
        for (const side of [-1, 1]) {
          seats.push({
            x: offset + a,
            z: z + s * 4.8 + side,
            angle: side > 0 ? 0 : Math.PI,
            cam: a < 19 ? -Math.PI / 2 : Math.PI / 2,
          })
        }
      if (room.sofaX && lot.architecture !== 'guest-room')
        seats.push({
          x: offset + room.sofaX,
          z: z + s * 4.83,
          angle: s > 0 ? 0 : Math.PI,
          cam: s > 0 ? 2.38 : -0.76,
          lounge: true,
        })
    }
    const menu = lot.menuId ? region.menus?.[lot.menuId] : region.cafeMenu
    if (kind === 'cafe') check(validMenu(menu), 'café menu')
    if (lot.hours)
      check(
        kind === 'cafe' &&
          pair(lot.hours) &&
          lot.hours.every(Number.isInteger) &&
          lot.hours[0] >= 0 &&
          lot.hours[0] < lot.hours[1] &&
          lot.hours[1] <= 1440,
        'service hours',
      )
    for (const seat of seats) {
      Object.assign(seat, placed(frame, seat.x - x, seat.z - z))
      seat.angle += frame.yaw
      seat.cam += frame.yaw
    }
    if (lot.court) {
      const { depth, rows, bays, previousFront } = lot.court
      check(
        lot.architecture === 'surf-kitchen' &&
          lot.parking &&
          Number.isFinite(depth) &&
          depth >= 4.4 &&
          depth <= 12 &&
          (!previousFront || pair(previousFront)) &&
          (!lot.court.priorCourt || pair(lot.court.priorCourt)) &&
          (lot.court.width == null ||
            (Number.isFinite(lot.court.width) &&
              lot.court.width >= shell.width &&
              lot.court.width <= 55)) &&
          (lot.court.buildingDepth == null ||
            (lot.court.buildingDepth >= shell.depth &&
              lot.court.buildingDepth <= 18)) &&
          (lot.court.buildingHeight == null ||
            (lot.court.buildingHeight >= 3.5 && lot.court.buildingHeight <= 6)),
        'courtyard frame',
      )
      check(
        Array.isArray(rows) &&
          rows.length &&
          rows.every(
            (a, i) =>
              Number.isFinite(a) &&
              a > 1.95 &&
              a < depth - 1.5 &&
              (!i || a - rows[i - 1] > 3.1),
          ),
        'courtyard seating',
      )
      check(
        Array.isArray(bays) &&
          bays.every((a, i) => {
            if (
              !Number.isFinite(a) ||
              Math.abs(a) < 3.6 ||
              Math.abs(a - (lot.court.offset ?? 0)) >
                Math.max(15, (lot.court.width ?? 16) / 2 - 1.55) ||
              (i && a - bays[i - 1] < 3.1)
            )
              return false
            const center = placed(frame, bayDepth(lot.court), a)
            const bounds = { ...center, ...dimensions(frame, 2.45, 1.08) }
            return (
              Math.hypot(center.x - lot.parking[0], center.z - lot.parking[1]) >
                4.45 && !data.roads.some((road) => touchesRoad(bounds, road))
            )
          }),
        'courtyard parking',
      )
      if (lot.court.guestBay != null) {
        const z = lot.court.guestBay
        const bounds = {
          ...placed(frame, bayDepth(lot.court), z),
          ...dimensions(frame, 2.45, 1.08),
        }
        check(
          Number.isFinite(z) &&
            Math.abs(z) >= 4 &&
            Math.abs(z) <= 9 &&
            bays.every((n) => Math.abs(z - n) > 3.15) &&
            !data.roads.some((r) => touchesRoad(bounds, r)),
          'reserved bay',
        )
      }
      const stations = lot.court.stations ?? [-4.7, 4.7]
      const mid = lot.court.offset ?? 0
      check(
        Number.isFinite(mid) &&
          Math.abs(mid) + 8 <= (lot.court.width ?? 16) / 2,
        'patio offset',
      )
      check(
        Array.isArray(stations) &&
          stations.length > 0 &&
          stations.every(
            (n, i) =>
              Number.isFinite(n) &&
              Math.abs(n) > 3.7 &&
              Math.abs(n - mid) < (lot.court.width ?? shell.width) / 2 - 2 &&
              (!i || n - stations[i - 1] >= 3.85),
          ),
        'patio stations',
      )
      for (const u of rows)
        for (const z of [...stations].sort((a, b) => Math.abs(a) - Math.abs(b)))
          for (const edge of [-1, 1]) {
            const side = Math.sign(z)
            seats.push({
              ...placed(frame, -u, z + edge * 0.865),
              angle: frame.yaw + (edge > 0 ? 0 : Math.PI),
              cam: frame.yaw + (side > 0 ? -1.16 : -1.98),
              patio: true,
              table: {
                uid: spec.id + '/' + lot.id,
                ...placed(frame, -u, z),
                y: 0.842,
              },
            })
          }
    }
    const choices = room.menu.map((key) => actions[key])
    check(
      choices.every(
        (a) =>
          a &&
          (a.type === 'order'
            ? ['water', 'coffee', 'meal', 'food'].includes(a.item)
            : label(a.label) &&
              (a.type === 'rest'
                ? Number.isFinite(a.hour) && a.hour >= 0 && a.hour < 24
                : a.type === 'wrap'
                  ? !a.color || rgb(a.color)
                  : ['tip', 'restroom'].includes(a.type))),
      ),
      'unknown action',
    )
    venues.push({
      ...lot,
      locality: spec.name,
      seed,
      uid: spec.id + '/' + lot.id,
      z,
      x,
      offset,
      footprint,
      seats,
      choices,
      menu: kind === 'cafe' ? menu : null,
      yaw: frame.yaw,
      tables,
      room,
      banner: lot.name.toUpperCase(),
      welcome: lot.welcome || room.welcome,
      tip: spec.tip,
      paint: palette[0],
      accent: parseInt(palette[0].slice(1), 16),
      wall: palette[1],
      trim: palette[2],
      // One footprint for planter walls, foliage and pedestrian collision.
      planters: lot.turn || lot.terrace
        ? []
        : [-1, 1].map((side) => ({
            x: x - 1.6,
            z: z + 5.8 * side,
            w: 0.755,
            d: 0.9375,
            seed: seed + side * 31,
          })),
      door: placed(frame, -0.7, 0),
      counter: placed(frame, shell.counterX - shell.facadeX, 0),
      clerk: placed(frame, shell.staffX - shell.facadeX, 0),
    })
  }
  // Only build a side elevation above an adjoining roof. Height is
  // expressed in storeys including the ground floor.
  for (const v of venues) {
    v.ends = [-1, 1].map((side) => {
      const neighbor = venues.find(
        (n) =>
          n !== v &&
          Math.abs(n.z - v.z - side * shell.width) < 0.001 &&
          Math.abs(n.x - v.x) < shell.depth,
      )
      return { side, covered: neighbor ? 1 + neighbor.levels : 0 }
    })
  }
  const shops = [],
    mall = spec.mall ?? null
  if (mall) {
    const rules = region.trade
    const price = (n) => Number.isSafeInteger(n) && n > 0
    check(
      label(mall.name) &&
        ['pergola', 'gallery'].includes(mall.kind) &&
        pair(mall.front) &&
        mall.front.every((n) => Math.abs(n) < 710) &&
        Array.isArray(mall.shops) &&
        mall.shops.length === 3 &&
        price(rules?.delivery) &&
        venues.some((v) => v.kind === 'cafe'),
      'shopping center',
    )
    const [x, center] = mall.front
    for (const s of mall.shops) {
      const { kind, bay } = s
      check(
        id(s.id) &&
          !ids.has(s.id) &&
          Object.hasOwn(stock, kind) &&
          label(s.name) &&
          label(s.staff) &&
          rgb(s.paint) &&
          [-1, 0, 1].includes(bay),
        'retail unit',
      )
      ids.add(s.id)
      const rates = rules[kind]
      check(
        label(rates?.pin) &&
          label(rates.title) &&
          label(rates.welcome) &&
          stock[kind].every((k) => price(rates[k])),
        'retail prices',
      )
      const z = center + 9 * bay,
        footprint = { x: x - 3.5, z, w: 3.5, d: 4.5 }
      check(
        ![...venues, ...shops].some((v) => overlaps(v.footprint, footprint)) &&
          !data.roads.some((l) => touchesRoad(footprint, l)) &&
          !includes(footprint, ...spec.spawn, 1.6),
        'retail overlap ' + s.id,
      )
      shops.push({
        ...s,
        retail: true,
        uid: spec.id + '/' + s.id,
        x,
        z,
        footprint,
        seed: spec.seed + 1777 * (bay + 2),
        accent: parseInt(s.paint.slice(1), 16),
        room: { pin: rates.pin },
        rates,
        banner: s.name + ' · ' + rates.title,
        welcome: rates.welcome,
        choices: [],
        door: { x: x + 1, z },
        counter: { x: x - 5, z },
        clerk: { x: x - 6, z },
      })
    }
    shops.sort((a, b) => a.bay - b.bay)
  }
  const reservations = []
  const locals = spec.locals || []
  check(
    Array.isArray(locals) &&
      new Set(locals.map((a) => a.id)).size === locals.length,
    'resident IDs',
  )
  for (const a of locals) {
    check(
      id(a.id) && label(a.name) && label(a.tip) && Array.isArray(a.schedule),
      'resident',
    )
    let end = 0
    for (const scene of a.schedule) {
      const { from, until, path, at, seat } = scene
      check(
        Number.isInteger(from) &&
          Number.isInteger(until) &&
          end <= from &&
          from < until &&
          until <= 1440 &&
          label(scene.line),
        'daily schedule',
      )
      end = until
      if (path)
        check(
          !at &&
            path.length === 2 &&
            path.every(pair) &&
            Math.hypot(path[0][0] - path[1][0], path[0][1] - path[1][1]) >= 4,
          'local walk',
        )
      else {
        const v = venues.find((v) => v.id === at)
        check(
          v?.menu &&
            Number.isInteger(seat) &&
            seat >= 2 &&
            v.seats[seat] &&
            (!v.hours || (from >= v.hours[0] && until <= v.hours[1])),
          'regular seat',
        )
        check(
          !reservations.some(
            (q) =>
              q.at === at &&
              q.seat === seat &&
              q.from < until &&
              q.until > from,
          ),
          'seat conflict',
        )
        reservations.push(scene)
      }
    }
  }
  const businesses = [...venues, ...shops]
  function locate(x, z) {
    const shop = shops.find(
      (s) => Math.abs(z - s.z) < 4.5 && x > s.x - 7 && x < s.x + 4,
    )
    if (shop)
      return {
        venue: shop,
        inside: x <= shop.x,
        counter:
          x <= shop.x - 2.4 &&
          x > shop.counter.x - 0.1 &&
          Math.abs(z - shop.z) < 2.25,
        board: null,
      }

    const venue = venues.find((v) => {
      const [u, t] = roomPoint(v, x, z)
      return (
        Math.abs(t - (u < 0 ? (v.court?.offset ?? 0) : 0)) <
          ((u < 0 && v.court?.width) || shell.width) / 2 &&
        u > -(v.court?.depth ?? 8) &&
        u < shell.depth
      )
    })
    if (!venue) return null
    const [u, t] = roomPoint(venue, x, z)
    const inside = u >= 0
    const counter =
      inside &&
      u >= shell.counterX - shell.facadeX - 4.4 &&
      u < shell.counterX - shell.facadeX + 0.2 &&
      Math.abs(t) < 3.7
    const board =
      inside && Math.abs(Math.abs(z - venue.z) - 4.2) < 1.26
        ? venue.room.boards?.findIndex(
            (b) => Math.abs(x - venue.offset - b) < 0.75,
          )
        : -1
    return {
      venue,
      inside,
      counter,
      board: board >= 0 ? venue.choices[board] : null,
    }
  }
  if (spec.approach) {
    const { from, hour, title, stop } = spec.approach
    check(
      Number.isFinite(from) &&
        from >= 0 &&
        from <= length &&
        Math.abs(from - station) > 100 &&
        hour >= 0 &&
        hour < 24 &&
        Number.isFinite(hour) &&
        label(title) &&
        ids.has(stop),
      'scenic approach',
    )
  }
  const street = streetscape(
    spec,
    venues.filter((v) => !v.parking),
    data,
    touchesRoad,
  )
  for (const v of venues)
    if (v.menu) {
      for (const seat of v.seats)
        seat.table ??= {
          uid: v.uid,
          x: seat.x - Math.sin(seat.angle),
          z: seat.z - Math.cos(seat.angle),
          y: 0.876,
        }
      for (const patio of street?.patios || [])
        if (patio.uid === v.uid)
          for (const seat of patio.seats)
            seat.table = {
              uid: v.uid,
              x: patio.x,
              z: patio.z,
              y: patio.y + 0.804,
            }
    }
  function chair(x, z) {
    for (const table of street?.patios || [])
      for (const seat of table.seats) {
        if (x < table.x + 0.68 && Math.hypot(x - seat.x, z - seat.z) < 1.06)
          return { ...seat }
      }
    for (const v of venues)
      for (const seat of v.seats) {
        if (seat.lounge) {
          if (Math.abs(x - seat.x) < 2.3 && Math.abs(z - seat.z) < 1.16)
            return { ...seat, x }
        } else if (Math.hypot(x - seat.x, z - seat.z) < 1.34) return { ...seat }
      }
    return null
  }
  function lane(sign, z) {
    let j = 1
    while (j < center.length - 1 && center[j][0] < z) j++
    const [a, x] = center[j - 1],
      [b, y] = center[j]
    return (
      x +
      (y - x) * Math.min(1, Math.max(0, (z - a) / (b - a))) +
      spec.lanes[sign > 0 ? 0 : 1]
    )
  }
  // Street runs repeat the terraced frontage kit along a mapped street
  // without a venue. `facing` 1 looks toward -X like a lot, -1 toward +X.
  // Without a grade the run is fitted between its end levels on the relief.
  const runs = []
  if (spec.streetRuns != null) {
    check(Array.isArray(spec.streetRuns) && spec.relief, 'street runs')
    const rect = (x, facing, a, b, depth) => ({
      x: x + facing * (depth / 2 - 0.49),
      z: (a + b) / 2,
      w: depth / 2,
      // Abutting fronts share a party wall. Ignore rounding at the joint.
      d: (b - a) / 2 - 0.02,
    })
    for (const run of spec.streetRuns) {
      const { front, facing = 1, grade, axis, curb, span, fronts, trees, bays } = run
      check(id(run.id) && !runs.some((r) => r.id === run.id), 'street run id ' + run.id)
      const fail = 'street run ' + run.id
      check(
        pair(front) &&
          front.every((v, i) => v > data.extent[i] + 24 && v < data.extent[i + 2] - 24) &&
          (facing === 1 || facing === -1) &&
          (grade == null || (Number.isFinite(grade) && Math.abs(grade) <= 0.15)) &&
          Number.isFinite(axis) && axis > curb + 3 && axis < 14 &&
          Number.isFinite(curb) && curb >= 2.6 && curb <= 5 &&
          Number.isFinite(span) && span >= 12 && span <= 32,
        fail + ' frame',
      )
      check(
        [trees, bays].every(
          (list) =>
            Array.isArray(list) &&
            list.every((d) => Number.isFinite(d) && Math.abs(d) <= span),
        ) &&
          bays.every((d, i) => Math.abs(d) <= span - 2.7 && (!i || d - bays[i - 1] >= 5.6)) &&
          trees.every((d) => bays.every((b) => Math.abs(d - b) > 2.9)),
        fail + ' kerb furniture',
      )
      check(
        Array.isArray(fronts) &&
          fronts.length > 0 &&
          fronts.every(
            (f, i) =>
              Array.isArray(f) &&
              ['apartments', 'gallery'].includes(f[0]) &&
              Number.isFinite(f[1]) && Number.isFinite(f[2]) &&
              f[2] - f[1] >= 4 && f[1] >= -span - 8 && f[2] <= span + 8 &&
              (!i || f[1] >= fronts[i - 1][2]) &&
              Number.isInteger(f[3]) && f[3] >= 2 && f[3] <= 8 &&
              /^[0-9a-f]{6}$/i.test(f[4]),
          ),
        fail + ' fronts',
      )
      const [x, z] = front
      const boxes = fronts.map((f) =>
        rect(x, facing, z + f[1], z + f[2], f[0] === 'apartments' ? 12 : 0.46),
      )
      check(
        boxes.every(
          (box) =>
            !businesses.some((v) => overlaps(v.footprint, box)) &&
            !runs.some((r) => r.boxes.some((b) => overlaps(b, box))) &&
            !venues.some((v) => v.terrace && v.terrace.fronts.some((f) =>
              overlaps(rect(v.x, 1, v.z + f[1], v.z + f[2], 12), box))) &&
            !data.roads.some((line) => touchesRoad(box, line)),
        ),
        fail + ' overlaps a lot, another run or a mapped road',
      )
      check(
        !includes({ x: x - facing * axis, z, w: axis, d: span }, ...spec.spawn, 0),
        fail + ' blocked spawn',
      )
      runs.push({
        id: run.id,
        run: true,
        x,
        z,
        facing,
        boxes,
        seed: [...run.id].reduce(
          (n, c) => Math.imul(n ^ c.charCodeAt(0), 16777619) >>> 0,
          spec.seed,
        ),
        parking: [x - facing * (curb + 1.35), z, 0],
        terrace: { grade, axis, curb, span, fronts, trees, bays },
      })
    }
  }
  const relief = spec.relief
    ? districtGrade(spec.relief, businesses, data.roads, runs)
    : null
  // Facing or abutting runs share one street surface. Reject a seam.
  if (relief)
    for (const [i, a] of relief.streets.entries()) {
      const owner = runs.find((r) => r.id === a.id)
      if (owner) owner.terrace.grade = a.grade
      for (const b of relief.streets.slice(0, i)) {
        if (Math.abs(a.axisX - b.axisX) > 1.5) continue
        const lo = Math.max(a.z - a.span, b.z - b.span),
          hi = Math.min(a.z + a.span, b.z + b.span)
        if (hi < lo) continue
        check(
          [lo, hi].every(
            (t) =>
              Math.abs(a.base + a.grade * (t - a.z) - b.base - b.grade * (t - b.z)) < 0.02,
          ),
          'street runs ' + a.id + ' and ' + b.id + ' disagree on the street level',
        )
      }
    }
  return {
    ...spec,
    court: spec.excursion ? chargeCourt(spec.excursion, station, length) : null,
    grade: relief || bluffProfile(spec.bluff, data),
    terraces: [...venues.filter((v) => v.terrace), ...runs],
    street,
    style,
    station,
    venues,
    shops,
    businesses,
    mall,
    lane,
    chair,
    locate,
    shell,
    region,
    excludes: (l, u, top, bottom) =>
      (mall &&
        mall.front[0] + 4 > l &&
        mall.front[0] - 8 < u &&
        mall.front[1] + 14 > top &&
        mall.front[1] - 14 < bottom) ||
      venues.some(
        ({ footprint: a }) =>
          a.x + a.w + 1 > l &&
          a.x - a.w - 2 < u &&
          a.z + a.d + 1 > top &&
          a.z - a.d - 1 < bottom,
      ),
    blocksCar: (x, z, r) =>
      businesses.some((v) => includes(v.footprint, x, z, r)),
  }
}
