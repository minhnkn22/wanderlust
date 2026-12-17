import { wiperModes } from './cabinSystems.js'
import { clock } from './journey'
import { el } from './hud'

// Touch regions match console.dashboard. Display distances use the current
// driver transform so traffic moves independently of the road/map heading.
export function drawCluster(panel, p, t, model, time, traffic) {
  const c = panel.image.getContext('2d')
  const night = t.hour < 6 || t.hour >= 18.5
  const ink = night ? '#f6f9fe' : '#1b212a'
  const muted = night ? '#a1adb8' : '#65727f'
  const accent = t.auto ? '#2983f8' : muted
  const plate = night ? '#22272c' : '#f6f7f8'
  function rect(x, y, w, h, r, fill) {
    c.beginPath()
    c.roundRect(x, y, w, h, r)
    c.fillStyle = fill
    c.fill()
  }
  function label(text, x, y, size, color = ink, weight = 550) {
    c.fillStyle = color
    c.font = weight + ' ' + size + 'px Inter,Arial'
    c.fillText(text, x, y)
  }
  c.save()
  c.textAlign = 'center'
  c.scale(2, 2)
  rect(0, 0, 768, 470, 0, plate)
  const reverse = t.driveGear === 'R' && model === 3
  if (!reverse) c.drawImage(el('map'), 270, -41, 500, 500)
  rect(288, 15, 242, 47, 11, plate)
  c.textAlign = 'left'
  label(
    reverse ? 'Rear camera' : t.destination?.name?.slice(0, 17) || 'Navigate',
    306,
    46,
    21,
  )
  c.textAlign = 'center'
  rect(633, 15, 118, 44, 10, plate)
  label(clock(t.hour), 692, 44, 18)
  for (let i = 0; i < 4; i++) {
    const gear = 'PRND'.indexOf(t.driveGear || 'P')
    label(
      'PRND'[i],
      23 + i * 25,
      31,
      19,
      i === gear ? ink : muted,
      i === gear ? 850 : 450,
    )
  }
  label(Math.round(t.tanks[model]) + '%', 187, 31, 18)
  rect(216, 16, 32, 16, 4, muted)
  rect(248, 20, 3, 8, 1, muted)
  rect(218, 18, 0.28 * t.tanks[model], 12, 2, '#4cb777')
  label(Math.round(Math.abs(p.speed) * 2.237), 85, 130, 94, ink, 520)
  label('MPH', 85, 157, 19, muted)
  rect(167, 64, 72, 75, 21, t.auto ? '#166ceb' : night ? '#353e46' : '#e4e8ed')
  label(t.limit, 203, 105, 37, t.auto ? 'white' : ink)
  label(
    t.rejoining ? 'MERGE' : t.auto ? 'AUTO' : 'SET',
    203,
    128,
    15,
    t.auto ? 'white' : muted,
  )
  c.save()
  c.beginPath()
  c.rect(0, 172, 270, 235)
  c.clip()
  const grad = c.createLinearGradient(0, 172, 0, 405)
  grad.addColorStop(0, plate)
  grad.addColorStop(1, night ? '#0c1015' : '#b4bdc6')
  rect(0, 172, 270, 235, 0, grad)
  const scale = (d) => 39 / (1 + Math.max(-0.64, d * 0.089))
  const y = (d) => 188 + 147 / (1 + Math.max(-0.64, d * 0.089))
  for (const lane of [-1.52, 1.52]) {
    c.beginPath()
    c.moveTo(135 + lane * scale(-4), y(-4))
    c.lineTo(135 + lane * scale(64), y(64))
    c.lineWidth = t.auto ? 5 : 3
    c.strokeStyle = t.auto ? accent : '#ffffffad'
    c.stroke()
  }
  if (t.auto) {
    c.beginPath()
    c.moveTo(123, 319)
    c.lineTo(134, 210)
    c.lineTo(148, 319)
    c.fillStyle = '#3295ff'
    c.fill()
  }
  function car(x, z, hero) {
    const w = scale(z)
    c.save()
    c.translate(135 + x * w, y(z))
    c.scale(w / 40, w / 40)
    rect(-41, -22, 82, 51, 17, '#17253977')
    rect(-36, -28, 72, 55, 11, hero ? '#eaecef' : '#8d959b')
    rect(-31, -49, 62, 46, 16, hero ? '#fafafa' : '#969da6')
    rect(-27, -44, 54, 33, 11, '#252e37')
    rect(-37, -8, 74, 6, 3, hero ? '#bd3137' : '#626c73')
    rect(-29, 14, 58, 11, 5, '#373e46')
    rect(-10, 3, 20, 7, 1, '#fff')
    c.restore()
  }
  const hazards = new Set()
  for (const { root } of traffic) {
    if (!root.visible) continue
    const x = root.position.x - p.x,
      z = root.position.z - p.z
    const d = -Math.sin(p.angle) * x - Math.cos(p.angle) * z
    const offset = Math.cos(p.angle) * x - Math.sin(p.angle) * z
    if (d > -9 && d < 2.2 && Math.abs(offset) < 4.8 && Math.abs(offset) > 1.2)
      hazards.add(Math.sign(offset))
    if (d > 0 && d < 65)
      car(Math.cos(p.angle) * x - Math.sin(p.angle) * z, d, false)
  }
  for (const side of hazards) {
    const x = 135 + side * 63
    rect(x - 4, 277, 8, 97, 4, t.signal === side ? '#ef412f' : '#ffad27')
  }
  car(0, 0, true)
  c.restore()
  if (t.high) {
    rect(168, 145, 70, 23, 7, '#2368db')
    label('HIGH', 203, 162, 16, 'white')
  }
  if (t.signal && time % 0.78 < 0.425)
    label(
      t.signal === 2 ? '←   →' : t.signal < 0 ? '←' : '→',
      135,
      174,
      38,
      '#19bf61',
    )
  if (t.rain > 0.06 || t.wipers)
    label('WIPERS  ' + wiperModes[t.wipers || 0].toUpperCase(), 135, 393, 16)
  rect(0, 404, 768, 66, 0, '#171c23')
  const menu = ['CarOS', 'Maps', 'Music', 'Browser', 'Drive']
  const colors = ['#b9c6cf', '#55a9ff', '#f16774', '#a68fea', '#6bd9b4']
  menu.forEach((name, i) => {
    const x = i * 153.6 + 22
    rect(x - 6, 424, 26, 26, 7, colors[i])
    label(['⌘', '↗', '♫', '◎', '◉'][i], x + 7, 444, 21, '#14222e', 700)
    label(name, x + 74, 445, 21, 'white')
  })
  c.restore()
  panel.needsUpdate = true
}
