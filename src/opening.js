import { worldAt } from './boarding.js'
import { placed } from './builder/roomFrame.js'
import './opening.css'

// Live shots use the same local coordinates as the front door, parking
// and playable character. No off-screen copies of the neighbourhood.
export function prologue({
  home,
  car,
  actor,
  name,
  area,
  region,
  meal,
  goal,
  miles,
  end,
}) {
  const reel = document.createElement('div')
  reel.id = 'prologue'
  reel.innerHTML = `<div class="filmTitle"><small></small><strong></strong><span></span></div><button>Skip intro　›</button><div class="timeline"><i></i><i></i><i></i></div>`
  const caption = reel.firstChild
  const shots = [
    [
      area + '　 /　 ' + region,
      'Wanderlust',
      miles + ' miles north to the ' + goal,
    ],
    [
      'HIGHWAY 1　 /　 NORTHBOUND',
      'The open road',
      'Your car is waiting outside. Stop anywhere along the coast.',
    ],
    [
      home.address,
      'Morning, ' + name,
      'First stop is ' + meal + ' for breakfast.',
    ],
  ]
  document.body.append(reel)
  const finish = () => {
    removeEventListener('keydown', skip, true)
    reel.remove()
    end()
  }
  function skip(e) {
    if (['Shift', 'Control', 'Alt', 'Meta', 'Tab'].includes(e.key)) return
    finish()
    if (e.key === ' ' || e.key === 'Enter') {
      e.preventDefault()
      e.stopImmediatePropagation()
    }
  }
  addEventListener('keydown', skip, true)
  reel.querySelector('button').onclick = finish
  let age = 0,
    last = -1
  return (dt, camera) => {
    age += dt
    const i = Math.floor(age / 3.8)
    if (i >= shots.length) return finish()
    const u = age / 3.8 - i
    if (i !== last) {
      last = i
      reel.dataset.scene = i
      shots[i].forEach((s, k) => (caption.children[k].textContent = s))
    }
    caption.style.opacity = Math.min(1, u * 9, (1 - u) * 9)
    reel
      .querySelectorAll('i')
      .forEach((b, k) =>
        b.style.setProperty(
          '--fill',
          Math.min(100, Math.max(0, (age / 3.8 - k) * 100)) + '%',
        ),
      )
    const point = (a, h, b, j) => {
      camera.position.set(a.x, h, a.z)
      camera.lookAt(b.x, j, b.z)
      camera.updateMatrixWorld()
    }
    if (i === 0)
      point(
        placed(home, -23 + u * 7, -22 + u * 4),
        12 - u * 4,
        placed(home, -5, 0),
        1.6,
      )
    if (i === 1)
      point(
        worldAt(car, -3 + u * 2, 5.65 - u * 0.9),
        1.32 - u * 0.43,
        worldAt(car, 0.32, 1),
        0.87,
      )
    if (i === 2)
      point(
        placed(
          home,
          (home.spawnDepth ?? 3.35) - 2.1 + 0.58 * u,
          -0.63 + 0.55 * u,
        ),
        1.54,
        actor.position,
        actor.position.y + 1.42,
      )
  }
}
