import { paint, rand } from './geometry'
import photo from './assets/wasteland_clouds_puresky.webp?inline'

export function coastalBackdrop(update) {
  const back = paint(1440, 1024, (c, w, h) => {
    const sky = c.createLinearGradient(0, 0, 0, h)
    for (const [s, k] of [
      [0, '#5087aa'],
      [0.42, '#ffc191'],
      [0.52, '#ffe2aa'],
      [0.525, '#86a5af'],
      [0.74, '#316578'],
      [1, '#102838'],
    ])
      sky.addColorStop(s, k)
    c.fillStyle = sky
    c.fillRect(0, 0, w, h)
    const random = rand(3804)
    c.filter = 'none'
    for (let i = 0; i < 3500; i++) {
      const x = random() * w,
        y = 540 + random() * 480
      c.fillStyle =
        Math.abs(x - 1100) < random() * (y - 460) * 0.5
          ? '#ffcb83cc'
          : '#fae6e936'
      c.fillRect(x, y, random() * 76, random() * 6)
    }
    const water = document.createElement('canvas')
    water.width = w
    water.height = h
    water.getContext('2d').drawImage(c.canvas, 0, 0)
    c.filter = 'blur(6px)'
    c.drawImage(water, 0, 0)
    for (let i = 0; i < 4; i++) {
      c.fillStyle = ['#c69082', '#a37b79', '#6c6471', '#394d5e'][i]
      c.beginPath()
      c.moveTo(-10, 650)
      for (let x = -12; x < 980 - i * 145; x += 5) {
        const ridge =
          0.5 * sin(x * 0.012 + i) +
          0.21 * sin(0.032 * x) +
          0.09 * sin(0.11 * x + i)
        c.lineTo(
          x,
          554 +
            23 * i -
            (1 - x / (980 - i * 145)) *
              (258 - 28 * i + ridge * 104 + random() * 14),
        )
      }
      c.closePath()
      c.fill()
    }
    const light = c.createRadialGradient(1130, 438, 16, 1130, 438, 560)
    light.addColorStop(0, '#fffce6')
    light.addColorStop(0.07, '#ffedabbd')
    light.addColorStop(0.55, '#ff925430')
    light.addColorStop(1, '#ff915000')
    c.fillStyle = light
    c.fillRect(0, 0, w, h)
    c.filter = 'none'
    function sin(x) {
      return Math.sin(x)
    }
  })
  const img = new Image()
  img.onload = () => {
    const c = back.image.getContext('2d')
    c.globalAlpha = 0.38
    c.globalCompositeOperation = 'screen'
    c.filter = 'blur(4px)'
    c.drawImage(
      img,
      img.width * 0.24,
      img.height * 0.22,
      img.width * 0.45,
      img.height * 0.28,
      0,
      0,
      1440,
      537,
    )
    back.needsUpdate = true
    update()
  }
  img.src = photo
  return back
}
