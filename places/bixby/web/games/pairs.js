// Sixteen cards, eight things of the coast.
import { h, mark } from '../ui.js'
import { say } from '../words.js'

const art = {
  sun: '<circle cx="24" cy="24" r="9" fill="#ffb256"/><path d="M24 5v6m0 26v6M5 24h6m26 0h6M10.5 10.5l4.3 4.3m18.4 18.4l4.3 4.3m0-27l-4.3 4.3M14.8 33.2l-4.3 4.3" stroke="#ffb256" stroke-width="3.5" stroke-linecap="round"/>',
  wave: '<path d="M4 33q9-19 22-17 11 2 9 11-2 6-8 3 1 9 17 6" fill="none" stroke="#2b87a0" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>',
  light: '<path d="M18 42l3-25h6l3 25z" fill="#e8553f"/><path d="M19.5 30h9l.8 6H18.8z" fill="#fff"/><path d="M19 10h10v7H19z" fill="#ffd75f"/><path d="M17 10l7-5 7 5z" fill="#33424f"/><path d="M31 13l11-4m-11 6l11 3M17 13L6 9m11 6L6 18" stroke="#ffb256" stroke-width="2" stroke-linecap="round"/>',
  bridge: '<path d="M4 33h40" stroke="#c8412c" stroke-width="4"/><path d="M14 8v32M34 8v32" stroke="#c8412c" stroke-width="4"/><path d="M4 24q6-3 10-14 10 24 20 0 4 11 10 14" fill="none" stroke="#c8412c" stroke-width="2"/><path d="M19 22v10m5-8v8m5-10v10M9 20v12m30-12v12" stroke="#c8412c" stroke-width="1.5"/>',
  palm: '<path d="M25 42q-3-12 1-24" fill="none" stroke="#8a5a35" stroke-width="4" stroke-linecap="round"/><path d="M26 18Q18 7 8 15q10-2 18 3zM26 18Q33 6 42 14q-10-2-16 4zM26 18Q13 18 11 29q6-9 15-11zM26 18q13 1 15 12-6-9-15-12z" fill="#3f9d6a"/>',
  board: '<path d="M33 5q7 14-4 26-7 8-15 11 1-9 6-18Q27 11 33 5z" fill="#4d92ff"/><path d="M33 5Q24 22 14 42" stroke="#fff" stroke-width="2"/><path d="M19 42l6 1-1-5" fill="#33424f"/>',
  whale: '<path d="M24 41V25q-1-8-9-7-8 0-10-8 10-3 16 3 2 3 3 6 1-3 3-6 6-6 16-3-2 8-10 8-8-1-9 7" fill="#3b6f8f"/><path d="M11 42q6-4 13 0t13 0" fill="none" stroke="#2b87a0" stroke-width="3" stroke-linecap="round"/>',
  van: '<path d="M5 33V20q0-7 7-7h24q5 0 6 7l1 13z" fill="#63c98f"/><path d="M5 25h38l.5 8H5z" fill="#fff6e3"/><path d="M9 17h7v6H8zM19 17h8v6h-8zM30 17h7l2 6h-9z" fill="#31506b"/><circle cx="14" cy="34" r="4.5" fill="#33424f"/><circle cx="34" cy="34" r="4.5" fill="#33424f"/><path d="M10 10h26" stroke="#e8553f" stroke-width="3" stroke-linecap="round"/>',
}
const names = { sun: 'Sun', wave: 'Wave', light: 'Lighthouse', bridge: 'Bridge', palm: 'Palm', board: 'Surfboard', whale: 'Whale', van: 'Van' }

export function pairs(box, { score, over }) {
  const grid = h('div', { class: 'wl-cards', role: 'group' })
  box.append(grid)
  let cards = []
  let up = []
  let moves = 0
  let live = false
  let timer = 0

  function deal() {
    const deck = [...Object.keys(art), ...Object.keys(art)]
    for (let i = deck.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1))
      ;[deck[i], deck[j]] = [deck[j], deck[i]]
    }
    cards = deck.map((kind, i) => {
      const face = h('span', { class: 'wl-face' })
      face.innerHTML = `<svg viewBox="0 0 48 48" aria-hidden="true">${art[kind]}</svg>`
      const node = h('button', { class: 'wl-flip', 'aria-label': String(i + 1), onclick: () => turn(card) }, h('span', { class: 'wl-flip-in' }, h('span', { class: 'wl-back' }), face))
      const card = { kind, node, i, up: false, found: false }
      node.dataset.kind = kind
      return card
    })
    grid.replaceChildren(...cards.map((card) => card.node))
  }
  function show(card, on) {
    card.up = on
    card.node.classList.toggle('wl-up', on)
    mark(card.node, 'aria-label', on ? names[card.kind] : String(card.i + 1))
  }
  function back() {
    clearTimeout(timer)
    for (const card of up) if (!card.found) show(card, false)
    up = []
  }
  function turn(card) {
    if (!live || card.up || card.found) return
    if (up.length === 2) back()
    show(card, true)
    up.push(card)
    if (up.length < 2) return
    score(++moves)
    if (up[0].kind === up[1].kind) {
      for (const one of up) {
        one.found = true
        one.node.classList.add('wl-found')
      }
      up = []
      if (cards.every((one) => one.found)) {
        timer = setTimeout(() => {
          live = false
          over(say('games.won'), moves)
        }, 700)
      }
    } else timer = setTimeout(back, 950)
  }
  deal()
  return {
    running: () => live,
    start() {
      clearTimeout(timer)
      up = []
      moves = 0
      score(0)
      deal()
      live = true
    },
    pause: () => (live = false),
    resume: () => (live = true),
    end() {
      live = false
      clearTimeout(timer)
    },
    key(event) {
      const row = getComputedStyle(grid).gridTemplateColumns.split(' ').length
      const way = { ArrowLeft: -1, KeyA: -1, ArrowRight: 1, KeyD: 1, ArrowUp: -row, KeyW: -row, ArrowDown: row, KeyS: row }[event.code]
      const at = cards.findIndex((card) => card.node === document.activeElement)
      if (way) {
        if (event.type === 'keydown') cards[at < 0 ? 0 : (at + way + 16) % 16].node.focus({ preventScroll: true })
        return true
      }
      if (['Space', 'Enter'].includes(event.code)) {
        if (event.type === 'keydown' && !event.repeat) at < 0 ? cards[0].node.focus({ preventScroll: true }) : turn(cards[at])
        return true
      }
      return false
    },
  }
}
