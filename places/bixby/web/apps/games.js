// The shelf of games and the frame that one is played in. A game stops its clock whenever it is not seen.
import { h, icon, keep, number, press, put } from '../ui.js'
import { say } from '../words.js'
import { pairs } from '../games/pairs.js'
import { reflex } from '../games/reflex.js'
import { snake } from '../games/snake.js'
import { stack } from '../games/stack.js'

// What counts, and whether less of it is better.
const kinds = {
  pairs: { make: pairs, unit: 'games.moves', less: true },
  reflex: { make: reflex, unit: 'games.ms', less: true },
  snake: { make: snake, unit: 'games.cars' },
  stack: { make: stack, unit: 'games.boards' },
}
const bests = keep('games', (v) => Object.fromEntries(Object.keys(kinds).map((id) => [id, number(v?.[id], 0, 1e6, null)])))

const covers = {
  pairs: '<rect x="-80" width="320" height="90" fill="#1c6f86"/><g transform="rotate(-9 60 46)"><rect x="40" y="18" width="40" height="54" rx="6" fill="#fff6e3"/><circle cx="60" cy="45" r="11" fill="#ffb256"/><path d="M60 27v5m0 26v5m-18-18h5m26 0h5M47 32l4 4m18 18l4 4m0-26l-4 4M51 54l-4 4" stroke="#ffb256" stroke-width="3" stroke-linecap="round"/></g><g transform="rotate(8 102 46)"><rect x="82" y="18" width="40" height="54" rx="6" fill="#fff6e3"/><path d="M87 50q7-9 15 0t15 0M87 41q7-9 15 0t15 0" fill="none" stroke="#1c6f86" stroke-width="4" stroke-linecap="round"/></g>',
  reflex: '<rect x="-80" width="320" height="90" fill="#232a33"/><path d="M0 90l58-52h44l58 52z" fill="#39424d"/><path d="M80 40v6m0 8v10m0 10v14" stroke="#ffd75f" stroke-width="3"/><rect x="60" y="10" width="40" height="17" rx="8.5" fill="#0d1218"/><circle cx="70" cy="18.5" r="5" fill="#4b3130"/><circle cx="80" cy="18.5" r="5" fill="#4b4430"/><circle cx="90" cy="18.5" r="5" fill="#63f0a7"/><path d="M62 72q0-10 6-10h24q6 0 6 10v8H62z" fill="#e8553f"/><path d="M67 63h26l2 7H65z" fill="#1a2028"/>',
  snake: '<rect x="-80" width="320" height="90" fill="#e7cf9f"/><path d="M-80 0H34q-12 22 0 44t-6 46H-80z" fill="#2b87a0"/><path d="M34 0q-12 22 0 44t-6 46" fill="none" stroke="#fff" stroke-width="4" opacity=".7"/><path d="M58 76V48q0-10 10-10h34q10 0 10-10V12" fill="none" stroke="#4a4f55" stroke-width="16" stroke-linejoin="round"/><g><rect x="53" y="62" width="10" height="15" rx="3" fill="#ffb256"/><rect x="53" y="44" width="10" height="15" rx="3" fill="#4d92ff"/><rect x="70" y="33" width="15" height="10" rx="3" fill="#63c98f"/><rect x="88" y="33" width="15" height="10" rx="3" fill="#e8553f"/><rect x="107" y="12" width="10" height="15" rx="3" fill="#fff"/></g>',
  stack: '<rect x="-80" width="320" height="90" fill="#f5b07a"/><circle cx="122" cy="28" r="13" fill="#fff0c9"/><path d="M-80 66q20-7 40 0t40 0 40 0 40 0 40 0 40 0 40 0 40 0v24H-80z" fill="#2b87a0"/><rect x="42" y="61" width="76" height="9" rx="4.5" fill="#fff6e3"/><rect x="45" y="51" width="70" height="9" rx="4.5" fill="#e8553f"/><rect x="45" y="41" width="62" height="9" rx="4.5" fill="#4d92ff"/><rect x="49" y="31" width="58" height="9" rx="4.5" fill="#ffd75f"/><rect x="26" y="15" width="58" height="9" rx="4.5" fill="#63c98f"/><path d="M76 65.5h8M76 55.5h8M72 45.5h8M74 35.5h8M51 19.5h8" stroke="#10202e" stroke-opacity=".35" stroke-width="2"/>',
}

export function games(pane, layer) {
  let game = null
  let which = null

  const tiles = h('div', { class: 'wl-tiles wl-games' })
  const best = {}
  for (const id of Object.keys(kinds)) {
    const art = h('i', { class: 'wl-cover' })
    art.innerHTML = `<svg viewBox="-70 0 300 90" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${covers[id]}</svg>`
    best[id] = h('small')
    tiles.append(h('button', { class: 'wl-tile wl-game', 'data-game': id, onclick: () => open(id) }, art, h('b', { text: say(`screen.games.${id}.name`) }), h('span', { text: say(`screen.games.${id}.how`) }), best[id]))
  }
  const title = h('b')
  const score = h('span', { class: 'wl-score', role: 'status' })
  const board = h('div', { class: 'wl-board' })
  const cover = h('div', { class: 'wl-over', hidden: true })
  const table = h('div', { class: 'wl-table', hidden: true }, h('div', { class: 'wl-table-head' }, press('back', say('games.back'), () => leave()), title, score), h('div', { class: 'wl-field-of-play' }, board, cover))
  pane.append(tiles, table)

  const counted = (id, value) => (id === 'reflex' ? `${value} ${say('games.ms')}` : `${say(kinds[id].unit)} ${value}`)
  function bestLine() {
    for (const id of Object.keys(kinds)) put(best[id], bests.get()[id] === null ? '' : `${say('games.best')}: ${counted(id, bests.get()[id])}`)
  }

  const hold = (on) => layer.hold('game', on)
  function veil(words, button, act, detail = '') {
    const go = h('button', { class: 'wl-press wl-main', text: button, onclick: act })
    cover.replaceChildren(h('b', { text: words }), detail && h('span', { text: detail }), go)
    cover.hidden = false
    hold(false)
  }

  function open(id) {
    which = id
    table.dataset.game = id
    tiles.hidden = true
    table.hidden = false
    put(title, say(`screen.games.${id}.name`))
    put(score, '')
    board.replaceChildren()
    game = kinds[id].make(board, {
      score: (value) => put(score, value === null ? '' : counted(id, value)),
      // Over: null where nothing was won or lost that could be counted.
      over(words, value) {
        if (value !== null) {
          const old = bests.get()[id]
          if (old === null || (kinds[id].less ? value < old : value > old)) bests.set({ ...bests.get(), [id]: value })
        }
        bestLine()
        const record = bests.get()[id]
        veil(words, say('games.again'), begin, [value !== null && counted(id, value), record !== null && `${say('games.best')}: ${counted(id, record)}`].filter(Boolean).join('  ·  '))
      },
    })
    game.laid?.()
    veil(say(`screen.games.${id}.name`), say('games.play'), begin, say(`screen.games.${id}.how`))
    cover.querySelector('button').focus({ preventScroll: true })
  }
  function begin() {
    cover.hidden = true
    hold(true)
    game.start()
    board.querySelector('button, canvas')?.focus({ preventScroll: true })
  }
  function pause() {
    if (!game?.running()) return
    game.pause()
    veil(say('games.paused'), say('games.resume'), () => {
      cover.hidden = true
      hold(true)
      game.resume()
      board.querySelector('button, canvas')?.focus({ preventScroll: true })
    })
  }
  function leave() {
    game?.end()
    game = which = null
    hold(false)
    tiles.hidden = false
    table.hidden = true
    bestLine()
    tiles.querySelector('button').focus({ preventScroll: true })
  }
  bestLine()
  document.addEventListener('visibilitychange', () => document.hidden && pause())

  return {
    gone: pause,
    rest: pause,
    laid: () => game?.laid?.(),
    key(event) {
      if (!game) return false
      if (event.type === 'keydown' && event.code === 'Escape') {
        if (game.running()) pause()
        else leave()
        return true
      }
      if (!cover.hidden) {
        // Space and Enter press the one button there is, wherever the focus went.
        if (['Space', 'Enter'].includes(event.code) && !cover.contains(document.activeElement)) {
          if (event.type === 'keydown' && !event.repeat) cover.querySelector('button').click()
          return true
        }
        return false
      }
      return game.key(event)
    },
  }
}
