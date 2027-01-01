// YouTube: a link or something from the shelf, a queue, and the place where the picture lies while it is docked.
import { h, icon, press, put } from '../ui.js'
import { say } from '../words.js'
import { address } from '../tube.js'

// On 1 January 2027 each was asked for at YouTube's oEmbed and then played in this frame in Chrome.
// Left out because YouTube refused to play them here: DWcJFNfaw9c (lofi beats), e-ORhEE9VVg (Blank Space), KQ6zr6kCPj8 (Party Rock Anthem).
const shelf = [
  ['LXb3EKWsInQ', 'Costa Rica in 4K', 'Jacob + Katie Schwarz'],
  ['WhWc3b3KhnY', 'Spring', 'Blender Studio'],
  ['4xDzrJKXOOY', 'Synthwave radio', 'Lofi Girl'],
  ['_cMxraX_5RE', 'Sprite Fright', 'Blender Studio'],
  ['aqz-KE-bpKQ', 'Big Buck Bunny', 'Blender'],
  ['eRsGyueVLvQ', 'Sintel', 'Blender'],
  ['R6MlUcmOul8', 'Tears of Steel', 'Blender'],
  ['UXqq0ZvbOnk', 'Charge', 'Blender Studio'],
  ['SkVqJ1SGeL0', 'Caminandes 3', 'Blender'],
]

export function video(pane, layer) {
  const { tube } = layer
  const slot = h('div', { class: 'wl-slot' })
  tube.setSlot(slot)
  const field = h('input', { class: 'wl-field', type: 'text', inputmode: 'url', autocomplete: 'off', spellcheck: 'false', placeholder: say('screen.video.field'), 'aria-label': say('screen.video.field') })
  const told = h('p', { class: 'wl-told', role: 'status' })
  const link = h('a', { class: 'wl-link', target: '_blank', rel: 'noopener noreferrer', hidden: true })
  const queue = press('more', say('screen.video.queue'), () => take(true), { class: 'wl-enqueue' })
  const form = h('form', { class: 'wl-row', novalidate: true }, field, h('button', { type: 'submit', class: 'wl-press wl-main' }, icon('play'), h('span', { text: say('screen.video.play') })), queue)
  const empty = h('p', { class: 'wl-quiet', text: say('screen.video.empty') })
  const waiting = h('ol', { class: 'wl-queue' })
  const cards = h('div', { class: 'wl-shelf' })
  pane.append(h('div', { class: 'wl-video-top' }, form, h('div', { class: 'wl-told-row' }, told, link)), slot, h('div', { class: 'wl-scroll wl-video-list' }, waiting, empty, h('h3', { text: say('video.shelf') }), cards, h('p', { class: 'wl-quiet wl-foot', text: say('screen.video.privacy') })))

  const tell = (words, url) => {
    put(told, words)
    link.hidden = !url
    if (url) {
      link.href = url
      put(link, say('video.search'))
    }
  }
  const start = (film) => tell(tube.play(film))

  function take(later) {
    const film = address(field.value)
    if (!film) {
      const words = field.value.trim()
      tell(words ? say('screen.video.bad') : '', words && !/^https?:/i.test(words) ? 'https://www.youtube.com/results?search_query=' + encodeURIComponent(words) : '')
      return field.focus()
    }
    const known = shelf.find(([id]) => id === film.id)
    if (known) film.title = known[1]
    field.value = ''
    if (later && tube.film) {
      tube.add(film)
      tell(say('video.queued'))
    } else start(film)
    field.blur()
  }
  form.addEventListener('submit', (event) => {
    event.preventDefault()
    take(false)
  })
  field.addEventListener('input', () => tell(''))

  for (const [id, title, channel] of shelf) {
    const still = h('i', { class: 'wl-still' })
    const card = h(
      'div',
      { class: 'wl-film', 'data-film': id },
      h('button', { class: 'wl-film-play', onclick: () => start({ id, title }), 'aria-label': `${say('screen.video.play')}: ${title}` }, still, h('b', { text: title }), h('small', { text: channel })),
      press('more', `${say('screen.video.queue')}: ${title}`, () => (tube.film ? (tube.add({ id, title }), tell(say('video.queued'))) : start({ id, title })), { quiet: true, class: 'wl-film-add' }),
    )
    cards.append(card)
  }
  // The stills come from YouTube's picture server, and only once this page is looked at.
  let stills = false
  function dress() {
    if (stills || !navigator.onLine) return
    stills = true
    for (const card of cards.children) {
      const img = h('img', { alt: '', loading: 'lazy', decoding: 'async', referrerpolicy: 'no-referrer', width: 320, height: 180 })
      img.addEventListener('error', () => img.remove())
      img.src = `https://i.ytimg.com/vi/${card.dataset.film}/mqdefault.jpg`
      card.querySelector('.wl-still').append(img)
    }
  }

  function draw() {
    const there = !!tube.film
    pane.classList.toggle('wl-has-film', there)
    pane.classList.toggle('wl-docked', there && tube.mode === 'dock')
    empty.hidden = there
    waiting.hidden = !tube.queue.length
    waiting.replaceChildren(
      ...tube.queue.map((film, i) =>
        h('li', {}, h('span', { text: film.title || film.id || film.list }), !i && press('skip', say('video.skip'), () => tube.next(), { quiet: true }), press('close', say('video.remove'), () => (tube.queue.splice(i, 1), draw()), { quiet: true })),
      ),
    )
  }
  tube.changed.add(draw)
  draw()
  const net = () => {
    if (navigator.onLine) {
      dress()
      if (told.textContent === say('screen.video.offline')) tell('')
    } else tell(say('screen.video.offline'))
  }
  addEventListener('online', () => pane.offsetParent && net())
  addEventListener('offline', () => pane.offsetParent && net())

  return {
    shown() {
      tube.home(true)
      draw()
      net()
    },
    gone: () => tube.home(false),
  }
}
