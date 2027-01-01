// Surfboards slide to and fro over a stack. What hangs over is cut off, so the next one is shorter.
import { calm, clamp } from '../ui.js'
import { say } from '../words.js'
import { field } from './canvas.js'

const paints = ['#fff6e3', '#e8553f', '#4d92ff', '#ffd75f', '#63c98f', '#8f7ae5', '#35b3c4', '#f27ea9']
// Shares of the board's width and height.
const FIRST = 0.46
const TALL = 0.072

export function stack(box, { score, over }) {
  let pile, mover, falling, rise, time, praise, live, count
  const ground = field(box, draw)
  const { canvas } = ground

  function reset() {
    pile = [{ x: 0.5, w: FIRST, paint: 0 }]
    falling = []
    rise = time = praise = count = 0
    launch()
  }
  function launch() {
    const side = count % 2 ? 1 : -1
    mover = { x: 0.5 + side * 0.5, w: pile.at(-1).w, paint: pile.length, way: -side, speed: Math.min(0.42 + count * 0.022, 1.15) }
  }
  function drop() {
    if (!live) return
    const under = pile.at(-1)
    const off = mover.x - under.x
    const left = mover.w - Math.abs(off)
    if (left <= 0.012) {
      falling.push({ x: mover.x, w: mover.w, paint: mover.paint, y: pile.length, v: 0 })
      live = false
      ground.halt()
      ground.laid()
      return over(say('games.fell'), count)
    }
    count++
    if (Math.abs(off) < 0.014) {
      // Square on top: nothing is lost, and a little is won back.
      pile.push({ x: under.x, w: Math.min(FIRST, under.w + 0.012), paint: mover.paint })
      praise = 1
    } else {
      pile.push({ x: under.x + off / 2, w: left, paint: mover.paint })
      const cut = Math.abs(off)
      falling.push({ x: mover.x + (Math.sign(off) * (mover.w - cut)) / 2, w: cut, paint: mover.paint, y: pile.length - 1, v: 0 })
    }
    score(count)
    launch()
  }
  function step(dt) {
    time += dt
    praise = Math.max(0, praise - dt * 1.3)
    mover.x += mover.way * mover.speed * dt
    if (mover.x > 1 && mover.way > 0) mover.way = -1
    if (mover.x < 0 && mover.way < 0) mover.way = 1
    for (const piece of falling) {
      piece.v += dt * 26
      piece.y -= piece.v * dt
    }
    falling = falling.filter((piece) => piece.y > pile.length - 14)
    const wish = Math.max(0, pile.length - 6)
    rise += (wish - rise) * Math.min(1, dt * 7)
  }

  function draw(pen, { w, h }) {
    const high = clamp(rise / 40, 0, 1)
    const sky = pen.createLinearGradient(0, 0, 0, h)
    const blend = (a, b) => `rgb(${a.map((v, i) => Math.round(v + (b[i] - v) * high)).join(' ')})`
    // From an evening at the beach up into the night.
    sky.addColorStop(0, blend([238, 131, 104], [18, 26, 62]))
    sky.addColorStop(1, blend([255, 214, 150], [74, 84, 140]))
    pen.fillStyle = sky
    pen.fillRect(0, 0, w, h)
    const wide = Math.min(w, h * 1.7)
    const X = (x) => w / 2 + (x - 0.5) * wide
    const one = h * TALL
    const Y = (row) => h * 0.86 - (row - rise) * one
    pen.fillStyle = '#fff0c9'
    pen.beginPath()
    pen.arc(w * 0.8, h * 0.3 + rise * one * 0.25, h * 0.1, 0, 7)
    pen.fill()
    const swell = calm() ? 0 : time
    for (const [down, paint, slow] of [[-0.35, '#3c9bb0', 0.7], [0.15, '#2b87a0', 1], [0.85, '#1f6f86', 1.3]]) {
      pen.fillStyle = paint
      pen.beginPath()
      pen.moveTo(0, h)
      for (let x = 0; x <= w + 10; x += 10) pen.lineTo(x, Y(-down) + one * 0.9 + Math.sin(x / (one * 2.4) + swell * slow) * one * 0.16)
      pen.lineTo(w, h)
      pen.fill()
    }
    const board = (x, row, width, paint) => {
      const long = width * wide
      const tall = one * 0.84
      const left = X(x) - long / 2
      const top = Y(row) - tall / 2
      const round = Math.min(tall / 2, long / 2)
      pen.fillStyle = paints[paint % paints.length]
      pen.beginPath()
      pen.roundRect(left, top, long, tall, round)
      pen.fill()
      pen.save()
      pen.clip()
      pen.fillStyle = '#ffffff59'
      pen.fillRect(left, top, long, tall * 0.28)
      pen.fillStyle = '#0c1c2d2e'
      pen.fillRect(left, top + tall * 0.78, long, tall * 0.22)
      pen.fillStyle = '#0c1c2d33'
      pen.fillRect(left, top + tall * 0.46, long, Math.max(1, tall * 0.07))
      if (long > tall * 3) {
        pen.fillStyle = '#ffffff90'
        pen.fillRect(left + long * 0.2, top, tall * 0.3, tall)
        pen.fillRect(left + long * 0.2 + tall * 0.5, top, tall * 0.16, tall)
      }
      pen.restore()
    }
    pile.forEach((one, i) => i > rise - 4 && board(one.x, i, one.w, one.paint))
    falling.forEach((piece) => board(piece.x, piece.y, piece.w, piece.paint))
    if (live) board(mover.x, pile.length + 0.35, mover.w, mover.paint)
    if (praise > 0) {
      pen.globalAlpha = Math.min(1, praise * 1.6)
      pen.fillStyle = high > 0.4 ? '#fff' : '#3b2130'
      pen.font = `700 ${Math.round(one * 0.95)}px "WL Barlow", sans-serif`
      pen.textAlign = 'center'
      pen.fillText(say('games.perfect'), X(pile.at(-1).x), Y(pile.length + 1.7) - (1 - praise) * one)
      pen.globalAlpha = 1
    }
  }
  canvas.addEventListener('pointerdown', (event) => {
    event.preventDefault()
    drop()
  })
  reset()
  return {
    laid: ground.laid,
    running: () => !!live,
    start() {
      reset()
      live = true
      score(0)
      ground.run(step)
    },
    pause() {
      live = false
      ground.halt()
    },
    resume() {
      live = true
      ground.run(step)
    },
    end() {
      live = false
      ground.halt()
    },
    key(event) {
      if (!['Space', 'Enter', 'ArrowDown'].includes(event.code)) return false
      if (event.type === 'keydown' && !event.repeat) drop()
      return true
    },
  }
}
