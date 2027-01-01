// A canvas that fits its box and is drawn only while a game runs.
import { h } from '../ui.js'

export function field(box, draw) {
  const canvas = h('canvas', { class: 'wl-canvas', tabindex: 0 })
  box.append(canvas)
  const pen = canvas.getContext('2d')
  const size = { w: 0, h: 0 }
  let frame = 0
  let before = 0
  let step = null

  function laid() {
    const w = box.clientWidth
    const tall = box.clientHeight
    if (!w || !tall) return
    const dense = Math.min(devicePixelRatio || 1, 2)
    if (size.w !== w || size.h !== tall || canvas.width !== Math.round(w * dense)) {
      size.w = w
      size.h = tall
      canvas.width = Math.round(w * dense)
      canvas.height = Math.round(tall * dense)
      canvas.style.width = w + 'px'
      canvas.style.height = tall + 'px'
      pen.setTransform(dense, 0, 0, dense, 0, 0)
    }
    draw(pen, size, 0)
  }
  function turn(now) {
    frame = requestAnimationFrame(turn)
    const dt = Math.min((now - before) / 1000, 0.05)
    before = now
    step(dt)
    if (frame) draw(pen, size, dt)
  }
  return {
    canvas,
    size,
    laid,
    run(fn) {
      cancelAnimationFrame(frame)
      step = fn
      before = performance.now()
      frame = requestAnimationFrame(turn)
    },
    halt() {
      cancelAnimationFrame(frame)
      frame = 0
    },
  }
}
