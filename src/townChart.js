import { cliffChart } from './cliffChart.js'
// Both maps use world-space metres. Keep this selection independent of
// renderer streaming so the travel map can pan to a distant town.
import { edges } from './blockGraph.js'
import { waterfronts } from './waterfronts.js'
import { strandLayout } from './strandWalk.js'
import { worldAt, localAt } from './boarding.js'
import { wharfSections } from './builder/wharf.js'
import { coffeeStops } from './coffeeStops.js'
import { along } from './drivePath.js'
import { townNodes } from './townNetwork.js'
export { onBranch, streetGuide } from './blockCues.js'
import { townLots, replacedBuilding } from './townBlocks.js'

const cellSize = 256
function grid(items, extent) {
  const cells = new Map()
  let edge = 0
  for (const item of items) {
    const key =
      Math.floor(item.x / cellSize) + ':' + Math.floor(item.z / cellSize)
    if (!cells.has(key)) cells.set(key, [])
    cells.get(key).push(item)
    edge = Math.max(edge, extent(item))
  }
  return (x, z, r) => {
    const out = []
    const l = Math.floor((x - r - edge) / cellSize),
      b = Math.floor((z - r - edge) / cellSize)
    const h = Math.floor((x + r + edge) / cellSize),
      t = Math.floor((z + r + edge) / cellSize)
    const include = (p) => {
      if ((x - p.x) ** 2 + (z - p.z) ** 2 <= (r + extent(p)) ** 2) out.push(p)
    }
    if ((h - l + 1) * (t - b + 1) > cells.size) {
      for (const p of items) include(p)
    } else {
      for (let i = l; i <= h; i++)
        for (let j = b; j <= t; j++) {
          const block = cells.get(i + ':' + j)
          if (block) for (const p of block) include(p)
        }
    }
    return out
  }
}
export function townIndex(nodes, lots, links = []) {
  const junctions = grid(nodes, (n) => Math.max(...n.arms.map((a) => a.length)))
  const parcels = grid(lots, (p) => p.extent)
  // Include streets crossing the viewport even if both ends are offscreen.
  const roads = grid(
    links.map((edge) => ({
      x: (edge.from.x + edge.to.x) / 2,
      z: (edge.from.z + edge.to.z) / 2,
      edge,
    })),
    (r) => (r.edge.length + r.edge.width) / 2,
  )
  return ({ x, z, reach, scale }) => ({
    nodes: scale < 0.065 ? [] : junctions(x, z, reach),
    edges: scale < 0.065 ? [] : roads(x, z, reach).map((r) => r.edge),
    lots: scale < 0.32 ? [] : parcels(x, z, reach),
  })
}
export const blocksInView = townIndex(townNodes, townLots, edges)
const mapped = new WeakMap()
export function chartBuildings(rows) {
  let visible = mapped.get(rows)
  if (!visible) {
    visible = rows.filter(
      ([x, z, w, d, yaw, , s]) => !replacedBuilding(x, z, w, d, yaw, s),
    )
    mapped.set(rows, visible)
  }
  return visible
}
// A cup points to the actual threshold, including when the through route
// or player arrow would otherwise cover it. Keep icon and name upright in
// logical pixels while preserving the canvas's display density.
function coffeePins(c, view, labels) {
  const { x, z, angle, scale, cx, cy, day, w, h } = view
  if (scale < 0.12) return
  const co = Math.cos(angle),
    si = Math.sin(angle)
  for (const stop of coffeeStops) {
    const dx = stop.x - x,
      dz = stop.z - z
    const u = (co * dx - si * dz) * scale,
      v = (si * dx + co * dz) * scale
    if (cx + u < 13 || cx + u > w - 13 || cy + v < 16 || cy + v > h - 16)
      continue
    const road = along(stop.s)
    const ex = stop.x - road.x,
      ez = stop.z - road.z
    const length = Math.max(0.01, Math.hypot(ex, ez))
    const nx = (co * ex - si * ez) / length,
      ny = (si * ex + co * ez) / length
    // Slide the pin outwards along the road normal until it clears the
    // route stroke and the player disc, even on the far side of the café.
    const roadGap = Math.max(0, 24 - length * scale)
    const alongNormal = u * nx + v * ny,
      across = u * ny - v * nx
    const clear = Math.sqrt(Math.max(0, 40 ** 2 - across ** 2))
    const shift =
      Math.abs(alongNormal + roadGap) < clear ? clear - alongNormal : roadGap
    const px = Math.max(14, Math.min(w - 14, cx + u + nx * shift))
    const py = Math.max(16, Math.min(h - 16, cy + v + ny * shift))
    const accent = '#' + stop.accent.toString(16).padStart(6, '0')
    c.save()
    c.transform(co / scale, -si / scale, si / scale, co / scale, stop.x, stop.z)
    const a = px - cx - u,
      b = py - cy - v
    c.lineJoin = 'round'
    if (Math.hypot(a, b) > 11) {
      c.beginPath()
      c.moveTo(0, 0)
      c.lineTo(a, b)
      c.lineWidth = 2
      c.strokeStyle = day ? accent : '#fff'
      c.stroke()
    }
    c.translate(a, b)
    labels.push([px - cx, py - cy])
    // The cup, handle, saucer and steam are vector paths, independent of
    // whether a platform replaces a coffee glyph with a coloured emoji.
    c.beginPath()
    c.arc(0, 0, 10.5, 0, Math.PI * 2)
    c.strokeStyle = '#fff'
    c.lineWidth = 3
    c.stroke()
    c.save()
    c.clip()
    c.fillStyle = accent
    c.fillRect(-11, -11, 22, 22)
    c.restore()
    c.beginPath()
    c.moveTo(-5, -2)
    c.lineTo(3, -2)
    c.lineTo(3, 0)
    c.bezierCurveTo(3, 5, -5, 5, -5, 0)
    c.closePath()
    c.moveTo(3, -2)
    c.bezierCurveTo(7, -2, 7, 2, 3, 2)
    c.moveTo(-5, 5.5)
    c.lineTo(3, 5.5)
    for (const t of [-2.5, 0.5]) {
      c.moveTo(t, -4)
      c.bezierCurveTo(t + 1, -5, t - 1, -5.5, t, -6.5)
    }
    c.lineWidth = 1.45
    c.stroke()
    // Prefer the side away from the highway. If the edge clips the name,
    // try the remaining sides before falling back to the icon alone.
    const candidates = [
      [45, 0],
      [-45, 0],
      [0, -22],
      [0, 22],
    ]
    candidates.sort(
      ([i, j], [k, l]) => (nx * (k - i)) / 45 + (ny * (l - j)) / 22,
    )
    for (const [i, j] of candidates) {
      const tx = px + i,
        ty = py + j
      if (
        tx < 32 ||
        tx > w - 32 ||
        ty < 12 ||
        ty > h - 12 ||
        (Math.abs(tx - cx) < 53 && Math.abs(ty - cy) < 32)
      )
        continue
      c.font = '700 12px Inter, sans-serif'
      c.textAlign = 'center'
      c.textBaseline = 'middle'
      c.lineWidth = 3.5
      c.strokeStyle = day ? '#fff' : '#142538'
      c.fillStyle = day ? accent : '#fff5dd'
      c.strokeText(stop.name, i, j, 56)
      c.fillText(stop.name, i, j, 56)
      labels.push([tx - cx, ty - cy])
      break
    }
    c.restore()
  }
}

// Cache the same paths, footprints and thresholds used in the simulation.
// In particular, never resample the moving rides or search a path per redraw.
function grounds(site) {
  const { park, boardwalk } = site
  if (!park) return
  const { config, frame } = park
  const project = ([x, , z]) => worldAt(frame, x, z)
  function trace(line, count) {
    return Array.from({ length: count }, (_, i) =>
      project(line.sample((i * line.length) / count).p),
    )
  }
  const arcades = config.arcades.map(([x, z, w, d, , name]) => ({
    name,
    point: worldAt(frame, x, z),
    bounds: [x - w / 2, z - d / 2, x + w / 2, z + d / 2],
  }))
  const { x, z, radius, name } = config.rotunda
  const path = site.parkPath
  const fork = site.walk.reduce((prev, p) =>
    squared(p, path[0]) < squared(prev, path[0]) ? p : prev,
  )
  return {
    arcades,
    rotunda: { ...worldAt(frame, x, z), radius, name },
    approach: [fork, ...path],
    tracks: [trace(park.line, 245), trace(park.lift, 116)],
    boardwalk,
  }
}
const squared = (a, b) => (a.x - b.x) ** 2 + (a.z - b.z) ** 2
function coast(site) {
  const beach = strandLayout(site)
  if (!beach) return
  const shore = [],
    land = []
  for (let t = 0; t <= 72; t++) {
    const u = beach.left + ((beach.right - beach.left) * t) / 72
    const p = beach.point(u, beach.shore(u))
    const [x, v] = localAt(site.street, p)
    // Clip the sand fill to the plaza side of the beach, even at an angle.
    shore.push(p)
    land.push(site.point(x, Math.min(v, site.plaza[3])))
  }
  const ramps = beach.gates.map((g) => ({
    start: site.point(g.x, g.z),
    end: g.toe,
    width: g.width,
    mid: site.point(g.x, g.z + g.depth / 2),
  }))
  return { shore, land: land.reverse(), ramps }
}
function connector(site, point, paths) {
  // A short branch should never lead people through a planting bed or a wall.
  let target,
    dist = Infinity
  for (const path of paths)
    for (let i = 1; i < path.length; i++) {
      const a = path[i - 1],
        b = path[i],
        dx = b.x - a.x,
        dz = b.z - a.z
      const k = Math.max(
        0,
        Math.min(
          1,
          ((point.x - a.x) * dx + (point.z - a.z) * dz) /
            Math.max(0.001, dx * dx + dz * dz),
        ),
      )
      const hit = { x: a.x + k * dx, z: a.z + k * dz }
      const d = squared(hit, point)
      if (d < dist) {
        dist = d
        target = hit
      }
    }
  const n = Math.ceil(Math.sqrt(dist) / 0.31)
  if (!target || n > 190) return
  for (let j = 1; j < n; j++)
    if (
      !site
        .at({
          x: point.x + ((target.x - point.x) * j) / n,
          z: point.z + ((target.z - point.z) * j) / n,
        })
        ?.pass(0.34)
    )
      return
  return [point, target]
}
const piers = grid(
  waterfronts.map((site) => {
    const { walk, deck, spec } = site
    const sections = wharfSections(spec)
    const edge = (sign) =>
      sections.map(({ width, z }) => site.pier(sign * width * 0.5, z))
    const outline = [...edge(1), ...edge(-1).reverse()]
    const park = grounds(site),
      sand = coast(site)
    const walks = park ? [walk, park.approach] : [walk]
    const gates = [
      ...site.shops,
      ...(site.park?.rides ?? []),
      ...(sand?.ramps ?? []).map((r) => r.start),
    ]
    const branches = gates.map((g) => connector(site, g, walks)).filter(Boolean)
    const centre = worldAt(deck, 0, spec.length / 2)
    const corners = []
    for (const x of [site.plaza[0], site.plaza[2]])
      for (const z of [site.plaza[1], site.plaza[3]])
        corners.push(site.point(x, z))
    const extent = [...outline, ...walk, ...corners, ...(sand?.shore ?? [])]
    const radius = Math.sqrt(Math.max(...extent.map((p) => squared(p, centre))))
    const steps = walk.filter((p) => localAt(deck, p)[1] < 0)
    return {
      ...centre,
      site,
      outline,
      radius,
      park,
      sand,
      walks,
      steps,
      branches,
    }
  }),
  (pier) => pier.radius,
)
function wharfShape(c, { outline, site, park, sand, walks, branches }, view) {
  const { day, scale, reach } = view
  c.save()
  c.lineJoin = c.lineCap = 'round'
  function slab(frame, l, t, r, b) {
    c.beginPath()
    for (const [i, j] of [
      [l, t],
      [r, t],
      [r, b],
      [l, b],
    ]) {
      const q = worldAt(frame, i, j)
      c.lineTo(q.x, q.z)
    }
    c.closePath()
    c.fill()
  }
  function path(points) {
    c.beginPath()
    for (const p of points) c.lineTo(p.x, p.z)
  }
  if (sand) {
    path(sand.shore)
    for (const p of sand.land) c.lineTo(p.x, p.z)
    c.closePath()
    c.fillStyle = day ? '#ffe8bb' : '#665847'
    c.fill()
    path(sand.shore)
    c.lineWidth = 1.4 / scale
    c.strokeStyle = day ? '#fff8dc' : '#6b98a6'
    c.stroke()
  }
  const [left, start, right, end] = site.plaza
  const [half, apron] = site.landing
  c.fillStyle = day ? '#f9ebd7' : '#4c4e51'
  slab(site.street, left, start, right, end)
  slab(site.street, -site.alley / 2, 2, site.alley / 2, start)
  slab(site.deck, -half, -apron, half, 0)
  if (site.link) {
    path(site.link.points)
    c.strokeStyle = c.fillStyle
    c.lineWidth = site.link.half * 2
    c.stroke()
  }
  if (
    park &&
    squared(view, park.boardwalk) <
      (reach + 0.5 * Math.hypot(park.boardwalk.width, park.boardwalk.depth)) **
        2
  ) {
    const { boardwalk, arcades, rotunda, tracks } = park
    const { width, depth } = boardwalk
    c.fillStyle = day ? '#f7cab0' : '#5a4655'
    slab(boardwalk, -width / 2, -depth / 2, width / 2, depth / 2)
    c.fillStyle = day ? '#d58970' : '#a16861'
    for (const a of arcades) slab(boardwalk, ...a.bounds)
    c.beginPath()
    c.arc(rotunda.x, rotunda.z, rotunda.radius, 0, Math.PI * 2)
    c.fill()
    for (const [i, line] of tracks.entries()) {
      path(line)
      c.closePath()
      c.strokeStyle = i
        ? day
          ? '#307582'
          : '#8fd1df'
        : day
          ? '#b84530'
          : '#f99a7a'
      c.lineWidth = Math.max(1.15 / scale, i ? 0.91 : 1.42)
      c.stroke()
    }
  }
  for (const shop of site.shops) {
    const { width, depth, opening } = shop.room
    c.fillStyle = shop.accent
    slab(shop, -width / 2, -depth, width / 2, 0)
    if (scale > 0.68) {
      c.fillStyle = day ? '#fff9f0' : '#ffc882'
      slab(shop, -opening / 2, -1.46, opening / 2, 0.45)
    }
  }
  if (scale > 0.32) {
    c.fillStyle = day ? '#a1bf93' : '#315848'
    for (const g of site.gardens)
      slab(g, -g.width / 2, -g.length / 2, g.width / 2, g.length / 2)
  }
  c.beginPath()
  for (const p of outline) c.lineTo(p.x, p.z)
  c.closePath()
  c.strokeStyle = day ? '#876444' : '#c7a77a'
  c.lineWidth = 2.5 / scale
  c.stroke()
  c.fillStyle = day ? '#f6e3be' : '#6d5945'
  c.fill()
  if (scale > 0.65)
    for (const v of site.vendors) {
      c.fillStyle = v.accent
      slab(v, -3.32, -1.4, 3.32, 1.4)
    }
  // Foot travel is dotted teal. Draw the full trace underneath the
  // active blue driving line so both remain continuous at the curb.
  function dotted(points) {
    path(points)
    c.lineWidth = (scale < 0.32 ? 3 : 5) / scale
    c.strokeStyle = day ? '#fff' : '#133549'
    c.stroke()
    c.lineWidth = (scale < 0.32 ? 1.55 : 2.75) / scale
    c.strokeStyle = day ? '#087260' : '#6cf9d2'
    c.setLineDash([0.55 / scale, 6 / scale])
    c.stroke()
    c.setLineDash([])
  }
  for (const line of walks) dotted(line)
  if (scale >= 0.35) for (const branch of branches) dotted(branch)
  for (const ramp of sand?.ramps ?? []) {
    path([ramp.start, ramp.end])
    c.strokeStyle = day ? '#b28852' : '#c9a565'
    c.lineWidth = Math.max(3 / scale, ramp.width)
    c.stroke()
    c.strokeStyle = day ? '#fff5d1' : '#644429'
    c.lineWidth = Math.max(1 / scale, ramp.width * 0.67)
    c.stroke()
  }
  c.restore()
}

function wharfLabels(c, { site, park, sand, steps }, view, labels) {
  const { x, z, cx, cy, w, h, angle, scale, day } = view
  if (scale < 0.12) return
  const co = Math.cos(angle),
    si = Math.sin(angle)
  const screen = (p) => [
    (co * (p.x - x) - si * (p.z - z)) * scale,
    (si * (p.x - x) + co * (p.z - z)) * scale,
  ]
  const inside = (u, v, half) =>
    u + cx > half + 6 && u + cx < w - half - 6 && v + cy > 16 && v + cy < h - 24
  const clear = (u, v, half) =>
    inside(u, v, half) &&
    (Math.abs(u) > half + 32 || Math.abs(v) > 36) &&
    !labels.some(
      ([a, b]) => Math.abs(a - u) < half + 33 && Math.abs(b - v) < 25,
    )
  c.save()
  c.transform(co / scale, -si / scale, si / scale, co / scale, x, z)
  c.textAlign = 'center'
  c.textBaseline = 'middle'
  c.lineJoin = 'round'
  function label(name, [u, v], main, anchor) {
    if (!inside(u, v, 0)) return
    const half = main ? Math.min(74, 4 * name.length) : 34
    const a = Math.max(half + 8 - cx, Math.min(w - half - 8 - cx, u))
    for (const [du, dv] of [
      [0, -39],
      [0, 39],
      [-half - 41, 0],
      [half + 41, 0],
      [0, -67],
      [0, 67],
    ]) {
      const tx = a + du,
        ty = v + dv
      if (!clear(tx, ty, half)) continue
      if (anchor) {
        c.beginPath()
        c.moveTo(u, v)
        c.lineTo(tx - Math.sign(du) * (du ? half : 0), ty - Math.sign(dv) * 7)
        c.strokeStyle = day ? anchor : '#c0f6e4'
        c.lineWidth = 1.1
        c.stroke()
        c.beginPath()
        c.arc(u, v, 3.7, 0, 2 * Math.PI)
        c.fillStyle = anchor
        c.fill()
        c.lineWidth = 1.5
        c.strokeStyle = '#fff'
        c.stroke()
      }
      c.font = main
        ? '700 12px Inter, sans-serif'
        : '600 11px Inter, sans-serif'
      c.lineWidth = 3.6
      c.strokeStyle = day ? '#fff' : '#102537'
      c.fillStyle = main
        ? day
          ? '#734b28'
          : '#ffe6ad'
        : day
          ? '#076354'
          : '#91ffe8'
      c.strokeText(name, tx, ty, half * 2)
      c.fillText(name, tx, ty, half * 2)
      labels.push([tx, ty, name])
      return
    }
  }
  // Attach the name to the stretch in view even with both ends clipped.
  const d = Math.max(0, Math.min(site.spec.length, localAt(site.deck, view)[1]))
  label(site.name, screen(site.pier(0, d)), true)
  if (scale >= 0.7) {
    const [u, v] = screen(site.letters)
    if (clear(u, v, 10)) {
      c.beginPath()
      c.arc(u, v, 9, 0, Math.PI * 2)
      c.fillStyle = day ? '#18665f' : '#256763'
      c.fill()
      c.lineWidth = 1.6
      c.strokeStyle = '#fff'
      c.stroke()
      c.beginPath()
      c.rect(u - 5, v - 3, 10, 6.8)
      c.moveTo(u - 2, v - 4.7)
      c.lineTo(u + 2, v - 4.7)
      c.moveTo(u + 2, v + 0.3)
      c.arc(u, v + 0.3, 2, 0, Math.PI * 2)
      c.lineWidth = 1.1
      c.stroke()
      labels.push([u, v])
    }
    let nearest,
      dist = Infinity
    for (const q of steps) {
      const [u, v] = screen(q)
      const d = u * u + v * v
      if (d < dist && inside(u, v, 0)) {
        dist = d
        nearest = [u, v]
      }
    }
    if (nearest) label('Footpath', nearest, false)
  }
  if (park && scale >= 0.14) {
    label(site.park.config.marquee, screen(park.boardwalk), true)
    for (const q of site.park.rides) label(q.name, screen(q), true, '#bb4738')
    if (scale > 1.45) {
      label(park.rotunda.name, screen(park.rotunda), false)
      for (const a of park.arcades) label(a.name, screen(a.point), false)
    }
  }
  if (scale > 0.48) {
    for (const q of sand?.ramps ?? [])
      label('Beach ramp', screen(q.mid), false, '#926737')
    // Label the storefront at the player's feet first on a narrow map.
    for (const q of [...site.shops].sort(
      (a, b) => squared(a, view) - squared(b, view),
    ))
      label(q.name, screen(q), false, q.accent)
    if (scale > 1.5)
      for (const v of site.vendors) label(v.name, screen(v), false, v.accent)
  }
  c.restore()
}
// The caller sets the normal X,Z canvas transform and restores the through
// route over the top. Street names stay legible from either approach.
export function paintTown(c, view, active) {
  cliffChart(c, view)
  const { nodes, lots, edges } = blocksInView(view)
  const visiblePiers =
    view.scale < 0.065 ? [] : piers(view.x, view.z, view.reach)
  if (!nodes.length && !lots.length && !edges.length && !visiblePiers.length)
    return
  const { day, scale, x, z, cx, cy, w, h, angle } = view
  c.save()
  c.fillStyle = day ? '#cfd7d6' : '#364957'
  for (const b of lots) {
    c.beginPath()
    for (const [dx, dz] of b.ring) c.lineTo(b.x + dx, b.z + dz)
    c.closePath()
    c.fill()
  }
  c.lineCap = 'round'
  const roads = []
  for (const n of nodes) for (const a of n.arms) roads.push([n, a])
  for (const a of edges) roads.push([a.from, a])
  // Join fills over all outlines to keep junctions continuous.
  function streets(outline) {
    c.strokeStyle = outline
      ? day
        ? '#c1cccf'
        : '#2e4354'
      : day
        ? '#fff'
        : '#556c7d'
    for (const [n, a] of roads) {
      c.beginPath()
      c.moveTo(n.x, n.z)
      c.lineTo(n.x + a.length * a.dx, n.z + a.length * a.dz)
      c.lineWidth =
        Math.max(1.45 / scale, a.width * 0.85) + (outline ? 1.6 / scale : 0)
      c.stroke()
    }
  }
  if (scale > 0.24) streets(true)
  streets(false)
  for (const pier of visiblePiers) wharfShape(c, pier, view)
  if (active?.line) {
    c.beginPath()
    for (let i = 0; i < active.line.length; i += 2)
      c.lineTo(active.line[i], active.line[i + 1])
    c.lineJoin = 'round'
    c.lineWidth = 6 / scale
    c.strokeStyle = day ? '#fff' : '#133349'
    c.stroke()
    c.setLineDash([4 / scale, 4 / scale])
    c.lineWidth = 3.5 / scale
    c.strokeStyle = day ? '#146ee0' : '#76e0fa'
    c.stroke()
    c.setLineDash([])
  }
  const labels = []
  coffeePins(c, view, labels)
  for (const pier of visiblePiers) wharfLabels(c, pier, view, labels)
  for (const [n, a] of roads) {
    if (!a.name || a.length * scale < 58) continue
    const d = a.length * 0.59
    const dx = n.x + a.dx * d - x,
      dz = n.z + a.dz * d - z
    const u = (dx * Math.cos(angle) - dz * Math.sin(angle)) * scale
    const v = (dx * Math.sin(angle) + dz * Math.cos(angle)) * scale
    if (
      Math.abs(u + cx - w / 2) > w / 2 - 39 ||
      v + cy < 28 ||
      v + cy > h - 28 ||
      Math.hypot(u, v) < 44 ||
      labels.some(
        ([i, j, label]) =>
          label === a.name || (Math.abs(i - u) < 95 && Math.abs(j - v) < 36),
      )
    )
      continue
    labels.push([u, v, a.name])
    const name = a.name
      .replace(/ Street$/, ' St')
      .replace(/ Avenue$/, ' Ave')
      .replace(/ Boulevard$/, ' Blvd')
    // The follow map has already applied its yaw. Orient text along
    // the local road, using the screen direction only for the flip.
    const bearing = Math.atan2(a.dz, a.dx)
    const heading = bearing + angle
    c.save()
    c.translate(x + dx, z + dz)
    c.rotate(Math.cos(heading) < 0 ? bearing + Math.PI : bearing)
    c.scale(1 / scale, 1 / scale)
    c.lineWidth = 3
    c.font = '600 11px Inter, sans-serif'
    c.textAlign = 'center'
    c.textBaseline = 'middle'
    c.strokeStyle = day ? '#fff' : '#243346'
    c.fillStyle = day ? '#465968' : '#dee8f1'
    const max = Math.min(102, a.length * scale * 0.76)
    const y = active?.line ? -10 : 0
    c.strokeText(name, 0, y, max)
    c.fillText(name, 0, y, max)
    c.restore()
  }
  c.restore()
}
