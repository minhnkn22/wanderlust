// A starting light: two amber lamps, then green after a while that nobody can guess.
import { h, put } from '../ui.js'
import { say } from '../words.js'

export function reflex(box, { score, over }) {
  const lamps = [0, 1, 2].map((i) => h('i', { class: 'wl-lamp wl-lamp-' + i }))
  const word = h('b')
  const pad = h('button', { class: 'wl-launch' }, h('span', { class: 'wl-lamps' }, ...lamps), word)
  box.append(pad)
  let live = false
  let green = 0
  const timers = []

  const clear = () => timers.splice(0).forEach(clearTimeout)
  function light(n, text) {
    pad.dataset.lit = n
    put(word, text)
  }
  function start() {
    clear()
    live = true
    green = 0
    score(null)
    light(0, say('games.wait'))
    timers.push(
      setTimeout(() => light(1, say('games.wait')), 600),
      setTimeout(() => light(2, say('games.wait')), 1200),
      setTimeout(
        () => {
          light(3, say('games.now'))
          // The clock runs from the moment that the lamp is on the glass, and not from when it was asked for.
          requestAnimationFrame((now) => (green = now))
        },
        2100 + Math.random() * 2600,
      ),
    )
  }
  function tap(at) {
    if (!live) return
    live = false
    clear()
    if (!green) {
      light(4, say('games.early'))
      return over(say('games.early'), null)
    }
    const took = Math.max(1, Math.round(at - green))
    score(took)
    over(`${took} ${say('games.ms')}`, took)
  }
  pad.addEventListener('pointerdown', (event) => {
    event.preventDefault()
    tap(event.timeStamp)
  })
  light(0, '')
  return {
    running: () => live,
    start,
    // A start that was broken off is not worth finishing.
    pause() {
      live = false
      clear()
      light(0, '')
    },
    resume: start,
    end() {
      live = false
      clear()
    },
    key(event) {
      if (!['Space', 'Enter'].includes(event.code)) return false
      if (event.type === 'keydown' && !event.repeat) tap(event.timeStamp)
      return true
    },
  }
}
