// Play with fingers: a stick under the left thumb, the keys a trip needs under
// the right one, and the rest of the picture to look around. It presses the
// same keys as a keyboard, so nothing in the game has to know about it, except
// for how far the wheel is turned.
import './touch.css'

const asked = new URLSearchParams(location.search).get('touch')
export const fingers = asked
  ? asked !== 'off'
  : matchMedia('(hover: none) and (pointer: coarse)').matches

// Beyond which share of the stick's way a key counts as held.
const HELD = 0.3
const stick = { x: 0, y: 0, by: null }
const held = new Set()

function press(code, on) {
  if (held.has(code) === on) return
  if (on) held.add(code)
  else held.delete(code)
  document.body.dispatchEvent(
    new KeyboardEvent(on ? 'keydown' : 'keyup', {
      code,
      bubbles: true,
      cancelable: true,
    }),
  )
}

// 1 is all the way to the left, as the keys have it. Slow near the middle.
export function wheel(keys) {
  if (stick.by === null) return keys
  const far = Math.max(0, (Math.abs(stick.x) - 0.08) / 0.92)
  return -Math.sign(stick.x) * far ** 1.5
}

const ACTIONS = [
  // id, key, word at the wheel, word on foot. Empty where it has no use.
  ['use', 'KeyE', 'Use', 'Use'],
  ['door', 'KeyF', 'Get out', 'Get in'],
  ['jump', 'Space', 'Brake', 'Jump'],
  ['run', 'ShiftLeft', '', 'Run'],
  ['pilot', 'KeyG', 'Self-drive', ''],
]

export function touchControls() {
  if (!fingers) return
  document.body.classList.add('fingers')
  const host = document.createElement('div')
  host.id = 'touch'
  host.innerHTML =
    '<div id="stick" aria-hidden="true"><i></i></div><div id="touchKeys">' +
    ACTIONS.map(
      ([id, , wheel_, foot]) =>
        `<button id="touch-${id}"><span class="atWheel">${wheel_}</span><span class="onFeet">${foot}</span></button>`,
    ).join('') +
    '</div>'
  document.body.append(host)
  // The map would lie under the stick. Its tab at the edge brings it back.
  setTimeout(() => document.getElementById('tuck')?.click())
  // The game turns the view with whatever touches the page, so these keep their touches to themselves.
  for (const name of [
    'pointerdown',
    'pointermove',
    'pointerup',
    'pointercancel',
  ])
    host.addEventListener(name, (e) => e.stopPropagation())
  host.addEventListener('contextmenu', (e) => e.preventDefault())

  const pad = host.querySelector('#stick')
  const knob = pad.firstChild
  function lean(e) {
    const box = pad.getBoundingClientRect()
    const reach = box.width * 0.36
    let x = (e.clientX - box.left - box.width / 2) / reach
    let y = (e.clientY - box.top - box.height / 2) / reach
    const far = Math.max(1, Math.hypot(x, y))
    x /= far
    y /= far
    stick.x = x
    stick.y = y
    knob.style.transform = `translate(${x * reach}px,${y * reach}px)`
    press('KeyW', y < -HELD)
    press('KeyS', y > HELD)
    press('KeyA', x < -HELD)
    press('KeyD', x > HELD)
  }
  function drop(e) {
    if (e && e.pointerId !== stick.by) return
    stick.x = stick.y = 0
    stick.by = null
    knob.style.transform = ''
    for (const code of ['KeyW', 'KeyS', 'KeyA', 'KeyD']) press(code, false)
  }
  pad.addEventListener('pointerdown', (e) => {
    if (stick.by !== null) return
    pad.setPointerCapture(e.pointerId)
    stick.by = e.pointerId
    lean(e)
  })
  pad.addEventListener(
    'pointermove',
    (e) => e.pointerId === stick.by && lean(e),
  )
  pad.addEventListener('pointerup', drop)
  pad.addEventListener('pointercancel', drop)

  for (const [id, code] of ACTIONS) {
    const button = host.querySelector('#touch-' + id)
    const up = () => {
      press(code, false)
      button.classList.remove('down')
    }
    button.addEventListener('pointerdown', (e) => {
      button.setPointerCapture(e.pointerId)
      button.classList.add('down')
      press(code, true)
    })
    button.addEventListener('pointerup', up)
    button.addEventListener('pointercancel', up)
  }
  // Nothing stays pressed behind a menu or another app.
  const all = () => {
    drop()
    for (const [id, code] of ACTIONS) {
      press(code, false)
      host.querySelector('#touch-' + id).classList.remove('down')
    }
  }
  addEventListener('blur', all)
  document.addEventListener('visibilitychange', () => document.hidden && all())
  new MutationObserver(
    () => document.body.classList.contains('inMenu') && all(),
  ).observe(document.body, { attributes: true, attributeFilter: ['class'] })
}
