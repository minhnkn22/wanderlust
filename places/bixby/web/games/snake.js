// A line of cars that grows by one at each car that it picks up. It may leave the board and comes in on the other side.
import { calm } from '../ui.js'
import { say } from '../words.js'
import { field } from './canvas.js'

const WIDE = 20
const HIGH = 11
const paints = ['#ffffff', '#4d92ff', '#e8553f', '#63c98f', '#ffb256', '#8f7ae5', '#35b3c4', '#f27ea9']
const ways = { ArrowLeft: [-1, 0], KeyA: [-1, 0], ArrowRight: [1, 0], KeyD: [1, 0], ArrowUp: [0, -1], KeyW: [0, -1], ArrowDown: [0, 1], KeyS: [0, 1] }

export function snake(box, { score, over }) {
  let line, way, turns, guest, gone, time, live
  const ground = field(box, draw)
  const { canvas, size } = ground

  function reset() {
    line = [[6, 5], [5, 5], [4, 5]]
    way = [1, 0]
    turns = []
    gone = 0
    time = 0
    invite()
  }
  function invite() {
    do guest = [Math.floor(Math.random() * WIDE), Math.floor(Math.random() * HIGH)]
    while (line.some(([x, y]) => x === guest[0] && y === guest[1]))
  }
  const pace = () => Math.max(0.085, 0.19 - line.length * 0.0035)

  function step(dt) {
    time += dt
    gone += dt / pace()
    while (gone >= 1 && live) {
      gone -= 1
      const next = turns.shift()
      if (next) way = next
      const head = [(line[0][0] + way[0] + WIDE) % WIDE, (line[0][1] + way[1] + HIGH) % HIGH]
      const eats = head[0] === guest[0] && head[1] === guest[1]
      // The last car moves on, so its place is free.
      if (line.some(([x, y], i) => (eats || i < line.length - 1) && x === head[0] && y === head[1])) {
        live = false
        ground.halt()
        return over(say('games.over'), line.length)
      }
      line.unshift(head)
      if (eats) {
        score(line.length)
        invite()
      } else line.pop()
    }
  }
  function steer(to) {
    const from = turns.at(-1) ?? way
    if (!live || turns.length > 2 || (to[0] === -from[0] && to[1] === -from[1]) || (to[0] === from[0] && to[1] === from[1])) return
    turns.push(to)
  }

  function draw(pen, { w, h }) {
    const one = Math.min(w / (WIDE + 2.6), h / HIGH)
    const left = (w - one * WIDE) / 2 + one * 1.1
    const top = (h - one * HIGH) / 2
    const X = (x) => left + (x + 0.5) * one
    const Y = (y) => top + (y + 0.5) * one
    pen.fillStyle = '#e9d3a6'
    pen.fillRect(0, 0, w, h)
    // Land where the cars drive, sand and sea along its left side.
    pen.fillStyle = '#a9bf8b'
    pen.beginPath()
    pen.roundRect(left - one * 0.15, top - one * 2, one * WIDE + w, one * HIGH + one * 4, one * 0.6)
    pen.fill()
    pen.fillStyle = '#93aa76'
    pen.fillRect(left, 0, w, top)
    pen.fillRect(left, top + one * HIGH, w, h)
    pen.fillRect(left + one * WIDE, 0, w, h)
    pen.fillStyle = '#9db57f'
    for (let y = 0; y < HIGH; y++) for (let x = y % 2; x < WIDE; x += 2) pen.fillRect(left + x * one, top + y * one, one, one)
    const swell = calm() ? 0 : Math.sin(time * 1.1) * one * 0.12
    const shore = (push) => {
      pen.beginPath()
      pen.moveTo(0, 0)
      for (let y = 0; y <= h + 8; y += 8) pen.lineTo(left - one * 0.95 + push + Math.sin(y / (one * 1.5)) * one * 0.22, y)
      pen.lineTo(0, h)
      pen.fill()
    }
    pen.fillStyle = '#fbf3df'
    shore(swell + one * 0.16)
    pen.fillStyle = '#2b87a0'
    shore(swell)

    // The road is where the line is. Between two beats each car is part of the way to the place before it.
    const late = live ? gone : 0
    const spots = line.map(([x, y], i) => {
      const to = i ? line[i - 1] : [x + (turns[0] ?? way)[0], y + (turns[0] ?? way)[1]]
      let dx = to[0] - x
      let dy = to[1] - y
      if (Math.abs(dx) > 1) dx = -Math.sign(dx)
      if (Math.abs(dy) > 1) dy = -Math.sign(dy)
      return [x + dx * late, y + dy * late, Math.atan2(dy, dx)]
    })
    const car = (x, y, turn, paint, big = 1) => {
      pen.save()
      pen.translate(X(x), Y(y))
      pen.rotate(turn)
      pen.scale(one * big * 1.12, one * big * 1.12)
      pen.fillStyle = '#0c1c2d40'
      pen.beginPath()
      pen.roundRect(-0.4, -0.2, 0.84, 0.52, 0.16)
      pen.fill()
      pen.fillStyle = paint
      pen.beginPath()
      pen.roundRect(-0.43, -0.27, 0.86, 0.54, 0.17)
      pen.fill()
      pen.fillStyle = '#22384b'
      pen.beginPath()
      pen.roundRect(-0.22, -0.2, 0.42, 0.4, 0.09)
      pen.fill()
      pen.fillStyle = paint
      pen.fillRect(-0.12, -0.19, 0.18, 0.38)
      pen.fillStyle = '#ffe9a8'
      pen.fillRect(0.38, -0.21, 0.05, 0.11)
      pen.fillRect(0.38, 0.1, 0.05, 0.11)
      pen.restore()
    }
    const pulse = calm() ? 1 : 1 + Math.sin(time * 5) * 0.06
    pen.strokeStyle = '#ffffffb0'
    pen.lineWidth = 2
    pen.beginPath()
    pen.arc(X(guest[0]), Y(guest[1]), one * 0.56 * pulse, 0, 7)
    pen.stroke()
    car(...guest, -Math.PI / 2, paints[line.length % paints.length], 0.92)
    for (let i = spots.length - 1; i >= 0; i--) car(...spots[i], paints[i % paints.length])
  }

  // A swipe, or a press on the side that the line shall turn to.
  let from = null
  canvas.addEventListener('pointerdown', (event) => {
    canvas.setPointerCapture(event.pointerId)
    from = [event.clientX, event.clientY, false]
  })
  const toward = (dx, dy) => steer(Math.abs(dx) > Math.abs(dy) ? [Math.sign(dx), 0] : [0, Math.sign(dy)])
  canvas.addEventListener('pointermove', (event) => {
    if (!from) return
    const dx = event.clientX - from[0]
    const dy = event.clientY - from[1]
    if (Math.hypot(dx, dy) < 22) return
    toward(dx, dy)
    from = [event.clientX, event.clientY, true]
  })
  canvas.addEventListener('pointerup', (event) => {
    if (from && !from[2]) {
      const r = canvas.getBoundingClientRect()
      const one = Math.min(size.w / (WIDE + 2.6), size.h / HIGH)
      const x = (event.clientX - r.left - ((size.w - one * WIDE) / 2 + one * 1.1)) / one - 0.5 - line[0][0]
      const y = (event.clientY - r.top - (size.h - one * HIGH) / 2) / one - 0.5 - line[0][1]
      // Only to the sides: it cannot turn on the spot.
      toward(way[0] ? 0 : x, way[0] ? y : 0)
    }
    from = null
  })

  reset()
  return {
    laid: ground.laid,
    running: () => !!live,
    start() {
      reset()
      live = true
      score(line.length)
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
      if (!ways[event.code]) return false
      if (event.type === 'keydown' && !event.repeat) steer(ways[event.code])
      return true
    },
  }
}
