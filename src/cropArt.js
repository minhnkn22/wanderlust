// One mipmapped source covers a 4 m repeat down each row. The midpoint
// of the top of a bed maps to the centre of the band in its planting plan.
// The sixth strip adds a porous fringe against the horizon for tall crops.
import * as T from 'three'
import { paint, rand, tau } from './geometry'

export function bedTexture() {
  const texture = paint(512, 1024, (ctx, W) => {
    const r = rand(561284)
    const ellipse = (x, y, w, h, a, c) => {
      ctx.fillStyle = c
      ctx.beginPath()
      ctx.ellipse(x, y, w, h, a, 0, tau)
      ctx.fill()
    }
    const gray = (g) => 'rgb(' + g + ',' + g + ',' + g + ')'
    // Each head or rosette has shaded lower leaves and pale folded tips.
    function crown(x, y, s, blade, seed) {
      const r = rand(seed)
      ellipse(x, y, s * 1.1, s * 0.85, 0, '#424242')
      for (let i = 0; i < 21; i++) {
        const a = i * 2.4 + r() * 0.16,
          b = (1 - i / 28) * s,
          w = s * (0.36 + r() * 0.24) * (1 - i * 0.016)
        const x1 = x + b * 0.62 * Math.cos(a),
          y1 = y + b * 0.55 * Math.sin(a)
        ellipse(
          x1,
          y1,
          w,
          w * blade,
          a,
          gray(Math.round(102 + r() * 64 + i * 2)),
        )
        ellipse(
          x1 + w * 0.48 * Math.cos(a),
          y1 + w * 0.48 * Math.sin(a),
          w * 0.5,
          w * blade * 0.43,
          a - 0.08,
          gray(Math.round(155 + r() * 86)),
        )
      }
    }
    for (let k = 0; k < 6; k++) {
      ctx.save()
      ctx.translate(0, 128 * k)
      ctx.beginPath()
      ctx.rect(0, 0, W, 128)
      ctx.clip()
      if (k !== 5) {
        ctx.fillStyle = k === 1 ? '#444' : '#a0a0a0'
        ctx.fillRect(0, 0, W, 128)
        for (let n = 0; n < 1300; n++) {
          const t = r()
          ellipse(
            r() * W,
            r() * 128,
            0.7 + r() * (k === 1 ? 13 : 4),
            0.6 + r() * 1.22,
            r() * 0.32,
            gray(Math.round((k === 1 ? 39 : 103) + t * 98)),
          )
        }
      }
      if (k === 0)
        for (let y = 16; y < 124; y += 16) {
          ctx.fillStyle = '#50383132'
          ctx.fillRect(0, y, W, 2)
          ctx.fillStyle = '#fff4'
          ctx.fillRect(0, y - 2, W, 1)
        }
      if (k > 0) {
        const rows = [0, 4, 3, 2, 5, 3][k],
          cols = [0, 12, 10, 7, 13, 11][k]
        for (let m = 0; m < rows; m++) {
          const offset = r(),
            span = 110 / rows
          for (let n = 0; n < cols; n++) {
            const x = ((n + offset) * W) / cols
            const y = (k === 5 ? 30 : 9) + span * (m + 0.36 + r() * 0.24)
            const size = span * (0.49 + 0.22 * r())
            // Redraw the same leaves across the repeat boundary.
            const seed = Math.floor(r() * 2147483647)
            for (const xx of [x, x < W / 2 ? x + W : x - W]) {
              if (xx < -size * 1.3 || xx > W + size * 1.3) continue
              crown(xx, y, size, k === 3 ? 0.23 : 0.56, seed)
            }
          }
        }
      }
      ctx.restore()
    }
    // Metal, wood and mulch trim can use neutral texels in the same batch.
    ctx.fillStyle = '#fafafa'
    ctx.fillRect(0, 768, W, 256)
  })
  texture.wrapS = T.RepeatWrapping
  texture.anisotropy = 4
  return texture
}
