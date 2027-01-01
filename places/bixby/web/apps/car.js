// How fast to cruise, what the plate says, and the switches of the car.
import { clamp, h, icon, mark, press, put } from '../ui.js'
import { say } from '../words.js'

const STEP = 5
/** Up to seven letters or digits, in capitals. Null where something else was typed. */
export function plate(text) {
  const bare = text.toUpperCase().replace(/[\s·.-]/g, '')
  return /^[A-Z0-9]{1,7}$/.test(bare) ? bare : null
}

export function car(pane, layer) {
  let wish = null
  let wished = 0
  let last = {}

  const big = h('b', { class: 'wl-cruise-number' })
  const scale = h('input', { type: 'range', min: 0, max: 155, step: STEP, 'aria-label': say('hud.cruise_hint'), class: 'wl-range' })
  const cruise = () => wish ?? last.cruiseMph ?? 0
  const most = () => last.cruiseMost || 155
  function set(mph) {
    wish = clamp(Math.round(mph / STEP) * STEP, 0, most())
    wished = performance.now()
    layer.send('cruise:set:' + wish)
    draw()
  }
  const less = press('less', say('car.slower'), () => set(cruise() - STEP), { quiet: true, class: 'wl-round' })
  const more = press('more', say('car.faster'), () => set(cruise() + STEP), { quiet: true, class: 'wl-round' })
  scale.addEventListener('input', () => set(+scale.value))

  const shown = h('div', { class: 'wl-plate' }, h('small', { text: 'California' }), h('b'))
  const field = h('input', { class: 'wl-field', maxlength: 9, autocomplete: 'off', autocapitalize: 'characters', spellcheck: 'false', 'aria-label': say('plate.label') })
  const told = h('p', { class: 'wl-told', role: 'status', text: say('plate.hint') })
  const form = h('form', { class: 'wl-row', novalidate: true }, field, h('button', { type: 'submit', class: 'wl-press wl-main', text: say('plate.change') }))
  form.addEventListener('submit', (event) => {
    event.preventDefault()
    const text = plate(field.value)
    mark(field, 'aria-invalid', !text)
    if (!text) {
      put(told, say('car.bad'))
      return field.focus()
    }
    layer.send('plate:' + text)
    put(shown.lastChild, text)
    put(told, say('plate.done', { plate: text }))
    field.value = ''
    field.blur()
    layer.toGame()
  })
  field.addEventListener('input', () => {
    mark(field, 'aria-invalid', field.value !== '' && !plate(field.value))
    put(told, field.value && !plate(field.value) ? say('car.bad') : say('plate.hint'))
  })

  const switches = {
    auto: ['wheel', 'car.auto', (s) => s.autopilot ?? s.itself],
    lights: ['lights', 'car.lights', (s) => s.lights],
    window: ['window', 'car.window', (s) => s.windowOpen, 'car.open', 'car.shut'],
  }
  const row = h('div', { class: 'wl-switches' })
  for (const [id, [sign, words]] of Object.entries(switches)) {
    const state = h('small')
    switches[id].state = state
    switches[id].button = h('button', { class: 'wl-switch', onclick: () => layer.send('act:' + id) }, icon(sign), h('span', { text: say(words) }), state)
    row.append(switches[id].button)
  }
  const who = h('button', { class: 'wl-switch wl-change', onclick: () => (layer.screen.close(), layer.traveller.ask()) }, icon('person'), h('span', { text: say('traveller.change') }), icon('next'))
  const outside = h('p', { class: 'wl-quiet', text: say('car.outside'), hidden: true })

  pane.append(
    h(
      'div',
      { class: 'wl-card wl-cruise' },
      h('h3', { text: say('hud.cruise_hint') }),
      h('div', { class: 'wl-cruise-row' }, less, h('div', { class: 'wl-cruise-value', role: 'status' }, big, h('span', { text: 'mph' })), more),
      scale,
    ),
    h('div', { class: 'wl-card wl-plate-card' }, h('h3', { text: say('plate.label') }), shown, form, told),
    row,
    who,
    outside,
  )

  function draw() {
    const mph = cruise()
    put(big, Math.round(mph))
    mark(scale, 'max', most())
    if (document.activeElement !== scale || wish === null) scale.value = mph
    scale.style.setProperty('--at', mph / most())
    less.disabled = mph <= 0
    more.disabled = mph >= most()
  }

  return {
    tick(s) {
      last = s
      // The game needs a moment to answer. Until then the wish stands.
      if (wish !== null && (Math.round(s.cruiseMph) === wish || performance.now() - wished > 1500)) wish = null
      draw()
      if (typeof s.plate === 'string' && document.activeElement !== field) put(shown.lastChild, s.plate || '·······')
      who.hidden = !s.traveller
      who.disabled = !!s.changing
      outside.hidden = s.seated !== false
      for (const one of Object.values(switches)) {
        const on = one[2](s)
        one.button.disabled = s.seated === false
        if (typeof on === 'boolean') mark(one.button, 'aria-pressed', on)
        put(one.state, typeof on === 'boolean' ? say(on ? one[3] ?? 'car.on' : one[4] ?? 'car.off') : '')
      }
    },
  }
}
