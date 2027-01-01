// Who takes the trip. The game shows the figure, this is the panel beside it. All that may be chosen comes from the game
// (window.storyState.traveller, out of game/data/traveller.json), and the game decides what it takes.
import { h, icon, mark, press, put } from './ui.js'
import { list, say } from './words.js'

const PARTS = ['skin', 'hair', 'top', 'bottoms', 'shoes']
const FIGURES = { pf: 'traveller.woman', pm: 'traveller.man' }
/** Milliseconds for which a press counts, until the game has answered. */
const PATIENCE = 1500
const TURN = 0.45

/** What the game keeps of a name while it is being written: letters of any alphabet, digits and what stands in names. */
export const letters = (text, most) => Array.from(text.replace(/[^\p{L}\p{M}\p{N} .'’-]/gu, '').replace(/^ +/, '').replace(/ {2,}/g, ' ')).slice(0, most).join('')

export function makeTraveller(layer) {
  let open = false
  let made = null
  let framed = ''
  const send = (what) => layer.send('traveller:' + what)

  /** One of several, as with radio buttons: Tab comes to the chosen one, the arrows go on from there. */
  function choice(id, all, draw, choose) {
    const row = h('div', { class: 'wl-choice wl-choice-' + id, role: 'radiogroup', 'aria-label': say('traveller.' + id) })
    let wish = null
    let wished = 0
    const buttons = all.map((one) => {
      const button = draw(one)
      for (const [name, value] of Object.entries({ role: 'radio', 'aria-checked': false, 'data-id': one.id })) button.setAttribute(name, value)
      button.addEventListener('click', () => pick(one.id))
      return button
    })
    function pick(now) {
      wish = now
      wished = performance.now()
      paint(now)
      choose(now)
    }
    function paint(now) {
      const at = all.findIndex((one) => one.id === now)
      buttons.forEach((button, i) => {
        mark(button, 'aria-checked', i === at)
        mark(button, 'tabindex', i === Math.max(at, 0) ? 0 : -1)
      })
      group.chosen?.(all[at])
    }
    row.addEventListener('keydown', (event) => {
      const by = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[event.code]
      const from = buttons.indexOf(event.target)
      if (!by || from < 0) return
      event.preventDefault()
      const to = (from + by + all.length) % all.length
      pick(all[to].id)
      buttons[to].focus()
    })
    row.append(...buttons)
    const group = {
      row,
      tell(now) {
        if (wish !== null && (now === wish || performance.now() - wished > PATIENCE)) wish = null
        if (wish === null) paint(now)
      },
      forget: () => (wish = null),
    }
    return group
  }

  function make(t) {
    const groups = {}
    const body = h('div', { class: 'wl-trav-body wl-scroll' })

    const field = h('input', { class: 'wl-field', id: 'wl-trav-name', autocomplete: 'off', autocapitalize: 'words', spellcheck: 'false', enterkeyhint: 'done', placeholder: say('traveller.name_hint') })
    const tell = () => {
      const text = letters(field.value, t.nameMost ?? 16)
      if (text !== field.value) field.value = text
      send('name:' + text.trim())
    }
    // Some alphabets are written in several strokes. Nothing is touched before a letter is there.
    field.addEventListener('input', (event) => event.isComposing || tell())
    field.addEventListener('compositionend', tell)
    field.addEventListener('blur', tell)
    field.addEventListener('keydown', (event) => event.key === 'Enter' && !event.isComposing && field.blur())
    body.append(h('div', { class: 'wl-trav-part' }, h('label', { for: 'wl-trav-name', text: say('traveller.name') }), field))

    const coming = h('p', { class: 'wl-told wl-trav-coming', role: 'status' })
    groups.who = choice('figure', t.choices.who.map((id) => ({ id })), (one) => h('button', { class: 'wl-trav-who', text: say(FIGURES[one.id] ?? one.id) }), (id) => send('who:' + id))
    body.append(h('div', { class: 'wl-trav-part' }, h('h3', { text: say('traveller.figure') }), groups.who.row, coming))

    // Only some builds have faces to choose from, and each figure has its own.
    const faces = h('div', { class: 'wl-trav-part' })
    body.append(faces)
    const face = (ids, now) => {
      if (faces.dataset.ids !== String(ids)) {
        faces.dataset.ids = String(ids)
        faces.hidden = ids.length < 2
        groups.face = choice('face', ids.map((id) => ({ id })), (one) => h('button', { class: 'wl-trav-who wl-trav-face', text: String(ids.indexOf(one.id) + 1) }), (id) => send('face:' + id))
        faces.replaceChildren(h('h3', { text: say('traveller.face') }), groups.face.row)
      }
      groups.face.tell(now)
    }

    for (const part of PARTS.filter((one) => t.choices[one]?.length)) {
      // The words of the page go before those that came with the colours.
      const names = list('traveller.swatches.' + part)
      const all = t.choices[part].map((one, i) => ({ ...one, name: names.length === t.choices[part].length ? names[i] : one.name }))
      const group = choice(part, all, (one) => h('button', { class: 'wl-swatch', style: `--c:${/^#[0-9a-f]{6}$/i.test(one.colour) ? one.colour : '#888888'}`, title: one.name, 'aria-label': one.name }, icon('check')), (id) => send('look:' + JSON.stringify({ [part]: id })))
      const chosen = h('small')
      group.chosen = (one) => put(chosen, one?.name ?? '')
      groups[part] = group
      body.append(h('div', { class: 'wl-trav-part' }, h('h3', {}, say('traveller.' + part), chosen), group.row))
    }

    const forget = () => ['face', ...PARTS].forEach((part) => groups[part]?.forget())
    const go = h('button', { class: 'wl-press wl-main wl-trav-go', onclick: () => finish() }, h('span'))
    const panel = h(
      'section',
      { class: 'wl-trav', role: 'dialog', 'aria-labelledby': 'wl-trav-title', tabindex: -1 },
      h('header', {}, h('h2', { class: 'wl-title', id: 'wl-trav-title', text: say('traveller.title') }), h('p', { class: 'wl-quiet', text: say('traveller.lead') })),
      body,
      h(
        'footer',
        {},
        press('dice', say('traveller.surprise'), () => (forget(), send('surprise')), { class: 'wl-trav-any' }),
        press('undo', say('traveller.reset'), () => (forget(), send('reset')), { quiet: true, class: 'wl-trav-first' }),
        go,
      ),
    )
    const turn = h(
      'div',
      { class: 'wl-trav-turn' },
      press('back', say('traveller.left'), () => send('turn:' + -TURN), { quiet: true, class: 'wl-round' }),
      h('span', { text: say('traveller.turn') }),
      press('next', say('traveller.right'), () => send('turn:' + TURN), { quiet: true, class: 'wl-round' }),
    )
    const all = h('div', { class: 'wl-trav-all' }, turn, panel)
    layer.root.append(all)
    return { all, panel, turn, field, groups, face, coming, go }
  }

  function finish() {
    made.field.blur()
    send('done')
  }

  /** Tells the game which part of the window is free for the figure. */
  function frame() {
    if (!open) return
    // Where it comes to lie, not where it is just now while it slides in.
    const { offsetLeft: left, offsetTop: top } = made.panel
    const beside = top < innerHeight * 0.25
    const wide = beside ? left / innerWidth : 1
    const tall = beside ? 1 : top / innerHeight
    made.turn.style.cssText = `right:${100 - wide * 100}%;bottom:${100 - tall * 100}%`
    const now = [0, 0, wide, tall].map((n) => +n.toFixed(3)).join(':')
    if (now !== framed) send('frame:' + (framed = now))
  }
  addEventListener('resize', frame)

  return {
    isOpen: () => open,
    ask: () => send('open'),
    /** True while the picture belongs to this screen. */
    tick(s) {
      const t = s.traveller
      const on = !!t?.open && !!t.choices
      if (on !== open) {
        open = on
        layer.hold('traveller', on)
        if (on) {
          made = make(t)
          framed = ''
          send('here')
          frame()
          made.field.value = t.name ?? ''
          made.panel.focus({ preventScroll: true })
        } else {
          const inside = made.all.contains(document.activeElement)
          made.all.remove()
          made = null
          if (inside) layer.toGame()
        }
      }
      if (!on) return false
      put(made.go.firstChild, say(t.first ? 'traveller.begin' : 'traveller.done'))
      made.groups.who.tell(t.coming || t.who)
      made.face((t.choices.face ?? []).map((one) => one.id), t.face)
      put(made.coming, t.coming ? say('traveller.coming') : '')
      mark(made.panel, 'aria-busy', !!t.coming)
      for (const part of PARTS) made.groups[part]?.tell(t.look?.[part])
      return true
    },
    /** True for a key that nothing else may use. The rest is for the button that has the focus. */
    key({ code, target }) {
      const chosen = target.closest?.('[role=radio]')
      if ((code === 'ArrowLeft' || code === 'ArrowRight') && !chosen) send('turn:' + (code === 'ArrowLeft' ? -TURN : TURN) / 2)
      else if (code === 'Escape') {
        if (!layer.now.traveller?.first) finish()
      } else if (made.all.contains(target)) return false
      else if (code === 'Tab') made.panel.focus({ preventScroll: true })
      return true
    },
  }
}
