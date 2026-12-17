// Perspective strip in road coordinates. Draw the same cars that the cruise
// controller sees, with distances compressed towards the horizon.
export function assistDisplay(canvas) {
  const c = canvas.getContext('2d')
  const glow = c.createLinearGradient(0, 0, 0, 340)
  glow.addColorStop(0, '#3185fe00')
  glow.addColorStop(0.38, '#389afe72')
  glow.addColorStop(1, '#368bff34')
  function ribbon(a, b, paint, start = -5, end = 139) {
    c.beginPath()
    c.moveTo(...project(a, start))
    c.lineTo(...project(b, start))
    c.lineTo(...project(b, end))
    c.lineTo(...project(a, end))
    c.closePath()
    c.fillStyle = paint
    c.fill()
  }
  let offset
  function project(x, d) {
    const k = 1 / (1 + d / 14)
    return [300 + (x - offset) * 70 * k, 2 + 248 * k]
  }
  return (t, p, driver, cars, flash) => {
    const stage = canvas.parentElement
    stage.classList.toggle('tracking', t.auto)
    if (!t.auto) return
    offset = driver.lane
    c.clearRect(0, 0, 600, 340)
    ribbon(-6, 6, '#0d1d32aa')
    ribbon(driver.target - 1.34, driver.target + 1.34, glow)
    for (let i of [-6, 0, 6])
      ribbon(i - 0.05, i + 0.05, i ? '#7791ae' : '#eab966')
    for (let i of [-3, 3])
      for (let d = -6 - ((p.s * t.dir) % 12); d < 128; d += 12) {
        if (d < -8) continue
        ribbon(i - 0.04, i + 0.04, '#c4d4ec', d, d + 5.8)
      }
    const vehicles = cars
      .filter((v) => v.enabled && v.root.visible)
      .map((v) => ({ v, d: (v.d - p.s) * t.dir }))
      .sort((a, b) => b.d - a.d)
    for (const { v, d } of vehicles) {
      if (d < -4 || d > 128) continue
      const same = v.sign === t.dir
      const [x, y] = project(v.lane * (same ? 1 : -1), d)
      const w = 128 / (1 + d / 14)
      c.save()
      c.translate(x, y)
      c.scale(w / 100, w / 100)
      c.fillStyle = '#020e2380'
      c.fillRect(-50, -4, 100, 11)
      c.fillStyle = same ? '#bdcddd' : '#8ca4bf'
      c.beginPath()
      c.roundRect(-49, -57, 98, 53, 12)
      c.fill()
      c.fillStyle = '#27394d'
      c.beginPath()
      c.roundRect(-37, -51, 74, 20, 7)
      c.fill()
      for (const s of [-1, 1]) {
        c.fillStyle =
          flash && v.signal === s ? '#ffa000' : same ? '#ff5155' : '#ffffef'
        c.fillRect(s * 33 - 11, -27, 22, 8)
      }
      c.restore()
    }
    const msg = stage.querySelector('small')
    msg.textContent = t.breakTime
      ? 'Taking a break'
      : driver.junction?.hold && driver.junction.distance < 105
        ? (p.speed < 0.25 ? 'Waiting at ' : 'Stopping at ') +
          driver.junction.label
        : t.signal < 0
          ? '◀  Moving left'
          : t.signal > 0
            ? 'Moving right  ▶'
            : driver.cap + 1 < driver.desired
              ? 'Following traffic'
              : 'Lane assist'
  }
}
