import stream from './assets/reserves.bin?inline&url'
import { unpack } from './meshkit'
import { parks, gridAt, readGrid } from './reserves'
let raster
// Positive seaward, encoded at 0.5 m per byte for the surf shader.
export function shoreBytes(r) {
  raster ??= new Int16Array(unpack(stream).buffer)
  const grid = new Uint8Array(r.nx * r.nz)
  for (let i = 0; i < grid.length; i++) {
    const shore = raster[r.offset + i * 3 + 1]
    grid[i] = 128 + Math.max(-127, Math.min(127, Math.round(-shore / 2)))
  }
  return grid
}
export function reserveAt(x, z) {
  for (const r of parks) if (gridAt(r, x, z)) return r
}
export function terrainSample(x, z) {
  const r = reserveAt(x, z)
  if (!r) return
  raster ??= new Int16Array(unpack(stream).buffer)
  const g = gridAt(r, x, z)
  return {
    r,
    edge: g.edge,
    y: readGrid(raster, g, 0) * 0.1,
    shore: readGrid(raster, g, 1) * 0.25,
    path: readGrid(raster, g, 2) * 0.1,
    weight: Math.min(1, g.edge / 128),
  }
}
export function localShore(p, road) {
  const q = terrainSample(p.x, p.z)
  if (!q || q.weight < 0.99 || q.shore > 220) return road
  const x = terrainSample(p.x + 3, p.z).shore - q.shore,
    z = terrainSample(p.x, p.z + 3).shore - q.shore
  return {
    ...road,
    x: p.x,
    z: p.z,
    angle: Math.atan2(-z, x),
    coast: q.shore + 10,
    beach: q.shore,
  }
}

// Use the signed coastline for the phone too. Cache only the active map
// and keep the path vector-based when zooming in.
let chart
export function parkChart(c, r, day, scale, angle) {
  if (chart?.r !== r || chart.day !== day) {
    raster ??= new Int16Array(unpack(stream).buffer)
    const tile = document.createElement('canvas')
    tile.width = r.nx
    tile.height = r.nz
    const ctx = tile.getContext('2d')
    const image = ctx.createImageData(r.nx, r.nz)
    for (let j = 0; j < r.nz; j++)
      for (let i = 0; i < r.nx; i++) {
        const n = i + j * r.nx,
          k = r.offset + 3 * n
        const distance = raster[k + 1] * 0.25
        const color =
          distance < 0
            ? day
              ? [129, 213, 238]
              : [17, 65, 93]
            : distance < 16
              ? day
                ? [254, 234, 194]
                : [105, 96, 77]
              : day
                ? [207, 228, 201]
                : [31, 57, 55]
        const relief = Math.min(
          10,
          Math.max(-12, (raster[k] - raster[k - 3] || 0) * 0.35),
        )
        for (let h = 0; h < 3; h++) image.data[n * 4 + h] = color[h] + relief
        image.data[n * 4 + 3] = Math.min(
          255,
          Math.min(i, j, r.nx - 1 - i, r.nz - 1 - j) * 16,
        )
      }
    ctx.putImageData(image, 0, 0)
    chart = { r, day, tile }
  }
  c.drawImage(
    chart.tile,
    r.lo[0] - r.step * 0.5,
    r.lo[1] - r.step * 0.5,
    r.step * r.nx,
    r.step * r.nz,
  )
  c.save()
  c.beginPath()
  for (const { x, z } of r.points) c.lineTo(x, z)
  c.strokeStyle = day ? 'white' : '#15273e'
  c.lineWidth = 7 / scale
  c.stroke()
  c.strokeStyle = day ? '#087560' : '#63eaca'
  c.lineWidth = 4 / scale
  c.setLineDash([6 / scale, 6 / scale])
  c.stroke()
  c.setLineDash([])
  for (const [q, label] of [
    [r.points[0], 'P'],
    [r.points.at(-1), '⚑'],
  ]) {
    c.save()
    c.translate(q.x, q.z)
    c.rotate(-angle)
    c.scale(1 / scale, 1 / scale)
    c.beginPath()
    c.arc(0, 0, 12, 0, 7)
    c.fillStyle = label === 'P' ? '#1560b9' : '#a85629'
    c.fill()
    c.font = 'bold 15px sans-serif'
    c.textAlign = 'center'
    c.fillStyle = 'white'
    c.fillText(label, 0, 5)
    c.restore()
  }
  c.restore()
}
