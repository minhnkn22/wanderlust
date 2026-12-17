import { bend, tau } from './geometry'
import {
  block,
  width,
  last,
  section,
  cross,
  road,
  roads,
  street,
} from './world'
export const el = (id) => document.getElementById(id)
const meter = Array.from({ length: 22 }, () =>
  el('meter').appendChild(document.createElement('span')),
)
const map = el('map').getContext('2d')
let toastTimer
export function toast(label, duration = 1700) {
  el('toast').textContent = label
  el('toast').style.opacity = 1
  clearTimeout(toastTimer)
  toastTimer = setTimeout(() => (el('toast').style.opacity = 0), duration)
}
export function nearest(x, z) {
  const row = Math.round((z + 80) / block),
    col = Math.max(0, Math.min(last, Math.round(x / width)))
  return {
    row,
    col,
    horizontal:
      x > bend(z) && Math.abs(z - cross(row)) < Math.abs(x - road(col, z)),
  }
}
export function speedometer(player, model, selected) {
  const { x, z, angle, speed } = player
  const mph = Math.round(Math.abs(speed) * 2.237)
  const gear =
    (model.electric && selected) ||
    (speed < -0.3
      ? 'R'
      : mph
        ? model.electric
          ? 'D'
          : Math.min(6, 1 + Math.floor(mph / 23))
        : 'N')
  el('speed').textContent = mph
  el('gear').textContent = gear
  el('model').textContent = model.name
  meter.forEach((bar, i) =>
    bar.classList.toggle('on', i < 2 + (20 * Math.abs(speed)) / model.top),
  )
}
export function hud(player, model, traffic) {
  speedometer(player, model)
  const { x, z, angle } = player
  const { row, col, horizontal } = nearest(x, z)
  el('street').textContent = horizontal ? street(row) : roads[col]
  el('district').textContent =
    x < 48 ? 'Pacific Beach' : x < 198 ? 'Palm Heights' : 'Vista Hills'
  const c = map
  c.save()
  c.clearRect(0, 0, 400, 400)
  c.fillStyle = '#192434d9'
  c.fillRect(0, 0, 400, 400)
  c.translate(200, 200)
  c.rotate(angle)
  c.scale(1.55, 1.55)
  c.translate(-x, -z)
  const z0 = z - 205
  const shore = (offset, color) => {
    c.beginPath()
    c.moveTo(-500, z0)
    for (let i = z0; i <= z + 210; i += 5) c.lineTo(bend(i) + offset, i)
    c.lineTo(-500, z + 210)
    c.fillStyle = color
    c.fill()
  }
  shore(-11, '#ad9578')
  shore(-51, '#327f95')
  c.fillStyle = '#405947'
  c.fillRect(320, z0, 222, 420)
  for (let j = 0; j <= last; j++) {
    c.beginPath()
    c.strokeStyle = j ? '#78828b' : '#fff4df'
    c.lineWidth = j ? 7 : 10
    for (let i = z0; i <= z + 210; i += 5) c.lineTo(road(j, i), i)
    c.stroke()
  }
  for (let i = section(z) - 2; i <= section(z) + 2; i++) {
    const a = cross(i)
    c.fillStyle = '#899197'
    c.fillRect(bend(a) + 4, a - 3.5, width * last - bend(a) - 4, 7)
    if ((i + 7 * 6) % 6 === 5) c.fillRect(bend(a + 32) - 174, a + 28, 159, 8)
  }
  for (let { root } of traffic) {
    const { x, z } = root.position
    c.fillStyle = '#fff'
    c.beginPath()
    c.arc(x, z, 2.2, 0, tau)
    c.fill()
  }
  c.restore()
  c.save()
  c.translate(200, 200)
  c.beginPath()
  c.moveTo(0, -32)
  c.lineTo(22, 23)
  c.lineTo(0, 14)
  c.lineTo(-22, 23)
  c.closePath()
  c.fillStyle = '#ffca43'
  c.strokeStyle = '#172133'
  c.lineWidth = 10
  c.stroke()
  c.fill()
  c.rotate(angle)
  c.translate(0, -166)
  c.rotate(-angle)
  c.beginPath()
  c.arc(0, 0, 23, 0, tau)
  c.fillStyle = '#111b28'
  c.fill()
  c.font = 'bold 27px sans-serif'
  c.textAlign = 'center'
  c.fillStyle = 'white'
  c.fillText('N', 0, 10)
  c.restore()
}
