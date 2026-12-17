import link from './builder/cliffLink.json' with { type: 'json' }
import houses from './builder/cliffHouses.json' with { type: 'json' }
import { coastalRoutes } from './cliffAccess.js'
export function cliffChart(c, view) {
  for (const site of coastalRoutes) paint(c, site, view)
}
function paint(c, site, { x, z, angle, scale, reach, day }) {
  x -= site.anchor.x
  z -= site.anchor.z
  if (scale < 0.038 || !site.inside(x, z, reach + 300)) return
  c.save()
  c.translate(site.anchor.x, site.anchor.z)
  function path(pts, color, width = 0) {
    c.beginPath()
    for (const [a, b] of pts) c.lineTo(a, b)
    if (width) {
      c.lineWidth = width
      c.strokeStyle = color
      c.stroke()
    } else {
      c.fillStyle = color
      c.fill()
    }
  }
  const coast = site.coast
  c.lineCap = c.lineJoin = 'round'
  path(
    [
      ...coast,
      ...(site.closure ?? [
        [-2560, 80],
        [970, 80],
      ]),
    ],
    day ? '#e7ece8' : '#182433',
  )
  path(
    [
      ...coast,
      ...(site.closure
        ? [
            [-4400, coast.at(-1)[1]],
            [-4400, -9900],
            [4900, -9900],
            [4900, coast[0][1]],
          ]
        : [
            [-2540, 3200],
            [1150, 3200],
          ]),
    ],
    day ? '#84d4ea' : '#0d4768',
  )
  path(coast, day ? '#f9e3ae' : '#598692', Math.max(3, 2 / scale))
  if (scale > 0.22) {
    for (const h of (site.houses ?? houses).lots) {
      if (Math.abs(h.x - x) > reach + 50 || Math.abs(h.z - z) > reach + 50)
        continue
      path(
        h.ring.map(([u, v]) => [h.x + u, h.z + v]),
        day ? '#ced7d6' : '#344657',
      )
    }
    for (const q of site.cuts)
      path(
        [
          [q.x, q.z],
          [q.x - 73 * Math.sin(q.angle), q.z - 73 * Math.cos(q.angle)],
        ],
        day ? '#fff' : '#50667b',
        6.8,
      )
  }
  for (const line of site.link ? [site.road, link.road] : [site.road]) {
    const width = Math.max(3 / scale, 9)
    path(line, day ? '#c0cece' : '#273c4d', width + 1.5 / scale)
    path(line, day ? '#fff' : '#50667b', width)
  }
  for (const q of site.stops) {
    const { x: a, z: b } = site.local(q)
    if (Math.abs(a - x) > reach + 40 || Math.abs(b - z) > reach + 40) continue
    if (q.via && scale > 0.24)
      path(
        [...q.via, [a, b]],
        day ? '#fafaf4' : '#607784',
        Math.max(1.85, 2 / scale),
      )
    c.save()
    c.translate(a, b)
    c.rotate(-angle)
    c.scale(1 / scale, 1 / scale)
    c.beginPath()
    c.arc(0, 0, 4.6, 0, Math.PI * 2)
    c.fillStyle = '#058778'
    c.fill()
    c.lineWidth = 1.6
    c.strokeStyle = '#fff'
    c.stroke()
    if (scale > 0.38 || q.id === 'light' || q.id === 'arch') {
      c.font = 'bold 12px Inter, sans-serif'
      c.textAlign = 'center'
      c.strokeStyle = day ? '#fff' : '#152b40'
      c.lineWidth = 3.4
      c.strokeText(q.name, 0, -11)
      c.fillStyle = day ? '#295157' : '#ceffec'
      c.fillText(q.name, 0, -11)
    }
    c.restore()
  }
  c.restore()
}
