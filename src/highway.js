import * as T from 'three'
import { paint, rand, Batch } from './geometry.js'
import { finishAt, repairAt } from './roadFinish.js'
import palette from './builder/roadFinish.json' with { type: 'json' }

// One continuous mask per 46 metres, baked once. A thin fissure and a wider
// seal coat occupy different channels, so wet highlights can follow repairs.
export function maintenance() {
  const t = paint(1024, 2048, (ctx, W, H) => {
    const r = rand(662)
    ctx.fillStyle = 'black'
    ctx.fillRect(0, 0, W, H)
    ctx.lineJoin = ctx.lineCap = 'round'
    function split(x, y, a, size, n, tar) {
      const heading = a
      ctx.beginPath()
      ctx.moveTo(x, y)
      const branches = []
      for (let i = 0; i < n; i++) {
        a += 1.24 * (r() - 0.5) - (a - heading) * 0.28
        const len = 2 + 9 * r()
        x += Math.cos(a) * len
        y += Math.sin(a) * len
        ctx.lineTo(x, y)
        if (r() < 0.062 && n > 10)
          branches.push([x, y, a + (r() > 0.5 ? 1 : -1) * 0.83])
      }
      if (tar) {
        ctx.strokeStyle = '#00b500'
        ctx.lineWidth = size * 4
        ctx.stroke()
        ctx.strokeStyle = '#68bd00'
      } else ctx.strokeStyle = '#f60000'
      ctx.lineWidth = size
      ctx.stroke()
      for (const b of branches) split(...b, size * 0.62, 4 + r() * 6, false)
    }
    for (let k = 0; k < 35; k++)
      split(
        r() * W,
        90 + r() * (H - 180),
        k % 3 ? Math.PI * 0.5 : 0,
        0.49 + r() * 0.98,
        7 + r() * 26,
        k % 6 === 0,
      )
  })
  t.colorSpace = T.NoColorSpace
  t.wrapS = t.wrapT = T.RepeatWrapping
  return t
}
// Keep millimetre-scale details stable 700 km from the origin. The local
// station wraps only at a tile boundary. All sampled frequencies are whole
// cycles over 2304 m. The resurfacing and repair descriptors never wrap.
export function chainage(geometry, start, ridge, roadbook, district, clear) {
  const count = geometry.attributes.position.count
  const coordinate = new Float32Array(count * 4)
  const finish = new Float32Array(count * 4)
  const repair = new Float32Array(count * 4)
  const samples = new Map()
  function sample(s) {
    if (!samples.has(s)) {
      const area = district(s)[2],
        express = roadbook.road(s)[1] === 'motorway'
      const width = ridge.width(s)
      const tone = finishAt(
        palette,
        s,
        area,
        express,
        !!ridge.bridge(s),
        roadbook.riparian(s),
      )
      samples.set(s, { area, express, width, tone, slim: ridge.strength(s) })
    }
    return samples.get(s)
  }
  let lot, cut
  for (let k = 0; k < count; k += 6) {
    const s = start + k
    const a = sample(s),
      b = sample(s + 6)
    const boundary = Math.floor(s / 72) * 72
    if (boundary !== lot) {
      lot = boundary
      const zone = sample(lot + 36)
      cut = repairAt(palette, lot, zone.area, zone.express, zone.width, true)
      if (cut[3] && !clear(lot + cut[1])) cut = [0, 0, 0, 0]
    }
    for (let n = 0; n < 6; n++) {
      const front = n === 1 || n === 2 || n === 4
      const { width, tone, slim } = front ? b : a
      const offset = 4 * (k + n)
      coordinate[offset] = n === 0 || n === 1 || n === 3 ? -width : width
      coordinate[offset + 1] = (start % 2304) + k + (front ? 6 : 0)
      coordinate[offset + 2] = width
      coordinate[offset + 3] = slim
      finish.set(tone, offset)
      repair.set(cut, offset)
    }
  }
  geometry.setAttribute('paveMetric', new T.BufferAttribute(coordinate, 4))
  geometry.setAttribute('paveFinish', new T.BufferAttribute(finish, 4))
  geometry.setAttribute('paveRepair', new T.BufferAttribute(repair, 4))
}
const zinc = new T.MeshStandardMaterial({
  vertexColors: true,
  metalness: 0.48,
  roughness: 0.43,
  side: T.DoubleSide,
})
export function steelwork() {
  const m = new Batch()
  function rail(a, b, angle, s) {
    // Folded W-beam, rolled edge lips, splice bolts and post blocks.
    const profile = [
      [0, 0.434],
      [0.028, 0.444],
      [0.097, 0.497],
      [0.097, 0.534],
      [0.018, 0.602],
      [0.097, 0.67],
      [0.097, 0.707],
      [0.028, 0.76],
      [0, 0.77],
    ]
    const p = (row, k) => row(-6.68 + profile[k][0], profile[k][1])
    for (let k = 0; k < profile.length - 1; k++)
      m.quad(
        p(a, k),
        p(a, k + 1),
        p(b, k + 1),
        p(b, k),
        [
          0x83827d, 0x91908d, 0xe3e0d2, 0xbbbdb8, 0x83827f, 0xe6e0d5, 0xc4c2b9,
          0xf5efdf,
        ][k],
      )
    const box = (u, y, w, h, d, col) => m.box(...a(u, y), w, h, d, col, angle)
    box(-6.814, 0.29, 0.142, 0.94, 0.155, 0x817a70)
    box(-6.713, 0.591, 0.116, 0.286, 0.162, 0x655342)
    for (const y of [0.516, 0.69]) box(-6.57, y, 0.029, 0.039, 0.043, 0x706963)
    if (s % 12 === 0) {
      box(-6.67, 0.786, 0.081, 0.146, 0.037, 0x55534f)
      box(-6.67, 0.805, 0.064, 0.09, 0.044, 0xfff1b5)
    }
  }
  return { rail, flush: (g) => m.mesh(g, zinc) }
}
